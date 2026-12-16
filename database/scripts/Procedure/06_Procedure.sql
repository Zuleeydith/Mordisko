
-- SP06 - Abrir caja 
-- Permitir que un administrador abra una caja nueva y registre el monto inicial 
-- No permite abrir otra caja mientras exista una abierta 
CREATE OR REPLACE PROCEDURE public.sp_abrir_caja(
    IN p_id_usuario BIGINT,
    IN p_monto_inicial NUMERIC(10,2),
    INOUT p_id_caja BIGINT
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
            'Solo un empleado o administrador activo puede abrir la caja.';
    END IF;

    -- Validar que el monto inicial no sea negativo.
    IF p_monto_inicial IS NULL OR p_monto_inicial < 0 THEN
        RAISE EXCEPTION 'El monto inicial debe ser mayor o igual a cero.';
    END IF;

    -- Evitar que dos operaciones simultáneas abran cajas diferentes.
    PERFORM pg_advisory_xact_lock(7242026);

    -- Comprobar que no exista otra caja abierta.
    PERFORM 1
    FROM public.caja
    WHERE estado = 'ABIERTA';

    IF FOUND THEN
        RAISE EXCEPTION 'Ya existe una caja abierta.';
    END IF;

    -- Crear la nueva caja.
    INSERT INTO public.caja (
        monto_inicial,
        estado
    )
    VALUES (
        p_monto_inicial,
        'ABIERTA'
    )
    RETURNING id_caja INTO p_id_caja;
END;
$$;