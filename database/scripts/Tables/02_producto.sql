-- 2. Tabla Producto 

CREATE TABLE public.producto (

    id_producto BIGINT
        GENERATED ALWAYS AS IDENTITY,

    nombre_producto VARCHAR(100)
        NOT NULL,

    descripcion TEXT,

    precio NUMERIC(10,2)
        NOT NULL,

    disponible BOOLEAN
        NOT NULL DEFAULT TRUE,

    activo BOOLEAN
        NOT NULL DEFAULT TRUE,

    imagen TEXT,

    -- Clave primaria
    CONSTRAINT pk_producto
        PRIMARY KEY (id_producto),

    -- Restricciones
    CONSTRAINT ck_producto_precio
        CHECK (precio > 0),

    CONSTRAINT ck_producto_nombre
        CHECK (LENGTH(TRIM(nombre_producto)) > 0)

);
