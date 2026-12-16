<?php

namespace App\Services;

class ProductImageUrl
{
    /**
     * Return a public URL for a product image and version it when its stored reference changes.
     */
    public static function toPublicUrl(int|string $productId, ?string $image): ?string
    {
        if (! $image) {
            return null;
        }

        if (filter_var($image, FILTER_VALIDATE_URL)) {
            return $image;
        }

        return route('api.productos.imagen', [
            'id' => $productId,
            'v' => substr(hash('sha256', $image), 0, 12),
        ]);
    }
}
