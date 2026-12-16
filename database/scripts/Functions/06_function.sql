-- FN06 - Stock bajo 
-- Determinar si la cantidad actual de un ingrediente está por debajo de la cantidad 
-- mínima establecida.

CREATE OR REPLACE FUNCTION public.fn_stock_bajo(
    p_id_ingrediente BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    v_stock_disponible NUMERIC(12,3);
    v_minimo NUMERIC(12,3);
BEGIN
    -- Calcular el stock disponible restando las reservas
    -- al inventario físico.
    SELECT
        cantidad_actual - cantidad_reservada,
        cantidad_minima
    INTO
        v_stock_disponible,
        v_minimo
    FROM public.inventario
    WHERE id_ingrediente = p_id_ingrediente;

    -- Comprobar que exista el registro de inventario.
    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No existe inventario para el ingrediente %.',
            p_id_ingrediente;
    END IF;

    -- TRUE cuando el stock disponible llega al mínimo
    -- o está por debajo de él.
    RETURN v_stock_disponible <= v_minimo;
END;
$$;
