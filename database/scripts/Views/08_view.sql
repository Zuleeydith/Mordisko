
-- VW08 - Historial de pagos 
-- consultar los cambios de estado de pagos, identificando quien realizó cada modificación
DROP VIEW IF EXISTS public.vw_historial_pagos;

CREATE VIEW public.vw_historial_pagos AS
SELECT
    hp.id_historial_pago,
    hp.id_pago,
    hp.id_usuario,
    COALESCE(
        ur.nombre_usuario,
        'Usuario no disponible'
    )::VARCHAR(100) AS responsable,
    hp.estado_anterior,
    hp.estado_actual,
    hp.fecha,
    pa.id_pedido,
    pe.numero_pedido,
    COALESCE(
        uc.nombre_usuario,
        'Cliente presencial'
    )::VARCHAR(100) AS cliente,
    pa.metodo_pago_solicitado,
    pa.metodo_pago,
    pa.monto,
    pa.estado AS estado_pago,
    pe.tipo_pedido
FROM public.historial_pago hp
INNER JOIN public.pago pa
    ON pa.id_pago = hp.id_pago
INNER JOIN public.pedido pe
    ON pe.id_pedido = pa.id_pedido
LEFT JOIN public.usuario uc
    ON uc.id_usuario = pe.id_usuario
LEFT JOIN public.usuario ur
    ON ur.id_usuario = hp.id_usuario;
