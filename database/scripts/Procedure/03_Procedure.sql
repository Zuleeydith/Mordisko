-- SP03 - RECHZAR PEDIDO 
-- Permitir que un administrador rechace un pedido que no ha sido entregado 

CREATE OR REPLACE PROCEDURE public.sp_rechazar_pedido(
    IN p_id_pedido BIGINT,
    IN p_id_usuario BIGINT,
    IN p_motivo TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado VARCHAR(20);
    v_tipo VARCHAR(15);
    v_cliente BIGINT;
    r RECORD;
BEGIN
    -- 1. Validar empleado o administrador activo.
    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
      AND estado = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solo un empleado o administrador activo puede rechazar pedidos.';
    END IF;

    -- 2. Consultar y bloquear el pedido.
    SELECT estado, tipo_pedido, id_usuario
    INTO v_estado, v_tipo, v_cliente
    FROM public.pedido
    WHERE id_pedido = p_id_pedido
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El pedido indicado no existe.';
    END IF;

    -- 3. Validar el estado.
    IF v_estado NOT IN ('RECIBIDO', 'EN_PREPARACION') THEN
        RAISE EXCEPTION
            'El pedido no puede rechazarse en su estado actual.';
    END IF;

    -- 4. Validar el motivo.
    IF p_motivo IS NULL OR LENGTH(TRIM(p_motivo)) = 0 THEN
        RAISE EXCEPTION
            'Debe indicar el motivo del rechazo.';
    END IF;

    -- 5. Registrar responsable para el historial.
    PERFORM set_config(
        'app.usuario_id',
        p_id_usuario::TEXT,
        TRUE
    );

    -- 6. Liberar las reservas activas.
    FOR r IN
        SELECT id_reserva, id_ingrediente, cantidad
        FROM public.reserva_inventario
        WHERE id_pedido = p_id_pedido
          AND estado = 'ACTIVA'
        ORDER BY id_ingrediente
        FOR UPDATE
    LOOP
        UPDATE public.inventario
        SET cantidad_reservada = cantidad_reservada - r.cantidad,
            fecha_actualizacion = CURRENT_TIMESTAMP
        WHERE id_ingrediente = r.id_ingrediente
          AND cantidad_reservada >= r.cantidad;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'No se pudo liberar la reserva del ingrediente %.',
                r.id_ingrediente;
        END IF;

        UPDATE public.reserva_inventario
        SET estado = 'LIBERADA',
            fecha_cambio = CURRENT_TIMESTAMP
        WHERE id_reserva = r.id_reserva;
    END LOOP;

    -- 7. Cancelar el pedido.
    UPDATE public.pedido
    SET estado = 'CANCELADO'
    WHERE id_pedido = p_id_pedido;

    -- 8. Notificar únicamente a clientes de plataforma.
    IF v_tipo = 'PLATAFORMA' AND v_cliente IS NOT NULL THEN
        INSERT INTO public.notificacion (
            id_pedido,
            id_usuario,
            mensaje
        )
        VALUES (
            p_id_pedido,
            v_cliente,
            'Tu pedido fue cancelado. Motivo: ' || TRIM(p_motivo)
        );
    END IF;

END;
$$;