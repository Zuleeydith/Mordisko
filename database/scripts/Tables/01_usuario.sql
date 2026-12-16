
-- MORDISKO
-- Tabla: usuario

CREATE TABLE usuario (

    id_usuario BIGINT
        GENERATED ALWAYS AS IDENTITY,

    nombre_usuario VARCHAR(100)
        NOT NULL,

    correo VARCHAR(254)
        NOT NULL,

    contrasena_hash VARCHAR(255)
        NOT NULL,

    telefono VARCHAR(20),

    rol VARCHAR(20)
        NOT NULL,

    estado BOOLEAN
        NOT NULL DEFAULT TRUE,

    fecha_registro TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Clave primaria
    CONSTRAINT pk_usuario
        PRIMARY KEY (id_usuario),

    -- Validaciones
    CONSTRAINT ck_usuario_nombre
        CHECK (LENGTH(TRIM(nombre_usuario)) > 0),

    CONSTRAINT ck_usuario_correo
        CHECK (LENGTH(TRIM(correo)) > 0),

    CONSTRAINT ck_usuario_rol
        CHECK (
            rol IN (
                'CLIENTE',
                'ADMINISTRADOR'
            )
        )
);

-- Evitar correos duplicados sin importar
-- mayúsculas o minúsculas.

CREATE UNIQUE INDEX uq_usuario_correo
ON usuario (LOWER(correo));


--CORRECCION DE LA RESTRICCION DEL ROL
ALTER TABLE public.usuario
DROP CONSTRAINT ck_usuario_rol;

ALTER TABLE public.usuario
ADD CONSTRAINT ck_usuario_rol
CHECK (
    rol IN (
        'CLIENTE',
        'EMPLEADO',
        'ADMINISTRADOR'
    )
);

-- Por defecto, todo el que se registra, será con el rol de cliente
ALTER TABLE public.usuario
ALTER COLUMN rol SET DEFAULT 'CLIENTE';