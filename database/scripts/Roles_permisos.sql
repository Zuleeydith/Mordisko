-- CREACIÓN DE ROLES TÉCNICOS


-- 1. Propietario de los objetos de la base de datos.
-- No podrá iniciar sesión.
-- Será propietario de tablas, vistas y otros objetos.

CREATE ROLE mordisko_owner
    NOLOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;


-- 2. Usuario técnico para ejecutar las migraciones.
-- Se utilizará durante el desarrollo y las actualizaciones.
-- No tendrá privilegios administrativos de PostgreSQL.

CREATE ROLE mordisko_migracion
    LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;


-- 3. Usuario que utilizará Laravel para conectarse.
-- Tendrá permisos limitados a las operaciones de la aplicación.

CREATE ROLE mordisko_app
    LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;


	-- Verificar los roles técnicos de Mordisko.

SELECT
    rolname AS nombre_rol,
    rolsuper AS superusuario,
    rolcreatedb AS puede_crear_bases,
    rolcreaterole AS puede_crear_roles,
    rolcanlogin AS puede_iniciar_sesion
FROM pg_roles
WHERE rolname IN (
    'mordisko_owner',
    'mordisko_migracion',
    'mordisko_app',
    'user_mdk'
)
ORDER BY rolname;



-- REVISIÓN DE PROPIETARIOS
-- 1. Propietario de la base de datos actual.

SELECT
    datname AS base_datos,
    pg_get_userbyid(datdba) AS propietario
FROM pg_database
WHERE datname = current_database();


-- 2. Propietarios de las secuencias.

SELECT
    schemaname AS esquema,
    sequencename AS secuencia,
    sequenceowner AS propietario
FROM pg_sequences
WHERE schemaname = 'public'
ORDER BY sequencename;


-- 3. Propietarios y características de funciones y procedimientos.

SELECT
    n.nspname AS esquema,
    p.proname AS nombre,
    CASE
        WHEN p.prokind = 'p' THEN 'PROCEDIMIENTO'
        WHEN p.prokind = 'f' THEN 'FUNCIÓN'
        ELSE 'OTRO'
    END AS tipo,
    pg_get_userbyid(p.proowner) AS propietario,
    p.prosecdef AS seguridad_definidor,
    pg_get_function_identity_arguments(p.oid) AS argumentos
FROM pg_proc p
JOIN pg_namespace n
    ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY tipo, nombre;


SELECT
    datname AS base_datos,
    pg_get_userbyid(datdba) AS propietario
FROM pg_database
WHERE datname = current_database();

SELECT
    schemaname AS esquema,
    sequencename AS secuencia,
    sequenceowner AS propietario
FROM pg_sequences
WHERE schemaname = 'public'
ORDER BY sequencename;

-- Permisos 
-- Consultar el nombre de la base de datos actual.
SELECT current_database() AS base_datos;

-- Consultar el usuario con el que estamos conectados.
SELECT current_user AS usuario_actual;

-- Consultar la versión de PostgreSQL.
SELECT version();


-- Mostrar los roles existentes en PostgreSQL.
-- LOGIN indica si el rol puede iniciar sesión.
-- SUPERUSER indica si tiene privilegios de superusuario.
-- CREATEDB indica si puede crear bases de datos.
-- CREATEROLE indica si puede crear o modificar otros roles.

SELECT
    rolname AS nombre_rol,
    rolsuper AS es_superusuario,
    rolinherit AS hereda_permisos,
    rolcreaterole AS puede_crear_roles,
    rolcreatedb AS puede_crear_bases_datos,
    rolcanlogin AS puede_iniciar_sesion
FROM pg_roles
ORDER BY rolname;


-- Identificar los propietarios de las tablas y vistas
-- del esquema public.

SELECT
    schemaname AS esquema,
    tablename AS objeto,
    tableowner AS propietario
FROM pg_tables
WHERE schemaname = 'public'

UNION ALL

SELECT
    schemaname,
    viewname,
    viewowner
FROM pg_views
WHERE schemaname = 'public'

ORDER BY objeto;


-- Consultar los permisos asignados al esquema public.

SELECT
    n.nspname AS esquema,
    pg_get_userbyid(n.nspowner) AS propietario,
    acl.grantee AS identificador_rol,
    CASE
        WHEN acl.grantee = 0 THEN 'PUBLIC'
        ELSE pg_get_userbyid(acl.grantee)
    END AS rol,
    acl.privilege_type AS permiso,
    acl.is_grantable AS puede_otorgar
FROM pg_namespace n
CROSS JOIN LATERAL
    aclexplode(
        COALESCE(n.nspacl, acldefault('n', n.nspowner))
    ) AS acl
WHERE n.nspname = 'public'
ORDER BY rol, permiso;

-- Permitir que mordisko_owner pueda crear objetos
-- dentro del esquema public.

GRANT CREATE ON SCHEMA public TO mordisko_owner;


-- TRANSFERENCIA DE PROPIEDAD
-- Destinatario: mordisko_owner
-- =====================================================

DO $$
DECLARE
    v_objeto RECORD;
