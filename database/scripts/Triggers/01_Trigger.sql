
-- TR-01: VALIDAR PRODUCTO DISPONIBLE Y CALCULAR SUBTOTAL
-- Tabla: detalle_pedido


CREATE OR REPLACE FUNCTION public.fn_validar_producto_disponible()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_activo BOOLEAN;
    v_disponible BOOLEAN;
    v_estado VARCHAR(20);
BEGIN
    -- No permitir modificar detalles cuando el pedido
    -- ya fue aceptado o finalizado.
    IF TG_OP = 'UPDATE' OR TG_OP = 'DELETE' THEN
        SELECT estado
        INTO v_estado
        FROM public.pedido
        WHERE id_pedido = OLD.id_pedido;

        IF v_estado <> 'RECIBIDO' THEN
            RAISE EXCEPTION
                'No se pueden modificar los productos de un pedido que ya fue aceptado.';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    -- Comprobar que el pedido todavía esté recibido.
    SELECT estado
    INTO v_estado
    FROM public.pedido
    WHERE id_pedido = NEW.id_pedido;

    IF v_estado <> 'RECIBIDO' THEN
        RAISE EXCEPTION
            'No se pueden agregar productos a un pedido que ya fue aceptado.';
    END IF;

    -- Bloquear el producto mientras se valida.
    SELECT activo, disponible
    INTO v_activo, v_disponible
    FROM public.producto
    WHERE id_producto = NEW.id_producto
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El producto indicado no existe.';
    END IF;

    IF NOT v_activo OR NOT v_disponible THEN
        RAISE EXCEPTION 'El producto no está disponible.';
    END IF;

    IF NEW.cantidad IS NULL OR NEW.cantidad <= 0 THEN
        RAISE EXCEPTION 'La cantidad debe ser mayor que cero.';
    END IF;

    NEW.subtotal := NEW.cantidad * NEW.precio_unitario;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validar_producto_disponible
ON public.detalle_pedido;

CREATE TRIGGER trg_validar_producto_disponible
BEFORE INSERT OR UPDATE
ON public.detalle_pedido
FOR EACH ROW
EXECUTE FUNCTION public.fn_validar_producto_disponible();