<?php

namespace App\Services;

class OrderCustomizationValidator
{
    /**
     * Validate client customizations against recipe ingredients and current add-on eligibility.
     *
     * @param  array<int, array<string, mixed>>  $details
     * @param  array<int, array<int, string|int|float>>  $recipeAmountsByProduct
     * @param  array<int, array<int, bool>>  $eligibleAdditionsByProduct
     * @return array<string, string>
     */
    public function validate(
        array $details,
        array $recipeAmountsByProduct,
        array $eligibleAdditionsByProduct,
    ): array {
        $errors = [];

        foreach ($details as $detailIndex => $detail) {
            $productId = (int) $detail['id_producto'];
            $seenIngredientIds = [];

            foreach ($detail['ingredientes'] ?? [] as $customizationIndex => $customization) {
                $ingredientId = (int) $customization['id_ingrediente'];
                $path = "detalles.{$detailIndex}.ingredientes.{$customizationIndex}";

                if (isset($seenIngredientIds[$ingredientId])) {
                    $errors["{$path}.id_ingrediente"] = 'No repitas un ingrediente en las modificaciones del mismo producto.';

                    continue;
                }

                $seenIngredientIds[$ingredientId] = true;
                $recipeAmount = $recipeAmountsByProduct[$productId][$ingredientId] ?? null;

                if ($recipeAmount === null) {
                    $errors["{$path}.id_ingrediente"] = 'Ese ingrediente no forma parte de la receta de este producto.';

                    continue;
                }

                if ($customization['accion'] === 'AGREGAR'
                    && ! ($eligibleAdditionsByProduct[$productId][$ingredientId] ?? false)) {
                    $errors["{$path}.id_ingrediente"] = 'Ese ingrediente no tiene disponibilidad adicional para este producto.';

                    continue;
                }

                if ($customization['accion'] === 'QUITAR'
                    && $this->toMilliunits($customization['cantidad']) !== $this->toMilliunits($recipeAmount)) {
                    $errors["{$path}.cantidad"] = 'La cantidad retirada debe corresponder a la porción incluida en la receta.';
                }
            }
        }

        return $errors;
    }

    private function toMilliunits(string|int|float $amount): int
    {
        return (int) round((float) $amount * 1000);
    }
}
