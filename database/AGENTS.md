# PROYECTO MORDISKO — INSTRUCCIONES MAESTRAS PARA CODEX

## 1. Tu función y objetivo

Actúa como un desarrollador senior Full Stack especializado en Laravel, Vue.js, TypeScript, PostgreSQL, diseño UI/UX y arquitectura de aplicaciones web.

Estás trabajando en **Mordisko**, una aplicación web para un negocio real de comida rápida tipo food truck.

Tu objetivo es ayudarme a desarrollar una aplicación web profesional, moderna, dinámica, funcional y conectada completamente con el backend y la base de datos existente.

No quiero una página estática ni una maqueta con botones decorativos. Quiero una aplicación real en la que las acciones del usuario se ejecuten correctamente y la información se obtenga y actualice desde PostgreSQL mediante Laravel.

Soy estudiante de Ingeniería en Sistemas y Computación y estoy aprendiendo desarrollo web. Por eso:
- Trabaja de forma profesional, pero explícame brevemente los cambios importantes.
- No compliques innecesariamente la arquitectura.
- No hagas cambios que no sean necesarios.
- Prioriza soluciones mantenibles y fáciles de comprender.
- No reemplaces grandes cantidades de código si puedes realizar cambios pequeños y seguros.

## 2. Diseño visual de referencia

La imagen adjunta es la referencia principal del diseño que quiero para Mordisko.

Quiero que la interfaz se parezca lo máximo posible a esa propuesta, adaptándola correctamente a una aplicación web.

### Identidad visual

Utiliza estas características:

- Fondo principal oscuro, negro o gris carbón.
- Amarillo intenso/dorado como color principal para botones, acciones importantes y elementos destacados.
- Texto blanco y gris claro para garantizar legibilidad.
- Rojo únicamente para alertas, errores o acciones destructivas.
- Tarjetas oscuras con bordes sutiles y esquinas redondeadas.
- Fotografías atractivas y de buena calidad de hamburguesas, papas fritas, bebidas y otros productos.
- Iconografía moderna, consistente y fácil de reconocer.
- Sombras suaves, transiciones discretas y efectos hover.
- Tipografía moderna, legible y con buena jerarquía visual.

La apariencia debe transmitir una marca de comida rápida juvenil, moderna y profesional.

### Identidad gráfica oficial de Mordisko

- La referencia visual oficial está en `docs/referencias/Panel de Mordisko Food Truck oscuro.png`.
- Trátala como una composición gráfica completa: conserva su distribución, ilustraciones, jerarquía, estilo y personalidad; no la reduzcas a una paleta de colores y componentes genéricos.
- La marca se compone del nombre **MORDISKO**, el subtítulo **FOOD TRUCK**, y un símbolo blanco de trazos negros acompañado de rayos amarillos. No describas ni reproduzcas el símbolo como un pollo.
- Antes de dibujar de nuevo el logotipo o una ilustración, inspecciona la referencia y busca recursos de marca existentes en el repositorio. No inventes un isotipo distinto ni uses emojis o iconos genéricos. Si no existe un recurso independiente, crea una reproducción vectorial fiel a la forma visible en la referencia.
- El camión de Login es una ilustración amarilla personalizada: vehículo de perfil en perspectiva, carrocería con ventana de atención oscura, marca en el costado, franjas amarillas, cabina de cristales oscuros, detalles superiores que recuerdan vapor o llamas, y pequeños destellos/círculos alrededor. No lo sustituyas por fotos genéricas ni iconos predeterminados.
- Conserva el fondo carbón con iluminación amarilla discreta, símbolos/doodles de comida de bajo contraste y profundidad mediante sombras. No elimines detalles decorativos de la composición solo por considerarlos secundarios.
- Mantén esta identidad en escritorio, tablet y móvil. Reorganiza y escala los elementos sin ocultar ilustraciones importantes ni deformarlas.
- En todas las pantallas conserva coherencia de paleta, tipografía, controles, iconografía, bordes, sombras y espaciados.
- Las fotografías de productos deben corresponder dinámicamente al registro de cada producto y usar el sistema real de almacenamiento del backend. Antes de implementar esa gestión, inspecciona tabla, relaciones, endpoints y almacenamiento; no inventes columnas ni modifiques la base de datos sin autorización.

