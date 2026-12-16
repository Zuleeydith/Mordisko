<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Database\QueryException;
use Carbon\CarbonImmutable;

class ReporteController extends Controller
{
    /** Resumen agregado de ventas y pedidos para el módulo administrativo. */
    public function estadisticas(Request $request)
    {
        if ($request->user()->rol !== 'ADMINISTRADOR') {
            return response()->json(['success' => false, 'message' => 'No tienes permisos para consultar las estadísticas.'], 403);
        }
        $filters = $request->validate([
            'periodo' => 'sometimes|in:hoy,7d,30d,mes,mes_anterior,anio,personalizado',
            'desde' => 'required_if:periodo,personalizado|nullable|date_format:Y-m-d',
            'hasta' => 'required_if:periodo,personalizado|nullable|date_format:Y-m-d|after_or_equal:desde',
        ]);
        $timezone = 'America/Panama';
        $today = CarbonImmutable::now($timezone)->startOfDay();
        $period = $filters['periodo'] ?? '7d';
        [$start, $end] = match ($period) {
            'hoy' => [$today, $today->addDay()],
            '30d' => [$today->subDays(29), $today->addDay()],
            'mes' => [$today->startOfMonth(), $today->addDay()],
            'mes_anterior' => [$today->subMonthNoOverflow()->startOfMonth(), $today->startOfMonth()],
            'anio' => [$today->startOfYear(), $today->addDay()],
            'personalizado' => [CarbonImmutable::parse($filters['desde'], $timezone)->startOfDay(), CarbonImmutable::parse($filters['hasta'], $timezone)->startOfDay()->addDay()],
            default => [$today->subDays(6), $today->addDay()],
        };
        if ($start->diffInDays($end) > 366) {
            return response()->json(['success' => false, 'message' => 'El período no puede superar 366 días.'], 422);
        }
        $startAt = $start->toIso8601String();
        $endAt = $end->toIso8601String();

        try {
            $sales = DB::table('venta')->where('estado', 'CONFIRMADA')
                ->where('fecha_venta', '>=', $startAt)->where('fecha_venta', '<', $endAt)
                ->selectRaw('COUNT(*) AS cantidad, COALESCE(SUM(monto), 0) AS total, COALESCE(AVG(monto), 0) AS ticket_promedio')->first();

            $orders = DB::table('pedido')->where('fecha_pedido', '>=', $startAt)->where('fecha_pedido', '<', $endAt);
            $orderCount = (clone $orders)->count();
            $stateRows = (clone $orders)->select('estado')->selectRaw('COUNT(*) AS cantidad')->groupBy('estado')->pluck('cantidad', 'estado');

            $terminalTransitions = DB::table('historial_pedido')
                ->whereIn('estado_actual', ['ENTREGADO', 'CANCELADO'])
                ->where('fecha', '>=', $startAt)->where('fecha', '<', $endAt)
                ->select('estado_actual')->selectRaw('COUNT(DISTINCT id_pedido) AS cantidad')->groupBy('estado_actual')->pluck('cantidad', 'estado_actual');

            $salesRows = DB::table('venta')->where('estado', 'CONFIRMADA')
                ->where('fecha_venta', '>=', $startAt)->where('fecha_venta', '<', $endAt);
            $isToday = $period === 'hoy';
            if ($isToday) {
                $seriesRows = (clone $salesRows)->selectRaw("DATE_TRUNC('hour', fecha_venta AT TIME ZONE 'America/Panama') AS bucket")
                    ->selectRaw('SUM(monto) AS total')->groupByRaw("DATE_TRUNC('hour', fecha_venta AT TIME ZONE 'America/Panama')")->orderBy('bucket')->get();
                $series = [];
                for ($hour = 0; $hour <= CarbonImmutable::now($timezone)->hour; $hour++) {
                    $key = $today->addHours($hour)->format('Y-m-d H:00:00');
                    $row = $seriesRows->first(fn ($item) => CarbonImmutable::parse($item->bucket, $timezone)->format('Y-m-d H:00:00') === $key);
                    $series[] = ['etiqueta' => $key, 'total' => (float) ($row?->total ?? 0)];
                }
            } elseif ($period === 'anio' || $start->diffInDays($end) > 90) {
                $seriesRows = (clone $salesRows)->selectRaw("DATE_TRUNC('month', fecha_venta AT TIME ZONE 'America/Panama') AS bucket")
                    ->selectRaw('SUM(monto) AS total')->groupByRaw("DATE_TRUNC('month', fecha_venta AT TIME ZONE 'America/Panama')")->orderBy('bucket')->get();
                $series = [];
                for ($date = $start->startOfMonth(); $date->lt($end); $date = $date->addMonth()) {
                    $key = $date->format('Y-m');
                    $row = $seriesRows->first(fn ($item) => CarbonImmutable::parse($item->bucket, $timezone)->format('Y-m') === $key);
                    $series[] = ['etiqueta' => $key, 'total' => (float) ($row?->total ?? 0)];
                }
            } else {
                $seriesRows = (clone $salesRows)->selectRaw("DATE(fecha_venta AT TIME ZONE 'America/Panama') AS bucket")
                    ->selectRaw('SUM(monto) AS total')->groupByRaw("DATE(fecha_venta AT TIME ZONE 'America/Panama')")->orderBy('bucket')->get()->keyBy('bucket');
                $series = [];
                for ($date = $start; $date->lt($end); $date = $date->addDay()) {
                    $key = $date->toDateString();
                    $series[] = ['etiqueta' => $key, 'total' => (float) ($seriesRows->get($key)?->total ?? 0)];
                }
            }

            $payments = DB::table('venta as v')->join('pago as pa', 'pa.id_pedido', '=', 'v.id_pedido')
                ->where('v.estado', 'CONFIRMADA')->where('pa.estado', 'CONFIRMADO')
                ->where('v.fecha_venta', '>=', $startAt)->where('v.fecha_venta', '<', $endAt)
                ->whereIn('pa.metodo_pago', ['EFECTIVO', 'YAPPY'])
                ->select('pa.metodo_pago')->selectRaw('COUNT(DISTINCT v.id_venta) AS cantidad_ventas')
                ->selectRaw('COALESCE(SUM(v.monto), 0) AS total')->groupBy('pa.metodo_pago')->get();

            $products = DB::table('venta as v')->join('pedido as pe', 'pe.id_pedido', '=', 'v.id_pedido')
                ->join('detalle_pedido as dp', 'dp.id_pedido', '=', 'pe.id_pedido')->join('producto as pr', 'pr.id_producto', '=', 'dp.id_producto')
                ->where('v.estado', 'CONFIRMADA')->where('v.fecha_venta', '>=', $startAt)->where('v.fecha_venta', '<', $endAt)
                ->select('pr.id_producto', 'pr.nombre_producto')->selectRaw('SUM(dp.cantidad) AS unidades_vendidas')
                ->selectRaw('SUM(dp.subtotal) AS ingresos')->groupBy('pr.id_producto', 'pr.nombre_producto')
                ->orderByDesc('unidades_vendidas')->orderBy('pr.nombre_producto')->limit(10)->get();

            return response()->json(['success' => true, 'data' => [
                'periodo' => $period, 'desde' => $start->toDateString(), 'hasta' => $end->subDay()->toDateString(),
                'actualizado_en' => CarbonImmutable::now($timezone)->toIso8601String(),
                'ventas' => ['cantidad' => (int) $sales->cantidad, 'total' => (float) $sales->total, 'ticket_promedio' => (float) $sales->ticket_promedio],
                'pedidos' => ['registrados' => (int) $orderCount,
                    'estados_actuales' => collect(['RECIBIDO', 'EN_PREPARACION', 'LISTO', 'ENTREGADO', 'CANCELADO'])->map(fn ($state) => ['estado' => $state, 'cantidad' => (int) ($stateRows[$state] ?? 0)])->values(),
                    'entregados_en_periodo' => (int) ($terminalTransitions['ENTREGADO'] ?? 0), 'cancelados_en_periodo' => (int) ($terminalTransitions['CANCELADO'] ?? 0)],
                'ventas_por_periodo' => $series, 'ventas_por_metodo_pago' => $payments,
                'productos_mas_vendidos' => $products,
            ]]);
        } catch (QueryException $exception) {
            report($exception);
            return response()->json(['success' => false, 'message' => 'No fue posible consultar las estadísticas. Inténtalo de nuevo.'], 500);
        }
    }

