# 2. Vista de procesos

## Criterio

Los diagramas siguientes representan el flujo implementado según componentes, rutas y SQL del repositorio; no representan pruebas de aceptación ni una instancia en producción. Las rutas parten de `/api`. Algunas operaciones delegan reglas a PostgreSQL, por lo que el controlador no reproduce necesariamente toda la lógica.

## 2.1 Registro e inicio de sesión

**Estado: VERIFICADO en código.** Actor: visitante/cliente. Pantallas: `LoginView.vue`, `RegisterView.vue`. Servicios: `frontend/src/services/auth.ts`. API: `POST /api/register`, `POST /api/login`; el login está limitado por throttle en `backend/routes/api.php`. `AuthController` valida credenciales/estado y usa el modelo `Usuario`; crea token Sanctum. El cliente conserva token y datos mínimos de usuario en `sessionStorage`. No se encontró evidencia de verificación por correo como requisito.

```mermaid
sequenceDiagram
  actor Usuario
  participant UI as LoginView o RegisterView
  participant Auth as auth.ts
  participant API as AuthController
  participant Modelo as Usuario y Sanctum
  participant PG as PostgreSQL
  Usuario->>UI: Envía formulario
  UI->>Auth: login o register
  Auth->>API: POST JSON /api/login o /api/register
  API->>API: Valida datos y estado
  API->>Modelo: Busca o crea usuario y token
  Modelo->>PG: Consulta/escritura
  PG-->>Modelo: Resultado
  Modelo-->>API: Usuario/token
  API-->>Auth: JSON; errores de validación/autenticación si falla
  Auth-->>UI: Guarda sesión o muestra error
```

## 2.2 Consulta del menú y personalización

**Estado: VERIFICADO en código.** Actor: visitante/cliente. Pantallas `MenuView.vue`, `ProductDetailView.vue`. Rutas `GET /api/productos`, `GET /api/productos/{id}`. `ProductoController` consulta `vw_menu_disponible` y detalle/ingredientes e inventario. `OrderCustomizationValidator` valida al guardar pedido que ingredientes agregados sean elegibles, no estén duplicados y que las cantidades retiradas correspondan a receta. El menú no expone existencia bruta al cliente.

```mermaid
sequenceDiagram
  actor Cliente
  participant UI as MenuView/ProductDetailView
  participant S as servicios menu/product
  participant API as ProductoController
  participant PG as PostgreSQL
  Cliente->>UI: Abre menú o producto
  UI->>S: Consulta productos/detalle
  S->>API: GET /api/productos[/id]
  API->>PG: Consulta vista y relaciones
  PG-->>API: Productos e ingredientes disponibles
  API-->>S: JSON y metadatos
  S-->>UI: Renderiza menú/detalle
  Cliente->>UI: Personaliza ingredientes
  UI->>UI: Mantiene selección para el carrito
  Note over UI,PG: La validación definitiva se repite al registrar el pedido
```

## 2.3 Registro de pedido web

**Estado: VERIFICADO en código; ejecución con pedidos reales no realizada.** Actor: cliente autenticado. Pantallas: carrito y confirmación. Servicio `frontend/src/services/orders.ts`; endpoint `POST /api/pedidos`; `PedidoController.store`. El controlador exige rol CLIENTE, valida líneas y personalización, comprueba caja abierta y utiliza transacción. Genera número con `fn_generar_numero_pedido('PLATAFORMA')` e invoca `sp_registrar_pedido`. El backend devuelve conflicto cuando no hay caja abierta y errores de validación/negocio según el caso. No se describe aquí una garantía de actualización de UI más allá del manejo de respuesta implementado.

```mermaid
sequenceDiagram
  actor Cliente
  participant UI as ConfirmOrderView
  participant S as orders.ts
  participant API as PedidoController.store
  participant V as OrderCustomizationValidator
  participant PG as PostgreSQL
  participant SP as fn_generar_numero_pedido y sp_registrar_pedido
  Cliente->>UI: Confirma carrito y método elegido
  UI->>S: Envío de líneas y personalizaciones
  S->>API: POST /api/pedidos con Bearer y JSON
  API->>API: Autoriza cliente, valida contenido y caja abierta
  API->>PG: Lee recetas y opciones permitidas
  API->>V: Valida modificaciones
  V-->>API: Válido o error
  API->>SP: Genera número e invoca registro en transacción
  SP->>PG: Crea pedido/detalles y activa reglas SQL
  PG-->>SP: Resultado
  SP-->>API: Pedido registrado
  API-->>S: JSON; 409 caja cerrada, 422 datos/regla, u otro error
  S-->>UI: Presenta éxito o conserva carrito y muestra error
```

Los estados y reservas posteriores se gestionan en aceptación/preparación. No confundir este endpoint con la ruta de pedido presencial.