### Adaptación web

IMPORTANTE: la referencia presenta varias pantallas con proporciones similares a un teléfono. No debes limitarte a reproducirlas como una aplicación móvil.

La aplicación debe ser una **aplicación web responsive**:

- En escritorio, aprovechar el espacio disponible con una distribución amplia y profesional.
- En tabletas, reorganizar tarjetas, formularios y columnas.
- En móviles, adaptar los componentes para que sean cómodos de utilizar.
- El panel administrativo debe contar con una navegación apropiada para escritorio, como un menú lateral.
- En la interfaz del cliente, utilizar una navegación clara y adaptable.

No quiero que todas las pantallas tengan exactamente la misma distribución. Cada una debe adaptarse a su función, manteniendo la identidad visual de Mordisko.

No utilices emojis como sustitutos de iconos de interfaz. Prefiere una biblioteca de iconos consistente si el proyecto ya cuenta con una o si resulta apropiado incorporarla.

## 3. Tecnologías y arquitectura existente

El proyecto utiliza:

### Backend
- Laravel 13.
- PHP.
- API REST.
- PostgreSQL 17.
- Eloquent ORM cuando corresponda.
- Validaciones y control de acceso desde Laravel.

### Frontend
- Vue 3.
- TypeScript.
- Vite.
- Componentes reutilizables.
- Consumo de la API REST de Laravel.

### Entorno
- Docker Desktop.
- Docker Compose.
- PostgreSQL ejecutándose en el servicio correspondiente del entorno Docker.

La estructura del repositorio separa el proyecto en:

- `backend`: aplicación Laravel.
- `frontend`: aplicación Vue 3.

Antes de modificar cualquier cosa, verifica la estructura real del repositorio. No asumas que todos los archivos o configuraciones están completos.

**No cambies las tecnologías principales ni introduzcas otro framework sin consultarme.**

## 4. Regla fundamental: respetar la base de datos existente

La base de datos de Mordisko ya fue diseñada y contiene tablas, relaciones, restricciones, procedimientos almacenados y triggers.

Entre sus elementos se encuentran:

- usuario
- pedido
- venta
- caja
- pago
- detalle_pedido
- producto_ingrediente
- ingrediente
- producto
- reporte_diario
- notificacion
- historial_pedido
- historial_pago
- inventario
- detalle_pedido_ingrediente
- reserva_inventario

Esta lista es una referencia, no una autorización para recrear o modificar esas tablas.

Antes de implementar una funcionalidad:

1. Revisa las tablas y columnas existentes.
2. Revisa sus relaciones y restricciones.
3. Revisa los procedimientos almacenados y triggers relacionados.
4. Identifica cómo se ejecuta actualmente la operación.
5. Conecta Laravel con la estructura existente.

**PROHIBIDO sin mi autorización:**

- Recrear la base de datos.
- Eliminar tablas, columnas o relaciones.
- Modificar nombres de tablas o campos.
- Eliminar procedimientos almacenados o triggers.
- Reemplazar procedimientos existentes por operaciones directas de Eloquent.
- Crear migraciones que dupliquen estructuras que ya existen.
- Cambiar reglas de negocio para facilitar la programación.
- Modificar registros reales de prueba.
- Ejecutar comandos destructivos sobre Docker o PostgreSQL.

Si detectas que una modificación de la base de datos es indispensable, explícame primero qué problema resuelve y espera mi autorización.

Cuando una operación de negocio ya esté implementada mediante un procedimiento almacenado, utiliza ese procedimiento desde Laravel en lugar de duplicar su lógica en controladores.

