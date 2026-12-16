<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class CajaController extends Controller
{
    // Consultar la caja que está abierta.
    public function actual(Request $request)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar la caja.',
            ], 403);
        }

        $caja = DB::table('caja')
            ->where('estado', 'ABIERTA')
            ->orderByDesc('fecha_apertura')
            ->first();

        if (! $caja) {
            return response()->json([
                'success' => true,
                'message' => 'No hay una caja abierta actualmente.',
                'data' => null,
            ]);
        }

        return response()->json([
            'success' => true,
            'data' => $caja,
        ]);
    }

    // Consultar el historial de cajas.
    public function index(Request $request)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar las cajas.',
            ], 403);
        }

        $cajas = DB::table('caja')
            ->select(
                'id_caja',
                'monto_inicial',
                'monto_final',
                'fecha_apertura',
                'fecha_cierre',
                'estado'
            )
            ->orderByDesc('fecha_apertura')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $cajas,
        ]);
    }

    // Consultar una caja específica.
    public function show(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar la caja.',
            ], 403);
        }

        $caja = DB::table('caja')
            ->where('id_caja', $id)
            ->first();

        if (! $caja) {
            return response()->json([
                'success' => false,
                'message' => 'La caja no existe.',
            ], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $caja,
        ]);
    }

    // Consultar el resumen de ventas de una caja.
    public function resumen(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar el resumen.',
            ], 403);
        }

        $caja = DB::table('caja')
            ->where('id_caja', $id)
            ->first();

        if (! $caja) {
            return response()->json([
                'success' => false,
                'message' => 'La caja no existe.',
            ], 404);
        }

        $resumen = DB::table('venta as v')
            ->join('pedido as pe', 'pe.id_pedido', '=', 'v.id_pedido')
            ->join('pago as pa', 'pa.id_pedido', '=', 'pe.id_pedido')
            ->where('pe.id_caja', $id)
            ->where('v.estado', 'CONFIRMADA')
            ->where('pa.estado', 'CONFIRMADO')
            ->selectRaw('COUNT(DISTINCT v.id_venta) AS cantidad_pedidos')
            ->selectRaw("
                COALESCE(SUM(
                    CASE WHEN pa.metodo_pago = 'EFECTIVO'
                    THEN v.monto ELSE 0 END
                ), 0) AS total_efectivo
            ")
            ->selectRaw("
                COALESCE(SUM(
                    CASE WHEN pa.metodo_pago = 'YAPPY'
                    THEN v.monto ELSE 0 END
                ), 0) AS total_yappy
            ")
            ->first();

        $totalVentas = DB::selectOne(
            'SELECT public.fn_total_caja(?) AS total_ventas',
            [$id]
        );

        $reporte = DB::table('reporte_diario')
            ->where('id_caja', $id)
            ->first();

        return response()->json([
            'success' => true,
            'data' => [
                'caja' => $caja,
                'cantidad_pedidos' => $resumen->cantidad_pedidos,
                'total_efectivo' => $resumen->total_efectivo,
                'total_yappy' => $resumen->total_yappy,
                'total_ventas' => $totalVentas->total_ventas,
                'reporte_diario' => $reporte,
            ],
        ]);
    }

    // Abrir una nueva caja.
    public function abrir(Request $request)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'Solo un empleado o administrador puede abrir la caja.',
            ], 403);
        }

        $datos = $request->validate([
            'monto_inicial' => 'required|numeric|gte:0',
        ]);

        try {
            $resultado = DB::selectOne(
                'CALL public.sp_abrir_caja(?, ?, NULL::bigint)',
                [
                    $usuario->id_usuario,
                    $datos['monto_inicial'],
                ]
            );

            $caja = DB::table('caja')
                ->where('id_caja', $resultado->p_id_caja)
                ->first();

            return response()->json([
                'success' => true,
                'message' => 'Caja abierta correctamente.',
                'data' => $caja,
            ], 201);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No se pudo abrir la caja. Verifica que no exista otra caja abierta y que los datos sean correctos.',
            ], 422);
        }
    }

    // Cerrar una caja.
    public function cerrar(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'Solo un empleado o administrador puede cerrar la caja.',
            ], 403);
        }

        $datos = $request->validate([
            'monto_final' => 'required|numeric|gte:0',
        ]);

        try {
            DB::transaction(function () use ($id, $usuario, $datos) {
                DB::statement(
                    'CALL public.sp_cerrar_caja(?, ?, ?)',
                    [
                        $id,
                        $usuario->id_usuario,
                        $datos['monto_final'],
                    ]
                );
            });

            $caja = DB::table('caja')
                ->where('id_caja', $id)
                ->first();

            $reporte = DB::table('reporte_diario')
                ->where('id_caja', $id)
                ->first();

            return response()->json([
                'success' => true,
                'message' => 'Caja cerrada correctamente.',
                'data' => [
                    'caja' => $caja,
                    'reporte_diario' => $reporte,
                ],
            ]);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No se pudo cerrar la caja. Verifica que no tenga pedidos pendientes y que los datos sean correctos.',
            ], 422);
        }
    }
}
