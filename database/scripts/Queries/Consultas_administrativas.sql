
-- CONSULTAS ADMINISTRATIVAS Y REPORTES
-- Estas consultas son para el administrador o para reportes.
-- Los resultados pueden cambiar según los datos registrados.


-- CA01. TOTAL DE VENTAS DEL DIA
-- Suma las ventas confirmadas cuya fecha corresponde al día actual.

SELECT
    CURRENT_DATE AS fecha_consultada,
    COUNT(*) AS cantidad_ventas,
    COALESCE(SUM(monto), 0) AS total_ventas
FROM public.venta
WHERE estado = 'CONFIRMADA'
  AND fecha_venta::DATE = CURRENT_DATE;


-- CA02. TOTAL DE VENTAS POR SEMANA
-- Agrupa las ventas confirmadas desde el inicio de la semana actual.
-- En PostgreSQL, date_trunc('week', ...) inicia la semana el lunes.

SELECT
    DATE_TRUNC('week', fecha_venta)::DATE AS inicio_semana,
    COUNT(*) AS cantidad_ventas,
    SUM(monto) AS total_ventas
FROM public.venta
WHERE estado = 'CONFIRMADA'
  AND fecha_venta >= DATE_TRUNC('week', CURRENT_DATE)
  AND fecha_venta < DATE_TRUNC('week', CURRENT_DATE) + INTERVAL '1 week'
GROUP BY DATE_TRUNC('week', fecha_venta)::DATE;


-- CA03. TOTAL DE VENTAS POR MES
-- Agrupa las ventas confirmadas del mes actual.

SELECT
    DATE_TRUNC('month', fecha_venta)::DATE AS inicio_mes,
    COUNT(*) AS cantidad_ventas,
    SUM(monto) AS total_ventas
FROM public.venta
WHERE estado = 'CONFIRMADA'
  AND fecha_venta >= DATE_TRUNC('month', CURRENT_DATE)
  AND fecha_venta < DATE_TRUNC('month', CURRENT_DATE) + INTERVAL '1 month'
GROUP BY DATE_TRUNC('month', fecha_venta)::DATE;


-- CA04. PRODUCTOS MAS VENDIDOS
-- Suma las unidades incluidas en pedidos con venta confirmada.

SELECT
    pr.id_producto,
    pr.nombre_producto,
    SUM(dp.cantidad) AS unidades_vendidas,
    SUM(dp.subtotal) AS ingreso_generado
FROM public.venta v
INNER JOIN public.pedido pe
    ON pe.id_pedido = v.id_pedido
INNER JOIN public.detalle_pedido dp
    ON dp.id_pedido = pe.id_pedido
INNER JOIN public.producto pr
    ON pr.id_producto = dp.id_producto
WHERE v.estado = 'CONFIRMADA'
GROUP BY
    pr.id_producto,
    pr.nombre_producto
ORDER BY unidades_vendidas DESC, pr.nombre_producto
LIMIT 10;


-- CA05. PRODUCTOS MENOS VENDIDOS
-- Incluye productos activos que todavía no registran ventas.
-- Los productos con cero unidades aparecerán al final.

SELECT
    pr.id_producto,
    pr.nombre_producto,
    COALESCE(
        SUM(dp.cantidad) FILTER (WHERE v.id_venta IS NOT NULL),
        0
    ) AS unidades_vendidas,
    COALESCE(
        SUM(dp.subtotal) FILTER (WHERE v.id_venta IS NOT NULL),
        0
    ) AS ingreso_generado
FROM public.producto pr
LEFT JOIN public.detalle_pedido dp
    ON dp.id_producto = pr.id_producto
LEFT JOIN public.pedido pe
    ON pe.id_pedido = dp.id_pedido
LEFT JOIN public.venta v
    ON v.id_pedido = pe.id_pedido
   AND v.estado = 'CONFIRMADA'
WHERE pr.activo = TRUE
GROUP BY
    pr.id_producto,
    pr.nombre_producto
ORDER BY unidades_vendidas ASC, pr.nombre_producto
LIMIT 10;


-- CA06. INGRESOS POR EFECTIVO Y YAPPY EN UNA CAJA
-- Aprovecha FN03 y FN04.
-- Cambia el 1 por el ID de la caja que deseas consultar.

