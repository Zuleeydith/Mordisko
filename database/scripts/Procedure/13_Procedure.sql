-- SP13 - ENTREGAR UN PEDIDO PRESENCIAL
-- Permite que un empleado o administrador confirme
-- que el cliente recibió su pedido.

CREATE OR REPLACE PROCEDURE public.sp_entregar_pedido_presencial(
    IN p_id_pedido BIGINT,
    IN p_id_usuario BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_rol VARCHAR(20);
    v_tipo_pedido VARCHAR(15);
    v_estado VARCHAR(20);
BEGIN

    -- 1. Validar que el usuario sea empleado
    -- o administrador activo.
    -- FOR SHARE protege su cuenta durante la operación.

    SELECT rol
    INTO v_rol
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND estado = TRUE
    FOR SHARE;

    IF NOT FOUND
       OR v_rol NOT IN ('EMPLEADO', 'ADMINISTRADOR') THEN

        RAISE EXCEPTION
            'No tiene permisos para entregar pedidos.';

    END IF;

    -- 2. Consultar y bloquear el pedido.

    SELECT tipo_pedido, estado
    INTO v_tipo_pedido, v_estado
    FROM public.pedido
    WHERE id_pedido = p_id_pedido
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El pedido no existe.';
    END IF;

    -- 3. Validar que sea presencial.

    IF v_tipo_pedido <> 'PRESENCIAL' THEN
        RAISE EXCEPTION
            'Este procedimiento solo permite entregar pedidos presenciales.';
    END IF;

    -- 4. Validar que el pedido esté listo.

    IF v_estado <> 'LISTO' THEN
        RAISE EXCEPTION
            'El pedido todavía no está listo para entregar.';
    END IF;

    -- 5. Verificar que exista una venta confirmada
    -- y un pago confirmado para el pedido.

    IF NOT EXISTS (
        SELECT 1
        FROM public.venta v
        INNER JOIN public.pago pa
            ON pa.id_pedido = v.id_pedido
        WHERE v.id_pedido = p_id_pedido
          AND v.estado = 'CONFIRMADA'
          AND pa.estado = 'CONFIRMADO'
    ) THEN

        RAISE EXCEPTION
            'No se puede entregar el pedido porque no tiene un pago y una venta confirmados.';

    END IF;

    -- 6. Establecer al responsable de la entrega.
    -- Permite que los triggers de historial identifiquen
    -- al empleado o administrador responsable.

    PERFORM set_config(
        'app.usuario_id',
        p_id_usuario::TEXT,
        TRUE
    );

    -- 7. Confirmar la entrega.

    UPDATE public.pedido
    SET estado = 'ENTREGADO'
    WHERE id_pedido = p_id_pedido;

    RAISE NOTICE
        'El pedido presencial % fue entregado correctamente.',
        p_id_pedido;

END;
$$;