<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class VerificarRol
{
    public function handle(
        Request $request,
        Closure $next,
        string ...$roles
    ): Response {
        $usuario = $request->user();

        if (!$usuario) {
            return response()->json([
                'mensaje' => 'No has iniciado sesión.'
            ], 401);
        }

        if (!$usuario->estado) {
            return response()->json([
                'mensaje' => 'Tu cuenta está inactiva.'
            ], 403);
        }

        if (!in_array($usuario->rol, $roles, true)) {
            return response()->json([
                'mensaje' => 'No tienes permiso para realizar esta acción.'
            ], 403);
        }

        return $next($request);
    }
}
