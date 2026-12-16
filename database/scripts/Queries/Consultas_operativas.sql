
-- CONSULTAS OPERATIVAS
-- Estas consultas sirven para las operaciones diarias del sistema.
-- Sustituye los valores de ejemplo (por ejemplo, 1) por los IDs
-- que correspondan en tu base de datos.


-- CO01. CONSULTAR EL MENU DISPONIBLE
-- Usa VW01: solo muestra productos activos y disponibles.
-- No expone información del inventario al cliente.

SELECT
    id_producto,
    nombre_producto,
    descripcion,
    precio,
    imagen
FROM public.vw_menu_disponible
ORDER BY nombre_producto;


-- CO02. CONSULTAR INGREDIENTES Y EXISTENCIAS
-- Usa VW06: muestra el inventario físico, reservado y disponible.
-- CONSULTA ADMINISTRATIVA: no debe mostrarse al cliente.

SELECT
    id_ingrediente,
    nombre_ingrediente,
    unidad_medida,
    cantidad_actual,
    cantidad_reservada,
    cantidad_disponible,
    cantidad_minima,
    estado_stock,
    fecha_actualizacion
FROM public.vw_inventario_actual
ORDER BY nombre_ingrediente;


-- CO03. CONSULTAR PEDIDOS PENDIENTES
-- Usa VW02: incluye pedidos RECIBIDO, EN_PREPARACION y LISTO.

SELECT
    id_pedido,
    numero_pedido,
    nombre_cliente,
    telefono,
    estado,
    total,
    fecha_pedido,
    tipo_pedido,
    estado_caja,
    metodo_pago_solicitado,
    nombre_usuario_registra
FROM public.vw_pedidos_pendientes
ORDER BY fecha_pedido ASC;

-- CO04. CONSULTAR EL DETALLE DE UN PEDIDO
-- Usa VW03: muestra productos, cantidades y personalizaciones.
-- Cambia el 1 por el ID del pedido que deseas consultar.

SELECT
    id_pedido,
    numero_pedido,
    nombre_cliente,
    estado_pedido,
    fecha_pedido,
    nombre_producto,
    cantidad,
    precio_unitario,
    subtotal,
    observaciones,
    personalizaciones,
    total_pedido,
    tipo_pedido,
    nombre_usuario_registra
FROM public.vw_detalle_pedidos
WHERE id_pedido = 1
ORDER BY id_detalle;


-- CO05. CONSULTAR EL HISTORIAL DE PEDIDOS DE UN CLIENTE
-- Filtra por el ID del cliente que inició sesión.
-- Se usa VW03 para recuperar los productos de cada pedido.
-- Los pedidos presenciales anónimos no aparecen porque no tienen
-- un id_usuario asociado al cliente.

SELECT
    pe.id_pedido,
    pe.numero_pedido,
    pe.estado,
    pe.fecha_pedido,
    pe.total,
    pe.tipo_pedido,
    dp.id_detalle,
    dp.nombre_producto,
    dp.cantidad,
    dp.subtotal,
    dp.personalizaciones
FROM public.pedido pe
INNER JOIN public.vw_detalle_pedidos dp
    ON dp.id_pedido = pe.id_pedido
WHERE pe.id_usuario = 1
ORDER BY pe.fecha_pedido DESC, dp.id_detalle;


-- CO06. CONSULTAR PAGOS PENDIENTES DE CONFIRMACION
-- Muestra los pagos que el administrador todavía debe revisar.
-- Incluye el método solicitado, que puede diferir del método real
-- que el administrador registre al confirmar el pago.

SELECT
    pa.id_pago,
    pe.id_pedido,
    pe.numero_pedido,
    pe.tipo_pedido,
    COALESCE(u.nombre_usuario, 'Cliente presencial') AS cliente,
    pa.monto,
    pa.metodo_pago_solicitado,
    pa.estado AS estado_pago,
    pe.estado AS estado_pedido,
    pa.fecha_pago
FROM public.pago pa
INNER JOIN public.pedido pe
    ON pe.id_pedido = pa.id_pedido
LEFT JOIN public.usuario u
    ON u.id_usuario = pe.id_usuario
WHERE pa.estado = 'PENDIENTE'
ORDER BY pe.fecha_pedido ASC;

-- CO07. CONSULTAR EL ESTADO DE LAS CAJAS
-- Permite conocer cuáles están abiertas o cerradas.

SELECT
    id_caja,
    estado,
    monto_inicial,
    monto_final,
    fecha_apertura,
    fecha_cierre
FROM public.caja
ORDER BY fecha_apertura DESC;


-- CO08. CONSULTAR LAS NOTIFICACIONES DE UN USUARIO
-- Cambia el 1 por el ID del usuario que inició sesión.
-- El filtro evita mostrar notificaciones de otras personas.

SELECT
    id_notificacion,
    id_pedido,
    id_ingrediente,
    mensaje,
    fecha,
    leida
FROM public.notificacion
WHERE id_usuario = 1
ORDER BY fecha DESC;


-- CONSULTA OPERATIVA ADICIONAL: ALERTAS DE INVENTARIO POR PEDIDO
-- Usa VW09. Es una consulta interna para que el administrador
-- identifique faltantes y advertencias antes de aceptar pedidos.
-- No debe exponerse al cliente.

SELECT
    id_pedido,
    numero_pedido,
    id_ingrediente,
    nombre_ingrediente,
    unidad_medida,
    cantidad_necesaria,
    cantidad_disponible,
    cantidad_faltante,
    estado_ingrediente
FROM public.vw_alertas_pedidos_inventario
ORDER BY id_pedido, nombre_ingrediente;
