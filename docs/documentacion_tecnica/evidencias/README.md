# Evidencias para el informe y la defensa

Esta lista propone capturas que el equipo debe obtener manualmente desde una instancia de pruebas. No se generaron capturas ficticias. Usar datos controlados y cuentas autorizadas de prueba; ocultar correos, teléfonos, tokens y cualquier dato personal. No efectuar cobros, ventas, reservas ni cambios de caja/inventario en producción.

## Pantallas sugeridas

1. Inicio de sesión y registro: `LoginView.vue`, `RegisterView.vue`.
2. Menú y detalle/personalización: `MenuView.vue`, `ProductDetailView.vue`.
3. Carrito y confirmación antes de enviar: `CartView.vue`, `ConfirmOrderView.vue`.
4. Historial, seguimiento y detalle: `MyOrdersView.vue`, `OrderHistoryView.vue`, `OrderTrackingView.vue`, `OrderDetailView.vue`.
5. Gestión staff con estados y filtros: `StaffOrdersView.vue`.
6. Registro presencial, usando entorno de datos controlados: `PresentialOrderView.vue`.
7. Gestión de productos e inventario: `AdminProductsView.vue`, `AdminInventoryView.vue`.
8. Usuarios: `AdminUsersView.vue`.
9. Caja: `CashManagementView.vue`.
10. Reportes: `ReportsView.vue`.
11. Notificaciones y dashboard: `NotificationsView.vue`, `AdminDashboardView.vue`.

Indicar para cada imagen el rol, fecha, escenario y si se trata de ambiente de desarrollo. No mostrar operaciones incompletas como si fueran éxito.

## Capturas de implementación

- Rutas/roles: `backend/routes/api.php` y `backend/app/Http/Middleware/VerificarRol.php`.
- Controlador de pedido web: `backend/app/Http/Controllers/PedidoController.php`.
- Validador de personalización: `backend/app/Services/OrderCustomizationValidator.php`.
- Cliente HTTP y auth: `frontend/src/services/auth.ts` y `frontend/src/services/orders.ts`.
- Organización/rutas de pantalla: `frontend/src/App.vue`.
- Esquema de tabla y FK: archivos concretos de `database/scripts/Tables/`.
- Procedimiento invocado: archivo correspondiente en `database/scripts/Procedure/`.
- Compose/Dockerfile: `compose.yaml`, `docker/php/Dockerfile`.

Recortar fragmentos relevantes y mantener visible el nombre del archivo; nunca incluir secretos de `.env` ni datos de registros reales.

## Evidencia que aún debe conseguir el equipo

- Confirmar orden reproducible para crear esquema SQL en una base de desarrollo vacía y verificar `database/init`.
- Confirmar con consulta de solo lectura que las rutinas desplegadas coinciden con la última definición SQL, especialmente cierres de caja duplicados.
- Ejecutar pruebas de aceptación con cliente real y conservar preguntas, observaciones y autorización.
- Probar los flujos en ambiente aislado con pedidos/datos sintéticos; documentar versiones de herramientas del equipo.
- Obtener capturas reales de navegador; esta investigación no accedió a una instancia UI para producirlas.
