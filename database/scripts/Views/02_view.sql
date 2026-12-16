-- VW02 - PEDIDOS PENDIENTES
-- Mostrar los pedidos que necesitan atención
-- del administrador o empleado.
-- Incluye pedidos RECIBIDO, EN_PREPARACION y LISTO.
-- Muestra el nombre del cliente presencial cuando corresponda.
DROP VIEW IF EXISTS public.vw_pedidos_pendientes;

CREATE OR REPLACE VIEW public.vw_pedidos_pendientes AS
SELECT
    pe.id_pedido,
    pe.numero_pedido,

    -- Nombre del cliente:
    -- 1. Nombre guardado en el pedido.
    -- 2. Nombre del usuario registrado.
    -- 3. Texto genérico si no existe ninguno.

    COALESCE(
        pe.nombre_cliente_presencial,
        uc.nombre_usuario,
        'Cliente presencial'
    )::VARCHAR(100) AS nombre_cliente,

    uc.telefono,
    pe.estado,
    pe.total,
    pe.fecha_pedido,
    c.id_caja,
    c.estado AS estado_caja,
    pe.tipo_pedido,
    pa.metodo_pago_solicitado,
    pe.id_usuario_registra,
    ur.nombre_usuario AS nombre_usuario_registra

FROM public.pedido pe

LEFT JOIN public.usuario uc
    ON uc.id_usuario = pe.id_usuario

INNER JOIN public.caja c
    ON c.id_caja = pe.id_caja

LEFT JOIN public.usuario ur
    ON ur.id_usuario = pe.id_usuario_registra

LEFT JOIN public.pago pa
    ON pa.id_pedido = pe.id_pedido

WHERE pe.estado IN (
    'RECIBIDO',
    'EN_PREPARACION',
    'LISTO'
);

