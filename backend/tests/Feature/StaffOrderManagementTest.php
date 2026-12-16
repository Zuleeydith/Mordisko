<?php

namespace Tests\Feature;

use App\Models\Usuario;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class StaffOrderManagementTest extends TestCase
{
    public function test_unauthenticated_user_cannot_list_staff_orders(): void
    {
        $this->getJson('/api/pedidos/gestion')->assertUnauthorized();
    }

    public function test_client_cannot_list_staff_orders(): void
    {
        Sanctum::actingAs($this->userWithRole('CLIENTE'));

        $this->getJson('/api/pedidos/gestion')->assertForbidden();
    }

    public function test_staff_order_list_rejects_an_unknown_status_before_querying_orders(): void
    {
        Sanctum::actingAs($this->userWithRole('EMPLEADO'));

        $this->getJson('/api/pedidos/gestion?estado=DESCONOCIDO')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('estado');
    }

    public function test_client_cannot_deliver_an_in_person_order(): void
    {
        Sanctum::actingAs($this->userWithRole('CLIENTE'));

        $this->postJson('/api/pedidos/42/entregar-presencial')->assertForbidden();
    }

    public function test_employee_delivery_calls_the_existing_procedure_with_order_and_user_ids(): void
    {
        Sanctum::actingAs($this->userWithRole('EMPLEADO', 7));

        DB::shouldReceive('statement')
            ->once()
            ->with('CALL public.sp_entregar_pedido_presencial(?, ?)', [42, 7])
            ->andReturnTrue();

        $this->postJson('/api/pedidos/42/entregar-presencial')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('message', 'El pedido presencial se marcó como entregado.');
    }

    private function userWithRole(string $role, int $id = 1): Usuario
    {
        $user = new Usuario;
        $user->forceFill([
            'id_usuario' => $id,
            'rol' => $role,
            'estado' => true,
        ]);

        return $user;
    }
}
