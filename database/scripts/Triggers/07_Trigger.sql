
CREATE OR REPLACE FUNCTION public.fn_notificar_stock_bajo()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_admin RECORD;
    v_nombre VARCHAR(100);
    v_stock_disponible NUMERIC(12,3);
    v_stock_anterior NUMERIC(12,3);
BEGIN
    -- Calcular el inventario realmente disponible.
    v_stock_disponible :=
        NEW.cantidad_actual - NEW.cantidad_reservada;

    SELECT nombre_ingrediente
    INTO v_nombre
    FROM public.ingrediente
    WHERE id_ingrediente = NEW.id_ingrediente;

    IF TG_OP = 'INSERT' THEN

        -- Si se crea el inventario por debajo del mínimo.
        IF v_stock_disponible > NEW.cantidad_minima THEN
            RETURN NEW;
        END IF;

    ELSE

        -- Calcular el disponible antes de la modificación.
        v_stock_anterior :=
            OLD.cantidad_actual - OLD.cantidad_reservada;

        -- Solo notificar cuando cruza de arriba hacia abajo.
        IF NOT (
            v_stock_anterior > OLD.cantidad_minima
            AND v_stock_disponible <= NEW.cantidad_minima
        ) THEN
            RETURN NEW;
        END IF;

    END IF;

    -- Notificar exclusivamente a administradores activos.
    FOR v_admin IN
        SELECT id_usuario
        FROM public.usuario
        WHERE rol = 'ADMINISTRADOR'
          AND estado = TRUE
    LOOP
        INSERT INTO public.notificacion (
            id_usuario,
            id_ingrediente,
            mensaje
        )
        VALUES (
            v_admin.id_usuario,
            NEW.id_ingrediente,
            FORMAT(
                'ALERTA DE INVENTARIO: %s tiene %s unidades disponibles. Cantidad mínima: %s.',
                v_nombre,
                v_stock_disponible,
                NEW.cantidad_minima
            )
        );
    END LOOP;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notificar_stock_bajo
ON public.inventario;

CREATE TRIGGER trg_notificar_stock_bajo
AFTER INSERT OR UPDATE OF cantidad_actual, cantidad_reservada, cantidad_minima
ON public.inventario
FOR EACH ROW
EXECUTE FUNCTION public.fn_notificar_stock_bajo();