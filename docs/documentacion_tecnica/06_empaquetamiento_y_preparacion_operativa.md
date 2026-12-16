# Estructura de empaquetamiento y preparación operativa

## Diagrama de empaquetamiento

El diagrama muestra la organización física que se encontró en el repositorio y las dependencias principales. Se trata de un diagrama elaborado a partir de las carpetas existentes, no de una clasificación UML declarada por el sistema.

![Estructura de empaquetamiento de Mordisko](diagramas/imagenes/estructura_empaquetamiento.png)

Fuente editable: [estructura_empaquetamiento.mmd](diagramas/estructura_empaquetamiento.mmd). Renderizador: [render_diagramas.py](diagramas/render_diagramas.py).

### Cómo leerlo

- **Frontend (`frontend/`)**: `src/App.vue` decide qué pantalla mostrar; `src/views/` contiene pantallas, `src/components/` piezas visuales reutilizables, `src/services/` llamadas y estado de la interfaz, y `src/assets/` recursos gráficos. `main.ts` inicia Vue y `style.css` contiene estilos.
- **Backend (`backend/`)**: `routes/api.php` asocia rutas con acciones; `app/Http/Middleware/` verifica autenticación/roles; `app/Http/Controllers/Api/` procesa solicitudes; `app/Models/` representa acceso a datos; `app/Services/` reúne auxiliares de aplicación existentes. `config/`, `bootstrap/` y `tests/` contienen configuración, arranque y pruebas.
- **Base de datos (`database/scripts/`)**: SQL está agrupado en tablas, vistas, funciones, procedimientos, triggers y consultas. Laravel accede mediante consultas Eloquent/SQL y llamadas `CALL` donde el flujo utiliza procedimientos.
- **Infraestructura/documentación**: `compose.yaml` coordina backend y servicios de datos; `docker/php/Dockerfile` define la imagen PHP; `docs/` agrupa documentación y referencias.

## ¿Qué impide que se use como sitio oficial de pedidos?

El repositorio muestra flujos funcionales para consultar el menú, registrar pedidos de plataforma, seguir pedidos, gestionar ventas presenciales, inventario, pagos, caja y reportes. Eso permite demostrar el sistema y podría permitir un piloto interno controlado. Sin embargo, **el repositorio por sí solo no acredita que esté listo para recibir pedidos comerciales públicos**. Estos puntos separan límites observados de trabajo que requiere verificación externa.

### Límites observados en el código/configuración

| Tema | Evidencia observada | Efecto práctico |
|---|---|---|
| Checkout y pago web | `ConfirmOrderView.vue` ofrece EFECTIVO/YAPPY y presenta el pago como PENDIENTE hasta que el personal lo confirma. `PagoController` llama `sp_confirmar_pago`; no se localizó integración con pasarela externa ni callbacks/webhooks de pago. | El pedido web se registra, pero no hay evidencia de cobro digital automatizado. Para un piloto se requiere conciliar y verificar manualmente; para checkout digital se necesita integración formal con proveedor y manejo de confirmaciones/reintentos. |
| Entrega/retiro | El formulario de confirmación revisado recoge productos y método de pago. `database/scripts/Tables/05_pedido.sql` define pedido, usuario, caja, tipo, estado, fecha y total, pero no dirección, coordenadas, franja horaria ni tarifa de entrega. No se encontró módulo de zonas/rutas de entrega. | El sitio no demuestra que pueda tomar y gestionar un envío a domicilio. Si el negocio trabaja solo con retiro, debe explicitar punto y horario; si hace delivery, falta acordar e implementar dirección, zonas/costo, horario y flujo de despacho. |
| Cierre/horario de pedidos | La pantalla de confirmación avisa que la caja cerrada impide registrar pedidos; `PedidoController` comprueba caja abierta. | La apertura de caja funciona como interruptor de recepción. Debe comprobarse que coincida con el horario comercial y cómo opera el personal en aperturas/cierres. |
| Aprovisionamiento SQL | `compose.yaml` monta `database/init` para inicialización, pero los SQL del proyecto están bajo `database/scripts/`. No se halló un orquestador que garantice aplicar el esquema completo desde cero. | Un despliegue limpio puede iniciar PostgreSQL sin todos los objetos de Mordisko. Hace falta un proceso reproducible, versionado y probado de creación/actualización de esquema, respaldado por el equipo. |
| Entorno de ejecución | Compose inicia PHP con `php artisan serve`; Vite define servidor de desarrollo y proxy local. No se encontró frontend en Compose, proxy inverso ni configuración de HTTPS/producción. `backend/.env.example` incluye `APP_DEBUG=true`, que es solo un valor de ejemplo y no debe copiarse a producción. | La configuración encontrada representa desarrollo local, no una publicación pública endurecida. Falta decidir hosting, dominio, TLS, build/servido del frontend, configuración segura de Laravel y gestión de secretos. |
| Comunicación al cliente | Hay una sección interna de notificaciones y endpoints. En `backend/.env.example`, `BROADCAST_CONNECTION=log`; no se localizó proveedor de SMS/correo transaccional conectado al flujo de pedido. | No hay evidencia de avisos externos confiables al cliente o al personal cuando un pedido cambia, falla o requiere atención. El personal puede depender de revisar la pantalla. |
| Recuperación de cuenta | `routes/api.php` declara registro, login y logout; no se localizaron rutas de recuperación/reinicio de contraseña o verificación de correo en esa API. | Un usuario que pierde acceso puede necesitar soporte manual; el negocio necesitaría definir y probar recuperación segura antes de atender público. |
| Cambios y reembolsos | La API permite gestionar estados/rechazar pedidos y confirmar pagos; no se localizaron endpoints de devolución/reembolso ni un flujo de cancelación iniciado por cliente. | Hay que establecer políticas y un procedimiento operativo para cancelaciones, pagos ya realizados, devoluciones y errores de pedido. No afirmar que el sistema procesa reembolsos. |
| Recibo/factura | Se registran ventas y reportes internos. No se localizó en los flujos inspeccionados generación o envío de factura/recibo fiscal electrónico. | Verificar con contabilidad qué comprobante debe emitir el negocio y si requiere integración externa. No se concluye aquí cumplimiento o incumplimiento fiscal. |
| Datos personales y publicación | El registro recoge nombre, correo, teléfono y contraseña; la contraseña se maneja con hash en backend. No se localizó en la documentación inspeccionada una política de privacidad/términos para el sitio público. | Antes de publicación hay que definir aviso, propósito/retención, contacto de soporte, controles de acceso y respuesta a solicitudes de titulares con asesoría adecuada. La existencia de seguridad básica no equivale a auditoría o cumplimiento legal. |
| Operación y continuidad | PostgreSQL persiste en un volumen local. No se encontró en Compose respaldo programado, monitoreo, alertas o procedimiento de restauración. | Un fallo del equipo/volumen puede interrumpir el servicio y poner datos en riesgo. Antes de producción hacen falta backups externos cifrados, pruebas de restauración, monitoreo y responsables de incidentes. |
| Validación | Hay pruebas PHPUnit en `backend/tests/`, incluyendo autorización y gestión de pedidos. No se verificó una campaña integral de aceptación con el cliente, pruebas de carga o ensayos de punta a punta en un entorno de producción representativo. | Las pruebas existentes respaldan partes del código, pero no demuestran por sí solas rendimiento, operación con datos reales, aceptación comercial ni corrección de todas las reglas. |

