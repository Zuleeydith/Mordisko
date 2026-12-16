<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Database\QueryException;

class InventarioController extends Controller
{
    // Consultar todos los ingredientes y sus existencias.
    public function index(Request $request)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede consultar el inventario.'
            ], 403);
        }

        $filters = $request->validate([
            'q' => 'nullable|string|max:100',
            'estado' => 'nullable|in:todos,disponibles,stock_bajo,agotados',
            'administrativo' => 'nullable|in:todos,activos,inactivos',
            'receta' => 'nullable|in:todos,habilitados,no_disponibles',
            'page' => 'nullable|integer|min:1',
            'per_page' => 'nullable|integer|min:1|max:100',
        ]);

        $cantidadDisponible = 'COALESCE(inv.cantidad_actual, 0) - COALESCE(inv.cantidad_reservada, 0)';
        $stockBajo = $cantidadDisponible . ' <= COALESCE(inv.cantidad_minima, 0)';

        $query = DB::table('ingrediente as i')
            ->leftJoin('inventario as inv', 'i.id_ingrediente', '=', 'inv.id_ingrediente')
            ->select(
                'i.id_ingrediente',
                'i.nombre_ingrediente',
                'i.unidad_medida',
                'i.activo',
                'i.disponible',
                'inv.id_inventario',
                'inv.cantidad_actual',
                'inv.cantidad_reservada',
                'inv.cantidad_minima',
                'inv.fecha_actualizacion'
            )
            ->selectRaw("{$cantidadDisponible} AS cantidad_disponible")
            ->selectRaw('
                CASE
                    WHEN inv.id_inventario IS NULL THEN TRUE
                    ELSE inv.cantidad_actual - inv.cantidad_reservada
                         <= inv.cantidad_minima
                END AS stock_bajo
            ')
            ->selectSub(
                DB::table('producto_ingrediente as pi')
                    ->join('producto as p', 'p.id_producto', '=', 'pi.id_producto')
                    ->whereColumn('pi.id_ingrediente', 'i.id_ingrediente')
                    ->where('p.activo', true)
                    ->where('p.disponible', true)
                    ->selectRaw("STRING_AGG(p.nombre_producto, ', ' ORDER BY p.nombre_producto)"),
                'productos_que_usan'
            );

        if (!empty($filters['q'])) {
            $query->where('i.nombre_ingrediente', 'ilike', '%' . $filters['q'] . '%');
        }

        if (($filters['administrativo'] ?? 'todos') === 'activos') {
            $query->where('i.activo', true);
        } elseif (($filters['administrativo'] ?? 'todos') === 'inactivos') {
            $query->where('i.activo', false);
        }

        if (($filters['receta'] ?? 'todos') === 'habilitados') {
            $query->where('i.disponible', true);
        } elseif (($filters['receta'] ?? 'todos') === 'no_disponibles') {
            $query->where('i.disponible', false);
        }

        switch ($filters['estado'] ?? 'todos') {
            case 'disponibles':
                $query->where('i.activo', true)->whereRaw("{$cantidadDisponible} > 0");
                break;
            case 'stock_bajo':
                $query->where('i.activo', true)->whereRaw($stockBajo);
                break;
            case 'agotados':
                $query->where('i.activo', true)->whereRaw("{$cantidadDisponible} <= 0");
                break;
        }

        $page = (int) ($filters['page'] ?? 1);
        $perPage = (int) ($filters['per_page'] ?? 30);
        $total = (clone $query)->count('i.id_ingrediente');
        $ingredientes = $query
            ->orderBy('i.nombre_ingrediente')
            ->orderBy('i.id_ingrediente')
            ->forPage($page, $perPage)
            ->get();

        $resumen = DB::table('ingrediente as i')
            ->leftJoin('inventario as inv', 'i.id_ingrediente', '=', 'inv.id_ingrediente')
            ->selectRaw('COUNT(*) AS total')
            ->selectRaw('COUNT(*) FILTER (WHERE i.activo = TRUE) AS activos')
            ->selectRaw("COUNT(*) FILTER (WHERE i.activo = TRUE AND {$stockBajo}) AS stock_bajo")
            ->selectRaw("COUNT(*) FILTER (WHERE i.activo = TRUE AND {$cantidadDisponible} <= 0) AS agotados")
            ->first();

        return response()->json([
            'success' => true,
            'data' => $ingredientes,
            'meta' => [
                'pagina' => $page,
                'por_pagina' => $perPage,
                'total_filtrado' => $total,
                'paginas' => max(1, (int) ceil($total / $perPage)),
                'resumen' => $resumen,
            ],
        ]);
    }

    // Consultar ingredientes con stock bajo.
    public function stockBajo(Request $request)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede consultar el inventario.'
            ], 403);
        }

        $ingredientes = DB::table('ingrediente as i')
            ->leftJoin('inventario as inv', 'i.id_ingrediente', '=', 'inv.id_ingrediente')
            ->where('i.activo', true)
            ->whereRaw('
                COALESCE(inv.cantidad_actual, 0)
                - COALESCE(inv.cantidad_reservada, 0)
                <= COALESCE(inv.cantidad_minima, 0)
            ')
            ->select(
                'i.id_ingrediente',
                'i.nombre_ingrediente',
                'i.unidad_medida',
                'inv.cantidad_actual',
                'inv.cantidad_reservada',
                'inv.cantidad_minima'
            )
            ->selectRaw('
                COALESCE(inv.cantidad_actual, 0)
                - COALESCE(inv.cantidad_reservada, 0)
                AS cantidad_disponible
            ')
            ->orderBy('i.nombre_ingrediente')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $ingredientes
        ]);
    }

    // Consultar un ingrediente específico.
    public function show(Request $request, $id)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede consultar el inventario.'
            ], 403);
        }

        $ingrediente = DB::table('ingrediente as i')
            ->leftJoin('inventario as inv', 'i.id_ingrediente', '=', 'inv.id_ingrediente')
            ->where('i.id_ingrediente', $id)
            ->select(
                'i.id_ingrediente',
                'i.nombre_ingrediente',
                'i.unidad_medida',
                'i.activo',
                'i.disponible',
                'inv.id_inventario',
                'inv.cantidad_actual',
                'inv.cantidad_reservada',
                'inv.cantidad_minima',
                'inv.fecha_actualizacion'
            )
            ->selectRaw('
                COALESCE(inv.cantidad_actual, 0)
                - COALESCE(inv.cantidad_reservada, 0)
                AS cantidad_disponible
            ')
            ->first();

        if (!$ingrediente) {
            return response()->json([
                'success' => false,
                'message' => 'El ingrediente indicado no existe.'
            ], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $ingrediente
        ]);
    }

    // Registrar un ingrediente nuevo.
    public function store(Request $request)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede registrar ingredientes.'
            ], 403);
        }

        $datos = $request->validate([
            'nombre_ingrediente' => 'required|string|max:100',
            'unidad_medida' => 'required|string|max:20',
            'activo' => 'sometimes|boolean',
            'disponible' => 'sometimes|boolean'
        ]);

        $datos['nombre_ingrediente'] = trim($datos['nombre_ingrediente']);
        $datos['unidad_medida'] = trim($datos['unidad_medida']);

        if ($datos['nombre_ingrediente'] === '' || $datos['unidad_medida'] === '') {
            return response()->json([
                'success' => false,
                'message' => 'El nombre y la unidad de medida no pueden estar vacíos.'
            ], 422);
        }

        $datos['activo'] = $datos['activo'] ?? true;
        $datos['disponible'] = $datos['disponible'] ?? true;

        $id = DB::table('ingrediente')->insertGetId(
            $datos,
            'id_ingrediente'
        );

        return response()->json([
            'success' => true,
            'message' => 'Ingrediente registrado correctamente.',
            'id_ingrediente' => $id
        ], 201);
    }

    // Actualizar la información de un ingrediente.
    public function update(Request $request, $id)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede actualizar ingredientes.'
            ], 403);
        }

        $existe = DB::table('ingrediente')
            ->where('id_ingrediente', $id)
            ->exists();

        if (!$existe) {
            return response()->json([
                'success' => false,
                'message' => 'El ingrediente indicado no existe.'
            ], 404);
        }

        $datos = $request->validate([
            'nombre_ingrediente' => 'sometimes|required|string|max:100',
            'unidad_medida' => 'sometimes|required|string|max:20',
            'activo' => 'sometimes|boolean',
            'disponible' => 'sometimes|boolean'
        ]);

        if (isset($datos['nombre_ingrediente'])) {
            $datos['nombre_ingrediente'] = trim($datos['nombre_ingrediente']);

            if ($datos['nombre_ingrediente'] === '') {
                return response()->json([
                    'success' => false,
                    'message' => 'El nombre no puede estar vacío.'
                ], 422);
            }
        }

        if (isset($datos['unidad_medida'])) {
            $datos['unidad_medida'] = trim($datos['unidad_medida']);

            if ($datos['unidad_medida'] === '') {
                return response()->json([
                    'success' => false,
                    'message' => 'La unidad de medida no puede estar vacía.'
                ], 422);
            }
        }

        if (empty($datos)) {
            return response()->json([
                'success' => false,
                'message' => 'Debes proporcionar al menos un campo para actualizar.'
            ], 422);
        }

        DB::table('ingrediente')
            ->where('id_ingrediente', $id)
            ->update($datos);

        return response()->json([
            'success' => true,
            'message' => 'Ingrediente actualizado correctamente.'
        ]);
    }

    // Agregar existencias mediante el procedimiento almacenado.
    public function ajustar(Request $request, $id)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede ajustar el inventario.'
            ], 403);
        }

        $datos = $request->validate([
            'cantidad' => 'required|numeric|gt:0'
        ]);

        try {
            DB::transaction(function () use ($id, $usuario, $datos) {
                DB::statement(
                    'CALL public.sp_ajustar_inventario(?, ?, ?)',
                    [
                        $usuario->id_usuario,
                        $id,
                        $datos['cantidad']
                    ]
                );
            });

            $inventario = DB::table('ingrediente as i')
                ->join('inventario as inv', 'i.id_ingrediente', '=', 'inv.id_ingrediente')
                ->where('i.id_ingrediente', $id)
                ->select(
                    'i.id_ingrediente',
                    'i.nombre_ingrediente',
                    'inv.cantidad_actual',
                    'inv.cantidad_reservada',
                    'inv.cantidad_minima'
                )
                ->selectRaw('
                    inv.cantidad_actual - inv.cantidad_reservada
                    AS cantidad_disponible
                ')
                ->first();

            return response()->json([
                'success' => true,
                'message' => 'Existencias agregadas correctamente.',
                'data' => $inventario
            ]);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No fue posible ajustar el inventario. Verifica que el ingrediente exista y esté activo.'
            ], 422);
        }
    }

    // Actualizar la cantidad mínima de un ingrediente.
    public function actualizarMinimo(Request $request, $id)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'Solo un administrador puede modificar el stock mínimo.'
            ], 403);
        }

        $datos = $request->validate([
            'cantidad_minima' => 'required|numeric|gte:0'
        ]);

        $inventario = DB::table('inventario')
            ->where('id_ingrediente', $id)
            ->first();

        if (!$inventario) {
            return response()->json([
                'success' => false,
                'message' => 'Este ingrediente todavía no tiene un registro de inventario. Primero debes agregar existencias.'
            ], 404);
        }

        DB::table('inventario')
            ->where('id_ingrediente', $id)
            ->update([
                'cantidad_minima' => $datos['cantidad_minima'],
                'fecha_actualizacion' => now()
            ]);

        return response()->json([
            'success' => true,
            'message' => 'Cantidad mínima actualizada correctamente.'
        ]);
    }
}
