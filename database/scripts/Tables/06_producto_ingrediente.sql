-- 6. Tabla  producto ingredientes 
CREATE TABLE public.producto_ingrediente (

    id_producto BIGINT NOT NULL,

    id_ingrediente BIGINT NOT NULL,

    cantidad NUMERIC(10,3)
        NOT NULL,

    CONSTRAINT pk_producto_ingrediente
        PRIMARY KEY (id_producto, id_ingrediente),

    CONSTRAINT fk_pi_producto
        FOREIGN KEY (id_producto)
        REFERENCES public.producto (id_producto),

    CONSTRAINT fk_pi_ingrediente
        FOREIGN KEY (id_ingrediente)
        REFERENCES public.ingrediente (id_ingrediente),

    CONSTRAINT ck_pi_cantidad
        CHECK (cantidad > 0)
);
