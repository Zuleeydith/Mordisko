-- FNO8 - Generar número de pedido 

-- Secuencia para pedidos realizados por plataforma.
CREATE SEQUENCE IF NOT EXISTS public.seq_pedido_web
START WITH 1
INCREMENT BY 1;

-- Secuencia para pedidos registrados presencialmente.
CREATE SEQUENCE IF NOT EXISTS public.seq_pedido_presencial
START WITH 1
INCREMENT BY 1;

-- FN08 - Generar número de pedido
-- Genera números diferentes según el origen del pedido.

CREATE OR REPLACE FUNCTION public.fn_generar_numero_pedido(
    p_tipo_pedido VARCHAR(15)
)
RETURNS VARCHAR(30)
LANGUAGE plpgsql
AS $$
DECLARE
    v_numero BIGINT;
    v_resultado VARCHAR(30);
BEGIN
    -- Seleccionar la secuencia según el tipo de pedido.
    IF p_tipo_pedido = 'PLATAFORMA' THEN

        v_numero := NEXTVAL('public.seq_pedido_web');

        v_resultado :=
            'WEB-' || LPAD(v_numero::TEXT, 6, '0');

    ELSIF p_tipo_pedido = 'PRESENCIAL' THEN

        v_numero := NEXTVAL('public.seq_pedido_presencial');

        v_resultado :=
            'PRE-' || LPAD(v_numero::TEXT, 6, '0');

    ELSE
        RAISE EXCEPTION
            'Tipo de pedido no válido: %.',
            p_tipo_pedido;
    END IF;

    RETURN v_resultado;
END;
$$;

-- Para evitar que una misma venta se contabilice tanto en efectivo
-- como en Yappy por tener varios intentos de pago
CREATE UNIQUE INDEX uq_pago_unico_confirmado
ON public.pago (id_pedido)
WHERE estado = 'CONFIRMADO';



