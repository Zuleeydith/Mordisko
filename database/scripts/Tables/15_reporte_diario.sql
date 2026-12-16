-- 15. Tabla reporte diario
CREATE TABLE public.reporte_diario (

    id_reporte BIGINT
        GENERATED ALWAYS AS IDENTITY,

    id_caja BIGINT
        NOT NULL,

    cantidad_pedidos INTEGER
        NOT NULL DEFAULT 0,

    total_efectivo NUMERIC(10,2)
        NOT NULL DEFAULT 0,

    total_yappy NUMERIC(10,2)
        NOT NULL DEFAULT 0,

    total_ventas NUMERIC(10,2)
        NOT NULL DEFAULT 0,

    fecha TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_reporte_diario
        PRIMARY KEY (id_reporte),

    CONSTRAINT uq_reporte_caja
        UNIQUE (id_caja),

    CONSTRAINT fk_reporte_caja
        FOREIGN KEY (id_caja)
        REFERENCES public.caja (id_caja),

    CONSTRAINT ck_reporte_pedidos
        CHECK (cantidad_pedidos >= 0),

    CONSTRAINT ck_reporte_efectivo
        CHECK (total_efectivo >= 0),

    CONSTRAINT ck_reporte_yappy
        CHECK (total_yappy >= 0),

    CONSTRAINT ck_reporte_ventas
        CHECK (total_ventas >= 0)
);