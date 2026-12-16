-- SP08 - REGISTRAR UNA VENTA PRESENCIAL
-- Permite registrar una venta realizada directamente
-- en el establecimiento.
-- El pedido permanece EN_PREPARACION hasta que el empleado
-- indique que está LISTO.

-- Eliminar la versión anterior de cuatro parámetros.
DROP PROCEDURE IF EXISTS public.sp_registrar_venta_presencial(
    BIGINT,
    BIGINT,
    VARCHAR,
    JSONB
);

CREATE OR REPLACE PROCEDURE public.sp_registrar_venta_presencial(
    IN p_id_empleado BIGINT,
    IN p_id_cliente BIGINT,
    IN p_nombre_cliente VARCHAR(100),
    IN p_metodo_pago VARCHAR(10),
    IN p_detalles JSONB
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_caja BIGINT;
    v_id_pedido BIGINT;
    v_numero_pedido VARCHAR(30);
    v_item JSONB;
    v_ingrediente JSONB;
    v_id_detalle BIGINT;
    v_id_producto BIGINT;
    v_id_ingrediente BIGINT;
    v_id_pago BIGINT;
    v_precio NUMERIC(10,2);
    v_total NUMERIC(10,2);
    v_cantidad INTEGER;
    v_cantidad_personalizacion NUMERIC;
    v_accion VARCHAR(20);
    v_nombre_cliente VARCHAR(100);
    r RECORD;
BEGIN

    -- 1. Validar al empleado o administrador activo.
    -- FOR SHARE evita que su cuenta sea desactivada
    -- mientras se ejecuta esta operación.

    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_empleado
      AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
      AND estado = TRUE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El usuario no tiene permisos para registrar ventas presenciales.';
    END IF;

    -- 2. Validar el cliente solo si se proporcionó uno.

    IF p_id_cliente IS NOT NULL THEN

        PERFORM 1
        FROM public.usuario
        WHERE id_usuario = p_id_cliente
          AND rol = 'CLIENTE'
          AND estado = TRUE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'El cliente no existe o está inactivo.';
        END IF;

    END IF;

    -- 3. Obtener el nombre del cliente.
    -- Si tiene cuenta, utilizar su nombre registrado.
    -- Si no tiene cuenta, utilizar el nombre ingresado.

    IF p_id_cliente IS NOT NULL THEN

        SELECT nombre_usuario
        INTO v_nombre_cliente
        FROM public.usuario
        WHERE id_usuario = p_id_cliente;

    ELSE

        v_nombre_cliente := NULLIF(
            BTRIM(p_nombre_cliente),
            ''
        );

        IF v_nombre_cliente IS NULL THEN
            RAISE EXCEPTION
                'Debe ingresar el nombre del cliente presencial.';
        END IF;

    END IF;

    -- 4. Validar el método de pago real.

    IF p_metodo_pago IS NULL
       OR p_metodo_pago NOT IN ('EFECTIVO', 'YAPPY') THEN

        RAISE EXCEPTION
            'El método de pago debe ser EFECTIVO o YAPPY.';
    END IF;

    -- 5. Validar los detalles del pedido.

    IF p_detalles IS NULL THEN
        RAISE EXCEPTION
            'Debe enviar los detalles del pedido.';
    END IF;

    IF jsonb_typeof(p_detalles) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION
            'Los detalles del pedido deben enviarse como arreglo.';
    END IF;

    IF jsonb_array_length(p_detalles) = 0 THEN
        RAISE EXCEPTION
            'Debe enviar al menos un producto.';
    END IF;

    -- 6. Buscar y bloquear la caja abierta.

    SELECT id_caja
    INTO v_id_caja
    FROM public.caja
    WHERE estado = 'ABIERTA'
    ORDER BY fecha_apertura DESC
    LIMIT 1
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No hay una caja abierta para registrar la venta.';
    END IF;

    -- 7. Establecer al responsable de la operación.
    -- Los triggers de historial pueden utilizar este valor.

    PERFORM set_config(
        'app.usuario_id',
        p_id_empleado::TEXT,
        TRUE
    );

    -- 8. Generar el número del pedido presencial.

    v_numero_pedido :=
        public.fn_generar_numero_pedido('PRESENCIAL');

    -- 9. Crear el pedido.

    INSERT INTO public.pedido (
        numero_pedido,
        id_usuario,
        id_usuario_registra,
        id_caja,
        tipo_pedido,
        nombre_cliente_presencial,
        estado,
        total
    )
    VALUES (
        v_numero_pedido,
        p_id_cliente,
        p_id_empleado,
        v_id_caja,
        'PRESENCIAL',
        v_nombre_cliente,
        'RECIBIDO',
        0
    )
    RETURNING id_pedido INTO v_id_pedido;

        -- 10. Registrar los productos y sus personalizaciones.

    FOR v_item IN
        SELECT value
        FROM jsonb_array_elements(p_detalles)
    LOOP

        -- Cada elemento debe ser un objeto JSON.
        IF jsonb_typeof(v_item) IS DISTINCT FROM 'object' THEN
            RAISE EXCEPTION
                'Cada producto debe enviarse como un objeto válido.';
        END IF;

        -- Validar y obtener el identificador del producto.
        v_id_producto := NULLIF(
            v_item->>'id_producto',
            ''
        )::BIGINT;

        IF v_id_producto IS NULL OR v_id_producto <= 0 THEN
            RAISE EXCEPTION
                'Debe proporcionar un identificador de producto válido.';
        END IF;

        -- Validar la cantidad.
        v_cantidad := NULLIF(
            v_item->>'cantidad',
            ''
        )::INTEGER;

        IF v_cantidad IS NULL OR v_cantidad <= 0 THEN
            RAISE EXCEPTION
                'La cantidad debe ser mayor que cero.';
        END IF;

        -- Verificar que el producto esté activo y disponible.
        SELECT precio
        INTO v_precio
        FROM public.producto
        WHERE id_producto = v_id_producto
          AND activo = TRUE
          AND disponible = TRUE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'El producto % no existe o no está disponible.',
                v_id_producto;
        END IF;

        -- Registrar el detalle del pedido.
        INSERT INTO public.detalle_pedido (
            id_pedido,
            id_producto,
            cantidad,
            precio_unitario,
            subtotal,
            observaciones
        )
        VALUES (
            v_id_pedido,
            v_id_producto,
            v_cantidad,
            v_precio,
            0,
            v_item->>'observaciones'
        )
        RETURNING id_detalle INTO v_id_detalle;

        -- Registrar las personalizaciones de ingredientes.
        IF v_item ? 'ingredientes' THEN

            IF jsonb_typeof(v_item->'ingredientes')
               IS DISTINCT FROM 'array' THEN

                RAISE EXCEPTION
                    'Las personalizaciones deben enviarse como arreglo.';

            END IF;

            FOR v_ingrediente IN
                SELECT value
                FROM jsonb_array_elements(v_item->'ingredientes')
            LOOP

                -- Cada personalización debe ser un objeto.
                IF jsonb_typeof(v_ingrediente)
                   IS DISTINCT FROM 'object' THEN

                    RAISE EXCEPTION
                        'Cada personalización debe ser un objeto válido.';

                END IF;

                -- Obtener el ingrediente.
                v_id_ingrediente := NULLIF(
                    v_ingrediente->>'id_ingrediente',
                    ''
                )::BIGINT;

                IF v_id_ingrediente IS NULL
                   OR v_id_ingrediente <= 0 THEN

                    RAISE EXCEPTION
                        'Debe proporcionar un ingrediente válido.';

                END IF;

    -- Validar la acción.
                v_accion := v_ingrediente->>'accion';

                IF v_accion IS NULL
                   OR v_accion NOT IN ('AGREGAR', 'QUITAR') THEN

                    RAISE EXCEPTION
                        'La acción debe ser AGREGAR o QUITAR.';

                END IF;

                -- Validar la cantidad de la personalización.
                v_cantidad_personalizacion := NULLIF(
                    v_ingrediente->>'cantidad',
                    ''
                )::NUMERIC;

                IF v_cantidad_personalizacion IS NULL
                   OR v_cantidad_personalizacion <= 0 THEN

                    RAISE EXCEPTION
                        'La cantidad de personalización debe ser mayor que cero.';

                END IF;

                -- Verificar que el ingrediente exista y esté activo.
                PERFORM 1
                FROM public.ingrediente
                WHERE id_ingrediente = v_id_ingrediente
                  AND activo = TRUE
                FOR SHARE;

                IF NOT FOUND THEN
                    RAISE EXCEPTION
                        'El ingrediente % no existe o está inactivo.',
                        v_id_ingrediente;
                END IF;

                -- Registrar la personalización.
                INSERT INTO public.detalle_pedido_ingrediente (
                    id_detalle,
                    id_ingrediente,
                    id_usuario,
                    accion,
                    cantidad
                )
                VALUES (
                    v_id_detalle,
                    v_id_ingrediente,
                    p_id_empleado,
                    v_accion,
                    v_cantidad_personalizacion
                );

            END LOOP;

        END IF;

    END LOOP;

    -- 11. Comprobar que las personalizaciones no produzcan
    -- cantidades negativas por detalle e ingrediente.

    IF EXISTS (
        WITH consumo AS (

            SELECT
                dp.id_detalle,
                pi.id_ingrediente,
                pi.cantidad AS cantidad
            FROM public.detalle_pedido dp
            JOIN public.producto_ingrediente pi
                ON pi.id_producto = dp.id_producto
            WHERE dp.id_pedido = v_id_pedido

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
            WHERE dp.id_pedido = v_id_pedido

        )

        SELECT 1
        FROM consumo
        GROUP BY id_detalle, id_ingrediente
        HAVING SUM(cantidad) < 0

    ) THEN

        RAISE EXCEPTION
            'Una personalización intenta quitar más ingredientes de los que contiene la receta.';

    END IF;

     -- 12. Bloquear los inventarios en orden de ID.
    -- Esto ayuda a evitar conflictos entre ventas simultáneas.

    PERFORM i.id_ingrediente
    FROM public.inventario i
    WHERE i.id_ingrediente IN (

        SELECT pi.id_ingrediente
        FROM public.detalle_pedido dp
        JOIN public.producto_ingrediente pi
            ON pi.id_producto = dp.id_producto
        WHERE dp.id_pedido = v_id_pedido

        UNION

        SELECT dpi.id_ingrediente
        FROM public.detalle_pedido dp
        JOIN public.detalle_pedido_ingrediente dpi
            ON dpi.id_detalle = dp.id_detalle
        WHERE dp.id_pedido = v_id_pedido

    )
    ORDER BY i.id_ingrediente
    FOR UPDATE;

    -- 13. Calcular y validar las existencias.

    FOR r IN

        WITH consumo AS (

            SELECT
                pi.id_ingrediente,
                pi.cantidad * dp.cantidad AS cantidad
            FROM public.detalle_pedido dp
            JOIN public.producto_ingrediente pi
                ON pi.id_producto = dp.id_producto
            WHERE dp.id_pedido = v_id_pedido

            UNION ALL

            SELECT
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
            WHERE dp.id_pedido = v_id_pedido

        )

        SELECT
            id_ingrediente,
            SUM(cantidad) AS cantidad_total
        FROM consumo
        GROUP BY id_ingrediente
        HAVING SUM(cantidad) > 0
        ORDER BY id_ingrediente

    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM public.inventario
            WHERE id_ingrediente = r.id_ingrediente
              AND cantidad_actual - cantidad_reservada
                  >= r.cantidad_total
        ) THEN

            RAISE EXCEPTION
                'No hay inventario suficiente para el ingrediente %.',
                r.id_ingrediente;

        END IF;

    END LOOP;

    -- 14. Reservar los ingredientes.

    FOR r IN

        WITH consumo AS (

            SELECT
                pi.id_ingrediente,
                pi.cantidad * dp.cantidad AS cantidad
            FROM public.detalle_pedido dp
            JOIN public.producto_ingrediente pi
                ON pi.id_producto = dp.id_producto
            WHERE dp.id_pedido = v_id_pedido

            UNION ALL

            SELECT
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
            WHERE dp.id_pedido = v_id_pedido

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
            v_id_pedido,
            r.id_ingrediente,
            r.cantidad_total,
            'ACTIVA'
        );

    END LOOP;
    
     -- 15. Cambiar el pedido a EN_PREPARACION.
    -- El empleado indicará posteriormente cuándo está LISTO.

    UPDATE public.pedido
    SET estado = 'EN_PREPARACION'
    WHERE id_pedido = v_id_pedido;

    -- 16. Consultar el total del pedido.

    SELECT total
    INTO v_total
    FROM public.pedido
    WHERE id_pedido = v_id_pedido;

    -- 17. Crear el pago pendiente.

    INSERT INTO public.pago (
        id_pedido,
        metodo_pago_solicitado,
        metodo_pago,
        monto,
        estado
    )
    VALUES (
        v_id_pedido,
        NULL,
        NULL,
        v_total,
        'PENDIENTE'
    )
    RETURNING id_pago INTO v_id_pago;

    -- 18. Confirmar el pago con el método recibido.

    UPDATE public.pago
    SET estado = 'CONFIRMADO',
        metodo_pago = p_metodo_pago
    WHERE id_pago = v_id_pago;

    -- 19. Registrar la venta.
    -- El trigger TR-06 consume las reservas de inventario.
    -- No se descuenta el inventario manualmente aquí.

    INSERT INTO public.venta (
        id_pedido,
        id_usuario,
        monto,
        estado
    )
    VALUES (
        v_id_pedido,
        p_id_empleado,
        v_total,
        'CONFIRMADA'
    );

    -- 20. Informar que el pedido fue registrado.
    -- Permanece EN_PREPARACION.

    RAISE NOTICE
        'Venta presencial registrada correctamente. Pedido: %. Cliente: %.',
        v_numero_pedido,
        v_nombre_cliente;

END;
$$;