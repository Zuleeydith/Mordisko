-- VW03 - Detalle de pedido 
-- reunir los datos generales de los pedidos con sus productos, cantidades y personalizaciones.

DROP VIEW IF EXISTS public.vw_detalle_pedidos;

CREATE VIEW public.vw_detalle_pedidos AS
SELECT
    pe.id_pedido,
    pe.numero_pedido,
    COALESCE(
        uc.nombre_usuario,
        'Cliente presencial'
    )::VARCHAR(100) AS nombre_cliente,
    uc.telefono,
    pe.estado AS estado_pedido,
    pe.fecha_pedido,
    dp.id_detalle,
    pr.nombre_producto,
    dp.cantidad,
    dp.precio_unitario,
    dp.subtotal,
    dp.observaciones,
    COALESCE(
        STRING_AGG(
            dpi.accion || ' ' ||
            dpi.cantidad || ' ' ||
            ing.nombre_ingrediente,
            ', '
        ),
        'Sin modificaciones'
    ) AS personalizaciones,
    pe.total AS total_pedido,
    pe.tipo_pedido,
    pe.id_usuario_registra,
    ur.nombre_usuario AS nombre_usuario_registra
FROM public.pedido pe
LEFT JOIN public.usuario uc
    ON uc.id_usuario = pe.id_usuario
LEFT JOIN public.usuario ur
    ON ur.id_usuario = pe.id_usuario_registra
INNER JOIN public.detalle_pedido dp
    ON dp.id_pedido = pe.id_pedido
INNER JOIN public.producto pr
    ON pr.id_producto = dp.id_producto
LEFT JOIN public.detalle_pedido_ingrediente dpi
    ON dpi.id_detalle = dp.id_detalle
LEFT JOIN public.ingrediente ing
    ON ing.id_ingrediente = dpi.id_ingrediente
GROUP BY
    pe.id_pedido,
    pe.numero_pedido,
    uc.nombre_usuario,
    uc.telefono,
    pe.estado,
    pe.fecha_pedido,
    dp.id_detalle,
    pr.nombre_producto,
    dp.cantidad,
    dp.precio_unitario,
    dp.subtotal,
    dp.observaciones,
    pe.total,
    pe.tipo_pedido,
    pe.id_usuario_registra,
    ur.nombre_usuario;
	
