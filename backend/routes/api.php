<?php

use App\Http\Controllers\Api\AdminDashboardController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CajaController;
use App\Http\Controllers\Api\InventarioController;
use App\Http\Controllers\Api\NotificacionController;
use App\Http\Controllers\Api\PagoController;
use App\Http\Controllers\Api\PedidoController;
use App\Http\Controllers\Api\ProductoAdminController;
use App\Http\Controllers\Api\ProductoController;
use App\Http\Controllers\Api\ReporteController;
use App\Http\Controllers\Api\UsuarioAdminController;
use Illuminate\Support\Facades\Route;

// Consultar productos disponibles del menú
Route::get('/productos', [ProductoController::class, 'index']);
Route::get('/productos/{id}/imagen', [ProductoController::class, 'image'])
    ->whereNumber('id')->name('api.productos.imagen');
Route::get('/productos/{id}', [ProductoController::class, 'show'])
    ->whereNumber('id');

// Autenticación
Route::post('/register', [AuthController::class, 'register'])
    ->middleware('throttle:3,1');

Route::post('/login', [AuthController::class, 'login'])
    ->middleware('throttle:5,1');

// Cerrar sesión (requiere autenticación)
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/admin/dashboard', [AdminDashboardController::class, 'index'])
        ->middleware('rol:ADMINISTRADOR');
    Route::prefix('admin')->middleware('rol:ADMINISTRADOR')->group(function () {
        Route::get('/usuarios', [UsuarioAdminController::class, 'index']);
        Route::patch('/usuarios/{id}/rol', [UsuarioAdminController::class, 'updateRole'])->whereNumber('id');
        Route::get('/productos', [ProductoAdminController::class, 'index']);
        Route::post('/productos', [ProductoAdminController::class, 'store']);
        Route::put('/productos/{id}', [ProductoAdminController::class, 'update'])->whereNumber('id');
        Route::patch('/productos/{id}/estado', [ProductoAdminController::class, 'updateStatus'])->whereNumber('id');
        Route::get('/productos/{id}/receta', [ProductoAdminController::class, 'recipe'])->whereNumber('id');
        Route::put('/productos/{id}/receta', [ProductoAdminController::class, 'updateRecipe'])->whereNumber('id');
    });
    Route::post('/pedidos/presenciales', [PedidoController::class, 'storePresential'])
        ->middleware('rol:ADMINISTRADOR,EMPLEADO');
    Route::post('/logout', [AuthController::class, 'logout']);
    // Gestión de pedidos
    Route::post('/pedidos', [PedidoController::class, 'store']);

    Route::get('/pedidos/mis-pedidos', [PedidoController::class, 'misPedidos']);

    Route::get('/pedidos/pendientes', [PedidoController::class, 'pendientes']);

    Route::get('/pedidos/gestion', [PedidoController::class, 'gestion']);

    Route::get('/pedidos/{id}', [PedidoController::class, 'show'])
        ->whereNumber('id');

    Route::post('/pedidos/{id}/aceptar', [PedidoController::class, 'aceptar'])
        ->whereNumber('id');

    Route::post('/pedidos/{id}/rechazar', [PedidoController::class, 'rechazar'])
        ->whereNumber('id');

    Route::put('/pedidos/{id}/estado', [PedidoController::class, 'actualizarEstado'])
        ->whereNumber('id');

    Route::post('/pedidos/{id}/entregar-presencial', [PedidoController::class, 'entregarPresencial'])
        ->whereNumber('id');

    // Control de pagos
    Route::get('/pagos/pendientes', [PagoController::class, 'pendientes']);

    Route::get('/pagos/{id}', [PagoController::class, 'show'])
        ->whereNumber('id');

    Route::post('/pagos/{id}/confirmar', [PagoController::class, 'confirmar'])
        ->whereNumber('id');

    // Control de inventario: exclusivo para administración.
    Route::middleware('rol:ADMINISTRADOR')->group(function () {
        Route::get('/inventario', [InventarioController::class, 'index']);

        Route::get('/inventario/stock-bajo', [InventarioController::class, 'stockBajo']);

        Route::get('/inventario/{id}', [InventarioController::class, 'show'])
            ->whereNumber('id');

        Route::post('/ingredientes', [InventarioController::class, 'store']);

        Route::put('/ingredientes/{id}', [InventarioController::class, 'update'])
            ->whereNumber('id');

        Route::post('/inventario/{id}/ajustar', [InventarioController::class, 'ajustar'])
            ->whereNumber('id');

        Route::put('/inventario/{id}/minimo', [InventarioController::class, 'actualizarMinimo'])
            ->whereNumber('id');
    });

    // Control de caja
    Route::get('/caja/actual', [CajaController::class, 'actual']);

    Route::get('/caja', [CajaController::class, 'index']);

    Route::get('/caja/{id}/resumen', [CajaController::class, 'resumen'])
        ->whereNumber('id');

    Route::get('/caja/{id}', [CajaController::class, 'show'])
        ->whereNumber('id');

    Route::post('/caja/abrir', [CajaController::class, 'abrir']);

    Route::post('/caja/{id}/cerrar', [CajaController::class, 'cerrar'])
        ->whereNumber('id');

    // Notificaciones
    Route::get('/notificaciones', [NotificacionController::class, 'index']);

    Route::get('/notificaciones/no-leidas', [NotificacionController::class, 'noLeidas']);

    Route::put('/notificaciones/leer-todas', [NotificacionController::class, 'marcarTodasLeidas']);

    Route::put('/notificaciones/{id}/leer', [NotificacionController::class, 'marcarLeida'])
        ->whereNumber('id');

    // Control de reportes
    Route::get('/reportes/estadisticas', [ReporteController::class, 'estadisticas']);
    Route::get('/reportes', [ReporteController::class, 'index']);

    Route::get('/reportes/historial-ventas', [ReporteController::class, 'historialVentas']);

    Route::get('/reportes/{id}', [ReporteController::class, 'show'])
        ->whereNumber('id');

});
