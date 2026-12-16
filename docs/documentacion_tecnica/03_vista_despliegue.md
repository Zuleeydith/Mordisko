# 3. Vista de despliegue

## 3.1 Configuración comprobada

`compose.yaml` declara tres servicios: PostgreSQL 17 (`db`), pgAdmin (`pgadmin`) y backend Laravel/PHP (`backend`). El frontend no aparece en Compose y se ejecuta con Vite desde `frontend/`. El backend publica el puerto 8000 y ejecuta `php artisan serve`; PostgreSQL publica 5432 y pgAdmin 5050. Hay volúmenes nombrados persistentes para PostgreSQL y pgAdmin. El backend monta `./backend` dentro del contenedor. PostgreSQL tiene healthcheck y el backend/pgAdmin esperan a que `db` esté saludable.

```mermaid
flowchart TB
  subgraph PC[Equipo de desarrollo]
    Browser[Navegador]
    Vite[Node y Vite, puerto declarado por Vite]
    Browser --> Vite
  end
  subgraph Compose[Red de Docker Compose]
    Laravel[backend: PHP 8.3 CLI y Laravel\ncontenedor mordisko_backend\npuerto publicado 8000]
    DB[(db: postgres:17\ncontenedor mordisko_postgres\npuerto publicado 5432)]
    Admin[pgadmin: dpage/pgadmin4:latest\ncontenedor mordisko_pgadmin\npuerto publicado 5050]
    Laravel -->|DB_HOST=db:5432| DB
    Admin --> DB
  end
  Vite -->|proxy HTTP /api a localhost:8000| Laravel
  Browser -->|opcional administración :5050| Admin
  VolDB[(Volumen postgres_data)] --> DB
  VolPg[(Volumen pgadmin_data)] --> Admin
  SQL[Bind mount ./database/init:ro] -. inicialización oficial si contiene scripts .-> DB
  Code[Bind mount ./backend] --> Laravel
```

El puerto de Vite no está fijado en Compose y lo elige/expone el servidor de desarrollo; confirmar en la salida de `npm run dev`. La API debe configurarse para usar el host `db` desde el contenedor. Un cliente en Windows normalmente accede al host publicado `localhost`.

**Limitación relevante:** el Compose monta `./database/init` en la ruta convencional de inicialización del contenedor PostgreSQL, pero el inventario del repositorio muestra scripts SQL en `database/scripts/`. No hay evidencia de que `database/init` contenga un bootstrap completo. En una instalación limpia no asumir que `docker compose up` crea el esquema Mordisko. Los scripts SQL deben aplicarse manualmente y en el orden documentado por el equipo; no ejecutar el procedimiento genérico de migración de Laravel sin confirmar configuración, porque no representa estos scripts de negocio.

pgAdmin no es necesario para que el cliente use la aplicación. Docker empaqueta PHP/extensiones y ofrece PostgreSQL persistente. No se encontró contenedor frontend ni configuración de proxy inverso/TLS/producción.

## 3.2 Guía de ejecución para Windows (desarrollo)

Los comandos siguientes reflejan `compose.yaml`, `docker/php/Dockerfile`, `frontend/package.json` y Vite. Se presentan como guía; no se ejecutaron aquí ni se debe apuntar a datos comerciales reales.

### Requisitos

- Docker Desktop con Docker Compose v2.
- Node.js/npm compatibles con la versión de Vite declarada por el lockfile.
- Git si se parte de un clon nuevo.
- Un cliente PostgreSQL (pgAdmin opcional) para aplicar los scripts SQL.

No se especifica versión exacta de Node ni de Docker CLI en los manifiestos. Verificar versiones instaladas con `node --version`, `npm --version`, `docker --version`, `docker compose version`.

### Preparar configuración sin exponer secretos

