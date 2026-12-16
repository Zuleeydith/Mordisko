-- 13. Tabla historial pago
CREATE TABLE public.historial_pago (

    id_historial_pago BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_pago BIGINT
        NOT NULL,

    id_usuario BIGINT
        NOT NULL,

    estado_anterior VARCHAR(20),

    estado_actual VARCHAR(20)
        NOT NULL,

    fecha TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_historial_pago
        PRIMARY KEY (id_historial_pago),

    CONSTRAINT fk_hpag_pago
        FOREIGN KEY (id_pago)
        REFERENCES public.pago (id_pago),

    CONSTRAINT fk_hpag_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES public.usuario (id_usuario),

    CONSTRAINT ck_hpag_estado_anterior
        CHECK (
            estado_anterior IS NULL
            OR estado_anterior IN (
                'PENDIENTE',
                'CONFIRMADO',
                'RECHAZADO',
                'REEMBOLSADO'
            )
        ),

    CONSTRAINT ck_hpag_estado_actual
        CHECK (
            estado_actual IN (
                'PENDIENTE',
                'CONFIRMADO',
                'RECHAZADO',
                'REEMBOLSADO'
            )
        )
);
