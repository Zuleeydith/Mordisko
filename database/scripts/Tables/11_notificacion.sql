-- 11. Tabla Notificación 

CREATE TABLE public.notificacion (

    id_notificacion BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pedido BIGINT,

    id_usuario BIGINT
        NOT NULL,

    id_ingrediente BIGINT,

    mensaje TEXT
        NOT NULL,

    fecha TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    leida BOOLEAN
        NOT NULL DEFAULT FALSE,

    CONSTRAINT pk_notificacion
        PRIMARY KEY (id_notificacion),

    CONSTRAINT fk_notificacion_pedido
        FOREIGN KEY (id_pedido)
        REFERENCES public.pedido (id_pedido),

    CONSTRAINT fk_notificacion_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES public.usuario (id_usuario),

    CONSTRAINT fk_notificacion_ingrediente
        FOREIGN KEY (id_ingrediente)
        REFERENCES public.ingrediente (id_ingrediente),

    CONSTRAINT ck_notificacion_mensaje
        CHECK (LENGTH(TRIM(mensaje)) > 0)
);

