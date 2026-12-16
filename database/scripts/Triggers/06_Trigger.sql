-- TR-06: DESCONTAR INGREDIENTES AL REGISTRAR UNA VENTA
-- Tabla: venta
--
-- Valida el pedido, la caja y el pago.
-- Consume las reservas de inventario.
--
-- PLATAFORMA: el pedido debe estar LISTO.
-- PRESENCIAL: el pedido debe estar EN_PREPARACION.

CREATE OR REPLACE FUNCTION public.fn_actualizar_inventario_venta()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tipo_pedido VARCHAR(15);
    v_estado_pedido VARCHAR(20);
    v_estado_caja VARCHAR(10);
    v_total_pedido NUMERIC(10,2);
    v_pago_confirmado BOOLEAN;
    v_reserva RECORD;
BEGIN

    -- 1. La venta debe registrarse como CONFIRMADA.
    IF NEW.estado <> 'CONFIRMADA' THEN
        RAISE EXCEPTION
            'La venta debe registrarse con estado CONFIRMADA.';
    END IF;


    -- 2. Bloquear el pedido y su caja.
    SELECT
        pe.tipo_pedido,
        pe.estado,
        c.estado,
        pe.total
    INTO
        v_tipo_pedido,
        v_estado_pedido,
        v_estado_caja,
        v_total_pedido
    FROM public.pedido pe
    INNER JOIN public.caja c
        ON c.id_caja = pe.id_caja
    WHERE pe.id_pedido = NEW.id_pedido
    FOR UPDATE OF pe, c;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No se encontró el pedido o su caja.';
    END IF;


    -- 3. Validar el estado según el tipo de pedido.
    IF v_tipo_pedido = 'PLATAFORMA' THEN

        IF v_estado_pedido <> 'LISTO' THEN
            RAISE EXCEPTION
                'El pedido de plataforma debe estar LISTO para registrar la venta.';
        END IF;

    ELSIF v_tipo_pedido = 'PRESENCIAL' THEN

        IF v_estado_pedido <> 'EN_PREPARACION' THEN
            RAISE EXCEPTION
                'El pedido presencial debe estar EN_PREPARACION para registrar la venta.';
        END IF;

    ELSE

        RAISE EXCEPTION
            'El tipo de pedido no es válido para registrar una venta.';

    END IF;


    -- 4. Verificar que la caja esté abierta.
    IF v_estado_caja <> 'ABIERTA' THEN
        RAISE EXCEPTION
            'La caja debe estar abierta.';
    END IF;


    -- 5. Verificar que el monto de la venta coincida
    -- con el total del pedido.
    IF NEW.monto IS DISTINCT FROM v_total_pedido THEN
        RAISE EXCEPTION
            'El monto de la venta no coincide con el pedido.';
    END IF;


    -- 6. Verificar que exista un pago confirmado
    -- por el monto correspondiente.
    SELECT EXISTS (
        SELECT 1
        FROM public.pago
        WHERE id_pedido = NEW.id_pedido
          AND estado = 'CONFIRMADO'
          AND monto = NEW.monto
    )
    INTO v_pago_confirmado;

    IF NOT v_pago_confirmado THEN
        RAISE EXCEPTION
            'El pedido no tiene un pago confirmado por el monto correspondiente.';
    END IF;


    -- 7. Bloquear y consumir las reservas activas
    -- en orden de identificador de ingrediente.
    FOR v_reserva IN

        SELECT
            id_reserva,
            id_ingrediente,
            cantidad
        FROM public.reserva_inventario
        WHERE id_pedido = NEW.id_pedido
          AND estado = 'ACTIVA'
        ORDER BY id_ingrediente
        FOR UPDATE

    LOOP

        -- Descontar la cantidad física y liberar
        -- la cantidad que estaba reservada.
        UPDATE public.inventario
        SET cantidad_actual =
                cantidad_actual - v_reserva.cantidad,
            cantidad_reservada =
                cantidad_reservada - v_reserva.cantidad,
            fecha_actualizacion = CURRENT_TIMESTAMP
        WHERE id_ingrediente = v_reserva.id_ingrediente
          AND cantidad_actual >= v_reserva.cantidad
          AND cantidad_reservada >= v_reserva.cantidad;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'No se pudo consumir la reserva del ingrediente %.',
                v_reserva.id_ingrediente;
        END IF;


        -- Marcar la reserva como consumida.
        UPDATE public.reserva_inventario
        SET estado = 'CONSUMIDA',
            fecha_cambio = CURRENT_TIMESTAMP
        WHERE id_reserva = v_reserva.id_reserva;

    END LOOP;


    -- 8. Comprobar que el pedido tenía reservas
    -- y que fueron consumidas.
    IF NOT EXISTS (
        SELECT 1
        FROM public.reserva_inventario
        WHERE id_pedido = NEW.id_pedido
          AND estado = 'CONSUMIDA'
    ) THEN

        RAISE EXCEPTION
            'El pedido no tiene reservas de inventario para consumir.';

    END IF;


    RETURN NEW;

END;
$$;


-- Recrear el trigger.
DROP TRIGGER IF EXISTS trg_actualizar_inventario
ON public.venta;

CREATE TRIGGER trg_actualizar_inventario
BEFORE INSERT
ON public.venta
FOR EACH ROW
EXECUTE FUNCTION public.fn_actualizar_inventario_venta();