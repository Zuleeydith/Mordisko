-- SP01_REGISTRAR PEDIDO 
-- Registra el pedido del cliente, sus productos, 
-- las cantidades, observaciones y personalizaciones de ingredientes 

CREATE OR REPLACE PROCEDURE public.sp_registrar_pedido(
    IN p_id_usuario BIGINT,
    IN p_id_caja BIGINT,
    IN p_numero_pedido VARCHAR(30),
    IN p_detalles JSONB,
    IN p_metodo_pago_solicitado VARCHAR(10),
    INOUT p_id_pedido BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_item JSONB;
    v_ingrediente JSONB;
    v_id_detalle BIGINT;
    v_rol VARCHAR(20);
    v_total NUMERIC(10,2);
    v_cantidad INTEGER;
BEGIN
    -- 1. Validar que el usuario sea un cliente activo.
    SELECT rol
    INTO v_rol
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND estado = TRUE;

    IF NOT FOUND OR v_rol <> 'CLIENTE' THEN
        RAISE EXCEPTION
            'El usuario no existe, está inactivo o no es cliente.';
    END IF;

    -- 2. Validar el método de pago solicitado.
    IF p_metodo_pago_solicitado IS NULL
       OR p_metodo_pago_solicitado NOT IN ('EFECTIVO', 'YAPPY') THEN
        RAISE EXCEPTION
            'Debe seleccionar EFECTIVO o YAPPY como método de pago.';
    END IF;

    -- 3. Verificar que la caja esté abierta.
    PERFORM 1
    FROM public.caja
    WHERE id_caja = p_id_caja
      AND estado = 'ABIERTA'
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No se pueden registrar pedidos: la caja está cerrada.';
    END IF;

    -- 4. Validar los detalles.
    IF p_detalles IS NULL
       OR jsonb_typeof(p_detalles) IS DISTINCT FROM 'array'
       OR jsonb_array_length(p_detalles) = 0 THEN
        RAISE EXCEPTION
            'El pedido debe contener al menos un producto.';
    END IF;

    -- 5. Crear el pedido de plataforma.
    INSERT INTO public.pedido (
        numero_pedido,
        id_usuario,
        id_usuario_registra,
        id_caja,
        tipo_pedido,
        estado,
        total
    )
    VALUES (
        p_numero_pedido,
        p_id_usuario,
        p_id_usuario,
        p_id_caja,
        'PLATAFORMA',
        'RECIBIDO',
        0
    )
    RETURNING id_pedido INTO p_id_pedido;

    -- 6. Registrar los productos y sus personalizaciones.
    FOR v_item IN
        SELECT value
        FROM jsonb_array_elements(p_detalles)
    LOOP
        v_cantidad := (v_item->>'cantidad')::INTEGER;

        IF v_cantidad IS NULL OR v_cantidad <= 0 THEN
            RAISE EXCEPTION
                'La cantidad de cada producto debe ser mayor que cero.';
        END IF;

        -- Comprobar que el producto esté activo y disponible.
        INSERT INTO public.detalle_pedido (
            id_pedido,
            id_producto,
            cantidad,
            precio_unitario,
            subtotal,
            observaciones
        )
        SELECT
            p_id_pedido,
            pr.id_producto,
            v_cantidad,
            pr.precio,
            0,
            v_item->>'observaciones'
        FROM public.producto pr
        WHERE pr.id_producto = (v_item->>'id_producto')::BIGINT
          AND pr.activo = TRUE
          AND pr.disponible = TRUE
        RETURNING id_detalle INTO v_id_detalle;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Uno de los productos no existe, está inactivo o no está disponible.';
        END IF;

        -- Registrar las personalizaciones.
        IF v_item ? 'ingredientes' THEN

            IF jsonb_typeof(v_item->'ingredientes') IS DISTINCT FROM 'array' THEN
                RAISE EXCEPTION
                    'Las personalizaciones deben enviarse como un arreglo JSON.';
            END IF;

            FOR v_ingrediente IN
                SELECT value
                FROM jsonb_array_elements(v_item->'ingredientes')
            LOOP
                INSERT INTO public.detalle_pedido_ingrediente (
                    id_detalle,
                    id_ingrediente,
                    id_usuario,
                    accion,
                    cantidad
                )
                VALUES (
                    v_id_detalle,
                    (v_ingrediente->>'id_ingrediente')::BIGINT,
                    p_id_usuario,
                    v_ingrediente->>'accion',
                    (v_ingrediente->>'cantidad')::NUMERIC
                );
            END LOOP;
        END IF;
    END LOOP;

    -- 7. Obtener el total calculado por el trigger.
    SELECT total
    INTO v_total
    FROM public.pedido
    WHERE id_pedido = p_id_pedido;

    -- 8. Crear el pago pendiente.
    INSERT INTO public.pago (
        id_pedido,
        metodo_pago_solicitado,
        metodo_pago,
        monto,
        estado
    )
    VALUES (
        p_id_pedido,
        p_metodo_pago_solicitado,
        NULL,
        v_total,
        'PENDIENTE'
    );

    -- 9. Notificar a los administradores.
    INSERT INTO public.notificacion (
        id_pedido,
        id_usuario,
        mensaje
    )
    SELECT
        p_id_pedido,
        id_usuario,
        'Se ha recibido un nuevo pedido pendiente de aceptación.'
    FROM public.usuario
    WHERE rol = 'ADMINISTRADOR'
      AND estado = TRUE;

END;
$$;