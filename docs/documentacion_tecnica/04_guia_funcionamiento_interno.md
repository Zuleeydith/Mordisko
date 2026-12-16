# 4. Guía para entender el funcionamiento interno

## 4.1 Mapa del repositorio

| Ruta | Responsabilidad comprobable |
|---|---|
| `frontend/src/views/` | Pantallas Vue por flujo/rol |
| `frontend/src/components/` | Componentes visuales reutilizables |
| `frontend/src/services/` | Solicitudes HTTP y servicios de estado/flujo del cliente |
| `frontend/src/App.vue` | Selección de pantalla/ruta del cliente mediante History API |
| `frontend/vite.config.ts` | Plugin Vue y proxy `/api` hacia Laravel en desarrollo |
| `backend/routes/api.php` | Declaración de rutas, middleware y restricciones de rol |
| `backend/app/Http/Controllers/` | Validación/coordinación de endpoints |
| `backend/app/Models/` | Modelos Eloquent y mapeo de tablas |
| `backend/app/Services/` | Reglas auxiliares/servicios presentes |
| `backend/config/` y `bootstrap/` | Configuración y arranque Laravel |
| `database/scripts/Tables/` | Definiciones de tablas y restricciones |
| `database/scripts/Procedure/`, `Functions/`, `Triggers/`, `Views/` | Lógica SQL agrupada por tipo |
| `docker/php/Dockerfile`, `compose.yaml` | Imagen PHP y servicios locales |
| `docs/referencias/` | Referencias visuales existentes |

## 4.2 Recorrido de un pedido web

El recorrido concreto se puede seguir en `frontend/src/views/ConfirmOrderView.vue`, `frontend/src/services/orders.ts`, `backend/routes/api.php`, `backend/app/Http/Controllers/PedidoController.php`, `backend/app/Services/OrderCustomizationValidator.php` y `database/scripts/Procedure/01_Procedure.sql` (registro; comprobar su contenido/versión SQL efectiva antes de citar líneas en exposición).

1. El cliente confirma el carrito en la vista Vue. La vista llama el servicio de pedidos con líneas, personalización y método seleccionado.
2. `orders.ts` serializa la información como JSON y llama `POST /api/pedidos`, incluyendo token Bearer guardado por autenticación.
3. En desarrollo el navegador solicita `/api`; Vite reenvía la llamada al backend en `localhost:8000`.
4. Laravel encuentra la ruta protegida de pedidos y el controlador verifica el usuario/rol cliente. La validación de Laravel rechaza forma o valores incorrectos.
5. `PedidoController` comprueba que exista caja abierta y consulta receta/opciones permitidas. El validador de personalización asegura que no se repitan ingredientes y limita agregados/retiros según la receta/disponibilidad.
6. Dentro de una transacción Laravel genera el número con `fn_generar_numero_pedido('PLATAFORMA')` e invoca `sp_registrar_pedido`.
7. PostgreSQL inserta las entidades involucradas y aplica constraints, procedimientos/triggers configurados. La lógica detallada depende de la versión del script aplicado; no se ejecutó una operación para esta guía.
8. Laravel devuelve JSON con resultado o error HTTP. Entre errores documentados por controlador se encuentran caja no abierta y reglas de producto/ingrediente.
9. El servicio frontend resuelve o propaga el error; la vista presenta éxito o mensaje y mantiene el carrito si el envío no se completó.

Este proceso no confirma automáticamente el pago de un pedido web: la confirmación tiene un flujo posterior. La venta presencial usa un procedimiento distinto.

## 4.3 Conceptos de base de datos con ejemplos del proyecto

