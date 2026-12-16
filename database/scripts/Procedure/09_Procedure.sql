
-- SP09 - AJUSTE DE INVENTARIO 
-- permitir que el administrador registre entradas de ingredientes o ajustes positivos de existencias. 
CREATE OR REPLACE PROCEDURE public.sp_ajustar_inventario(
    IN p_id_admin BIGINT,
    IN p_id_ingrediente BIGINT,
    IN p_cantidad NUMERIC(12,3)
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Validar administrador activo.
    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_admin
      AND rol = 'ADMINISTRADOR'
      AND estado = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solo un administrador activo puede ajustar el inventario.';
    END IF;

    -- Validar cantidad positiva.
    IF p_cantidad IS NULL OR p_cantidad <= 0 THEN
        RAISE EXCEPTION
            'La cantidad que se agregará debe ser mayor que cero.';
    END IF;

    -- Validar ingrediente activo.
    PERFORM 1
    FROM public.ingrediente
    WHERE id_ingrediente = p_id_ingrediente
      AND activo = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El ingrediente no existe o está inactivo.';
    END IF;

    -- Crear el registro si no existe.
    -- Si ya existe, aumentar las existencias.
    INSERT INTO public.inventario (
        id_ingrediente,
        cantidad_actual
    )
    VALUES (
        p_id_ingrediente,
        p_cantidad
    )
    ON CONFLICT (id_ingrediente)
    DO UPDATE SET
        cantidad_actual =
            public.inventario.cantidad_actual + EXCLUDED.cantidad_actual,
        fecha_actualizacion = CURRENT_TIMESTAMP;

END;
$$;CREATE OR REPLACE PROCEDURE public.sp_ajustar_inventario(
    IN p_id_admin BIGINT,
    IN p_id_ingrediente BIGINT,
    IN p_cantidad NUMERIC(12,3)
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Validar administrador activo.
    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_admin
      AND rol = 'ADMINISTRADOR'
      AND estado = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solo un administrador activo puede ajustar el inventario.';
    END IF;

    -- Validar cantidad positiva.
    IF p_cantidad IS NULL OR p_cantidad <= 0 THEN
        RAISE EXCEPTION
            'La cantidad que se agregará debe ser mayor que cero.';
    END IF;

    -- Validar ingrediente activo.
    PERFORM 1
    FROM public.ingrediente
    WHERE id_ingrediente = p_id_ingrediente
      AND activo = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El ingrediente no existe o está inactivo.';
    END IF;

    -- Crear el registro si no existe.
    -- Si ya existe, aumentar las existencias.
    INSERT INTO public.inventario (
        id_ingrediente,
        cantidad_actual
    )
    VALUES (
        p_id_ingrediente,
        p_cantidad
    )
    ON CONFLICT (id_ingrediente)
    DO UPDATE SET
        cantidad_actual =
            public.inventario.cantidad_actual + EXCLUDED.cantidad_actual,
        fecha_actualizacion = CURRENT_TIMESTAMP;

END;
$$;