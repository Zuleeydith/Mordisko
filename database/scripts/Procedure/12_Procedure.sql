
-- SP12 - DESACTIVAR UN USUARIO 
-- Permitir que e administrado desactive una cuenta sin eliminarla de la base de datos 
--Así se conserva su información y el historial de pedidos y ventas.
CREATE OR REPLACE PROCEDURE public.sp_desactivar_usuario(
    IN p_id_admin BIGINT,
    IN p_id_usuario BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_rol VARCHAR(20);
BEGIN

    -- Evitar que dos administradores desactiven usuarios simultáneamente.
    PERFORM pg_advisory_xact_lock(7242027);

    -- 1. Validar que quien realiza la operación sea administrador activo.
    PERFORM 1
    FROM public.usuario
    WHERE id_usuario = p_id_admin
      AND rol = 'ADMINISTRADOR'
      AND estado = TRUE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Solo un administrador activo puede desactivar usuarios.';
    END IF;

    -- 2. Consultar y bloquear la cuenta que se desea desactivar.
    SELECT rol
    INTO v_rol
    FROM public.usuario
    WHERE id_usuario = p_id_usuario
      AND estado = TRUE
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El usuario no existe o ya está desactivado.';
    END IF;

    -- 3. Evitar que un administrador se desactive a sí mismo.
    IF p_id_usuario = p_id_admin THEN
        RAISE EXCEPTION 'No puedes desactivar tu propia cuenta de administrador.';
    END IF;

    -- 4. Evitar desactivar al último administrador activo.
    IF v_rol = 'ADMINISTRADOR'
       AND (
           SELECT COUNT(*)
           FROM public.usuario
           WHERE rol = 'ADMINISTRADOR'
             AND estado = TRUE
       ) <= 1 THEN
        RAISE EXCEPTION 'No se puede desactivar al último administrador activo.';
    END IF;

    -- 5. Desactivar la cuenta sin eliminar sus registros.
    UPDATE public.usuario
    SET estado = FALSE
    WHERE id_usuario = p_id_usuario;

END;
$$;