- **Tabla**: conjunto de registros; por ejemplo `pedido`, `detalle_pedido`, `producto`, `pago`, `venta`, `inventario`.
- **Clave primaria (PK)**: identifica cada fila, por ejemplo `id_pedido`. **Clave foránea (FK)** enlaza filas y mantiene integridad; revisar los scripts `database/scripts/Tables/` para columnas exactas.
- **Relaciones derivadas de claves y restricciones del esquema**: un pedido contiene detalles; producto e ingrediente se relacionan mediante `producto_ingrediente`; pago y venta se asocian a pedido; inventario se vincula a ingrediente; caja agrupa operaciones; historial conserva cambios; reserva vincula pedido e ingrediente. La cardinalidad exacta debe citarse desde PK/FK/UNIQUE de cada script, no deducirse de la interfaz.
- **Vista SQL**: consulta guardada de lectura. El menú usa `vw_menu_disponible`; otras vistas se agrupan en `database/scripts/Views/`.
- **Función SQL**: devuelve un valor/resultado reutilizable; ejemplos en `Functions/` incluyen generación de número, totales y consultas de stock.
- **Procedimiento**: operación invocada por aplicación; ejemplos incluyen registro/aceptación/rechazo de pedido, pago, caja, ajuste de inventario y venta presencial.
- **Trigger**: acción disparada por una operación de tabla; scripts `Triggers/` incluyen historial, totales, inventario/alerta. No se clasifica como patrón GoF.
- **Restricción**: validación estructural (PK, FK, UNIQUE, CHECK); evita estados de datos imposibles independientemente del formulario.

Para inventario, disponibilidad funcional considera cantidad actual menos reservada. La aceptación de pedidos reserva según reglas SQL; ajustes de administrador pasan por el procedimiento disponible. Pagos y ventas deben respetar el tipo de pedido: la venta presencial se registra ya confirmada por su procedimiento; el pago web se confirma después por flujo separado. No se debe inferir que suma de ventas sea utilidad: costos completos podrían no existir.

No se consultó la base en vivo; el modelo anterior se basa en definiciones SQL del repositorio. Los detalles exactos de columnas, cardinalidades y objetos repetidos se deben cotejar con los scripts concretos antes de insertar en un ER definitivo.

## 4.4 Docker explicado en el contexto del proyecto

Un contenedor es un proceso aislado que usa una imagen como plantilla. `compose.yaml` coordina `db`, `backend` y `pgadmin`. El backend comparte el código por bind mount (`./backend:/var/www/html`) y habla con PostgreSQL dentro de la red Compose. Para que un contenedor se conecte a otro se usa el nombre de servicio como DNS: el host de base es `db`, puerto 5432; `localhost` dentro del contenedor significaría ese mismo contenedor, no el host Windows ni `db`.

El volumen `postgres_data` conserva los datos de PostgreSQL al detener/eliminar el contenedor; `pgadmin_data` conserva configuración de pgAdmin. Detener contenedores no implica borrar volúmenes. Reiniciar: `docker compose start`; levantar por primera vez: `docker compose up -d --build`; estado: `docker compose ps`; logs: `docker compose logs`. No utilizar borrado de volumen como paso rutinario.

pgAdmin es una interfaz administrativa opcional; la aplicación no depende de ella en tiempo de uso. Los scripts SQL del negocio no aparecen unidos automáticamente a `database/init`, así que crear el contenedor no garantiza crear el esquema completo.

## 4.5 Límites de lo comprobado

- No se validó operación de pedidos/pagos/caja en datos reales.
- No se verificó una instancia PostgreSQL limpia ni la secuencia completa de carga SQL.
- No se confirmó despliegue productivo, HTTPS, dominio ni proveedor de alojamiento.
- La configuración Compose de pgAdmin usa etiqueta `latest`; no ofrece versión reproducible.
- En `database/scripts/Procedure/07_Procedure.sql` se detectaron definiciones repetidas de cierre de caja. La última definición prevalece al ejecutar el archivo entero; comprobar la rutina presente en el entorno que se expondrá.
- La existencia de un componente no prueba que una pantalla esté operativa o aprobada por el cliente.
