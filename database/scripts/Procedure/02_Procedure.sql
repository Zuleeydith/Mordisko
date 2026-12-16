-- SP02 - ACEPTAR PEDIDO 
-- Permititr que un administrador acepte un pedido recibido y lo cambie 

CREATE OR REPLACE PROCEDURE public.sp_aceptar_pedido(
    IN p_id_pedido BIGINT,
    IN p_id_usuario BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    r RECORD;
    v_disponible NUMERIC(12,3);
BEGIN
    -- 1. Validar empleado o administrador activo.
    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
      AND estado = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solo un empleado o administrador activo puede aceptar pedidos.';
    END IF;

    -- 2. Bloquear el pedido.
    PERFORM 1
    FROM public.pedido
    WHERE id_pedido = p_id_pedido
      AND estado = 'RECIBIDO'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El pedido no existe o no está pendiente de aceptación.';
    END IF;

    -- 3. Evitar aceptar dos veces el mismo pedido.
    IF EXISTS (
        SELECT 1
        FROM public.reserva_inventario
        WHERE id_pedido = p_id_pedido
          AND estado = 'ACTIVA'
    ) THEN
        RAISE EXCEPTION
            'El pedido ya tiene reservas activas.';
    END IF;

    -- 4. Validar que las personalizaciones no generen
    -- un consumo negativo por ingrediente y detalle.
    IF EXISTS (
        WITH consumo AS (
            SELECT
                dp.id_detalle,
                pi.id_ingrediente,
                pi.cantidad AS cantidad
            FROM public.detalle_pedido dp
            JOIN public.producto_ingrediente pi
                ON pi.id_producto = dp.id_producto
            WHERE dp.id_pedido = p_id_pedido

            UNION ALL

            SELECT
                dp.id_detalle,
                dpi.id_ingrediente,
                CASE
                    WHEN dpi.accion = 'AGREGAR'
                        THEN dpi.cantidad
                    WHEN dpi.accion = 'QUITAR'
                        THEN -dpi.cantidad
                END
            FROM public.detalle_pedido dp
            JOIN public.detalle_pedido_ingrediente dpi
                ON dpi.id_detalle = dp.id_detalle
            WHERE dp.id_pedido = p_id_pedido
        )
        SELECT 1
        FROM consumo
        GROUP BY id_detalle, id_ingrediente
        HAVING SUM(cantidad) < 0
    ) THEN
        RAISE EXCEPTION
            'Una personalización intenta quitar más ingredientes de los que contiene la receta.';
    END IF;

    /*
      5. Calcular los ingredientes necesarios:
      receta original + agregados - eliminados.
    */
    FOR r IN
        WITH consumo AS (
            SELECT
                dp.id_detalle,
                pi.id_ingrediente,
                pi.cantidad * dp.cantidad AS cantidad
            FROM public.detalle_pedido dp
            JOIN public.producto_ingrediente pi
                ON pi.id_producto = dp.id_producto
            WHERE dp.id_pedido = p_id_pedido

            UNION ALL

            SELECT
                dp.id_detalle,
                dpi.id_ingrediente,
                CASE
                    WHEN dpi.accion = 'AGREGAR'
                        THEN dpi.cantidad * dp.cantidad
                    WHEN dpi.accion = 'QUITAR'
                        THEN -dpi.cantidad * dp.cantidad
                END
            FROM public.detalle_pedido dp
            JOIN public.detalle_pedido_ingrediente dpi
                ON dpi.id_detalle = dp.id_detalle
            WHERE dp.id_pedido = p_id_pedido
        )
        SELECT
            id_ingrediente,
            SUM(cantidad) AS cantidad_total
        FROM consumo
        GROUP BY id_ingrediente
        HAVING SUM(cantidad) > 0
        ORDER BY id_ingrediente
    LOOP
        -- Bloquear cada ingrediente en orden de ID.
        SELECT cantidad_actual - cantidad_reservada
        INTO v_disponible
        FROM public.inventario
        WHERE id_ingrediente = r.id_ingrediente
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'No existe inventario para el ingrediente %.',
                r.id_ingrediente;
        END IF;

        -- Comprobar disponibilidad.
        IF v_disponible < r.cantidad_total THEN
            RAISE EXCEPTION
                'Stock insuficiente del ingrediente %. Disponible: %, requerido: %.',
                r.id_ingrediente,
                v_disponible,
                r.cantidad_total;
        END IF;
    END LOOP;

    -- 6. Registrar las reservas después de comprobar
    -- que todos los ingredientes tienen existencias suficientes.
    FOR r IN
        WITH consumo AS (
            SELECT
                dp.id_detalle,
                pi.id_ingrediente,
                pi.cantidad * dp.cantidad AS cantidad
            FROM public.detalle_pedido dp
            JOIN public.producto_ingrediente pi
                ON pi.id_producto = dp.id_producto
            WHERE dp.id_pedido = p_id_pedido

            UNION ALL

            SELECT
                dp.id_detalle,
                dpi.id_ingrediente,
                CASE
                    WHEN dpi.accion = 'AGREGAR'
                        THEN dpi.cantidad * dp.cantidad
                    WHEN dpi.accion = 'QUITAR'
                        THEN -dpi.cantidad * dp.cantidad
                END
            FROM public.detalle_pedido dp
            JOIN public.detalle_pedido_ingrediente dpi
                ON dpi.id_detalle = dp.id_detalle
            WHERE dp.id_pedido = p_id_pedido
        )
        SELECT
            id_ingrediente,
            SUM(cantidad) AS cantidad_total
        FROM consumo
        GROUP BY id_ingrediente
        HAVING SUM(cantidad) > 0
        ORDER BY id_ingrediente
    LOOP
        UPDATE public.inventario
        SET cantidad_reservada =
                cantidad_reservada + r.cantidad_total,
            fecha_actualizacion = CURRENT_TIMESTAMP
        WHERE id_ingrediente = r.id_ingrediente;

        INSERT INTO public.reserva_inventario (
            id_pedido,
            id_ingrediente,
            cantidad,
            estado
        )
        VALUES (
            p_id_pedido,
            r.id_ingrediente,
            r.cantidad_total,
            'ACTIVA'
        );
    END LOOP;

    -- 7. Registrar quién aceptó el pedido.
    PERFORM set_config(
        'app.usuario_id',
        p_id_usuario::TEXT,
        TRUE
    );

    -- 8. Cambiar el pedido a preparación.
    UPDATE public.pedido
    SET estado = 'EN_PREPARACION'
    WHERE id_pedido = p_id_pedido;

    -- 9. Notificar únicamente al cliente de plataforma.
    INSERT INTO public.notificacion (
        id_pedido,
        id_usuario,
        mensaje
    )
    SELECT
        id_pedido,
        id_usuario,
        'Tu pedido ha sido aceptado y se encuentra en preparación.'
    FROM public.pedido
    WHERE id_pedido = p_id_pedido
      AND tipo_pedido = 'PLATAFORMA'
      AND id_usuario IS NOT NULL;

END;
$$;
