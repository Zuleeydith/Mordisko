-- VW01 - Menu disponible 
-- Mostra únicamente los productis que pueden ser seleccionados por los clientes 
-- No muestra productos desactivados o temporalmente no disponibles 
CREATE OR REPLACE VIEW public.vw_menu_disponible AS
SELECT
    id_producto,
    nombre_producto,
    descripcion,
    precio,
    imagen
FROM public.producto
WHERE activo = TRUE
  AND disponible = TRUE;