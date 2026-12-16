-- 12. Tabla historial pedido 
CREATE TABLE public.historial_pedido (

    id_historial BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pedido BIGINT
        NOT NULL,

    id_usuario BIGINT
        NOT NULL,

    estado_anterior VARCHAR(20),

    estado_actual VARCHAR(20)
        NOT NULL,

    fecha TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_historial_pedido
        PRIMARY KEY (id_historial),

    CONSTRAINT fk_hp_pedido
        FOREIGN KEY (id_pedido)
        REFERENCES public.pedido (id_pedido),

    CONSTRAINT fk_hp_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES public.usuario (id_usuario),

    CONSTRAINT ck_hp_estado_anterior
        CHECK (
            estado_anterior IS NULL
            OR estado_anterior IN (
                'RECIBIDO',
                'EN_PREPARACION',
                'LISTO',
                'ENTREGADO',
                'CANCELADO'
            )
        ),

    CONSTRAINT ck_hp_estado_actual
        CHECK (
            estado_actual IN (
                'RECIBIDO',
                'EN_PREPARACION',
                'LISTO',
                'ENTREGADO',
                'CANCELADO'
            )
        )
);
