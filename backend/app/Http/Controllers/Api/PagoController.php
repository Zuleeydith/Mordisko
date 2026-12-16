<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class PagoController extends Controller
{
    // Consultar pagos pendientes.
    // Administradores y empleados pueden consultar.
    public function pendientes(Request $request)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar los pagos pendientes.',
            ], 403);
        }

        $pagos = DB::table('pago as pa')
            ->join('pedido as pe', 'pe.id_pedido', '=', 'pa.id_pedido')
            ->leftJoin('usuario as u', 'u.id_usuario', '=', 'pe.id_usuario')
            ->where('pa.estado', 'PENDIENTE')
            ->select(
                'pa.id_pago',
                'pa.id_pedido',
                'pe.numero_pedido',
                'pe.estado as estado_pedido',
                'pe.fecha_pedido',
                'pe.total',
                'pa.monto',
                'pa.metodo_pago_solicitado',
                'pa.estado as estado_pago',
                'u.nombre_usuario',
                'u.correo'
            )
            ->orderBy('pe.fecha_pedido', 'ASC')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $pagos,
        ]);
    }

    // Consultar un pago específico.
    public function show(Request $request, $id)
    {
        $usuario = $request->user();

        $pago = DB::table('pago as pa')
            ->join('pedido as pe', 'pe.id_pedido', '=', 'pa.id_pedido')
            ->leftJoin('usuario as u', 'u.id_usuario', '=', 'pe.id_usuario')
            ->where('pa.id_pago', $id)
            ->select(
                'pa.id_pago',
                'pa.id_pedido',
                'pa.metodo_pago',
                'pa.metodo_pago_solicitado',
                'pa.monto',
                'pa.fecha_pago',
                'pa.estado',
                'pe.numero_pedido',
                'pe.estado as estado_pedido',
                'pe.fecha_pedido',
                'u.id_usuario as id_cliente',
                'u.nombre_usuario',
                'u.correo'
            )
            ->first();

        if (! $pago) {
            return response()->json([
                'success' => false,
                'message' => 'El pago indicado no existe.',
            ], 404);
        }

        // Los clientes solamente pueden consultar sus propios pagos.
        if (
            ! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO']) &&
            $pago->id_cliente != $usuario->id_usuario
        ) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar este pago.',
            ], 403);
        }

        return response()->json([
            'success' => true,
            'data' => $pago,
        ]);
    }

    // Confirmar un pago.
    // Administradores y empleados pueden confirmar pagos de plataforma.
    public function confirmar(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para confirmar pagos.',
            ], 403);
        }

        $datos = $request->validate([
            'metodo_pago' => 'required|in:EFECTIVO,YAPPY',
        ]);

        try {
            DB::transaction(function () use ($id, $usuario, $datos) {

                // Buscar y bloquear el pago.
                $pago = DB::table('pago')
                    ->where('id_pago', $id)
                    ->lockForUpdate()
                    ->first();

                if (! $pago) {
                    throw new \Exception('El pago indicado no existe.');
                }

                if ($pago->estado !== 'PENDIENTE') {
                    throw new \Exception('Este pago no está pendiente de confirmación.');
                }

                $pedido = DB::table('pedido')
                    ->where('id_pedido', $pago->id_pedido)
                    ->lockForUpdate()
                    ->first();

                if (! $pedido) {
                    throw new \Exception('El pedido indicado no existe.');
                }

                if ($pedido->tipo_pedido !== 'PLATAFORMA' || $pedido->estado !== 'LISTO') {
                    throw new \Exception('El pedido debe estar listo para confirmar el pago.');
                }

                // El procedimiento recibe el ID del pedido,
                // no el ID del pago.
                DB::statement(
                    'CALL public.sp_confirmar_pago(?, ?, ?)',
                    [
                        $pago->id_pedido,
                        $usuario->id_usuario,
                        $datos['metodo_pago'],
                    ]
                );
            });

            return response()->json([
                'success' => true,
                'message' => 'El pago fue confirmado y la venta se registró correctamente.',
            ]);

        } catch (QueryException $e) {

            report($e);

            return response()->json([
                'success' => false,
                'message' => 'No se pudo confirmar el pago.',
            ], 422);

        } catch (\Exception $e) {

            return response()->json([
                'success' => false,
                'message' => $e->getMessage(),
            ], 422);
        }
    }
}
