-- VW04 - Historial de Venta 
-- consultar las ventas registradas, incluyendo el cliente, el reponsable 
-- de la operación y el método del pago 

CREATE OR REPLACE VIEW public.vw_historial_ventas AS
SELECT
    v.id_venta,
    v.id_pedido,
    pe.numero_pedido,

    cliente.nombre_usuario AS nombre_cliente,

    responsable.nombre_usuario AS responsable_venta,

    v.monto,
    v.fecha_venta,
    v.estado AS estado_venta,

    pa.metodo_pago,
    pa.fecha_pago,
    pa.estado AS estado_pago,

    -- Nuevos campos.
    pa.metodo_pago_solicitado,
    pe.tipo_pedido

FROM public.venta v

INNER JOIN public.pedido pe
    ON pe.id_pedido = v.id_pedido

LEFT JOIN public.usuario cliente
    ON cliente.id_usuario = pe.id_usuario

INNER JOIN public.usuario responsable
    ON responsable.id_usuario = v.id_usuario

LEFT JOIN LATERAL (
    SELECT
        metodo_pago,
        metodo_pago_solicitado,
        fecha_pago,
        estado
    FROM public.pago
    WHERE id_pedido = v.id_pedido
      AND estado = 'CONFIRMADO'
    ORDER BY fecha_pago DESC NULLS LAST
    LIMIT 1
) pa ON TRUE;