BEGIN

    -- 1. TRANSFERIR LAS TABLAS
    FOR v_objeto IN
        SELECT tablename
        FROM pg_tables
        WHERE schemaname = 'public'
    LOOP

        EXECUTE FORMAT(
            'ALTER TABLE public.%I OWNER TO mordisko_owner',
            v_objeto.tablename
        );

        RAISE NOTICE 'Tabla transferida: %', v_objeto.tablename;

    END LOOP;



    -- 2. TRANSFERIR LAS VISTAS
 
    FOR v_objeto IN
        SELECT viewname
        FROM pg_views
        WHERE schemaname = 'public'
    LOOP

        EXECUTE FORMAT(
            'ALTER VIEW public.%I OWNER TO mordisko_owner',
            v_objeto.viewname
        );

        RAISE NOTICE 'Vista transferida: %', v_objeto.viewname;

    END LOOP;


    -- 3. TRANSFERIR LAS SECUENCIAS

    FOR v_objeto IN
        SELECT sequencename
        FROM pg_sequences
        WHERE schemaname = 'public'
    LOOP

        EXECUTE FORMAT(
            'ALTER SEQUENCE public.%I OWNER TO mordisko_owner',
            v_objeto.sequencename
        );

        RAISE NOTICE 'Secuencia transferida: %', v_objeto.sequencename;

    END LOOP;

END;
$$;

-- Verificar propietarios de tablas y vistas.
SELECT
    objeto,
    tipo,
    propietario
FROM (
    SELECT
        tablename AS objeto,
        'TABLA' AS tipo,
        tableowner AS propietario
    FROM pg_tables
    WHERE schemaname = 'public'

    UNION ALL

    SELECT
        viewname,
        'VISTA',
        viewowner
    FROM pg_views
    WHERE schemaname = 'public'
) AS objetos
ORDER BY tipo, objeto;

-- verificar las vistas 
SELECT
    sequencename AS secuencia,
    sequenceowner AS propietario
FROM pg_sequences
WHERE schemaname = 'public'
ORDER BY sequencename;


-- TRANSFERIR FUNCIONES Y PROCEDIMINETOS
DO $$
DECLARE
    objeto RECORD;
BEGIN
    FOR objeto IN
        SELECT
            p.oid,
            p.prokind
        FROM pg_proc p
        JOIN pg_namespace n
            ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
          AND p.prokind IN ('f', 'p')
    LOOP

        IF objeto.prokind = 'p' THEN

            EXECUTE format(
                'ALTER PROCEDURE %s OWNER TO mordisko_owner',
                objeto.oid::regprocedure
            );

        ELSE

            EXECUTE format(
                'ALTER FUNCTION %s OWNER TO mordisko_owner',
                objeto.oid::regprocedure
            );

        END IF;

    END LOOP;
END;
$$;

-- verificar los propietario de las funciones y procedimientos
SELECT
    p.proname AS nombre,
    CASE
        WHEN p.prokind = 'p' THEN 'PROCEDIMIENTO'
        ELSE 'FUNCIÓN'
    END AS tipo,
    r.rolname AS propietario
FROM pg_proc p
JOIN pg_namespace n
    ON n.oid = p.pronamespace
JOIN pg_roles r
    ON r.oid = p.proowner
WHERE n.nspname = 'public'
  AND p.prokind IN ('f', 'p')
ORDER BY tipo, nombre;

-- Hacer que migracion se parte de ownwer y pueda trabajar con los 
-- objetos que pertenecen a él
GRANT mordisko_owner TO mordisko_migracion;

-- comprobar la membresía
SELECT
    r.rolname AS rol,
    m.rolname AS miembro
FROM pg_auth_members am
JOIN pg_roles r ON r.oid = am.roleid
JOIN pg_roles m ON m.oid = am.member
WHERE r.rolname = 'mordisko_owner'
  AND m.rolname = 'mordisko_migracion';

-- Establecer configuracion de mordisko_app
-- Permitir que mordisko_app se conecte a la base de datos.
GRANT CONNECT ON DATABASE mordisko_db TO mordisko_app;


-- Permitir que mordisko_app acceda al esquema public.
GRANT USAGE ON SCHEMA public TO mordisko_app;


-- Permitir consultar, insertar, modificar y eliminar
-- registros de todas las tablas y vistas existentes en public.
GRANT SELECT, INSERT, UPDATE, DELETE
ON ALL TABLES IN SCHEMA public
TO mordisko_app;


-- Permitir utilizar las secuencias existentes.
-- USAGE permite obtener valores nuevos (por ejemplo, con nextval).
-- SELECT permite consultar el valor actual de una secuencia.
GRANT USAGE, SELECT
ON ALL SEQUENCES IN SCHEMA public
TO mordisko_app;


-- Permitir ejecutar todas las funciones existentes en public.
GRANT EXECUTE
ON ALL FUNCTIONS IN SCHEMA public
TO mordisko_app;


-- Permitir ejecutar todos los procedimientos existentes en public.
GRANT EXECUTE
ON ALL PROCEDURES IN SCHEMA public
TO mordisko_app;


-- CONFIGURACION DE PERMISOS PREDETERMINADOS
-- Permite que PostgresSQL otrogue los permisos automáticamente a los 
-- objetos creados por mordiko_owner 
ALTER DEFAULT PRIVILEGES
FOR ROLE mordisko_owner
IN SCHEMA public
GRANT SELECT, INSERT, UPDATE, DELETE
ON TABLES TO mordisko_app;

ALTER DEFAULT PRIVILEGES
FOR ROLE mordisko_owner
IN SCHEMA public
GRANT USAGE, SELECT
ON SEQUENCES TO mordisko_app;

ALTER DEFAULT PRIVILEGES
FOR ROLE mordisko_owner
IN SCHEMA public
GRANT EXECUTE
ON FUNCTIONS TO mordisko_app;

-- Conceder permiso de ejecución al usuario de la aplicación.
GRANT EXECUTE ON PROCEDURE
public.sp_registrar_venta_presencial(
    BIGINT,
    BIGINT,
    VARCHAR,
    VARCHAR,
    JSONB
)
TO mordisko_app;

-- Permitir que la aplicación ejecute el procedimiento.
GRANT EXECUTE ON PROCEDURE
public.sp_entregar_pedido_presencial(BIGINT, BIGINT)
TO mordisko_app;