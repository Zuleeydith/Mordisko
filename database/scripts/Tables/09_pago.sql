-- 9. Tabla Pago
CREATE TABLE public.pago (

    id_pago BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pedido BIGINT
        NOT NULL,

    metodo_pago VARCHAR(20)
        NOT NULL,

    monto NUMERIC(10,2)
        NOT NULL,

    fecha_pago TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    estado VARCHAR(20)
        NOT NULL DEFAULT 'PENDIENTE',

    CONSTRAINT pk_pago
        PRIMARY KEY (id_pago),

    CONSTRAINT fk_pago_pedido
        FOREIGN KEY (id_pedido)
        REFERENCES public.pedido (id_pedido),

    CONSTRAINT ck_pago_metodo
        CHECK (metodo_pago IN ('EFECTIVO', 'YAPPY')),

    CONSTRAINT ck_pago_monto
        CHECK (monto > 0),

    CONSTRAINT ck_pago_estado
        CHECK (
            estado IN (
                'PENDIENTE',
                'CONFIRMADO',
                'RECHAZADO',
                'REEMBOLSADO'
            )
        )
);


-- La fecha debe permanecer vacía mientras el pago esté pendiente.
ALTER TABLE public.pago
ALTER COLUMN fecha_pago DROP NOT NULL;

-- Evitar que se asigne una fecha al crear un pago pendiente.
ALTER TABLE public.pago
ALTER COLUMN fecha_pago DROP DEFAULT;

-- Un pedido solamente puede tener un registro de pago.
CREATE UNIQUE INDEX uq_pago_pedido
ON public.pago (id_pedido);

-- Un pago confirmado
CREATE UNIQUE INDEX uq_pago_unico_confirmado
ON public.pago (id_pedido)
WHERE estado = 'CONFIRMADO';

-- Modificaciones 
BEGIN;

-- Método que el cliente indica al realizar el pedido.
ALTER TABLE public.pago
ADD COLUMN metodo_pago_solicitado VARCHAR(10);

-- El método real se registra cuando el administrador confirma el pago.
ALTER TABLE public.pago
ALTER COLUMN metodo_pago DROP NOT NULL;

-- La fecha se establece cuando el pago se confirma.
ALTER TABLE public.pago
ALTER COLUMN fecha_pago DROP NOT NULL;

ALTER TABLE public.pago
ALTER COLUMN fecha_pago DROP DEFAULT;

-- Conservamos el método de los pagos históricos como método solicitado.
UPDATE public.pago
SET metodo_pago_solicitado = metodo_pago
WHERE metodo_pago IS NOT NULL
  AND metodo_pago_solicitado IS NULL;

-- Validamos los dos campos de método.
ALTER TABLE public.pago
ADD CONSTRAINT ck_pago_metodos
CHECK (
    (metodo_pago IS NULL OR metodo_pago IN ('EFECTIVO', 'YAPPY'))
    AND
    (metodo_pago_solicitado IS NULL
     OR metodo_pago_solicitado IN ('EFECTIVO', 'YAPPY'))
);

-- Un pago confirmado debe tener método real y fecha.
ALTER TABLE public.pago
ADD CONSTRAINT ck_pago_confirmado_datos
CHECK (
    estado <> 'CONFIRMADO'
    OR (metodo_pago IS NOT NULL AND fecha_pago IS NOT NULL)
);

COMMIT;
