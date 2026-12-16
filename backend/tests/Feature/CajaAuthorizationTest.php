<?php

namespace Tests\Feature;

use App\Models\Usuario;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CajaAuthorizationTest extends TestCase
{
    public function test_employee_reaches_close_validation_without_closing_a_cash_register(): void
    {
        Sanctum::actingAs($this->userWithRole('EMPLEADO'));

        $this->postJson('/api/caja/1/cerrar')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('monto_final');
    }

    public function test_administrator_reaches_close_validation_without_closing_a_cash_register(): void
    {
        Sanctum::actingAs($this->userWithRole('ADMINISTRADOR'));

        $this->postJson('/api/caja/1/cerrar')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('monto_final');
    }

    public function test_client_cannot_reach_close_validation(): void
    {
        Sanctum::actingAs($this->userWithRole('CLIENTE'));

        $this->postJson('/api/caja/1/cerrar')
            ->assertForbidden();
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