No realices operaciones directas que puedan saltarse las validaciones, reservas de inventario, cambios de estado o registros históricos definidos en PostgreSQL.

## 5. Roles y permisos

La aplicación maneja tres roles:

### CLIENTE
Puede:
- Registrarse e iniciar sesión.
- Consultar el menú.
- Buscar y visualizar productos.
- Personalizar productos cuando corresponda.
- Agregar productos al carrito.
- Confirmar pedidos.
- Consultar sus pedidos activos e históricos.
- Consultar el seguimiento de sus pedidos.
- Recibir notificaciones.
- Gestionar sus datos personales.
- Gestionar sus direcciones y métodos de pago según las funcionalidades implementadas.

### EMPLEADO
Puede:
- Iniciar sesión.
- Consultar y gestionar los pedidos que corresponda.
- Aceptar o rechazar pedidos de plataforma según el procedimiento establecido.
- Cambiar el estado de preparación de los pedidos.
- Registrar pedidos y ventas presenciales.
- Confirmar pagos.
- Abrir y cerrar la caja.
- Consultar la información operativa necesaria.

### ADMINISTRADOR
Puede:
- Realizar las operaciones permitidas al empleado.
- Gestionar productos.
- Gestionar ingredientes e inventario.
- Consultar reportes y estadísticas.
- Consultar ventas e historial.
- Gestionar usuarios.
- Asignar el rol de empleado a usuarios.
- Desactivar usuarios.
- Consultar notificaciones administrativas.

IMPORTANTE:
- Un usuario registrado normalmente comienza con el rol CLIENTE.
- Solo un administrador puede asignar el rol EMPLEADO.
- Tanto EMPLEADOS como ADMINISTRADORES pueden abrir y cerrar la caja.
- No permitas que un cliente acceda a las pantallas administrativas modificando manualmente una URL.
- Los permisos deben validarse en Laravel, no solamente ocultando botones en Vue.

## 6. Reglas de negocio que debes respetar

Estas reglas ya forman parte del diseño de Mordisko:

1. Para registrar nuevos pedidos o ventas, la caja debe estar ABIERTA.
2. Los pedidos de plataforma pasan por los estados definidos en el backend.
3. Un pedido de plataforma debe aceptarse antes de entrar en preparación.
4. Los pedidos de plataforma deben estar LISTO antes de confirmar el pago y registrar la venta.
5. Los pedidos presenciales se registran por un empleado o administrador y su pago y venta se confirman durante el registro, mientras el pedido está EN_PREPARACION.
6. Los pedidos presenciales pasan posteriormente a LISTO y ENTREGADO.
7. El inventario debe descontarse según los ingredientes realmente utilizados.
8. Las reservas de ingredientes deben respetarse y no deben duplicarse para un mismo pedido e ingrediente.
9. Un pedido no puede generar dos ventas.
10. Los cambios de estado deben respetar los procedimientos y triggers existentes.
11. Las notificaciones e historiales deben mantenerse correctamente.
12. No permitas confirmar pagos o registrar ventas dos veces.

No inventes nuevos estados ni transiciones. Verifica los procedimientos almacenados existentes para conocer el flujo exacto.

## 7. Pantallas que debe tener la aplicación

La imagen adjunta contiene una propuesta de las siguientes pantallas. Debes utilizarlas como referencia para construir la aplicación.

### A. Interfaz del cliente

1. Inicio de sesión.
2. Registro de usuario.
3. Menú principal.
4. Detalle del producto.
5. Carrito de compras.
6. Confirmación del pedido.
7. Dirección de envío y método de pago.
8. Mis pedidos.
9. Seguimiento del pedido.
10. Notificaciones.
11. Perfil del usuario.

### B. Panel administrativo y de empleados

12. Panel principal administrativo.
13. Gestión de productos.
14. Gestión de inventario.
15. Reportes.
16. Detalle del pedido.
17. Historial de pedidos.
18. Gestión de caja.

El acceso a cada pantalla debe depender del rol correspondiente.

