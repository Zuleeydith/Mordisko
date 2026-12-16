-- 4. Tabla Caja

CREATE TABLE public.caja (

    id_caja BIGINT
        GENERATED ALWAYS AS IDENTITY,

    monto_inicial NUMERIC(10,2)
        NOT NULL,

    monto_final NUMERIC(10,2),

    fecha_apertura TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    fecha_cierre TIMESTAMPTZ,

    estado VARCHAR(10)
        NOT NULL DEFAULT 'ABIERTA',

    -- Clave primaria
    CONSTRAINT pk_caja
        PRIMARY KEY (id_caja),

    -- Validaciones
    CONSTRAINT ck_caja_monto_inicial
        CHECK (monto_inicial >= 0),

    CONSTRAINT ck_caja_monto_final
        CHECK (monto_final IS NULL OR monto_final >= 0),

    CONSTRAINT ck_caja_estado
        CHECK (estado IN ('ABIERTA', 'CERRADA')),

    CONSTRAINT ck_caja_fechas
        CHECK (
            fecha_cierre IS NULL
            OR fecha_cierre >= fecha_apertura
        )
);
 
