-- FN07 - Pagos pendientes 
--contar los pedidos que impiden cerrar una caja.

CREATE OR REPLACE FUNCTION fn_pedidos_pendientes(
    p_id_caja BIGINT
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_cantidad INTEGER;
BEGIN
    -- Verificar que la caja exista.
    IF NOT EXISTS (
        SELECT 1
        FROM caja
        WHERE id_caja = p_id_caja
    ) THEN
        RAISE EXCEPTION 'La caja indicada no existe.';
    END IF;

    -- Contar pedidos que todavía no han sido entregados o cancelados.
    SELECT COUNT(*)
    INTO v_cantidad
    FROM pedido
    WHERE id_caja = p_id_caja
      AND estado IN (
          'RECIBIDO',
          'EN_PREPARACION',
          'LISTO'
      );

    RETURN v_cantidad;
END;
$$;



