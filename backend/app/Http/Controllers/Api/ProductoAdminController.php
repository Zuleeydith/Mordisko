<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\ProductImageUrl;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class ProductoAdminController extends Controller
{
    public function index(Request $request)
    {
        $filters = $request->validate([
            'q' => 'nullable|string|max:100',
            'estado' => 'sometimes|in:todos,activos,inactivos',
            'disponibilidad' => 'sometimes|in:todas,disponibles,no_disponibles',
            'orden' => 'sometimes|in:nombre,precio_asc,precio_desc',
            'page' => 'sometimes|integer|min:1',
        ]);

        $query = DB::table('producto')->select(
            'id_producto', 'nombre_producto', 'descripcion', 'precio',
            'activo', 'disponible', 'imagen'
        );

        if (! empty($filters['q'])) {
            $query->whereRaw('LOWER(nombre_producto) LIKE ?', ['%'.mb_strtolower(trim($filters['q'])).'%']);
        }

        if (($filters['estado'] ?? 'todos') === 'activos') {
            $query->where('activo', true);
        } elseif (($filters['estado'] ?? 'todos') === 'inactivos') {
            $query->where('activo', false);
        }

        if (($filters['disponibilidad'] ?? 'todas') === 'disponibles') {
            $query->where('disponible', true);
        } elseif (($filters['disponibilidad'] ?? 'todas') === 'no_disponibles') {
            $query->where('disponible', false);
        }

        match ($filters['orden'] ?? 'nombre') {
            'precio_asc' => $query->orderBy('precio')->orderBy('nombre_producto'),
            'precio_desc' => $query->orderByDesc('precio')->orderBy('nombre_producto'),
            default => $query->orderBy('nombre_producto'),
        };

        $products = $query->paginate(20)->through(function (object $product): object {
            $product->id_producto = (int) $product->id_producto;
            $product->imagen = ProductImageUrl::toPublicUrl($product->id_producto, $product->imagen);

            return $product;
        });

        $counts = DB::table('producto')
            ->selectRaw('COUNT(*) AS total')
            ->selectRaw('COUNT(*) FILTER (WHERE activo = TRUE) AS activos')
            ->selectRaw('COUNT(*) FILTER (WHERE activo = FALSE) AS inactivos')
            ->first();

        return response()->json([
            'success' => true,
            'data' => $products->items(),
            'meta' => [
                'pagina' => $products->currentPage(),
                'paginas' => $products->lastPage(),
                'total_filtrado' => $products->total(),
                'por_pagina' => $products->perPage(),
                'resumen' => [
                    'total' => (int) $counts->total,
                    'activos' => (int) $counts->activos,
                    'inactivos' => (int) $counts->inactivos,
                    'visibles_en_menu' => DB::table('vw_menu_disponible')->count(),
                ],
            ],
        ]);
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'nombre_producto' => 'required|string|max:100',
            'descripcion' => 'nullable|string',
            'precio' => 'required|numeric|gt:0|max:99999999.99',
            'activo' => 'sometimes|boolean',
            'disponible' => 'sometimes|boolean',
            'imagen' => 'nullable|image|mimes:jpg,jpeg,png,webp|max:5120',
        ]);
        $data['nombre_producto'] = trim($data['nombre_producto']);
        if ($data['nombre_producto'] === '') {
            return response()->json(['success' => false, 'message' => 'El nombre del producto es obligatorio.'], 422);
        }

        $storedImage = $this->storeImage($request);
        if ($request->hasFile('imagen') && ! $storedImage) {
            return response()->json(['success' => false, 'message' => 'No se pudo guardar la fotografía.'], 500);
        }

        try {
            $id = DB::table('producto')->insertGetId([
                'nombre_producto' => $data['nombre_producto'],
                'descripcion' => $data['descripcion'] ?? null,
                'precio' => $data['precio'],
                'activo' => $data['activo'] ?? true,
                'disponible' => $data['disponible'] ?? true,
                'imagen' => $storedImage,
            ], 'id_producto');
        } catch (QueryException $exception) {
            if ($storedImage) {
                Storage::disk('public')->delete($storedImage);
            }
            report($exception);

            return response()->json(['success' => false, 'message' => 'No se pudo registrar el producto.'], 500);
        }

        return response()->json([
            'success' => true,
            'message' => 'Producto registrado correctamente.',
            'data' => $this->findProduct($id),
        ], 201);
    }

    public function update(Request $request, int $id)
    {
        $exists = DB::table('producto')->where('id_producto', $id)->exists();
        if (! $exists) {
            return response()->json(['success' => false, 'message' => 'El producto no existe.'], 404);
        }

        $data = $request->validate([
            'nombre_producto' => 'sometimes|required|string|max:100',
            'descripcion' => 'sometimes|nullable|string',
            'precio' => 'sometimes|required|numeric|gt:0|max:99999999.99',
            'activo' => 'sometimes|boolean',
            'disponible' => 'sometimes|boolean',
            'imagen' => 'nullable|image|mimes:jpg,jpeg,png,webp|max:5120',
        ]);
        if (! $data && ! $request->hasFile('imagen')) {
            return response()->json(['success' => false, 'message' => 'No hay cambios para guardar.'], 422);
        }
        if (array_key_exists('nombre_producto', $data)) {
            $data['nombre_producto'] = trim($data['nombre_producto']);
            if ($data['nombre_producto'] === '') {
                return response()->json(['success' => false, 'message' => 'El nombre del producto es obligatorio.'], 422);
            }
        }

        $newImage = $this->storeImage($request);
        if ($request->hasFile('imagen') && ! $newImage) {
            return response()->json(['success' => false, 'message' => 'No se pudo guardar la fotografía.'], 500);
        }
        if ($request->hasFile('imagen')) {
            $data['imagen'] = $newImage;
        }

        try {
            DB::table('producto')->where('id_producto', $id)->update($data);
        } catch (QueryException $exception) {
            if ($newImage) {
                Storage::disk('public')->delete($newImage);
            }
            report($exception);

            return response()->json(['success' => false, 'message' => 'No se pudieron guardar los cambios del producto.'], 500);
        }

        return response()->json([
            'success' => true,
            'message' => 'Producto actualizado correctamente.',
            'data' => $this->findProduct($id),
        ]);
    }

    public function updateStatus(Request $request, int $id)
    {
        $data = $request->validate(['activo' => 'required|boolean']);
        $updated = DB::table('producto')->where('id_producto', $id)->update(['activo' => $data['activo']]);
        if (! $updated && ! DB::table('producto')->where('id_producto', $id)->exists()) {
            return response()->json(['success' => false, 'message' => 'El producto no existe.'], 404);
        }

        return response()->json([
            'success' => true,
            'message' => $data['activo'] ? 'Producto activado correctamente.' : 'Producto desactivado correctamente.',
            'data' => $this->findProduct($id),
        ]);
    }

    public function recipe(int $id)
    {
        if (! DB::table('producto')->where('id_producto', $id)->exists()) {
            return response()->json(['success' => false, 'message' => 'El producto no existe.'], 404);
        }

        $recipe = DB::table('producto_ingrediente as pi')
            ->join('ingrediente as i', 'i.id_ingrediente', '=', 'pi.id_ingrediente')
            ->where('pi.id_producto', $id)
            ->orderBy('i.nombre_ingrediente')
            ->get(['i.id_ingrediente', 'i.nombre_ingrediente', 'i.unidad_medida', 'i.activo', 'pi.cantidad']);

        $ingredients = DB::table('ingrediente')
            ->orderBy('nombre_ingrediente')
            ->get(['id_ingrediente', 'nombre_ingrediente', 'unidad_medida', 'activo', 'disponible']);

        return response()->json(['success' => true, 'data' => ['receta' => $recipe, 'ingredientes' => $ingredients]]);
    }

    public function updateRecipe(Request $request, int $id)
    {
        if (! DB::table('producto')->where('id_producto', $id)->exists()) {
            return response()->json(['success' => false, 'message' => 'El producto no existe.'], 404);
        }

        $data = $request->validate([
            'ingredientes' => 'present|array',
            'ingredientes.*.id_ingrediente' => ['required', 'integer', 'distinct', Rule::exists('ingrediente', 'id_ingrediente')],
            'ingredientes.*.cantidad' => 'required|numeric|gt:0|max:9999999.999',
        ]);

        $existingIds = DB::table('producto_ingrediente')
            ->where('id_producto', $id)
            ->pluck('id_ingrediente')
            ->map(fn ($ingredientId) => (int) $ingredientId);
        $newIds = collect($data['ingredientes'])
            ->pluck('id_ingrediente')
            ->map(fn ($ingredientId) => (int) $ingredientId)
            ->diff($existingIds);
        if ($newIds->isNotEmpty() && DB::table('ingrediente')
            ->whereIn('id_ingrediente', $newIds)
            ->where(fn ($query) => $query->where('activo', false)->orWhere('disponible', false))
            ->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'No se pueden agregar ingredientes inactivos o no disponibles a la receta.',
            ], 422);
        }

        DB::transaction(function () use ($id, $data): void {
            DB::table('producto_ingrediente')->where('id_producto', $id)->delete();
            if (! empty($data['ingredientes'])) {
                $rows = array_map(fn (array $item): array => [
                    'id_producto' => $id,
                    'id_ingrediente' => $item['id_ingrediente'],
                    'cantidad' => $item['cantidad'],
                ], $data['ingredientes']);
                DB::table('producto_ingrediente')->insert($rows);
            }
        });

        return $this->recipe($id);
    }

    private function findProduct(int $id): ?object
    {
        $product = DB::table('producto')->where('id_producto', $id)->first([
            'id_producto', 'nombre_producto', 'descripcion', 'precio', 'activo', 'disponible', 'imagen',
        ]);
        if ($product) {
            $product->imagen = ProductImageUrl::toPublicUrl($id, $product->imagen);
        }

        return $product;
    }

    private function storeImage(Request $request): ?string
    {
        if (! $request->hasFile('imagen')) {
            return null;
        }

        return $request->file('imagen')->store('productos', 'public') ?: null;
    }
}
