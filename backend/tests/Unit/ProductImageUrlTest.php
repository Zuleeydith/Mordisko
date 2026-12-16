<?php

namespace Tests\Unit;

use App\Services\ProductImageUrl;
use Tests\TestCase;

class ProductImageUrlTest extends TestCase
{
    public function test_it_returns_null_when_a_product_has_no_image(): void
    {
        $this->assertNull(ProductImageUrl::toPublicUrl(42, null));
    }

    public function test_it_preserves_an_existing_external_image_url(): void
    {
        $imageUrl = 'https://images.example.test/product.jpg';

        $this->assertSame($imageUrl, ProductImageUrl::toPublicUrl(42, $imageUrl));
    }

    public function test_it_generates_a_versioned_api_url_for_a_stored_image(): void
    {
        $path = 'productos/photo.jpg';
        $url = ProductImageUrl::toPublicUrl(42, $path);

        $this->assertSame(
            route('api.productos.imagen', [
                'id' => 42,
                'v' => substr(hash('sha256', $path), 0, 12),
            ]),
            $url,
        );
    }
}
