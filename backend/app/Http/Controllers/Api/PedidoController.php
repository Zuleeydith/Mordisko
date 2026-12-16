<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\OrderCustomizationValidator;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class PedidoController extends Controller
{
    /** Register an in-person sale using the database's authoritative procedure. */
    public function storePresential(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! in_array($user->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'Tu cuenta no tiene permiso para registrar pedidos presenciales.',
            ], 403);
        }

        $data = $request->validate([
            'nombre_cliente' => ['required', 'string', 'max:100'],
            'metodo_pago' => ['required', 'in:EFECTIVO,YAPPY'],
            'detalles' => ['required', 'array', 'min:1'],
            'detalles.*.id_producto' => ['required', 'integer', 'min:1', 'distinct'],
            'detalles.*.cantidad' => ['required', 'integer', 'min:1', 'max:2147483647'],
        ]);

        $idempotencyKey = $request->header('Idempotency-Key');
        validator(['key' => $idempotencyKey], [
            'key' => ['required', 'uuid'],
        ])->validate();

        $details = collect($data['detalles'])
            ->map(fn (array $detail): array => [
                'id_producto' => (int) $detail['id_producto'],
                'cantidad' => (int) $detail['cantidad'],
            ])
            ->values()
            ->all();
        $fingerprint = hash('sha256', json_encode([
            'nombre_cliente' => trim($data['nombre_cliente']),
            'metodo_pago' => $data['metodo_pago'],
            'detalles' => $details,
        ], JSON_UNESCAPED_UNICODE | JSON_THROW_ON_ERROR));

        // This file-backed lock avoids depending on a database cache table and
        // makes a retried request replay its result without calling the SP twice.
        $cache = Cache::store('file');
        $cacheKey = 'mordisko:presencial:'.$user->id_usuario.':'.hash('sha256', $idempotencyKey);
        $lock = $cache->lock($cacheKey.':lock', 120);

        if (! $lock->get()) {
            return response()->json([
                'success' => false,
                'message' => 'El registro de este pedido ya está en proceso. Espera y vuelve a consultar.',
            ], 409);
        }

        try {
            $cached = $cache->get($cacheKey);
            if ($cached !== null) {
                if (! hash_equals($cached['fingerprint'], $fingerprint)) {
                    return response()->json([
                        'success' => false,
                        'message' => 'La clave de esta solicitud ya se utilizó con otros datos. Inicia un nuevo registro.',
                    ], 409);
                }

                return response()->json($cached['response']);
            }

            $availableIds = DB::table('vw_menu_disponible')
                ->whereIn('id_producto', collect($details)->pluck('id_producto'))
                ->pluck('id_producto')
                ->map(fn ($id): int => (int) $id)
                ->all();
            $unavailableIds = array_values(array_diff(
                collect($details)->pluck('id_producto')->all(),
                $availableIds
            ));

            if ($unavailableIds !== []) {
                return response()->json([
                    'success' => false,
                    'message' => 'Uno o más productos ya no están disponibles. Actualiza el menú e inténtalo nuevamente.',
                    'errors' => ['detalles' => ['Productos no disponibles: '.implode(', ', $unavailableIds).'.']],
                ], 422);
            }

            try {
                $response = DB::transaction(function () use ($data, $details, $user): array {
                    DB::statement(
                        'CALL public.sp_registrar_venta_presencial(?, NULL::BIGINT, ?, ?, ?::JSONB)',
                        [
                            $user->id_usuario,
                            trim($data['nombre_cliente']),
                            $data['metodo_pago'],
                            json_encode($details, JSON_THROW_ON_ERROR),
                        ]
                    );

                    // The procedure reports success with RAISE NOTICE and has
                    // no OUT parameters; currval identifies its inserted order
                    // on this same PostgreSQL connection and transaction.
                    $orderId = DB::selectOne(
                        "SELECT currval(pg_get_serial_sequence('public.pedido', 'id_pedido')) AS id_pedido"
                    )->id_pedido;

                    $order = DB::table('pedido as p')
                        ->leftJoin('pago as pa', 'pa.id_pedido', '=', 'p.id_pedido')
                        ->where('p.id_pedido', $orderId)
                        ->first([
                            'p.id_pedido', 'p.numero_pedido', 'p.tipo_pedido',
                            'p.estado', 'p.fecha_pedido', 'p.total',
                            'pa.metodo_pago', 'pa.estado as estado_pago', 'pa.monto as monto_pago',
                        ]);

                    if (! $order) {
                        throw new \RuntimeException('No fue posible recuperar el pedido registrado.');
                    }

                    return [
                        'id_pedido' => (int) $order->id_pedido,
                        'numero_pedido' => $order->numero_pedido,
                        'tipo_pedido' => $order->tipo_pedido,
                        'estado' => $order->estado,
                        'fecha_pedido' => $order->fecha_pedido,
                        'total' => $order->total,
                        'metodo_pago' => $order->metodo_pago,
                        'estado_pago' => $order->estado_pago,
                        'monto_pago' => $order->monto_pago,
                    ];
                });
            } catch (QueryException $exception) {
                $reason = strtolower($exception->getPrevious()?->getMessage() ?? $exception->getMessage());
                $message = match (true) {
                    str_contains($reason, 'no hay una caja abierta') => 'La caja está cerrada. Abre la caja antes de registrar una venta.',
                    str_contains($reason, 'no existe o no está disponible') => 'Uno de los productos dejó de estar disponible. Actualiza el menú.',
                    str_contains($reason, 'inventario') || str_contains($reason, 'existencias') => 'No hay ingredientes suficientes para uno o más productos.',
                    str_contains($reason, 'método de pago') => 'Selecciona Efectivo o Yappy como método de pago.',
                    str_contains($reason, 'nombre del cliente') => 'Ingresa el nombre del cliente presencial.',
                    str_contains($reason, 'permisos para registrar ventas presenciales') => 'Tu cuenta no puede registrar pedidos presenciales.',
                    default => 'No se pudo registrar el pedido. Revisa los datos y vuelve a intentarlo.',
                };

                return response()->json(['success' => false, 'message' => $message], 422);
            }

            $payload = [
                'success' => true,
                'message' => 'Pedido presencial registrado correctamente.',
                'data' => $response,
            ];
            $cache->put($cacheKey, [
                'fingerprint' => $fingerprint,
                'response' => $payload,
            ], now()->addDay());

            return response()->json($payload, 201);
        } finally {
            $lock->release();
        }
    }

    // Registrar un pedido desde la plataforma.
    public function store(Request $request, OrderCustomizationValidator $customizationValidator)
    {
        $usuario = $request->user();

        if ($usuario->rol !== 'CLIENTE') {
            return response()->json([
                'success' => false,
                'message' => 'Solo una cuenta de cliente puede registrar pedidos de plataforma.',
            ], 403);
        }

        $datos = $request->validate([
            'detalles' => ['required', 'array', 'min:1'],
            'detalles.*.id_producto' => ['required', 'integer', 'min:1'],
            'detalles.*.cantidad' => ['required', 'integer', 'min:1', 'max:2147483647'],
            'detalles.*.observaciones' => ['nullable', 'string', 'max:500'],
            'detalles.*.ingredientes' => ['sometimes', 'array'],
            'detalles.*.ingredientes.*.id_ingrediente' => ['required', 'integer', 'min:1'],
            'detalles.*.ingredientes.*.accion' => ['required', 'in:AGREGAR,QUITAR'],
            'detalles.*.ingredientes.*.cantidad' => ['required', 'numeric', 'gt:0', 'max:9999999.999', 'decimal:0,3'],
            'metodo_pago_solicitado' => ['required', 'in:EFECTIVO,YAPPY'],
        ]);

        try {
            $resultado = DB::transaction(function () use ($datos, $usuario, $customizationValidator) {
                // Obtener la caja que se encuentra abierta.
                $caja = DB::table('caja')
                    ->where('estado', 'ABIERTA')
                    ->orderByDesc('fecha_apertura')
                    ->first();

                if (! $caja) {
                    return null;
                }

                $productIds = collect($datos['detalles'])
                    ->pluck('id_producto')
                    ->unique()
                    ->values();

                $recipeAmountsByProduct = [];
                foreach (DB::table('producto_ingrediente')
                    ->whereIn('id_producto', $productIds)
                    ->get(['id_producto', 'id_ingrediente', 'cantidad']) as $recipeIngredient) {
                    $recipeAmountsByProduct[(int) $recipeIngredient->id_producto][(int) $recipeIngredient->id_ingrediente] = $recipeIngredient->cantidad;
                }

                $eligibleAdditionsByProduct = [];
                foreach (DB::table('producto_ingrediente as pi')
                    ->join('ingrediente as i', 'i.id_ingrediente', '=', 'pi.id_ingrediente')
                    ->join('inventario as inv', 'inv.id_ingrediente', '=', 'i.id_ingrediente')
                    ->whereIn('pi.id_producto', $productIds)
                    ->where('i.activo', true)
                    ->where('i.disponible', true)
                    ->whereRaw('(inv.cantidad_actual - inv.cantidad_reservada) > pi.cantidad')
                    ->get(['pi.id_producto', 'pi.id_ingrediente']) as $eligibleIngredient) {
                    $eligibleAdditionsByProduct[(int) $eligibleIngredient->id_producto][(int) $eligibleIngredient->id_ingrediente] = true;
                }

                $customizationErrors = $customizationValidator->validate(
                    $datos['detalles'],
                    $recipeAmountsByProduct,
                    $eligibleAdditionsByProduct,
                );

                if ($customizationErrors !== []) {
                    throw ValidationException::withMessages($customizationErrors);
                }

                // Generar el número del pedido mediante PostgreSQL.
                $numero = DB::selectOne(
                    "SELECT public.fn_generar_numero_pedido('PLATAFORMA')
                     AS numero_pedido"
                );

                // Ejecutar el procedimiento almacenado SP01.
                $resultado = DB::selectOne(
                    'CALL public.sp_registrar_pedido(
                        ?, ?, ?, CAST(? AS JSONB), ?, NULL
                    )',
                    [
                        $usuario->id_usuario,
                        $caja->id_caja,
                        $numero->numero_pedido,
                        json_encode($datos['detalles']),
                        $datos['metodo_pago_solicitado'],
                    ]
                );

                $total = DB::table('pedido')
                    ->where('id_pedido', $resultado->p_id_pedido)
                    ->value('total');

                return [
                    'id_pedido' => $resultado->p_id_pedido,
                    'numero_pedido' => $numero->numero_pedido,
                    'total' => $total,
                ];
            });
        } catch (QueryException $e) {
            $databaseMessage = strtolower($e->getPrevious()?->getMessage() ?? $e->getMessage());

            if (str_contains($databaseMessage, 'caja')) {
                return response()->json([
                    'success' => false,
                    'message' => 'La caja se cerró antes de registrar el pedido. Tu carrito sigue guardado.',
                ], 409);
            }

            if (str_contains($databaseMessage, 'producto')) {
                return response()->json([
                    'success' => false,
                    'message' => 'Uno de los productos ya no está disponible. Regresa al carrito y revisa tu selección.',
                ], 422);
            }

            if (str_contains($databaseMessage, 'ingrediente')) {
                return response()->json([
                    'success' => false,
                    'message' => 'Una personalización no pudo validarse. Regresa al carrito y revisa los ingredientes.',
                ], 422);
            }

            return response()->json([
                'success' => false,
                'message' => 'No fue posible validar el pedido. Tu carrito sigue guardado; inténtalo nuevamente.',
            ], 500);
        }

        if (! $resultado) {
            return response()->json([
                'success' => false,
                'message' => 'No se pueden registrar pedidos porque no hay una caja abierta.',
            ], 409);
        }

        return response()->json([
            'success' => true,
            'message' => 'Pedido registrado correctamente.',
            'data' => $resultado,
        ], 201);
    }

    // Consultar los pedidos del cliente autenticado.
    public function misPedidos(Request $request)
    {
        if ($request->user()->rol !== 'CLIENTE') {
            return response()->json([
                'success' => false,
                'message' => 'Solo una cuenta de cliente puede consultar sus pedidos.',
            ], 403);
        }

        $pedidos = DB::table('pedido')
            ->where('id_usuario', $request->user()->id_usuario)
            ->where('tipo_pedido', 'PLATAFORMA')
            ->orderByDesc('fecha_pedido')
            ->get([
                'id_pedido',
                'numero_pedido',
                'estado',
                'fecha_pedido',
                'total',
                'tipo_pedido',
            ]);

        $ids = $pedidos->pluck('id_pedido');

        $detalles = DB::table('vw_detalle_pedidos')
            ->whereIn('id_pedido', $ids)
            ->orderBy('id_detalle')
            ->get([
                'id_pedido', 'id_detalle', 'nombre_producto', 'cantidad',
                'precio_unitario', 'subtotal', 'observaciones',
            ]);

        return response()->json([
            'success' => true,
            'data' => $this->attachCustomerOrderData($pedidos, $detalles),
        ]);
    }

    // Consultar pedidos pendientes para empleados y administradores.
    public function pendientes(Request $request)
    {
        if (! in_array($request->user()->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar estos pedidos.',
            ], 403);
        }

        $pedidos = DB::table('vw_pedidos_pendientes')
            ->orderBy('fecha_pedido')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $pedidos,
        ]);
    }

    /** List staff-visible orders with their details, payment, and status counts. */
    public function gestion(Request $request): JsonResponse
    {
        $user = $request->user();
        if (! in_array($user->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para consultar la gestión de pedidos.',
            ], 403);
        }

        $filters = $request->validate([
            'estado' => ['sometimes', 'in:todos,RECIBIDO,EN_PREPARACION,LISTO,ENTREGADO,CANCELADO'],
            'q' => ['sometimes', 'nullable', 'string', 'max:30'],
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);
        $search = trim((string) ($filters['q'] ?? ''));
        $page = (int) ($filters['page'] ?? 1);
        $perPage = (int) ($filters['per_page'] ?? 20);

        $validStatuses = ['RECIBIDO', 'EN_PREPARACION', 'LISTO', 'ENTREGADO', 'CANCELADO'];
        $countQuery = DB::table('pedido')->whereIn('estado', $validStatuses);
        if ($search !== '') {
            $countQuery->whereRaw('numero_pedido ILIKE ?', ['%'.$search.'%']);
        }
        $counts = $countQuery
            ->select('estado')
            ->selectRaw('COUNT(*) AS total')
            ->groupBy('estado')
            ->pluck('total', 'estado');

        $ordersQuery = DB::table('pedido as pe')
            ->whereIn('pe.estado', $validStatuses)
            ->leftJoin('usuario as cliente', 'cliente.id_usuario', '=', 'pe.id_usuario')
            ->leftJoin('usuario as registrador', 'registrador.id_usuario', '=', 'pe.id_usuario_registra')
            ->leftJoin('pago as pa', 'pa.id_pedido', '=', 'pe.id_pedido')
            ->select([
                'pe.id_pedido', 'pe.numero_pedido', 'pe.tipo_pedido', 'pe.estado',
                'pe.fecha_pedido', 'pe.total',
                'registrador.nombre_usuario as nombre_usuario_registra',
                'pa.id_pago', 'pa.metodo_pago_solicitado', 'pa.metodo_pago',
                'pa.estado as estado_pago', 'pa.monto as monto_pago', 'pa.fecha_pago',
            ])
            ->selectRaw("COALESCE(NULLIF(BTRIM(pe.nombre_cliente_presencial), ''), cliente.nombre_usuario, 'Cliente presencial') AS nombre_cliente");

        if ($search !== '') {
            $ordersQuery->whereRaw('pe.numero_pedido ILIKE ?', ['%'.$search.'%']);
        }
        if (($filters['estado'] ?? 'todos') !== 'todos') {
            $ordersQuery->where('pe.estado', $filters['estado']);
        }

        $ordersPage = $ordersQuery
            ->orderByDesc('pe.fecha_pedido')
            ->orderByDesc('pe.id_pedido')
            ->paginate($perPage, ['*'], 'page', $page);
        $orders = $ordersPage->getCollection();
        $orderIds = $orders->pluck('id_pedido');

        $details = collect();
        $customizationsByDetail = collect();
        if ($orderIds->isNotEmpty()) {
            $details = DB::table('vw_detalle_pedidos')
                ->whereIn('id_pedido', $orderIds)
                ->orderBy('id_detalle')
                ->get([
                    'id_pedido', 'id_detalle', 'nombre_producto', 'cantidad',
                    'precio_unitario', 'subtotal', 'observaciones',
                ]);

            $customizationsByDetail = DB::table('detalle_pedido_ingrediente as dpi')
                ->leftJoin('ingrediente as i', 'i.id_ingrediente', '=', 'dpi.id_ingrediente')
                ->whereIn('dpi.id_detalle', $details->pluck('id_detalle'))
                ->orderBy('dpi.id_detalle_ingrediente')
                ->get([
                    'dpi.id_detalle', 'dpi.id_ingrediente', 'dpi.accion',
                    'dpi.cantidad', 'i.nombre_ingrediente',
                ])
                ->groupBy('id_detalle');
        }

        $detailsByOrder = $details->map(function (object $detail) use ($customizationsByDetail): object {
            $detail->personalizaciones = $customizationsByDetail->get($detail->id_detalle, collect())->values();

            return $detail;
        })->groupBy('id_pedido');

        $items = $orders->map(function (object $order) use ($detailsByOrder): object {
            $order->detalles = $detailsByOrder->get($order->id_pedido, collect())->values();

            return $order;
        })->values();

        return response()->json([
            'success' => true,
            'data' => $items,
            'meta' => [
                'pagina' => $ordersPage->currentPage(),
                'paginas' => $ordersPage->lastPage(),
                'total' => $ordersPage->total(),
                'por_pagina' => $ordersPage->perPage(),
                'contadores' => [
                    'RECIBIDO' => (int) ($counts['RECIBIDO'] ?? 0),
                    'EN_PREPARACION' => (int) ($counts['EN_PREPARACION'] ?? 0),
                    'LISTO' => (int) ($counts['LISTO'] ?? 0),
                    'ENTREGADO' => (int) ($counts['ENTREGADO'] ?? 0),
                    'CANCELADO' => (int) ($counts['CANCELADO'] ?? 0),
                ],
            ],
        ]);
    }

    // Consultar los detalles de un pedido.
    public function show(Request $request, $id)
    {
        $usuario = $request->user();

        $pedido = DB::table('pedido')
            ->where('id_pedido', $id)
            ->first();

        if (! $pedido) {
            return response()->json([
                'success' => false,
                'message' => 'El pedido no existe.',
            ], 404);
        }

        // Los clientes solamente pueden consultar sus propios pedidos.
        if (
            $usuario->rol === 'CLIENTE' &&
            (
                $pedido->id_usuario != $usuario->id_usuario ||
                $pedido->tipo_pedido !== 'PLATAFORMA'
            )
        ) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permiso para consultar este pedido.',
            ], 403);
        }

        if ($usuario->rol === 'CLIENTE' && $pedido->tipo_pedido !== 'PLATAFORMA') {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permiso para consultar este pedido.',
            ], 403);
        }

        $detalles = DB::table('vw_detalle_pedidos')
            ->where('id_pedido', $id)
            ->orderBy('id_detalle')
            ->get([
                'id_pedido', 'id_detalle', 'nombre_producto', 'cantidad',
                'precio_unitario', 'subtotal', 'observaciones',
            ]);

        $pedidoCliente = (object) [
            'id_pedido' => $pedido->id_pedido,
            'numero_pedido' => $pedido->numero_pedido,
            'estado' => $pedido->estado,
            'fecha_pedido' => $pedido->fecha_pedido,
            'total' => $pedido->total,
            'tipo_pedido' => $pedido->tipo_pedido,
        ];
        $data = $this->attachCustomerOrderData(collect([$pedidoCliente]), $detalles)->first();
        $historial = DB::table('historial_pedido')
            ->where('id_pedido', $id)
            ->orderBy('fecha')
            ->orderBy('id_historial')
            ->get(['estado_anterior', 'estado_actual', 'fecha']);

        return response()->json([
            'success' => true,
            'data' => [
                'pedido' => $data,
                'detalles' => $data->detalles,
                'historial' => $historial,
            ],
        ]);
    }

    /** Attach only customer-safe payment and historical customization data. */
    private function attachCustomerOrderData($pedidos, $detalles)
    {
        $orderIds = $pedidos->pluck('id_pedido');
        $detailIds = $detalles->pluck('id_detalle');

        $payments = DB::table('pago')
            ->whereIn('id_pedido', $orderIds)
            ->get(['id_pedido', 'metodo_pago_solicitado', 'estado'])
            ->keyBy('id_pedido');

        $customizations = DB::table('detalle_pedido_ingrediente as dpi')
            ->leftJoin('ingrediente as i', 'i.id_ingrediente', '=', 'dpi.id_ingrediente')
            ->whereIn('dpi.id_detalle', $detailIds)
            ->orderBy('dpi.id_detalle_ingrediente')
            ->get([
                'dpi.id_detalle', 'dpi.id_ingrediente', 'dpi.accion',
                'dpi.cantidad', 'i.nombre_ingrediente',
            ])
            ->groupBy('id_detalle');

        $detailsByOrder = $detalles->map(function ($detail) use ($customizations) {
            $detail->personalizaciones = $customizations->get($detail->id_detalle, collect());

            return $detail;
        })->groupBy('id_pedido');

        return $pedidos->map(function ($pedido) use ($payments, $detailsByOrder) {
            $payment = $payments->get($pedido->id_pedido);
            $pedido->metodo_pago_solicitado = $payment?->metodo_pago_solicitado;
            $pedido->estado_pago = $payment?->estado;
            $pedido->detalles = $detailsByOrder->get($pedido->id_pedido, collect())->values();

            return $pedido;
        });
    }

    // Aceptar un pedido (solo administrador).
    public function aceptar(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para aceptar pedidos.',
            ], 403);
        }

        DB::statement(
            'CALL public.sp_aceptar_pedido(?, ?)',
            [$id, $usuario->id_usuario]
        );

        return response()->json([
            'success' => true,
            'message' => 'Pedido aceptado correctamente. Los ingredientes han sido reservados.',
        ]);
    }

    // Rechazar un pedido (solo administrador).
    public function rechazar(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para rechazar pedidos.',
            ], 403);
        }

        $datos = $request->validate([
            'motivo' => ['required', 'string', 'max:500'],
        ]);

        DB::statement(
            'CALL public.sp_rechazar_pedido(?, ?, ?)',
            [$id, $usuario->id_usuario, $datos['motivo']]
        );

        return response()->json([
            'success' => true,
            'message' => 'Pedido rechazado correctamente.',
        ]);
    }

    // Actualizar estado del pedido (empleado o administrador).
    public function actualizarEstado(Request $request, $id)
    {
        $usuario = $request->user();

        if (! in_array($usuario->rol, ['ADMINISTRADOR', 'EMPLEADO'])) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para actualizar pedidos.',
            ], 403);
        }

        $datos = $request->validate([
            'nuevo_estado' => ['required', 'in:LISTO'],
        ]);

        DB::statement(
            'CALL public.sp_actualizar_estado_pedido(?, ?, ?)',
            [$id, $datos['nuevo_estado'], $usuario->id_usuario]
        );

        return response()->json([
            'success' => true,
            'message' => 'Estado del pedido actualizado correctamente.',
        ]);
    }

    /** Deliver an in-person order using the existing database procedure. */
    public function entregarPresencial(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        if (! in_array($user->rol, ['ADMINISTRADOR', 'EMPLEADO'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'No tienes permisos para entregar pedidos.',
            ], 403);
        }

        try {
            DB::statement('CALL public.sp_entregar_pedido_presencial(?, ?)', [$id, $user->id_usuario]);
        } catch (QueryException $exception) {
            $reason = strtolower($exception->getPrevious()?->getMessage() ?? $exception->getMessage());
            $message = match (true) {
                str_contains($reason, 'no existe') => 'No encontramos ese pedido.',
                str_contains($reason, 'solo permite entregar pedidos presenciales') => 'Esta opción solo corresponde a pedidos presenciales.',
                str_contains($reason, 'todavía no está listo') => 'El pedido debe estar listo antes de entregarlo.',
                str_contains($reason, 'no se puede entregar') => 'El pedido necesita tener el pago y la venta confirmados antes de entregarse.',
                str_contains($reason, 'no tiene permisos') => 'No tienes permisos para entregar pedidos.',
                default => 'No se pudo completar la entrega. Actualiza el pedido e inténtalo nuevamente.',
            };

            return response()->json(['success' => false, 'message' => $message], 422);
        }

        return response()->json([
            'success' => true,
            'message' => 'El pedido presencial se marcó como entregado.',
        ]);
    }
}
