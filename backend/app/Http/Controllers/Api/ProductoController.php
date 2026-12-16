<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\ProductImageUrl;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class ProductoController extends Controller
{
    /**
     * Consultar todos los productos disponibles del menú.
     */
    public function index()
    {
        try {
            $productos = DB::table('vw_menu_disponible')
                ->orderBy('nombre_producto')
                ->get()
                ->map(function (object $product): object {
                    $product->imagen = ProductImageUrl::toPublicUrl($product->id_producto, $product->imagen);

                    return $product;
                });

            return response()->json([
                'success' => true,
                'message' => 'Productos obtenidos correctamente.',
                'data' => $productos,
                'meta' => [
                    // Expose only whether ordering is open; caja details stay private.
                    'pedidos_habilitados' => DB::table('caja')
                        ->where('estado', 'ABIERTA')
                        ->exists(),
                ],
            ], 200);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No fue posible consultar el menú.',
            ], 500);
        }
    }

    /**
     * Consultar un producto específico.
     */
    public function show(string $id): JsonResponse
    {
        try {
            $producto = DB::table('vw_menu_disponible')
                ->where('id_producto', $id)
                ->first();

            if (! $producto) {
                return response()->json([
                    'success' => false,
                    'message' => 'Producto no encontrado o no disponible.',
                ], 404);
            }

            $producto->imagen = ProductImageUrl::toPublicUrl($producto->id_producto, $producto->imagen);

            $receta = DB::table('producto_ingrediente as pi')
                ->join('ingrediente as i', 'i.id_ingrediente', '=', 'pi.id_ingrediente')
                ->where('pi.id_producto', $id)
                ->orderBy('i.nombre_ingrediente')
                ->get([
                    'i.id_ingrediente',
                    'i.nombre_ingrediente',
                    'i.unidad_medida',
                    'pi.cantidad',
                ])
                ->map(fn (object $ingredient): array => [
                    'id_ingrediente' => (int) $ingredient->id_ingrediente,
                    'nombre_ingrediente' => $ingredient->nombre_ingrediente,
                    'unidad_medida' => $ingredient->unidad_medida,
                    'cantidad' => $ingredient->cantidad,
                    'removable' => true,
                ])
                ->values();

            // Only ingredients already present in this product's recipe are
            // known to be compatible. Inventory quantities remain private.
            $agregables = DB::table('producto_ingrediente as pi')
                ->join('ingrediente as i', 'i.id_ingrediente', '=', 'pi.id_ingrediente')
                ->join('inventario as inv', 'inv.id_ingrediente', '=', 'i.id_ingrediente')
                ->where('pi.id_producto', $id)
                ->where('i.activo', true)
                ->where('i.disponible', true)
                ->whereRaw('(inv.cantidad_actual - inv.cantidad_reservada) > pi.cantidad')
                ->orderBy('i.nombre_ingrediente')
                ->get([
                    'i.id_ingrediente',
                    'i.nombre_ingrediente',
                    'i.unidad_medida',
                ])
                ->map(fn (object $ingredient): array => [
                    'id_ingrediente' => (int) $ingredient->id_ingrediente,
                    'nombre_ingrediente' => $ingredient->nombre_ingrediente,
                    'unidad_medida' => $ingredient->unidad_medida,
                ])
                ->values();

            $producto->ingredientes_receta = $receta;
            $producto->ingredientes_agregables = $agregables;

            return response()->json([
                'success' => true,
                'message' => 'Producto obtenido correctamente.',
                'data' => $producto,
                'meta' => [
                    'pedidos_habilitados' => DB::table('caja')
                        ->where('estado', 'ABIERTA')
                        ->exists(),
                ],
            ], 200);

        } catch (QueryException $e) {
            return response()->json([
                'success' => false,
                'message' => 'No fue posible consultar el producto.',
            ], 500);
        }
    }

    /** Servir archivos del disco público sin depender de que exista el symlink storage:link. */
    public function image(string $id)
    {
        $path = DB::table('producto')->where('id_producto', $id)->value('imagen');
        if (! $path || filter_var($path, FILTER_VALIDATE_URL)) {
            return response()->json(['success' => false, 'message' => 'La imagen no existe.'], 404);
        }

        $path = ltrim(preg_replace('#^/?storage/#', '', $path) ?? $path, '/');
        $disk = Storage::disk('public');
        if (! $disk->exists($path)) {
            return response()->json(['success' => false, 'message' => 'La imagen no está disponible.'], 404);
        }

        return $disk->response($path, null, ['Cache-Control' => 'public, max-age=3600']);
    }
}
