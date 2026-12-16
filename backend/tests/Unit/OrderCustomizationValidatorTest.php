<?php

namespace Tests\Unit;

use App\Services\OrderCustomizationValidator;
use PHPUnit\Framework\TestCase;

class OrderCustomizationValidatorTest extends TestCase
{
    public function test_it_accepts_a_recipe_removal_and_an_available_recipe_extra(): void
    {
        $errors = (new OrderCustomizationValidator)->validate([
            ['id_producto' => 10, 'ingredientes' => [
                ['id_ingrediente' => 20, 'accion' => 'QUITAR', 'cantidad' => 0.125],
                ['id_ingrediente' => 21, 'accion' => 'AGREGAR', 'cantidad' => 0.25],
            ]],
        ], [10 => [20 => '0.125', 21 => '0.300']], [10 => [21 => true]]);

        $this->assertSame([], $errors);
    }

    public function test_it_rejects_an_ingredient_outside_the_product_recipe(): void
    {
        $errors = (new OrderCustomizationValidator)->validate([
            ['id_producto' => 10, 'ingredientes' => [
                ['id_ingrediente' => 99, 'accion' => 'AGREGAR', 'cantidad' => 0.1],
            ]],
        ], [10 => [20 => '0.125']], [10 => [20 => true]]);

        $this->assertArrayHasKey('detalles.0.ingredientes.0.id_ingrediente', $errors);
    }

    public function test_it_rejects_an_extra_that_is_no_longer_available(): void
    {
        $errors = (new OrderCustomizationValidator)->validate([
            ['id_producto' => 10, 'ingredientes' => [
                ['id_ingrediente' => 20, 'accion' => 'AGREGAR', 'cantidad' => 0.1],
            ]],
        ], [10 => [20 => '0.125']], [10 => [20 => false]]);

        $this->assertArrayHasKey('detalles.0.ingredientes.0.id_ingrediente', $errors);
    }

    public function test_it_only_allows_removing_the_recipe_quantity(): void
    {
        $errors = (new OrderCustomizationValidator)->validate([
            ['id_producto' => 10, 'ingredientes' => [
                ['id_ingrediente' => 20, 'accion' => 'QUITAR', 'cantidad' => 0.1],
            ]],
        ], [10 => [20 => '0.125']], [10 => []]);

        $this->assertArrayHasKey('detalles.0.ingredientes.0.cantidad', $errors);
    }

    public function test_it_rejects_duplicate_customizations_for_an_ingredient(): void
    {
        $errors = (new OrderCustomizationValidator)->validate([
            ['id_producto' => 10, 'ingredientes' => [
                ['id_ingrediente' => 20, 'accion' => 'QUITAR', 'cantidad' => 0.125],
                ['id_ingrediente' => 20, 'accion' => 'AGREGAR', 'cantidad' => 0.1],
            ]],
        ], [10 => [20 => '0.125']], [10 => [20 => true]]);

        $this->assertArrayHasKey('detalles.0.ingredientes.1.id_ingrediente', $errors);
    }
}
