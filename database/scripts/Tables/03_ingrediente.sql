-- 3. Tabla Ingrediente
CREATE TABLE public.ingrediente (

    id_ingrediente BIGINT
        GENERATED ALWAYS AS IDENTITY,

    nombre_ingrediente VARCHAR(100)
        NOT NULL,

    unidad_medida VARCHAR(20)
        NOT NULL,

    activo BOOLEAN
        NOT NULL DEFAULT TRUE,

    disponible BOOLEAN
        NOT NULL DEFAULT TRUE,

    -- Clave primaria
    CONSTRAINT pk_ingrediente
        PRIMARY KEY (id_ingrediente),

    -- Validaciones
    CONSTRAINT ck_nombre_ingrediente
        CHECK (LENGTH(TRIM(nombre_ingrediente)) > 0),

    CONSTRAINT ck_unidad_medida
        CHECK (LENGTH(TRIM(unidad_medida)) > 0)
);

