
-- FN02 - Total de caja 
-- Total de ventas confirmadas en caja 
CREATE OR REPLACE FUNCTION public.fn_total_caja(
    p_id_caja BIGINT
)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(10,2);
BEGIN
    -- Sumar únicamente las ventas confirmadas
    -- pertenecientes a los pedidos de esta caja.
    SELECT COALESCE(SUM(v.monto), 0)
    INTO v_total
    FROM public.venta v
    INNER JOIN public.pedido pe
        ON pe.id_pedido = v.id_pedido
    WHERE pe.id_caja = p_id_caja
      AND v.estado = 'CONFIRMADA';

    RETURN v_total;
END;
$$;