1. Clonar repositorio y abrir su raíz en PowerShell.
2. Crear configuración local a partir de `.env.example` según nombres requeridos por Compose. No compartir los valores. El Compose necesita `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `PGADMIN_DEFAULT_EMAIL` y `PGADMIN_DEFAULT_PASSWORD`.
3. Configurar el entorno Laravel para PostgreSQL con conexión `pgsql`, host `db`, puerto `5432` y los mismos nombre/usuario/clave definidos para el servicio `db`. `backend/.env.example` contiene valores Laravel de ejemplo; revisar antes de copiar porque Laravel puede tener SQLite por defecto. El frontend usa el proxy Vite de `frontend/vite.config.ts`, cuyo destino predeterminado es `http://localhost:8000`.

Evitar copiar valores secretos en documentación, capturas o comandos visibles en el historial.

### Levantar servicios

```powershell
docker compose up -d --build db backend pgadmin
docker compose ps
docker compose logs --tail 100 db backend
```

El backend espera el healthcheck de PostgreSQL. Para ver logs en vivo: `docker compose logs -f backend` (Ctrl+C detiene la visualización, no los contenedores).

### Preparar Laravel

El Dockerfile contiene Composer 2 y PHP 8.3 con extensiones PostgreSQL. Instalar dependencias PHP dentro del contenedor si `backend/vendor` aún no existe:

```powershell
docker compose exec backend composer install
```

No usar a ciegas el script `composer setup` del manifiesto: incluye migración forzada de Laravel y no demuestra que aplique el esquema de `database/scripts`.

### Preparar PostgreSQL

Primero confirmar que se trata de una base aislada de desarrollo. Aplicar los scripts de `database/scripts/Tables/`, `Functions/`, `Procedure/`, `Views/` y `Triggers/` con el cliente PostgreSQL, respetando dependencias y orden establecidos por el proyecto/docente. No se detectó un script orquestador completo ni se verificó el orden de ejecución desde cero; por eso no se proporciona una secuencia ficticia de importación. No borrar el volumen ni utilizar comandos de reinicialización para preparar este entorno.

El endpoint/cliente sólo funcionará si el esquema y los objetos SQL requeridos están aplicados y las credenciales de Laravel coinciden con Compose.

### Iniciar Vite y abrir

```powershell
Set-Location frontend
npm ci
npm run dev
```

Abrir la URL que Vite imprime en consola, normalmente `http://localhost:5173`. La configuración `frontend/vite.config.ts` proxyfica `/api` a `http://localhost:8000` por defecto. Compose publica pgAdmin en `http://localhost:5050` y API/backend en `http://localhost:8000`; son direcciones de desarrollo.

Para compilar frontend: `npm run build`. Para detener servicios sin borrar sus datos: `docker compose stop`; para iniciarlos luego: `docker compose start`. `docker compose down` elimina contenedores/red, pero deja los volúmenes nombrados salvo que se pida expresamente borrarlos; no usar `down -v` en una base con datos que se deban conservar.

### Comprobación no comercial

- `docker compose ps` debe mostrar `db` healthy y backend en ejecución.
- `docker compose logs db` permite revisar el arranque.
- `http://localhost:8000/up` es el health endpoint Laravel declarado en `backend/bootstrap/app.php`.
- Vite debe imprimir URL y compilar con `npm run build`.
- Una consulta del menú puede probar conectividad de lectura sólo si el esquema ya está correctamente provisionado; no registrar pedido ni ejecutar operaciones de caja/inventario para una prueba inicial.

## 3.3 Componentes por equipo

| Lugar | Componente | Papel |
|---|---|---|
| Host Windows de desarrollo | Vite/Node y navegador | Servir interfaz y mostrar aplicación |
| Docker Compose | PHP/Laravel | Procesar API, permisos y lógica de aplicación |
| Docker Compose | PostgreSQL | Persistencia y lógica SQL |
| Docker Compose opcional | pgAdmin | Administración técnica |
| Producción | NO VERIFICADO | No se atribuye un servidor/proxy/cloud al sistema actual |

Para responder a la profesora, describir Compose como entorno declarado de desarrollo, no como arquitectura productiva demostrada.
