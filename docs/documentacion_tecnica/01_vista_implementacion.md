# 1. Vista de implementación

## Diagnóstico del repositorio

Este documento describe el código y configuración encontrados en `backend/`, `frontend/`, `database/`, `docker/` y `compose.yaml`. Las rutas son relativas a la raíz del repositorio. La evidencia documental no demuestra por sí sola que cada flujo esté desplegado o aceptado por el cliente.

| Elemento | Estado | Evidencia y lectura |
|---|---|---|
| Aplicación web de pedidos para Food Truck | VERIFICADO | `README.md` la describe como sistema web para gestionar un Food Truck. |
| Cliente Vue separado de API Laravel | VERIFICADO | `frontend/src/`, `backend/routes/api.php`, `frontend/vite.config.ts`. |
| API con respuestas JSON y autenticación Bearer/Sanctum | VERIFICADO | Servicios HTTP de `frontend/src/services/`, middleware y rutas de `backend/routes/api.php`. |
| PostgreSQL como persistencia de negocio | VERIFICADO en configuración y SQL | `compose.yaml`, `backend/config/database.php`, `database/scripts/`. No se hizo inspección directa de instancia viva. |
| Backend y PostgreSQL en Compose; Vite fuera de Compose | VERIFICADO por configuración | `compose.yaml` define `db`, `pgadmin`, `backend`, no frontend; `frontend/package.json` define Vite. |
| Despliegue de producción | NO VERIFICADO | No se encontró configuración inequívoca de producción, proxy TLS o manifiestos de despliegue. |
| Carga automática del esquema SQL del proyecto | NO VERIFICADO | Compose monta `database/init`, pero los scripts están en `database/scripts`; no se identificó inicializador que los copie/aplique. |

## 1.1 Arquitectura de desarrollo

Mordisko usa una arquitectura cliente-servidor con frontend y backend separados. El navegador ejecuta Vue 3 y TypeScript. En desarrollo, Vite sirve el frontend y reenvía `/api` a Laravel, según `frontend/vite.config.ts`. Laravel expone rutas HTTP en `backend/routes/api.php`; controladores coordinan validación y acceso a PostgreSQL mediante Eloquent, `DB` y, para algunos procesos, funciones o procedimientos SQL. PostgreSQL guarda datos y aplica parte de las reglas mediante constraints, procedimientos y triggers.

El backend sigue una organización MVC reconocible: rutas → controladores → modelos/vistas de persistencia. También hay servicios de aplicación para tareas concretas, pero no se debe afirmar que toda operación pasa por una capa de servicios uniforme. No es una SPA basada en Vue Router: `frontend/src/App.vue` administra rutas del navegador mediante History API y `popstate`.

```mermaid
flowchart LR
  U[Usuario] --> B[Navegador]
  B --> V[Vue 3 y TypeScript]
  V --> H[Servicios HTTP fetch y JSON]
  H -->|Proxy /api en desarrollo| L[API Laravel]
  L --> R[Rutas API y middleware]
  R --> C[Controladores]
  C --> M[Modelos Eloquent y consultas DB]
  C --> S[Servicios de aplicación existentes]
  M --> P[(PostgreSQL)]
  S --> P
  P --> Q[Funciones, procedimientos, triggers y vistas SQL]
  subgraph Docker_Compose
    L
    P
    G[pgAdmin opcional]
  end
```

El navegador recibe respuestas HTTP, principalmente JSON. Las llamadas de desarrollo a `/api` se redirigen a `http://localhost:8000` por la configuración Vite; la API se conecta al servicio `db` desde la red Compose. pgAdmin es una herramienta de administración, no requisito funcional del navegador.

## 1.2 Herramientas y tecnologías

Las versiones con rangos son declaraciones del manifiesto; no implican que toda máquina tenga esa versión. Los nombres de imágenes son configuración, no prueba de ejecución actual.

| Tecnología | Versión detectada | Función | Evidencia |
|---|---|---|---|
| Vue | `^3.5.44` declarada | Vistas/componentes frontend | `frontend/package.json` |
| TypeScript | `~6.0.3` declarada | Tipado y compilación | `frontend/package.json`, `tsconfig*.json` |
| Vite | `^8.3.6` declarada | Servidor y build frontend | `frontend/package.json`, `frontend/vite.config.ts` |
| Laravel | `^13.17` declarada | API/backend | `backend/composer.json` |
| PHP | `^8.3` declarada; contenedor `php:8.3-cli` | Runtime Laravel | `backend/composer.json`, `docker/php/Dockerfile` |
| PostgreSQL | imagen `postgres:17` | Base relacional | `compose.yaml` |
| Docker Compose | CLI no fijada | Orquestación local | `compose.yaml` |
| pgAdmin | `dpage/pgadmin4:latest` (no fijada) | Administración opcional | `compose.yaml` |
| Sanctum | `^4.0` declarada | Tokens API | `backend/composer.json`, rutas/middleware |
| Node/npm | versión no fijada | Ejecutar Vite e instalar paquetes | `frontend/package.json`, lockfile |
| Composer | versión no fijada en proyecto | Dependencias PHP | `backend/composer.json`, Dockerfile copia Composer 2 |
| Visual Studio Code | NO VERIFICADO por archivos | Editor posible | No hay versión declarada |
| Git | repositorio contiene `.git` | Control de versiones | `.git/`; versión no fijada |
| GitHub | NO VERIFICADO | Hospedaje remoto posible | README lo menciona, no demuestra remoto/despliegue |

## 1.3 Entorno y comunicación

