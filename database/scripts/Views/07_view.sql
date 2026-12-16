-- VW07 - Inventario bajo 
-- mostrar exclusivamente los ingredientes que necesitan reposición porque 
--su existencia está por debajo del mínimo establecido 
-- Muestra ingredientes que necesitan reposición.

CREATE OR REPLACE VIEW public.vw_inventario_bajo AS
SELECT
    i.id_ingrediente,
    ing.nombre_ingrediente,
    ing.unidad_medida,
    i.cantidad_actual,
    i.cantidad_minima,
    i.fecha_actualizacion,

    -- Nuevos campos.
    i.cantidad_reservada,
    (i.cantidad_actual - i.cantidad_reservada)
        AS cantidad_disponible

FROM public.inventario i

INNER JOIN public.ingrediente ing
    ON ing.id_ingrediente = i.id_ingrediente

WHERE i.cantidad_actual - i.cantidad_reservada
      <= i.cantidad_minima
  AND ing.activo = TRUE;
