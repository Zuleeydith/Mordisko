
-- SP07 - CIERRE DE CAJA 
-- Permitir cerrar la caja y finalizar la jornada
-- Verificar que no existan pedidos pendientes 
-- Registra el monto final y la fecha de cierre 
CREATE OR REPLACE PROCEDURE public.sp_cerrar_caja(
    IN p_id_caja BIGINT,
    IN p_id_usuario BIGINT,
    IN p_monto_final NUMERIC(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Validar que el usuario sea un empleado o administrador activo.
    IF NOT EXISTS (
        SELECT 1
        FROM public.usuario
        WHERE id_usuario = p_id_usuario
        AND rol IN ('EMPLEADO', 'ADMINISTRADOR')
        AND estado = TRUE
    ) THEN
        RAISE EXCEPTION
            'Solo un empleado o administrador activo puede cerrar la caja.';
    END IF;

    IF p_monto_final IS NULL OR p_monto_final < 0 THEN
        RAISE EXCEPTION
            'El monto final debe ser mayor o igual a cero.';
    END IF;

    PERFORM 1
    FROM public.caja
    WHERE id_caja = p_id_caja
      AND estado = 'ABIERTA'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La caja no existe o ya está cerrada.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.pedido
        WHERE id_caja = p_id_caja
          AND estado IN ('RECIBIDO', 'EN_PREPARACION', 'LISTO')
    ) THEN
        RAISE EXCEPTION
            'No se puede cerrar la caja: existen pedidos pendientes.';
    END IF;

    -- Generar el reporte antes de cerrar la caja.
    CALL public.sp_generar_reporte_diario(
        p_id_usuario,
        p_id_caja
    );

    UPDATE public.caja
    SET monto_final = p_monto_final,
        fecha_cierre = CURRENT_TIMESTAMP,
        estado = 'CERRADA'
    WHERE id_caja = p_id_caja;
END;
$$;CREATE OR REPLACE PROCEDURE public.sp_cerrar_caja(
    IN p_id_caja BIGINT,
    IN p_id_usuario BIGINT,
    IN p_monto_final NUMERIC(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM public.usuario
        WHERE id_usuario = p_id_usuario
          AND rol = 'ADMINISTRADOR'
          AND estado = TRUE
    ) THEN
        RAISE EXCEPTION
            'Solo un administrador activo puede cerrar la caja.';
    END IF;

    IF p_monto_final IS NULL OR p_monto_final < 0 THEN
        RAISE EXCEPTION
            'El monto final debe ser mayor o igual a cero.';
    END IF;

    PERFORM 1
    FROM public.caja
    WHERE id_caja = p_id_caja
      AND estado = 'ABIERTA'
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La caja no existe o ya está cerrada.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.pedido
        WHERE id_caja = p_id_caja
          AND estado IN ('RECIBIDO', 'EN_PREPARACION', 'LISTO')
    ) THEN
        RAISE EXCEPTION
            'No se puede cerrar la caja: existen pedidos pendientes.';
    END IF;

    -- Generar el reporte antes de cerrar la caja.
    CALL public.sp_generar_reporte_diario(
        p_id_usuario,
        p_id_caja
    );

    UPDATE public.caja
    SET monto_final = p_monto_final,
        fecha_cierre = CURRENT_TIMESTAMP,
        estado = 'CERRADA'
    WHERE id_caja = p_id_caja;
END;
$$;