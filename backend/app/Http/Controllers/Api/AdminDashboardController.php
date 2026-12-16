<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Carbon\CarbonImmutable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Database\QueryException;

class AdminDashboardController extends Controller
{
    public function index(Request $request)
    {
        $filters = $request->validate([
            'periodo' => 'sometimes|in:7d,30d,mes',
        ]);

        $period = $filters['periodo'] ?? '7d';
        $timezone = 'America/Panama';
        $today = CarbonImmutable::now($timezone)->startOfDay();
        $start = match ($period) {
            '30d' => $today->subDays(29),
            'mes' => $today->startOfMonth(),
            default => $today->subDays(6),
        };
        $end = $today->addDay();
        $startAt = $start->toIso8601String();
        $todayAt = $today->toIso8601String();
        $endAt = $end->toIso8601String();

        try {
            $salesToday = DB::table('venta')
                ->where('estado', 'CONFIRMADA')
                ->where('fecha_venta', '>=', $todayAt)
                ->where('fecha_venta', '<', $endAt)
                ->selectRaw('COUNT(*) AS cantidad, COALESCE(SUM(monto), 0) AS total')
                ->first();

            $ordersPeriod = DB::table('pedido')
                ->where('fecha_pedido', '>=', $startAt)
                ->where('fecha_pedido', '<', $endAt)
                ->count();

            $ordersToday = DB::table('pedido')
                ->where('fecha_pedido', '>=', $todayAt)
                ->where('fecha_pedido', '<', $endAt)
                ->count();

            $orderStates = DB::table('pedido')
                ->whereIn('estado', ['RECIBIDO', 'EN_PREPARACION', 'LISTO', 'ENTREGADO', 'CANCELADO'])
                ->select('estado')
                ->selectRaw('COUNT(*) AS cantidad')
                ->groupBy('estado')
                ->pluck('cantidad', 'estado');

            $salesRows = DB::table('venta')
                ->where('estado', 'CONFIRMADA')
                ->where('fecha_venta', '>=', $startAt)
                ->where('fecha_venta', '<', $endAt)
                ->selectRaw("DATE(fecha_venta AT TIME ZONE 'America/Panama') AS fecha")
                ->selectRaw('SUM(monto) AS total')
                ->groupByRaw("DATE(fecha_venta AT TIME ZONE 'America/Panama')")
                ->orderBy('fecha')
                ->get()
                ->keyBy('fecha');

            $salesSeries = [];
            for ($date = $start; $date->lt($end); $date = $date->addDay()) {
                $key = $date->toDateString();
                $row = $salesRows->get($key);
                $salesSeries[] = [
                    'fecha' => $key,
                    'total' => (float) ($row?->total ?? 0),
                ];
            }

            $paymentRows = DB::table('pago as pa')
                ->join('venta as v', 'v.id_pedido', '=', 'pa.id_pedido')
                ->where('pa.estado', 'CONFIRMADO')
                ->where('v.estado', 'CONFIRMADA')
                ->where('v.fecha_venta', '>=', $startAt)
                ->where('v.fecha_venta', '<', $endAt)
                ->whereIn('pa.metodo_pago', ['EFECTIVO', 'YAPPY'])
                ->select('pa.metodo_pago')
                ->selectRaw('COUNT(DISTINCT v.id_venta) AS cantidad_ventas')
                ->selectRaw('COALESCE(SUM(v.monto), 0) AS total')
                ->groupBy('pa.metodo_pago')
                ->get();

            $topProducts = DB::table('venta as v')
                ->join('pedido as pe', 'pe.id_pedido', '=', 'v.id_pedido')
                ->join('detalle_pedido as dp', 'dp.id_pedido', '=', 'pe.id_pedido')
                ->join('producto as pr', 'pr.id_producto', '=', 'dp.id_producto')
                ->where('v.estado', 'CONFIRMADA')
                ->where('v.fecha_venta', '>=', $startAt)
                ->where('v.fecha_venta', '<', $endAt)
                ->select('pr.id_producto', 'pr.nombre_producto')
                ->selectRaw('SUM(dp.cantidad) AS unidades_vendidas')
                ->groupBy('pr.id_producto', 'pr.nombre_producto')
                ->orderByDesc('unidades_vendidas')
                ->orderBy('pr.nombre_producto')
                ->limit(5)
                ->get();

            $box = DB::table('caja')
                ->where('estado', 'ABIERTA')
                ->orderByDesc('fecha_apertura')
                ->select('id_caja', 'estado', 'monto_inicial', 'fecha_apertura')
                ->first();

            $lowStockCount = DB::table('vw_inventario_bajo')->count();

            return response()->json([
                'success' => true,
                'data' => [
                    'periodo' => $period,
                    'actualizado_en' => CarbonImmutable::now($timezone)->toIso8601String(),
                    'ventas_hoy' => [
                        'cantidad' => (int) $salesToday->cantidad,
                        'total' => (float) $salesToday->total,
                    ],
                    'pedidos_periodo' => (int) $ordersPeriod,
                    'pedidos_hoy' => (int) $ordersToday,
                    'estados_pedido' => collect(['RECIBIDO', 'EN_PREPARACION', 'LISTO', 'ENTREGADO', 'CANCELADO'])
                        ->map(fn ($estado) => ['estado' => $estado, 'cantidad' => (int) ($orderStates[$estado] ?? 0)])
                        ->values(),
                    'ventas_por_dia' => $salesSeries,
                    'ventas_por_metodo_pago' => $paymentRows,
                    'productos_mas_vendidos' => $topProducts,
                    'caja_actual' => $box,
                    'ingredientes_stock_bajo' => (int) $lowStockCount,
                ],
            ]);
        } catch (QueryException $exception) {
            report($exception);

            return response()->json([
                'success' => false,
                'message' => 'No fue posible cargar el resumen administrativo. Inténtalo de nuevo.',
            ], 500);
        }
    }
}
