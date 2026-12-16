

-- TR-02: ACTUALIZAR TOTAL DEL PEDIDO
-- Tabla: detalle_pedido
CREATE OR REPLACE FUNCTION fn_actualizar_total_pedido()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_ids BIGINT[];
    v_id BIGINT;
BEGIN

    -- Determinar qué pedido o pedidos necesitan
    -- recalcular su total.
    IF TG_OP = 'INSERT' THEN

        v_ids := ARRAY[NEW.id_pedido];

    ELSIF TG_OP = 'DELETE' THEN

        v_ids := ARRAY[OLD.id_pedido];

    ELSIF TG_OP = 'UPDATE' THEN

        IF OLD.id_pedido = NEW.id_pedido THEN

            v_ids := ARRAY[NEW.id_pedido];

        ELSE

            -- Ordenar los identificadores para reducir
            -- el riesgo de bloqueos cruzados.
            v_ids := ARRAY[
                LEAST(OLD.id_pedido, NEW.id_pedido),
                GREATEST(OLD.id_pedido, NEW.id_pedido)
            ];

        END IF;

    END IF;

    -- Bloquear cada pedido antes de recalcularlo.
    FOREACH v_id IN ARRAY v_ids
    LOOP

        PERFORM 1
        FROM public.pedido
        WHERE id_pedido = v_id
        FOR UPDATE;

        -- Recalcular el total sumando todos sus detalles.
        UPDATE public.pedido
        SET total = (
            SELECT COALESCE(SUM(subtotal), 0)
            FROM public.detalle_pedido
            WHERE id_pedido = v_id
        )
        WHERE id_pedido = v_id;

    END LOOP;

    -- Retornar el registro correspondiente al evento.
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;

END;
$$;


-- Eliminar el trigger anterior si existe.
DROP TRIGGER IF EXISTS trg_actualizar_total_pedido
ON public.detalle_pedido;


-- Crear el trigger.
CREATE TRIGGER trg_actualizar_total_pedido
AFTER INSERT OR UPDATE OR DELETE
ON public.detalle_pedido
FOR EACH ROW
EXECUTE FUNCTION fn_actualizar_total_pedido();