El workspace inspeccionado está en una ruta Windows y las instrucciones usan PowerShell; esto acredita el entorno de esta inspección, no que todo el equipo desarrollara solo en Windows. El contenedor PHP parte de Linux `php:8.3-cli`.

Los lenguajes detectados son PHP, TypeScript/JavaScript y SQL. HTTP transporta solicitudes y respuestas entre frontend y API; los servicios usan `fetch`, encabezados JSON y `Authorization: Bearer ...` cuando corresponde. JSON es el formato de intercambio observado. Laravel envía consultas SQL a PostgreSQL; dentro de Compose el host es el servicio `db`, mientras una herramienta en el host utiliza el puerto publicado. HTTPS/TLS en producción NO VERIFICADO.

El comando `php artisan serve` es el servidor de desarrollo configurado en `docker/php/Dockerfile`; no debe presentarse como servidor productivo endurecido.

## 1.4 Patrones y estilos respaldados

| Patrón/estilo | Estado y evidencia | Aplicación y límite |
|---|---|---|
| Cliente-servidor | VERIFICADO: Vue/fetch y API Laravel en `frontend/src/services/` y `backend/routes/api.php` | El cliente solicita operaciones y servidor autentica/valida. Estilo arquitectónico. |
| MVC en backend | VERIFICADO como organización reconocible: `routes/api.php`, `app/Http/Controllers/`, `app/Models/` | Laravel separa entrada, coordinación y persistencia. Algunas acciones acceden a DB/procedimientos desde controladores; no es una separación estricta universal. |
| Service Layer | PARCIAL | Existen clases en `backend/app/Services/` y servicios HTTP en `frontend/src/services/`. Los del cliente son adaptadores de API; no prueban una Service Layer backend uniforme. |
| Repository, Factory, Strategy, Observer GoF | NO VERIFICADO | No se encontró evidencia suficiente. Triggers SQL no son patrones GoF. |

```mermaid
flowchart TB
  subgraph Cliente
    V[Views y componentes Vue]
    FS[Servicios HTTP frontend]
    V --> FS
  end
  FS -->|HTTP JSON| RT[Rutas API]
  subgraph Laravel
    MW[Middleware de autenticación y rol]
    CT[Controladores]
    SV[Servicios backend existentes]
    MD[Modelos Eloquent]
    RT --> MW --> CT
    CT --> SV
    CT --> MD
    SV --> MD
  end
  MD --> DB[(PostgreSQL)]
  CT -. consultas y procedimientos en algunos flujos .-> DB
```

## 1.5 Pantallas localizadas

La existencia de un componente no equivale a una prueba de ejecución. Los roles se deducen de `frontend/src/App.vue` y deben contrastarse con middleware en `backend/routes/api.php`.

| Rol | Pantallas Vue encontradas | Captura sugerida |
|---|---|---|
| Compartidas/autenticación | `LoginView.vue`, `RegisterView.vue` | Formularios sin datos personales |
| Cliente | `MenuView.vue`, `ProductDetailView.vue`, `CartView.vue`, `ConfirmOrderView.vue`, `MyOrdersView.vue`, `OrderHistoryView.vue`, `OrderTrackingView.vue`, `OrderDetailView.vue`, `NotificationsView.vue`, `ProfileView.vue` | Menú; personalización; carrito/confirmación; seguimiento; historial; detalle; notificaciones |
| Empleado | `StaffOrdersView.vue`, `PresentialOrderView.vue`, `CashManagementView.vue`, `OrderDetailView.vue`, `NotificationsView.vue`, `ProfileView.vue` | Gestión por estado; detalle; venta presencial; caja; notificación |
| Administrador | `AdminDashboardView.vue`, `AdminProductsView.vue`, `AdminInventoryView.vue`, `AdminUsersView.vue`, `ReportsView.vue`, además de pedidos, presencial, caja, detalle, notificaciones y perfil según `App.vue` | Panel; producto; inventario; usuarios; caja; reportes; pedidos |

Archivos en `frontend/src/views/`. Capturar manualmente con ambiente de prueba y rol correspondiente; no hay capturas de ejecución verificadas en esta inspección.

## 1.6 Evidencias de código

| Evidencia | Archivos | Qué demuestra |
|---|---|---|
| Rutas y roles | `backend/routes/api.php`, `backend/app/Http/Middleware/VerificarRol.php` | Endpoints y protección |
| Autenticación | `backend/app/Http/Controllers/AuthController.php`, `backend/app/Models/Usuario.php` | Registro, login y token |
| Pedido web | `frontend/src/services/orders.ts`, `backend/app/Http/Controllers/PedidoController.php` | Solicitud y orquestación |
| Personalización | `backend/app/Services/OrderCustomizationValidator.php`, `frontend/src/views/ProductDetailView.vue` | Restricciones de ingredientes |
| Pedido presencial | `frontend/src/services/presential-orders.ts`, `PedidoController.php`, `database/scripts/Procedure/10_Procedure.sql` | Flujo separado |
| Gestión staff | `frontend/src/views/StaffOrdersView.vue`, `frontend/src/services/staff-orders.ts` | Consulta y acciones |
| Inventario | `frontend/src/views/AdminInventoryView.vue`, controlador de inventario, `database/scripts/Procedure/09_Procedure.sql` | Consulta/ajustes |
| SQL | `database/scripts/Tables/`, `Views/`, `Functions/`, `Procedure/`, `Triggers/` | Persistencia y reglas |
| Docker | `compose.yaml`, `docker/php/Dockerfile` | Contenedores, puertos y volúmenes |

No incluir tokens, `.env`, correos/teléfonos reales, pedidos o credenciales en capturas.
