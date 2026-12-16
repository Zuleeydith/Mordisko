-- VW06 - Inventario actual
-- consultar las existencias actuales de todos los ingredientes registrados en el inventario
-- Muestra el estado completo del inventario para administración.

CREATE OR REPLACE VIEW public.vw_inventario_actual AS
SELECT
    i.id_ingrediente,
    ing.nombre_ingrediente,
    ing.unidad_medida,
    i.cantidad_actual,
    i.cantidad_minima,
    i.fecha_actualizacion,

    -- Se conserva la posición original de esta columna.
    CASE
        WHEN (i.cantidad_actual - i.cantidad_reservada)
             < i.cantidad_minima
            THEN 'STOCK BAJO'

        WHEN (i.cantidad_actual - i.cantidad_reservada)
             = i.cantidad_minima
            THEN 'EN EL MINIMO'

        ELSE 'DISPONIBLE'
    END AS estado_stock,

    -- Nuevas columnas al final.
    i.cantidad_reservada,
    (i.cantidad_actual - i.cantidad_reservada)
        AS cantidad_disponible

FROM public.inventario i

INNER JOIN public.ingrediente ing
    ON ing.id_ingrediente = i.id_ingrediente;
	
