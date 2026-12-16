-- ============================================================
-- SP04 - ACTUALIZAR ESTADO DEL PEDIDO
-- Permite que un empleado o administrador cambie un pedido
-- de EN_PREPARACION a LISTO.
-- ============================================================

CREATE OR REPLACE PROCEDURE public.sp_actualizar_estado_pedido(
    IN p_id_pedido BIGINT,
    IN p_nuevo_estado VARCHAR(20),
    IN p_id_usuario BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_estado_actual VARCHAR(20);
    v_tipo_pedido VARCHAR(15);
    v_id_cliente BIGINT;
BEGIN

    -- 1. Validar que el usuario tenga permisos.
    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
      AND estado = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El usuario no tiene permisos para actualizar pedidos.';
    END IF;

    -- 2. Consultar y bloquear el pedido.
    SELECT estado, tipo_pedido, id_usuario
    INTO v_estado_actual, v_tipo_pedido, v_id_cliente
    FROM public.pedido
    WHERE id_pedido = p_id_pedido
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El pedido indicado no existe.';
    END IF;

    -- 3. Solo permitir EN_PREPARACION -> LISTO.
    -- La transición RECIBIDO -> EN_PREPARACION se realiza
    -- mediante SP02, que valida y reserva los ingredientes.
    IF v_estado_actual <> 'EN_PREPARACION'
       OR p_nuevo_estado <> 'LISTO' THEN

        RAISE EXCEPTION
            'Transición no permitida. El pedido debe estar EN_PREPARACION para pasar a LISTO.';
    END IF;

    -- 4. Registrar quién realizó el cambio.
    PERFORM set_config(
        'app.usuario_id',
        p_id_usuario::TEXT,
        TRUE
    );

    -- 5. Actualizar el estado.
    UPDATE public.pedido
    SET estado = 'LISTO'
    WHERE id_pedido = p_id_pedido;

    -- 6. Notificar únicamente a clientes de plataforma.
    IF v_tipo_pedido = 'PLATAFORMA'
       AND v_id_cliente IS NOT NULL THEN

        INSERT INTO public.notificacion (
            id_pedido,
            id_usuario,
            mensaje
        )
        VALUES (
            p_id_pedido,
            v_id_cliente,
            'Tu pedido está listo. Ya puedes pasar a recogerlo.'
        );

    END IF;

END;
$$;