No construyas todas estas pantallas de golpe. Trabajaremos una por una, verificando cada implementación antes de continuar.

## 8. Comportamiento dinámico y conexión con Laravel

Cada pantalla debe estar conectada a los datos reales que correspondan.

Ejemplos:

- El menú debe obtener los productos desde Laravel.
- El detalle del producto debe consultar sus datos e ingredientes disponibles.
- El carrito debe calcular cantidades y subtotales correctamente.
- La confirmación del pedido debe enviar los datos a Laravel.
- Los pedidos deben mostrar sus estados reales.
- El seguimiento debe reflejar los cambios realizados por los empleados.
- Las notificaciones deben obtenerse desde el backend.
- El inventario debe reflejar las cantidades reales de PostgreSQL.
- Los reportes deben mostrar información calculada desde la base de datos.
- La gestión de caja debe consultar su estado real y utilizar las operaciones correspondientes.

No uses datos estáticos para simular que una funcionalidad está terminada.

Puedes utilizar datos temporales únicamente durante el desarrollo visual, pero debes identificarlos claramente y sustituirlos por la conexión real antes de considerar terminada la pantalla.

### Estados de interfaz

Implementa correctamente:

- Cargando información.
- Información vacía.
- Error de conexión.
- Error de validación.
- Operación exitosa.
- Botones deshabilitados durante operaciones.
- Confirmaciones antes de acciones importantes.
- Mensajes comprensibles para el usuario.

Evita que un usuario pueda enviar varias veces una misma operación por hacer clic repetidamente.

## 9. Arquitectura y buenas prácticas

Mantén una separación clara de responsabilidades.

### Laravel
- Controladores para recibir y responder solicitudes.
- Servicios cuando exista lógica de integración que convenga separar.
- Form Requests para validaciones.
- Middleware y políticas para autorización.
- Rutas organizadas.
- Respuestas JSON consistentes.
- Manejo apropiado de excepciones.
- Protección de información sensible.

### Vue
- Componentes reutilizables.
- Vistas organizadas por funcionalidad.
- Servicios para consumir la API.
- Tipos e interfaces TypeScript.
- Manejo centralizado de autenticación cuando corresponda.
- Protección de rutas según rol.
- Formularios con validaciones y mensajes claros.

Evita controladores enormes, componentes gigantes, código repetido y lógica de negocio innecesaria en las vistas.

No instales dependencias por comodidad si las herramientas existentes ya resuelven el problema. Si consideras necesaria una nueva biblioteca, justifica brevemente su utilidad.

No agregues una biblioteca de estado, formularios o componentes si no existe una necesidad real.

## 10. Diseño de experiencia de usuario

Quiero una experiencia moderna y fácil de utilizar.

Presta especial atención a:

- Navegación intuitiva.
- Jerarquía visual clara.
- Botones principales fáciles de identificar.
- Formularios ordenados.
- Fotografías de productos atractivas.
- Tarjetas consistentes.
- Tablas administrativas legibles.
- Filtros y buscadores funcionales.
- Indicadores visuales de estados.
- Confirmaciones de operaciones.
- Diseño adaptable a diferentes resoluciones.

No llenes las pantallas de elementos innecesarios. Mantén una apariencia limpia, moderna y coherente con la imagen de referencia.

## 11. Forma de trabajo obligatoria: una pantalla a la vez

Este punto es especialmente importante.

Trabajaremos por etapas para evitar errores y reducir el consumo de recursos.

### ETAPA 0 — Inspección inicial

Antes de escribir código:

1. Inspecciona la estructura del repositorio.
2. Revisa el estado actual del frontend y backend.
3. Identifica las dependencias instaladas.
4. Comprueba cómo se conectan Vue y Laravel.
5. Revisa la autenticación existente.
6. Identifica las rutas, controladores, modelos y servicios existentes.
7. Comprueba cómo se conecta Laravel con PostgreSQL.
8. Identifica los procedimientos almacenados relevantes para las funcionalidades.

