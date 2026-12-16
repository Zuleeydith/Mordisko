
-- SP10 - GENERAR REPORTE DIARIO 
-- calcular las ventas de una caja determinada, separando los ingresos por efectivo y Yappy.
-- También calcula la cantidad de pedidos vendidos y el total general.
CREATE OR REPLACE PROCEDURE public.sp_generar_reporte_diario(
    IN p_id_admin BIGINT,
    IN p_id_caja BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cantidad_pedidos INTEGER;
    v_total_efectivo NUMERIC(10,2);
    v_total_yappy NUMERIC(10,2);
    v_total_ventas NUMERIC(10,2);
BEGIN
    -- Validar que el usuario sea un empleado o administrador activo.
    IF NOT EXISTS (
        SELECT 1
        FROM public.usuario
        WHERE id_usuario = p_id_admin
        AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
        AND estado = TRUE
    ) THEN
        RAISE EXCEPTION
            'Solo un empleado o administrador activo puede generar el reporte diario.';
    END IF;

    -- 2. Verificar que la caja exista.
    PERFORM 1
    FROM public.caja
    WHERE id_caja = p_id_caja;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La caja indicada no existe.';
    END IF;

    -- 3. Contar pedidos que tienen ventas confirmadas.
    SELECT COUNT(*)
    INTO v_cantidad_pedidos
    FROM public.venta v
    JOIN public.pedido pe ON pe.id_pedido = v.id_pedido
    WHERE pe.id_caja = p_id_caja
      AND v.estado = 'CONFIRMADA';

    -- 4. Calcular los ingresos por método de pago.
    SELECT
        COALESCE(SUM(
            CASE WHEN pa.metodo_pago = 'EFECTIVO'
                 THEN v.monto ELSE 0 END
        ), 0),
        COALESCE(SUM(
            CASE WHEN pa.metodo_pago = 'YAPPY'
                 THEN v.monto ELSE 0 END
        ), 0)
    INTO v_total_efectivo, v_total_yappy
    FROM public.venta v
    JOIN public.pedido pe ON pe.id_pedido = v.id_pedido
    JOIN public.pago pa ON pa.id_pedido = pe.id_pedido
    WHERE pe.id_caja = p_id_caja
      AND v.estado = 'CONFIRMADA'
      AND pa.estado = 'CONFIRMADO';

    -- 5. Calcular el total general.
    v_total_ventas := v_total_efectivo + v_total_yappy;

    -- 6. Guardar el reporte.
    -- Si ya existe un reporte para esa caja, actualizar sus valores.
    INSERT INTO public.reporte_diario (
        id_caja,
        cantidad_pedidos,
        total_efectivo,
        total_yappy,
        total_ventas,
        fecha
    )
    VALUES (
        p_id_caja,
        v_cantidad_pedidos,
        v_total_efectivo,
        v_total_yappy,
        v_total_ventas,
        CURRENT_TIMESTAMP
    )
    ON CONFLICT (id_caja)
    DO UPDATE SET
        cantidad_pedidos = EXCLUDED.cantidad_pedidos,
        total_efectivo = EXCLUDED.total_efectivo,
        total_yappy = EXCLUDED.total_yappy,
        total_ventas = EXCLUDED.total_ventas,
        fecha = CURRENT_TIMESTAMP;

END;
$$;