### Qué sería razonable completar antes de publicar

1. **Definir el servicio real:** retiro, entrega a domicilio o ambos; áreas, horarios, costo, mínimo de compra, capacidad por hora y quién despacha.
2. **Acordar pagos:** si el negocio seguirá cobrando en efectivo/Yappy manualmente o necesita pasarela. Para cobro electrónico, elegir proveedor compatible con Panamá, validar onboarding, conciliación, webhooks firmados, idempotencia y manejo de pagos pendientes/reversos. No guardar datos de tarjeta propios.
3. **Preparar producción:** hosting mantenido, DNS/dominio, HTTPS, build frontend de producción, servidor de aplicación adecuado, configuración por entorno, secretos fuera del repositorio, controles de acceso, límites de solicitudes, políticas de CORS/CSP y actualización de dependencias.
4. **Hacer reproducible la base:** definir migraciones o scripts versionados con orden, transacción cuando aplique y estrategia de actualización; probar instalación desde base vacía y restauración de backup. No borrar el volumen actual para lograrlo.
5. **Completar operación de cliente:** recuperación de cuenta, contacto de soporte, avisos de pedido, confirmación inequívoca de aceptación/tiempo estimado y procedimiento documentado para cancelación, rechazo, devolución y falta de producto.
6. **Revisar obligaciones comerciales:** con asesoría local, comprobar privacidad, términos, comprobantes fiscales, tratamiento de pagos, conservación de registros, licencias y políticas de devolución aplicables. Este documento no certifica cumplimiento jurídico/fiscal en Panamá.
7. **Validar con el negocio:** simulación en staging con datos ficticios, varios dispositivos, mala conexión, pedidos simultáneos, inventario agotado, cierre de caja y conciliación. Obtener aceptación firmada y capacitar al personal.
8. **Operar con continuidad:** backups fuera del host, restauración ensayada, monitoreo/alertas, rotación de credenciales, logs protegidos, responsables de soporte y plan de incidentes.

### ¿Puede usarse ya de alguna forma?

La interfaz y el backend implementan un recorrido de pedido digital con pago pendiente que el personal confirma. Eso puede evaluarse en una demostración o piloto **supervisado y limitado**, siempre en un entorno acordado y después de verificar base de datos, seguridad y procesos. No lo presentaría como una tienda pública lista para operar ni como sistema certificado: esa conclusión requeriría pruebas de despliegue, validación del cliente y revisión comercial/legal que el código no demuestra.

## Referencias de repositorio

- Empaquetamiento: `frontend/src/`, `backend/routes/api.php`, `backend/app/`, `database/scripts/`, `compose.yaml`, `docker/php/Dockerfile`.
- Checkout: `frontend/src/views/ConfirmOrderView.vue`, `frontend/src/services/orders.ts`, `backend/app/Http/Controllers/Api/PedidoController.php`.
- Pago y ventas: `backend/app/Http/Controllers/Api/PagoController.php`, `database/scripts/Procedure/05_Procedure.sql`, `database/scripts/Procedure/08_Procedure.sql`, `database/scripts/Procedure/13_Procedure.sql`.
- Modelo de pedido: `database/scripts/Tables/05_pedido.sql`.
- Configuración local: `compose.yaml`, `frontend/vite.config.ts`, `backend/.env.example`.
- Rutas disponibles: `backend/routes/api.php`.
