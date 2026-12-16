-- FN05 - Stock actual 
-- Consultar la cantidad actual disponible de un ingrediente 
CREATE OR REPLACE FUNCTION public.fn_stock_actual(
    p_id_ingrediente BIGINT
)
RETURNS NUMERIC(12,3)
LANGUAGE plpgsql
AS $$
DECLARE
    v_stock NUMERIC(12,3);
BEGIN
    -- Consultar la cantidad actual del ingrediente.
    SELECT cantidad_actual
    INTO v_stock
    FROM public.inventario
    WHERE id_ingrediente = p_id_ingrediente;

    -- Si no existe un registro de inventario,
    -- informar que no se encontró el ingrediente.
    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe inventario para el ingrediente %.',
            p_id_ingrediente;
    END IF;

    RETURN v_stock;
END;
$$;

