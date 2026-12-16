-- 10. Tabla venta 

CREATE TABLE public.venta (

    id_venta BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pedido BIGINT
        NOT NULL,

    id_usuario BIGINT
        NOT NULL,

    monto NUMERIC(10,2)
        NOT NULL,

    fecha_venta TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    estado VARCHAR(15)
        NOT NULL DEFAULT 'CONFIRMADA',

    CONSTRAINT pk_venta
        PRIMARY KEY (id_venta),

    CONSTRAINT uq_venta_pedido
        UNIQUE (id_pedido),

    CONSTRAINT fk_venta_pedido
        FOREIGN KEY (id_pedido)
        REFERENCES public.pedido (id_pedido),

    CONSTRAINT fk_venta_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES public.usuario (id_usuario),

    CONSTRAINT ck_venta_monto
        CHECK (monto > 0),

    CONSTRAINT ck_venta_estado
        CHECK (estado IN ('CONFIRMADA', 'ANULADA'))
);
