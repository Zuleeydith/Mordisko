-- 7. Tabla inventario 
CREATE TABLE public.inventario (

    id_inventario BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_ingrediente BIGINT
        NOT NULL,

    cantidad_actual NUMERIC(12,3)
        NOT NULL DEFAULT 0,

    cantidad_minima NUMERIC(12,3)
        NOT NULL DEFAULT 0,

    fecha_actualizacion TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_inventario
        PRIMARY KEY (id_inventario),

    CONSTRAINT uq_inventario_ingrediente
        UNIQUE (id_ingrediente),

    CONSTRAINT fk_inventario_ingrediente
        FOREIGN KEY (id_ingrediente)
        REFERENCES public.ingrediente (id_ingrediente),

    CONSTRAINT ck_inventario_cantidad
        CHECK (cantidad_actual >= 0),

    CONSTRAINT ck_inventario_minimo
        CHECK (cantidad_minima >= 0)
);

ALTER TABLE public.inventario
ADD COLUMN cantidad_reservada NUMERIC(12,3)
NOT NULL DEFAULT 0;

ALTER TABLE public.inventario
ADD CONSTRAINT ck_inventario_reservado
CHECK (
    cantidad_reservada >= 0
    AND cantidad_reservada <= cantidad_actual
);



-- Evitar que una cantidad de reserva sea cero o negativa.
ALTER TABLE public.reserva_inventario
ADD CONSTRAINT chk_reserva_cantidad_positiva
CHECK (cantidad > 0);