SELECT
    c.id_caja,
    c.estado,
    public.fn_total_efectivo(c.id_caja) AS total_efectivo,
    public.fn_total_yappy(c.id_caja) AS total_yappy,
    public.fn_total_caja(c.id_caja) AS total_ventas
FROM public.caja c
WHERE c.id_caja = 1;


-- CA07. HISTORIAL DE VENTAS
-- Usa VW04: muestra cliente, responsable, monto y método real.

SELECT
    id_venta,
    id_pedido,
    numero_pedido,
    nombre_cliente,
    responsable_venta,
    monto,
    fecha_venta,
    estado_venta,
    metodo_pago,
    fecha_pago,
    metodo_pago_solicitado,
    tipo_pedido
FROM public.vw_historial_ventas
ORDER BY fecha_venta DESC;

-- CA08. INGREDIENTES CON STOCK BAJO
-- Usa VW07. Considera las cantidades reservadas.

SELECT
    id_ingrediente,
    nombre_ingrediente,
    unidad_medida,
    cantidad_actual,
    cantidad_reservada,
    cantidad_disponible,
    cantidad_minima,
    fecha_actualizacion
FROM public.vw_inventario_bajo
ORDER BY cantidad_disponible ASC, nombre_ingrediente;


-- CA09. CANTIDAD DE PEDIDOS CANCELADOS
-- Cuenta los pedidos cancelados y permite distinguir su origen.

SELECT
    tipo_pedido,
    COUNT(*) AS cantidad_cancelados
FROM public.pedido
WHERE estado = 'CANCELADO'
GROUP BY tipo_pedido
ORDER BY tipo_pedido;


-- CA10. VENTAS POR CAJA
-- Muestra cada caja y el total de ventas confirmadas asociado.
-- Aprovecha FN02 para calcular el total de cada caja.

SELECT
    c.id_caja,
    c.estado,
    c.fecha_apertura,
    c.fecha_cierre,
    COUNT(v.id_venta) AS cantidad_ventas,
    public.fn_total_caja(c.id_caja) AS total_ventas
FROM public.caja c
LEFT JOIN public.pedido pe
    ON pe.id_caja = c.id_caja
LEFT JOIN public.venta v
    ON v.id_pedido = pe.id_pedido
   AND v.estado = 'CONFIRMADA'
GROUP BY
    c.id_caja,
    c.estado,
    c.fecha_apertura,
    c.fecha_cierre
ORDER BY c.fecha_apertura DESC;


-- CA11. INGRESOS POR PERIODO
-- Ejemplo: ingresos por día durante los últimos 30 días.
-- Se utiliza la fecha de la venta y solo se cuentan ventas confirmadas.

SELECT
    fecha_venta::DATE AS fecha,
    COUNT(*) AS cantidad_ventas,
    SUM(monto) AS ingreso_total
FROM public.venta
WHERE estado = 'CONFIRMADA'
  AND fecha_venta >= CURRENT_DATE - INTERVAL '29 days'
  AND fecha_venta < CURRENT_DATE + INTERVAL '1 day'
GROUP BY fecha_venta::DATE
ORDER BY fecha;


-- CA12. RESUMEN DE CAJAS Y REPORTES
-- Usa VW05: incluye totales del reporte y pedidos pendientes.

SELECT
    id_caja,
    fecha_apertura,
    fecha_cierre,
    estado_caja,
    monto_inicial,
    monto_final,
    cantidad_pedidos,
    total_efectivo,
    total_yappy,
    total_ventas,
    pedidos_pendientes
FROM public.vw_reporte_caja
ORDER BY fecha_apertura DESC;


-- CA13. HISTORIAL DE CAMBIOS DE ESTADO DE PAGOS
-- Usa VW08: permite revisar quién modificó el estado de cada pago.

SELECT
    id_historial_pago,
    id_pago,
    id_pedido,
    numero_pedido,
    cliente,
    responsable,
    estado_anterior,
    estado_actual,
    fecha,
    metodo_pago_solicitado,
    metodo_pago,
    monto,
    estado_pago,
    tipo_pedido
FROM public.vw_historial_pagos
ORDER BY fecha DESC;