## 2.4 Gestión de pedido de plataforma

**Estado: VERIFICADO en rutas, controlador, vista y SQL.** Actores: empleado o administrador. Pantalla `StaffOrdersView.vue`; servicio `staff-orders.ts`; consulta `GET /api/pedidos/gestion`, detalle `GET /api/pedidos/{id}`, aceptación/rechazo, actualización y pago según rutas de `backend/routes/api.php`. Middleware de rol restringe acciones staff. El SQL implementa transiciones controladas: RECIBIDO se acepta o rechaza; aceptación revisa existencia y reserva ingredientes; preparación puede pasar a LISTO; el pago de plataforma se confirma mediante su operación cuando procede. Las transiciones exactas deben leerse conjuntamente con `sp_aceptar_pedido`, `sp_rechazar_pedido`, `sp_actualizar_estado_pedido`, `sp_confirmar_pago`.

```mermaid
sequenceDiagram
  actor Staff as Empleado o administrador
  participant UI as StaffOrdersView
  participant S as staff-orders.ts
  participant API as PedidoController y controladores de pago
  participant MW as auth:sanctum y rol
  participant PG as PostgreSQL
  participant SP as Procedimientos de pedido/pago
  Staff->>UI: Abre gestión y filtra estado
  UI->>S: Lista paginada y filtros
  S->>API: GET /api/pedidos/gestion
  API->>MW: Autentica y verifica rol
  MW-->>API: Permitido
  API->>PG: Consulta pedido/detalles
  PG-->>API: Resultados
  API-->>UI: JSON de lista
  Staff->>UI: Acepta/rechaza o cambia estado
  UI->>S: Acción del pedido seleccionado
  S->>API: Solicitud autenticada
  API->>MW: Comprueba rol
  API->>SP: Ejecuta transición existente
  SP->>PG: Valida estado, reserva o libera según acción
  PG-->>API: Éxito o excepción de negocio
  API-->>UI: Resultado JSON
  UI->>S: Actualiza/recarga lista del pedido
```

La API vuelve a autorizar; ocultar un botón Vue no sustituye el control del backend. Los históricos ENTREGADO/CANCELADO se consultan sin acciones incompatibles.

## 2.5 Confirmación de pago de plataforma

**Estado: VERIFICADO en flujo SQL/API disponible.** El procedimiento `sp_confirmar_pago` es el punto de negocio: revisa pedido listo, pago pendiente, actor autorizado y caja abierta; confirma pago y crea venta, evitando duplicación según sus comprobaciones. La pantalla no debe ofrecer esta acción para venta presencial ya pagada. No se ejecutó un pago durante esta inspección.

```mermaid
sequenceDiagram
  actor Staff as Empleado o administrador
  participant UI as Gestión de pedidos
  participant API as Endpoint de pago
  participant MW as Middleware de rol
  participant SP as sp_confirmar_pago
  participant PG as PostgreSQL
  Staff->>UI: Solicita confirmar pago web elegible
  UI->>API: POST de confirmación con token
  API->>MW: Verifica identidad/rol
  MW-->>API: Autorizado
  API->>SP: Invoca procedimiento para pedido/actor
  SP->>PG: Comprueba estado, pago y caja; registra confirmación/venta
  PG-->>SP: Confirmación o error de regla
  SP-->>API: Resultado
  API-->>UI: JSON de éxito o error
  UI->>UI: Actualiza el pedido en la lista
```

## 2.6 Venta presencial y entrega

**Estado: VERIFICADO en integración.** Actor: empleado/administrador. Pantalla `PresentialOrderView.vue`; servicio `presential-orders.ts`; `POST /api/pedidos/presenciales`. El servicio envía `Idempotency-Key`; el backend usa protección de repetición e invoca `sp_registrar_venta_presencial`, que contiene la lógica de pedido, pago confirmado y venta. La entrega es una operación separada `POST /api/pedidos/{id}/entregar-presencial`, que llama `sp_entregar_pedido_presencial`; no vuelve a cobrar ni inserta una segunda venta en PHP. No ejecutar sobre registros reales.

```mermaid
sequenceDiagram
  actor Staff as Empleado o administrador
  participant UI as PresentialOrderView
  participant S as presential-orders.ts
  participant API as PedidoController
  participant SP1 as sp_registrar_venta_presencial
  participant SP2 as sp_entregar_pedido_presencial
  participant PG as PostgreSQL
  Staff->>UI: Registra venta presencial
  UI->>S: Artículos y método
  S->>API: POST /api/pedidos/presenciales + Idempotency-Key
  API->>API: Verifica rol, clave y menú
  API->>SP1: Invoca registro existente
  SP1->>PG: Pedido, pago confirmado, venta y efectos SQL
  PG-->>API: Identificadores/resultado
  API-->>UI: Pedido presencial registrado
  Staff->>UI: Marca entrega
  UI->>API: POST /api/pedidos/{id}/entregar-presencial
  API->>SP2: ID pedido y actor
  SP2->>PG: Valida tipo/estado y marca entrega
  PG-->>API: Resultado
  API-->>UI: Confirmación/error; sin cobrar otra vez
```

