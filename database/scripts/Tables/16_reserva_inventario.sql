
-- TABLA: reserva_inventario

-- Registrar los ingredientes reservados para cada pedido.


CREATE TABLE public.reserva_inventario (

    id_reserva BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pedido BIGINT
        NOT NULL,

    id_ingrediente BIGINT
        NOT NULL,

    cantidad NUMERIC(12,3)
        NOT NULL,

    estado VARCHAR(15)
        NOT NULL DEFAULT 'ACTIVA',

    fecha_reserva TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    fecha_cambio TIMESTAMPTZ,

    CONSTRAINT pk_reserva_inventario
        PRIMARY KEY (id_reserva),

    CONSTRAINT fk_reserva_pedido
        FOREIGN KEY (id_pedido)
        REFERENCES public.pedido(id_pedido),

    CONSTRAINT fk_reserva_ingrediente
        FOREIGN KEY (id_ingrediente)
        REFERENCES public.ingrediente(id_ingrediente),

    CONSTRAINT uq_reserva_pedido_ingrediente
        UNIQUE (id_pedido, id_ingrediente),

    CONSTRAINT ck_reserva_cantidad
        CHECK (cantidad > 0),

    CONSTRAINT ck_reserva_estado
        CHECK (
            estado IN (
                'ACTIVA',
                'CONSUMIDA',
                'LIBERADA'
            )
        )
);