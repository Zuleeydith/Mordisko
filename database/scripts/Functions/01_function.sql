-- FNO1 - Total pedido 
-- Total pedido sumando los subtotales 
CREATE OR REPLACE FUNCTION public.fn_total_pedido(
    p_id_pedido BIGINT
)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(10,2);
BEGIN
    -- Sumar los subtotales de todos los productos del pedido.
    SELECT COALESCE(SUM(subtotal), 0)
    INTO v_total
    FROM public.detalle_pedido
    WHERE id_pedido = p_id_pedido;

    -- Devolver el total calculado.
    RETURN v_total;
END;
$$;

