-- FN03 - Total efectivo 
-- Clacular cuanto dinero se recibio mediante pago en efectivo en caja 

-- FN03 - Total efectivo 
-- Clacular cuanto dinero se recibio mediante pago en efectivo en caja 
CREATE OR REPLACE FUNCTION public.fn_total_efectivo(
    p_id_caja BIGINT
)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(10,2);
BEGIN
    -- Sumar las ventas confirmadas cuyo pago confirmado
    -- corresponde al método de pago EFECTIVO.
    SELECT COALESCE(SUM(v.monto), 0)
    INTO v_total
    FROM public.venta v
    INNER JOIN public.pedido pe
        ON pe.id_pedido = v.id_pedido
    INNER JOIN LATERAL (
        -- Obtener el pago confirmado más reciente del pedido.
        SELECT pa.metodo_pago
        FROM public.pago pa
        WHERE pa.id_pedido = v.id_pedido
          AND pa.estado = 'CONFIRMADO'
        ORDER BY pa.fecha_pago DESC
        LIMIT 1
    ) pa ON TRUE
    WHERE pe.id_caja = p_id_caja
      AND v.estado = 'CONFIRMADA'
      AND pa.metodo_pago = 'EFECTIVO';

    RETURN v_total;
END;
$$;




