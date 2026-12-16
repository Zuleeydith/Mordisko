-- VW09 - Alertas de ingredientes por pedido
-- Calcula los ingredientes necesarios para cada pedido recibido.
-- Incluye las personalizaciones AGREGAR y QUITAR.

CREATE OR REPLACE VIEW public.vw_alertas_pedidos_inventario AS

WITH ingredientes_necesarios AS (

    -- Ingredientes de la receta original.
    SELECT
        dp.id_pedido,
        pi.id_ingrediente,
        SUM(pi.cantidad * dp.cantidad) AS cantidad_necesaria

    FROM public.detalle_pedido dp

    INNER JOIN public.producto_ingrediente pi
        ON pi.id_producto = dp.id_producto

    INNER JOIN public.pedido pe
        ON pe.id_pedido = dp.id_pedido

    WHERE pe.estado = 'RECIBIDO'

    GROUP BY
        dp.id_pedido,
        pi.id_ingrediente

    UNION ALL

    -- Ingredientes agregados o retirados por el cliente.
    SELECT
        dp.id_pedido,
        dpi.id_ingrediente,

        SUM(
            CASE
                WHEN dpi.accion = 'AGREGAR'
                    THEN dpi.cantidad * dp.cantidad

                WHEN dpi.accion = 'QUITAR'
                    THEN -dpi.cantidad * dp.cantidad

                ELSE 0
            END
        ) AS cantidad_necesaria

    FROM public.detalle_pedido dp

    INNER JOIN public.detalle_pedido_ingrediente dpi
        ON dpi.id_detalle = dp.id_detalle

    INNER JOIN public.pedido pe
        ON pe.id_pedido = dp.id_pedido

    WHERE pe.estado = 'RECIBIDO'

    GROUP BY
        dp.id_pedido,
        dpi.id_ingrediente
),

totales AS (

    -- Consolidar receta y personalizaciones.
    SELECT
        id_pedido,
        id_ingrediente,
        SUM(cantidad_necesaria) AS cantidad_necesaria

    FROM ingredientes_necesarios

    GROUP BY
        id_pedido,
        id_ingrediente
)

SELECT
    pe.id_pedido,
    pe.numero_pedido,

    ing.id_ingrediente,
    ing.nombre_ingrediente,
    ing.unidad_medida,

    t.cantidad_necesaria,

    COALESCE(
        i.cantidad_actual - i.cantidad_reservada,
        0
    ) AS cantidad_disponible,

    GREATEST(
        t.cantidad_necesaria -
        COALESCE(i.cantidad_actual - i.cantidad_reservada, 0),
        0
    ) AS cantidad_faltante,

    CASE
        WHEN i.id_inventario IS NULL
            THEN 'INSUFICIENTE'

        WHEN (i.cantidad_actual - i.cantidad_reservada)
             < t.cantidad_necesaria
            THEN 'INSUFICIENTE'

        WHEN (i.cantidad_actual - i.cantidad_reservada
              - t.cantidad_necesaria) <= i.cantidad_minima
            THEN 'ADVERTENCIA'

        ELSE 'DISPONIBLE'
    END AS estado_ingrediente

FROM totales t

INNER JOIN public.pedido pe
    ON pe.id_pedido = t.id_pedido

INNER JOIN public.ingrediente ing
    ON ing.id_ingrediente = t.id_ingrediente

LEFT JOIN public.inventario i
    ON i.id_ingrediente = t.id_ingrediente

WHERE t.cantidad_necesaria > 0;
