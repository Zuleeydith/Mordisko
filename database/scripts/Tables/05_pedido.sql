-- 5. Tabla pedido 

CREATE TABLE public.pedido (

    id_pedido BIGINT
        GENERATED ALWAYS AS IDENTITY,

    numero_pedido VARCHAR(30)
        NOT NULL,

    id_usuario BIGINT
        NOT NULL,

    id_caja BIGINT
        NOT NULL,

    estado VARCHAR(20)
        NOT NULL DEFAULT 'RECIBIDO',

    fecha_pedido TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    total NUMERIC(10,2)
        NOT NULL DEFAULT 0,

    CONSTRAINT pk_pedido
        PRIMARY KEY (id_pedido),

    CONSTRAINT uq_pedido_numero
        UNIQUE (numero_pedido),

    CONSTRAINT fk_pedido_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES public.usuario (id_usuario),

    CONSTRAINT fk_pedido_caja
        FOREIGN KEY (id_caja)
        REFERENCES public.caja (id_caja),

    CONSTRAINT ck_pedido_numero
        CHECK (LENGTH(TRIM(numero_pedido)) > 0),

    CONSTRAINT ck_pedido_estado
        CHECK (
            estado IN (
                'RECIBIDO',
                'EN_PREPARACION',
                'LISTO',
                'ENTREGADO',
                'CANCELADO'
            )
        ),

    CONSTRAINT ck_pedido_total
        CHECK (total >= 0)
);

-- Modificaciones 
-- Diferenciar el origen del pedido.
ALTER TABLE public.pedido
ADD COLUMN tipo_pedido VARCHAR(15)
NOT NULL DEFAULT 'PLATAFORMA';

-- Identificar quién registró el pedido.
ALTER TABLE public.pedido
ADD COLUMN id_usuario_registra BIGINT;

-- Relacionar al usuario que lo registró.
ALTER TABLE public.pedido
ADD CONSTRAINT fk_pedido_registrador
FOREIGN KEY (id_usuario_registra)
REFERENCES public.usuario(id_usuario);

-- Permitir que un pedido presencial no tenga cliente registrado.
ALTER TABLE public.pedido
ALTER COLUMN id_usuario DROP NOT NULL;

-- Completar el registrador de los pedidos existentes.
UPDATE public.pedido
SET id_usuario_registra = id_usuario
WHERE id_usuario_registra IS NULL;

-- A partir de ahora, todo pedido debe tener un registrador.
ALTER TABLE public.pedido
ALTER COLUMN id_usuario_registra SET NOT NULL;

-- Crear la nueva columna para el cliente presencial 
ALTER TABLE public.pedido
ADD COLUMN nombre_cliente_presencial VARCHAR(100);

-- Validar el tipo de pedido y la relación con el cliente.
ALTER TABLE public.pedido
ADD CONSTRAINT ck_pedido_tipo
CHECK (
    (
        tipo_pedido = 'PLATAFORMA'
        AND id_usuario IS NOT NULL
    )
    OR
    (
        tipo_pedido = 'PRESENCIAL'
    )
);