# 5. Preguntas y respuestas para la defensa

Las respuestas describen el repositorio inspeccionado. Cuando un punto está marcado “pendiente”, no afirmarlo como característica comprobada hasta validarlo.

1. **¿Qué arquitectura utiliza Mordisko?** Cliente-servidor: Vue/TypeScript en navegador consume API Laravel y PostgreSQL persiste los datos. Compose empaqueta backend y servicios de datos en desarrollo.
2. **¿Por qué separar frontend y backend?** La interfaz y la lógica/API tienen carpetas, dependencias y despliegue local distintos. El proxy de Vite y rutas API prueban esa separación técnica; no se encontró documento que pruebe una justificación histórica del equipo.
3. **¿Qué hace Laravel?** Recibe rutas HTTP, autentica, autoriza, valida y coordina acceso a datos y procedimientos SQL.
4. **¿Qué hace Vue?** Construye pantallas/componentes reactivos; sus servicios solicitan datos y acciones al backend.
5. **¿Cómo se comunican?** HTTP, solicitudes JSON con `fetch`; operaciones protegidas envían token Bearer. Vite reenvía `/api` durante desarrollo.
6. **¿Qué es una API REST aquí?** Una interfaz HTTP organizada en rutas de recursos/acciones, como `/api/productos` o `/api/pedidos`; en el proyecto las respuestas son JSON. No afirmar conformidad completa a todos los niveles REST.
7. **¿Por qué PostgreSQL?** Es el motor definido en Compose y los scripts usan SQL/procedimientos/triggers PostgreSQL; no hay evidencia de una evaluación comparativa que explique la elección original.
8. **¿Qué aporta Docker?** Reproducir servicios locales PostgreSQL, Laravel/PHP y pgAdmin con puertos/volúmenes configurados.
9. **¿Qué servicios están en Docker?** `db`, `backend`, `pgadmin`; frontend Vite no aparece en Compose.
10. **¿Qué es MVC?** Organización que separa acceso/rutas, control de solicitudes y modelos de datos. Laravel presenta esas carpetas, aunque algunas acciones llaman directamente consultas/procedimientos.
11. **¿Qué patrones se usaron?** Se confirma cliente-servidor y una organización MVC; Service Layer solo parcialmente. No atribuir Factory, Repository, Strategy u Observer sin evidencia.
12. **¿Cómo se registra un pedido web?** `ConfirmOrderView` llama `orders.ts`, que envía `POST /api/pedidos`; `PedidoController` valida y coordina función/procedimiento de PostgreSQL en transacción.
13. **¿Cómo se personaliza un producto?** La vista permite cambios de ingredientes y backend valida receta, elegibilidad, duplicados y disponibilidad antes del registro.
14. **¿Cómo se controla inventario?** Hay cantidad actual y reservada; la disponibilidad toma ambas, pedidos pueden reservar stock y ajustes usan procedimiento SQL. No introducir operaciones manuales fuera del flujo.
15. **¿Cómo se gestionan estados?** Backend y procedimientos validan transiciones. Staff gestiona pedidos; no debe confiarse solo en botones frontend.
16. **¿Cómo se procesa pago web?** Se confirma por endpoint/procedimiento posterior según estado y reglas; el procedimiento crea venta cuando corresponde. No se ejecutó para pruebas de documentación.
17. **¿Qué diferencia hay con la venta presencial?** `sp_registrar_venta_presencial` registra pedido con pago/venta según flujo presencial. Entregar usa procedimiento separado y no debe cobrar otra vez.
18. **¿Cómo funcionan las notificaciones?** Existe tabla/API y vista cliente. Triggers/procedimientos pueden crear tipos de notificación; notificación administrativa de cada pedido y tiempo real requieren validar la implementación desplegada.
19. **¿Cómo se ejecuta el frontend?** `npm ci`, `npm run dev` en `frontend/`; Vite imprime la URL local y proxyfica `/api`.
20. **¿Cómo se ejecuta el backend?** Compose construye el contenedor PHP; el Dockerfile arranca `php artisan serve` en puerto 8000.
21. **¿Cómo se inicia PostgreSQL?** Servicio `db` de Compose, imagen `postgres:17`, host interno `db`, puerto 5432 y volumen persistente.
22. **¿Compose crea por sí solo todas las tablas?** No se ha comprobado. Monta `database/init`, pero scripts visibles están en `database/scripts`; confirmar/ejecutar bootstrap SQL por el procedimiento oficial del equipo.
23. **¿Qué ocurre si Laravel no responde?** La solicitud HTTP falla/no obtiene respuesta; la interfaz debe manejar error de red. No hay evidencia de cola de reintentos general.
24. **¿Qué pasa si PostgreSQL no está disponible?** Las consultas del backend fallan; Compose retrasa inicio del backend hasta healthcheck saludable, pero eso no garantiza que la base siga disponible después.
25. **¿Qué función tienen triggers y procedimientos?** Encapsulan restricciones y operaciones en PostgreSQL y pueden ejecutarse desde cambios de datos o llamadas Laravel. No son patrones de diseño GoF.
26. **¿Está desplegado con HTTPS en producción?** No se verificó configuración de producción/TLS en el repositorio inspeccionado; no afirmarlo.
27. **¿Qué significa que el frontend oculte una acción?** Es solo comportamiento de interfaz. La API también verifica autenticación, rol y estado, que es la autoridad de seguridad.
28. **¿Qué es un volumen Docker?** Almacenamiento persistente separado del ciclo del contenedor; aquí `postgres_data` mantiene los datos del motor.
29. **¿pgAdmin es necesario para el cliente?** No; es interfaz de administración. Laravel puede comunicarse directamente con PostgreSQL.
30. **¿Cómo se validó el sistema con el cliente?** No se encontraron evidencias suficientes de encuestas/aceptación en esta inspección; el equipo debe conseguir actas, observaciones o pruebas firmadas, sin inventar una aprobación.
