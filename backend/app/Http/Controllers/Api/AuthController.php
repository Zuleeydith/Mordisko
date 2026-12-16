<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Usuario;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\PersonalAccessToken;

class AuthController extends Controller
{
    /**
     * Registrar un nuevo cliente.
     * POST /api/register
     */
    public function register(Request $request)
    {
        $datos = $request->validate([
            'nombre_usuario' => ['required', 'string', 'max:100'],
            'correo' => [
                'required',
                'email',
                'max:254',
                function ($attribute, $value, $fail) {
                    $existe = Usuario::whereRaw(
                        'LOWER(correo) = LOWER(?)',
                        [$value]
                    )->exists();

                    if ($existe) {
                        $fail('Este correo electrónico ya está registrado.');
                    }
                }
            ],
            'contrasena' => ['required', 'string', 'min:8'],
            'telefono' => ['nullable', 'string', 'max:20']
        ]);

        $usuario = Usuario::create([
            'nombre_usuario' => $datos['nombre_usuario'],
            'correo' => strtolower(trim($datos['correo'])),
            'contrasena_hash' => Hash::make($datos['contrasena']),
            'telefono' => $datos['telefono'] ?? null,
            'rol' => 'CLIENTE',
            'estado' => true
        ]);

        $token = $usuario->createToken('mordisko')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Usuario registrado correctamente.',
            'data' => [
                'usuario' => [
                    'id_usuario' => $usuario->id_usuario,
                    'nombre_usuario' => $usuario->nombre_usuario,
                    'correo' => $usuario->correo,
                    'telefono' => $usuario->telefono,
                    'rol' => $usuario->rol
                ],
                'token' => $token
            ]
        ], 201);
    }

    /**
     * Iniciar sesión.
     * POST /api/login
     */
    public function login(Request $request)
    {
        $datos = $request->validate([
            'correo' => ['required', 'email'],
            'contrasena' => ['required', 'string']
        ]);

        $usuario = Usuario::whereRaw(
            'LOWER(correo) = LOWER(?)',
            [trim($datos['correo'])]
        )->first();

        if (
            !$usuario ||
            !$usuario->estado ||
            !Hash::check($datos['contrasena'], $usuario->contrasena_hash)
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Correo o contraseña incorrectos.'
            ], 401);
        }

        $token = $usuario->createToken('mordisko')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Inicio de sesión exitoso.',
            'data' => [
                'usuario' => [
                    'id_usuario' => $usuario->id_usuario,
                    'nombre_usuario' => $usuario->nombre_usuario,
                    'correo' => $usuario->correo,
                    'telefono' => $usuario->telefono,
                    'rol' => $usuario->rol
                ],
                'token' => $token
            ]
        ], 200);
    }

    /**
     * Cerrar sesión.
     * POST /api/logout
     */
    public function logout(Request $request)
    {
        $token = $request->user()->currentAccessToken();

        if ($token instanceof PersonalAccessToken) {
            $token->delete();
        }

        return response()->json([
            'success' => true,
            'message' => 'Sesión cerrada correctamente.'
        ], 200);
    }
}
