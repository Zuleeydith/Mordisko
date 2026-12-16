-- TR-04: REGISTRAR HISTORIAL DE PAGOS
-- Tabla: pago

-- Registra quién realizó el cambio y qué estado tenía
-- anteriormente el pago.
CREATE OR REPLACE FUNCTION public.fn_historial_pago()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_usuario BIGINT;
    v_rol VARCHAR(20);
BEGIN
    IF OLD.estado IS DISTINCT FROM NEW.estado THEN

        v_usuario := NULLIF(
            current_setting('app.usuario_id', TRUE),
            ''
        )::BIGINT;

        IF v_usuario IS NULL THEN
            RAISE EXCEPTION
                'No se ha identificado al usuario responsable.';
        END IF;

        SELECT rol
        INTO v_rol
        FROM public.usuario
        WHERE id_usuario = v_usuario
          AND estado = TRUE;

        IF NOT FOUND
           OR v_rol NOT IN ('ADMINISTRADOR', 'EMPLEADO') THEN
            RAISE EXCEPTION
                'El responsable no tiene autorización para modificar pagos.';
        END IF;

        INSERT INTO public.historial_pago (
            id_pago,
            id_usuario,
            estado_anterior,
            estado_actual
        )
        VALUES (
            NEW.id_pago,
            v_usuario,
            OLD.estado,
            NEW.estado
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_historial_pago
ON public.pago;

CREATE TRIGGER trg_historial_pago
AFTER UPDATE OF estado
ON public.pago
FOR EACH ROW
EXECUTE FUNCTION public.fn_historial_pago();