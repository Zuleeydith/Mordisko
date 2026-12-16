-- 8. Tabla detalle pedido
CREATE TABLE public.detalle_pedido (

    id_detalle BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pedido BIGINT
        NOT NULL,

    id_producto BIGINT
        NOT NULL,

    cantidad INTEGER
        NOT NULL,

    precio_unitario NUMERIC(10,2)
        NOT NULL,

    subtotal NUMERIC(10,2)
        NOT NULL,

    observaciones TEXT,

    CONSTRAINT pk_detalle_pedido
        PRIMARY KEY (id_detalle),

    CONSTRAINT fk_dp_pedido
        FOREIGN KEY (id_pedido)
        REFERENCES public.pedido (id_pedido),

    CONSTRAINT fk_dp_producto
        FOREIGN KEY (id_producto)
        REFERENCES public.producto (id_producto),

    CONSTRAINT ck_dp_cantidad
        CHECK (cantidad > 0),

    CONSTRAINT ck_dp_precio
        CHECK (precio_unitario > 0),

    CONSTRAINT ck_dp_subtotal
        CHECK (subtotal >= 0)
);