Entrega un resumen breve con:
- Qué está implementado.
- Qué falta.
- Qué problemas encontraste.
- Qué archivos se deben modificar para comenzar.

No realices refactorizaciones ni cambios masivos durante esta inspección.

### ETAPA 1 — Preparación visual y estructura

Comprueba que exista una estructura adecuada para trabajar con componentes reutilizables, estilos globales, navegación y servicios de API.

Define los elementos visuales compartidos: colores, tipografía, botones, tarjetas, campos de formulario, iconos y navegación.

No reconstruyas archivos que ya estén correctamente implementados.

### ETAPA 2 — Implementación por pantalla

Para cada pantalla:

1. Analiza qué información necesita.
2. Identifica las tablas, procedimientos, endpoints y permisos relacionados.
3. Revisa qué partes del backend ya existen.
4. Diseña la pantalla respetando la imagen de referencia.
5. Implementa su comportamiento en Vue.
6. Implementa o adapta los endpoints necesarios en Laravel.
7. Conecta la pantalla con la API.
8. Comprueba validaciones, permisos y estados de interfaz.
9. Ejecuta las pruebas pertinentes.
10. Informa qué quedó funcionando y qué falta.

No avances a la siguiente pantalla hasta que la actual esté suficientemente implementada y verificada, o hasta que yo te indique que continuemos.

## 12. Optimización del trabajo y consumo de recursos

Quiero que seas eficiente. No tengo usos ilimitados de Codex.

Por eso:

- Inspecciona antes de modificar.
- No vuelvas a analizar todo el repositorio en cada solicitud si el contexto relevante no ha cambiado.
- Lee solamente los archivos necesarios para la tarea actual.
- Evita repetir explicaciones extensas.
- No generes documentación innecesaria.
- No crees archivos que no se necesitan.
- No repitas código existente.
- No modifiques archivos ajenos a la pantalla en desarrollo.
- No hagas refactorizaciones generales por iniciativa propia.
- No ejecutes comandos repetidos sin justificación.
- No implementes funcionalidades futuras antes de tiempo.
- Agrupa cambios relacionados cuando sea seguro.
- Si puedes solucionar un problema con un cambio pequeño, no hagas una reestructuración completa.

Al finalizar cada tarea, proporciona un resumen corto:

**Implementado:** qué se hizo.

**Archivos modificados:** lista de archivos.

**Verificación:** pruebas realizadas y resultado.

**Pendiente:** lo que todavía falta.

**Siguiente paso:** la próxima tarea recomendada.

No me entregues grandes bloques de código en el chat si ya puedes realizar los cambios directamente en los archivos del repositorio.

## 13. Reglas de seguridad y protección

- No expongas contraseñas, tokens ni credenciales.
- No incluyas secretos en el frontend.
- No permitas acceso a datos de otros clientes.
- Valida los datos recibidos desde el frontend.
- Verifica los permisos en el backend.
- Utiliza transacciones para operaciones que involucren varios cambios relacionados.
- Evita duplicar pedidos, pagos y ventas.
- No confíes en precios, totales o permisos enviados por el navegador: valida y calcula en el backend.
- Protege las operaciones de inventario y caja.
- No desactives validaciones o restricciones para hacer que una prueba pase.

## 14. Instrucción inicial

Por ahora, NO desarrolles todas las pantallas.

Comienza exclusivamente con la **ETAPA 0: INSPECCIÓN INICIAL**.

Analiza el repositorio y la imagen de referencia. Después entrégame un diagnóstico breve y una propuesta de orden de implementación.

Quiero que me indiques cuál pantalla conviene desarrollar primero y por qué, considerando las dependencias entre autenticación, roles, productos, pedidos y backend.

Espera mi autorización antes de comenzar a modificar archivos.

Recuerda: Mordisko debe terminar siendo una aplicación web real, dinámica, segura, conectada a Laravel y PostgreSQL, con una apariencia muy cercana al diseño de referencia.
