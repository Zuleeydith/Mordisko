-- 14. Tabla detalle pedido ingrediente 
CREATE TABLE public.detalle_pedido_ingrediente (

    id_detalle_ingrediente BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_detalle BIGINT
        NOT NULL,

    id_ingrediente BIGINT
        NOT NULL,

    id_usuario BIGINT
        NOT NULL,

    accion VARCHAR(10)
        NOT NULL,

    cantidad NUMERIC(10,3)
        NOT NULL,

    CONSTRAINT pk_detalle_pedido_ingrediente
        PRIMARY KEY (id_detalle_ingrediente),

    CONSTRAINT fk_dpi_detalle
        FOREIGN KEY (id_detalle)
        REFERENCES public.detalle_pedido (id_detalle),

    CONSTRAINT fk_dpi_ingrediente
        FOREIGN KEY (id_ingrediente)
        REFERENCES public.ingrediente (id_ingrediente),

    CONSTRAINT fk_dpi_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES public.usuario (id_usuario),

    CONSTRAINT ck_dpi_accion
        CHECK (accion IN ('AGREGAR', 'QUITAR')),

    CONSTRAINT ck_dpi_cantidad
        CHECK (cantidad > 0)
);