## 2.7 Inventario

**Estado: VERIFICADO parcialmente como flujo completo.** Administración: `AdminInventoryView.vue` y servicio de inventario. Las consultas leen inventario/vistas; el ajuste de entrada invoca `sp_ajustar_inventario`. La disponibilidad considera cantidad actual menos reservada; aceptar pedidos reserva existencias y el flujo de pedido/venta y triggers actualizan inventario según SQL. La interfaz no reemplaza validaciones de PostgreSQL. Consultar `database/scripts/Procedure/09_Procedure.sql`, vistas de inventario y triggers `database/scripts/Triggers/`.

```mermaid
sequenceDiagram
  actor Admin
  participant UI as AdminInventoryView
  participant S as Servicio de inventario
  participant API as Controlador de inventario
  participant PG as PostgreSQL
  participant SP as sp_ajustar_inventario
  Admin->>UI: Consulta existencias
  UI->>S: Solicita inventario
  S->>API: GET de inventario
  API->>PG: Consulta vista/datos de inventario
  PG-->>UI: Resumen disponible y actual
  Admin->>UI: Registra entrada permitida
  UI->>API: POST ajuste
  API->>SP: Invoca procedimiento
  SP->>PG: Valida y registra ajuste
  PG-->>API: Resultado/error
  API-->>UI: Actualiza datos o muestra error
```

## 2.8 Caja y reportes

**Estado: PARCIAL para reglas por rol, debido a definiciones SQL duplicadas.** `CashManagementView.vue`, servicio y controlador gestionan consulta/abrir/cerrar. Los procedimientos `sp_abrir_caja` y `sp_cerrar_caja` contienen comprobaciones de caja/actor. En `database/scripts/Procedure/07_Procedure.sql` aparecen definiciones repetidas de cierre; al aplicar secuencialmente `CREATE OR REPLACE`, prevalece la última. Confirme contra base desplegada y no afirme un permiso único sin esa verificación.

Reportes: `ReportsView.vue` solicita datos a endpoints de reportes; backend consulta funciones/vistas y `sp_generar_reporte_diario` puede persistir el resumen asociado a caja. No se ejecuta el procedimiento para esta documentación.

```mermaid
sequenceDiagram
  actor Staff as Personal autorizado
  participant UI as CashManagementView o ReportsView
  participant API as Controlador de caja/reportes
  participant PG as PostgreSQL
  participant SP as sp_abrir_caja, sp_cerrar_caja o sp_generar_reporte_diario
  Staff->>UI: Abre caja, solicita cierre o reporte
  UI->>API: Solicitud HTTP autenticada
  API->>PG: Consulta estado/resumen
  opt Operación de caja/reporte
    API->>SP: Invoca procedimiento correspondiente
    SP->>PG: Valida y actualiza datos del flujo
  end
  PG-->>API: Totales/resultado
  API-->>UI: JSON para actualizar pantalla
```

## 2.9 Notificaciones

**Estado: PARCIAL.** Existen tabla `notificacion`, endpoints de notificaciones, modelo/controlador y `NotificationsView.vue`. Los triggers incluyen notificación de stock bajo y los procedimientos de pedido pueden generar avisos. El mecanismo de actualización debe describirse como consulta HTTP según servicio existente; no se encontró evidencia suficiente para WebSockets. La notificación de pedido nuevo dirigida a administradores y su actualización automática deben validarse contra lógica exacta y no inferirse solo por existir la tabla.

```mermaid
sequenceDiagram
  actor Usuario
  participant UI as NotificationsView
  participant S as Servicio de notificaciones
  participant API as API de notificaciones
  participant PG as PostgreSQL
  Usuario->>UI: Abre notificaciones
  UI->>S: Solicita notificaciones
  S->>API: GET autenticado
  API->>PG: Consulta notificación del usuario
  PG-->>API: Filas
  API-->>UI: JSON
  UI->>Usuario: Lista notificaciones disponibles
  opt Marcar leída o abrir destino
    Usuario->>UI: Selecciona notificación
    UI->>API: Acción de lectura si ruta disponible
    API->>PG: Actualiza/consulta con autorización
    API-->>UI: Resultado
  end
```

## Procesos no afirmados

El proceso de registro, pedido, inventario, caja y notificaciones tiene código correlacionado en varias capas. La cobertura de pruebas integrales, aprobación del cliente y operación productiva no se verificó. Para presentar un proceso como aceptado, recopilar evidencia de prueba y validación aparte.
