
-- TR-05: REGISTRAR HISTORIAL DE PEDIDOS
-- Tabla: pedido

-- Registra los cambios de estado y el usuario responsable.


CREATE OR REPLACE FUNCTION fn_historial_pedido()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_usuario BIGINT;
    v_rol VARCHAR(20);
BEGIN

    -- Comprobar que el estado realmente haya cambiado.
    IF OLD.estado IS DISTINCT FROM NEW.estado THEN

        -- Obtener el usuario autenticado desde la transacción.
        v_usuario :=
            NULLIF(
                current_setting('app.usuario_id', TRUE),
                ''
            )::BIGINT;

        -- Verificar que exista un usuario responsable.
        IF v_usuario IS NULL THEN
            RAISE EXCEPTION
                'No se ha identificado al usuario responsable del pedido.';
        END IF;

        -- Consultar el rol del usuario.
        SELECT rol
        INTO v_rol
        FROM public.usuario
        WHERE id_usuario = v_usuario
          AND estado = TRUE;

        -- Solo los administradores y empleados activos
        -- pueden realizar cambios en los estados de pedidos.
        IF NOT FOUND
           OR v_rol NOT IN ('ADMINISTRADOR', 'EMPLEADO') THEN

            RAISE EXCEPTION
                'El usuario no tiene autorización para modificar pedidos.';

        END IF;

        -- Registrar la transición del pedido.
        INSERT INTO public.historial_pedido (
            id_pedido,
            id_usuario,
            estado_anterior,
            estado_actual
        )
        VALUES (
            NEW.id_pedido,
            v_usuario,
            OLD.estado,
            NEW.estado
        );

    END IF;

    RETURN NEW;

END;
$$;


-- Eliminar el trigger anterior si existe.
DROP TRIGGER IF EXISTS trg_historial_pedido
ON public.pedido;


-- Crear el trigger.
CREATE TRIGGER trg_historial_pedido
AFTER UPDATE OF estado
ON public.pedido
FOR EACH ROW
EXECUTE FUNCTION fn_historial_pedido();
