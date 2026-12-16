<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Usuario;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\Rule;

class UsuarioAdminController extends Controller
{
    private const ROLES = ['CLIENTE', 'EMPLEADO', 'ADMINISTRADOR'];

    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
            'rol' => ['sometimes', 'nullable', Rule::in(self::ROLES)],
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ]);

        $query = Usuario::query()->select([
            'id_usuario',
            'nombre_usuario',
            'correo',
            'rol',
            'estado',
            'fecha_registro',
        ]);

        $search = trim((string) ($filters['q'] ?? ''));
        if ($search !== '') {
            $term = '%'.mb_strtolower($search).'%';
            $query->where(function ($builder) use ($term): void {
                $builder->whereRaw('LOWER(nombre_usuario) LIKE ?', [$term])
                    ->orWhereRaw('LOWER(correo) LIKE ?', [$term]);
            });
        }

        if (! empty($filters['rol'])) {
            $query->where('rol', $filters['rol']);
        }

        $users = $query->orderByDesc('id_usuario')
            ->paginate((int) ($filters['per_page'] ?? 15))
            ->withQueryString();

        return response()->json([
            'success' => true,
            'data' => array_map(fn (Usuario $user): array => $this->userData($user), $users->items()),
            'meta' => [
                'pagina' => $users->currentPage(),
                'paginas' => $users->lastPage(),
                'total_filtrado' => $users->total(),
                'por_pagina' => $users->perPage(),
            ],
        ]);
    }

    public function updateRole(Request $request, int $id): JsonResponse
    {
        $validated = $request->validate([
            'rol' => ['required', 'string', Rule::in(self::ROLES)],
        ]);

        $actorId = (int) $request->user()->getAuthIdentifier();
        $newRole = $validated['rol'];

        try {
            $change = DB::transaction(function () use ($actorId, $id, $newRole): array {
                $connection = DB::connection();
                if ($connection->getDriverName() === 'pgsql') {
                    $connection->select('SELECT pg_advisory_xact_lock(?)', [7242027]);
                }

                $actor = Usuario::query()->whereKey($actorId)->lockForUpdate()->first();
                if (! $actor || ! $actor->estado || $actor->rol !== 'ADMINISTRADOR') {
                    abort(403, 'Solo un administrador activo puede cambiar roles.');
                }

                if ($actorId === $id) {
                    abort(422, 'No puedes cambiar el rol de tu propia cuenta.');
                }

                $target = Usuario::query()->whereKey($id)->lockForUpdate()->firstOrFail();
                $previousRole = $target->rol;

                if (
                    $target->estado
                    && $previousRole === 'ADMINISTRADOR'
                    && $newRole !== 'ADMINISTRADOR'
                ) {
                    $activeAdministrators = Usuario::query()
                        ->where('rol', 'ADMINISTRADOR')
                        ->where('estado', true)
                        ->orderBy('id_usuario')
                        ->lockForUpdate()
                        ->get(['id_usuario'])
                        ->count();

                    if ($activeAdministrators <= 1) {
                        abort(422, 'No se puede degradar al último administrador activo.');
                    }
                }

                $changed = $previousRole !== $newRole;
                if ($changed) {
                    if (
                        $connection->getDriverName() === 'pgsql'
                        && $previousRole === 'CLIENTE'
                        && $newRole === 'EMPLEADO'
                    ) {
                        $connection->statement('CALL public.sp_asignar_empleado(?, ?)', [$actorId, $id]);
                    } else {
                        Usuario::query()->whereKey($id)->update(['rol' => $newRole]);
                    }

                    $target->rol = $newRole;
                    $target->tokens()->delete();
                }

                return [
                    'usuario' => $target,
                    'rol_anterior' => $previousRole,
                    'cambio_realizado' => $changed,
                ];
            });
        } catch (QueryException $exception) {
            report($exception);

            return response()->json([
                'success' => false,
                'message' => 'No se pudo actualizar el rol. Inténtalo nuevamente.',
            ], 500);
        }

        if ($change['cambio_realizado']) {
            Log::info('Cambio de rol de usuario realizado', [
                'administrador_id' => $actorId,
                'usuario_id' => $id,
                'rol_anterior' => $change['rol_anterior'],
                'rol_nuevo' => $newRole,
            ]);
        }

        return response()->json([
            'success' => true,
            'message' => $change['cambio_realizado']
                ? 'El rol del usuario se actualizó correctamente.'
                : 'El usuario ya tenía ese rol.',
            'data' => $this->userData($change['usuario']),
        ]);
    }

    /**
     * @return array{id_usuario: int, nombre_usuario: string, correo: string, rol: string, estado: bool, fecha_registro: string|null}
     */
    private function userData(Usuario $user): array
    {
        return [
            'id_usuario' => (int) $user->id_usuario,
            'nombre_usuario' => (string) $user->nombre_usuario,
            'correo' => (string) $user->correo,
            'rol' => (string) $user->rol,
            'estado' => (bool) $user->estado,
            'fecha_registro' => $user->fecha_registro?->toISOString(),
        ];
    }
}
