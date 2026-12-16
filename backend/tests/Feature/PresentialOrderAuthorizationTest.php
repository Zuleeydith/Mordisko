<?php

namespace Tests\Feature;

use App\Models\Usuario;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class PresentialOrderAuthorizationTest extends TestCase
{
    public function test_unauthenticated_user_cannot_register_a_presential_order(): void
    {
        $this->postJson('/api/pedidos/presenciales')
            ->assertUnauthorized();
    }

    public function test_client_cannot_register_a_presential_order(): void
    {
        Sanctum::actingAs($this->userWithRole('CLIENTE'));

        $this->postJson('/api/pedidos/presenciales')
            ->assertForbidden();
    }

    public function test_employee_reaches_request_validation_without_registering(): void
    {
        Sanctum::actingAs($this->userWithRole('EMPLEADO'));

        $this->postJson('/api/pedidos/presenciales')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['nombre_cliente', 'metodo_pago', 'detalles']);
    }

    public function test_administrator_reaches_request_validation_without_registering(): void
    {
        Sanctum::actingAs($this->userWithRole('ADMINISTRADOR'));

        $this->postJson('/api/pedidos/presenciales')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['nombre_cliente', 'metodo_pago', 'detalles']);
    }

    private function userWithRole(string $role): Usuario
    {
        $user = new Usuario;
        $user->forceFill([
            'id_usuario' => 1,
            'rol' => $role,
            'estado' => true,
        ]);

        return $user;
    }
}
