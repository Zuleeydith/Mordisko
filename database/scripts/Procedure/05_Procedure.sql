-- SP05 - CONFIRMAR PAGO 
-- Cuando el administador ya a retirar su pedido y paga en efectivo o yappy 
-- el  adiministrador confirma el pago 
CREATE OR REPLACE PROCEDURE public.sp_confirmar_pago(
    IN p_id_pedido BIGINT,
    IN p_id_usuario BIGINT,
    IN p_metodo_pago VARCHAR(10)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(10,2);
    v_estado_pedido VARCHAR(20);
    v_estado_caja VARCHAR(10);
    v_tipo VARCHAR(15);
    v_cliente BIGINT;
    v_id_pago BIGINT;
BEGIN
    -- Validar empleado o administrador activo.
    IF NOT EXISTS (
        SELECT 1
        FROM public.usuario
        WHERE id_usuario = p_id_usuario
        AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
        AND estado = TRUE
    ) THEN
        RAISE EXCEPTION
            'Solo un empleado o administrador activo puede confirmar pagos.';
    END IF;

    IF p_metodo_pago NOT IN ('EFECTIVO', 'YAPPY') THEN
        RAISE EXCEPTION
            'El método real debe ser EFECTIVO o YAPPY.';
    END IF;

    -- Bloquear pedido y caja.
    SELECT pe.total, pe.estado, c.estado,
           pe.tipo_pedido, pe.id_usuario
    INTO v_total, v_estado_pedido, v_estado_caja,
         v_tipo, v_cliente
    FROM public.pedido pe
    JOIN public.caja c ON c.id_caja = pe.id_caja
    WHERE pe.id_pedido = p_id_pedido
    FOR UPDATE OF pe, c;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El pedido no existe.';
    END IF;

    IF v_estado_pedido <> 'LISTO' THEN
        RAISE EXCEPTION
            'Solo se puede confirmar el pago de pedidos listos.';
    END IF;

    IF v_estado_caja <> 'ABIERTA' THEN
        RAISE EXCEPTION 'La caja está cerrada.';
    END IF;

    -- Bloquear el pago pendiente.
    SELECT id_pago
    INTO v_id_pago
    FROM public.pago
    WHERE id_pedido = p_id_pedido
      AND estado = 'PENDIENTE'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No existe un pago pendiente para este pedido.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.venta
        WHERE id_pedido = p_id_pedido
    ) THEN
        RAISE EXCEPTION
            'Este pedido ya tiene una venta registrada.';
    END IF;

    PERFORM set_config('app.usuario_id', p_id_usuario::TEXT, TRUE);

    -- Confirmar el método real y el estado.
    -- TR-03 establece la fecha de confirmación.
    -- TR-04 registra el historial.
    UPDATE public.pago
    SET metodo_pago = p_metodo_pago,
        estado = 'CONFIRMADO'
    WHERE id_pago = v_id_pago;

    -- Registrar la venta.
    -- TR-06 consume las reservas activas.
    INSERT INTO public.venta (
        id_pedido,
        id_usuario,
        monto,
        estado
    )
    VALUES (
        p_id_pedido,
        p_id_usuario,
        v_total,
        'CONFIRMADA'
    );

    -- Entregar el pedido.
    UPDATE public.pedido
    SET estado = 'ENTREGADO'
    WHERE id_pedido = p_id_pedido;

    -- Notificar únicamente al cliente de plataforma.
    IF v_tipo = 'PLATAFORMA' AND v_cliente IS NOT NULL THEN
        INSERT INTO public.notificacion (
            id_pedido,
            id_usuario,
            mensaje
        )
        VALUES (
            p_id_pedido,
            v_cliente,
            'Tu pago fue confirmado y tu pedido ha sido entregado.'
        );
    END IF;
END;
$$;