
-- TR-03: REGISTRAR LA FECHA REAL DEL PAGO
-- Tabla: pago

-- Cuando el administrador confirma que recibió el dinero,
-- se registra la fecha y hora en fecha_pago.


CREATE OR REPLACE FUNCTION public.fn_registrar_fecha_pago()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.estado = 'CONFIRMADO'
       AND OLD.estado IS DISTINCT FROM NEW.estado THEN

        IF NEW.metodo_pago IS NULL THEN
            RAISE EXCEPTION
                'Debe indicar el método de pago realmente recibido.';
        END IF;

        NEW.fecha_pago := CURRENT_TIMESTAMP;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_registrar_fecha_pago
ON public.pago;

CREATE TRIGGER trg_registrar_fecha_pago
BEFORE UPDATE OF estado, metodo_pago
ON public.pago
FOR EACH ROW
EXECUTE FUNCTION public.fn_registrar_fecha_pago();