    // Consultar todos los reportes de cajas cerradas.
    public function index(Request $request)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar los reportes.'
            ], 403);
        }

        try {
            $filters = $request->validate([
                'desde' => 'sometimes|date_format:Y-m-d',
                'hasta' => 'sometimes|date_format:Y-m-d|after_or_equal:desde',
            ]);
            $reportesQuery = DB::table('vw_reporte_caja')->where('estado_caja', 'CERRADA');
            if (isset($filters['desde'])) $reportesQuery->where('fecha_cierre', '>=', CarbonImmutable::parse($filters['desde'], 'America/Panama')->startOfDay()->toIso8601String());
            if (isset($filters['hasta'])) $reportesQuery->where('fecha_cierre', '<', CarbonImmutable::parse($filters['hasta'], 'America/Panama')->startOfDay()->addDay()->toIso8601String());
            $reportes = $reportesQuery
                ->orderByDesc('fecha_cierre')
                ->get();

            return response()->json([
                'success' => true,
                'message' => 'Reportes obtenidos correctamente.',
                'data' => $reportes
            ], 200);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No fue posible consultar los reportes.'
            ], 500);
        }
    }

    // Consultar el reporte de una caja específica.
    public function show(Request $request, $id)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar este reporte.'
            ], 403);
        }

        try {
            $reporte = DB::table('vw_reporte_caja')
                ->where('id_caja', $id)
                ->where('estado_caja', 'CERRADA')
                ->first();

            if (!$reporte) {
                return response()->json([
                    'success' => false,
                    'message' => 'No existe un reporte para esta caja o todavía no ha sido cerrada.'
                ], 404);
            }

            return response()->json([
                'success' => true,
                'message' => 'Reporte obtenido correctamente.',
                'data' => $reporte
            ], 200);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No fue posible consultar el reporte.'
            ], 500);
        }
    }

    // Consultar el historial de ventas.
    public function historialVentas(Request $request)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'ADMINISTRADOR') {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar el historial de ventas.'
            ], 403);
        }

        try {
            $ventas = DB::table('vw_historial_ventas')
                ->where('estado_venta', 'CONFIRMADA')
                ->orderByDesc('fecha_venta')
                ->get();

            return response()->json([
                'success' => true,
                'message' => 'Historial de ventas obtenido correctamente.',
                'data' => $ventas
            ], 200);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No fue posible consultar el historial de ventas.'
            ], 500);
        }
    }
}
