-- SP11 - ASIGNAR EL ROL DE EMPLEADO
-- Permite que un administrador convierta una cuenta
-- de cliente en empleado.
-- El usuario debe estar registrado previamente.

CREATE OR REPLACE PROCEDURE public.sp_asignar_empleado(
    IN p_id_admin BIGINT,
    IN p_id_usuario BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_rol VARCHAR(20);
BEGIN

    -- 1. Verificar que quien realiza la operación
    -- sea un administrador activo.
    -- FOR SHARE protege su cuenta durante la operación.

    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_admin
      AND rol = 'ADMINISTRADOR'
      AND estado = TRUE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Solo un administrador activo puede asignar empleados.';
    END IF;

    -- 2. Bloquear y consultar la cuenta que se desea modificar.

    SELECT rol
    INTO v_rol
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND estado = TRUE
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El usuario no existe o está inactivo.';
    END IF;

    -- 3. Evitar modificar cuentas que ya tienen otro rol.

    IF v_rol <> 'CLIENTE' THEN
        RAISE EXCEPTION
            'Solo se puede asignar el rol EMPLEADO a una cuenta CLIENTE.';
    END IF;

    -- 4. Identificar al administrador responsable.
    -- Los triggers de historial pueden utilizar este valor.

    PERFORM set_config(
        'app.usuario_id',
        p_id_admin::TEXT,
        TRUE
    );

    -- 5. Cambiar el rol del usuario.

    UPDATE public.usuario
    SET rol = 'EMPLEADO'
    WHERE id_usuario = p_id_usuario;

END;
$$;