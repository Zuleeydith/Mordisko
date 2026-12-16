<?php

namespace Tests\Feature;

use App\Models\Usuario;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Routing\Middleware\ThrottleRequests;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class UserRoleManagementTest extends TestCase
{
    private int $userSequence = 0;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'database.default' => 'sqlite',
            'database.connections.sqlite.database' => ':memory:',
        ]);
        DB::purge('sqlite');
        DB::setDefaultConnection('sqlite');

        Schema::connection('sqlite')->create('usuario', function (Blueprint $table): void {
            $table->bigIncrements('id_usuario');
            $table->string('nombre_usuario', 100);
            $table->string('correo', 254)->unique();
            $table->string('contrasena_hash');
            $table->string('telefono', 20)->nullable();
            $table->string('rol', 20);
            $table->boolean('estado')->default(true);
            $table->timestampTz('fecha_registro')->useCurrent();
        });

        Schema::connection('sqlite')->create('personal_access_tokens', function (Blueprint $table): void {
            $table->id();
            $table->morphs('tokenable');
            $table->text('name');
            $table->string('token', 64)->unique();
            $table->text('abilities')->nullable();
            $table->timestamp('last_used_at')->nullable();
            $table->timestamp('expires_at')->nullable()->index();
            $table->timestamps();
        });
    }

    public function test_public_registration_always_assigns_client_role_even_when_role_is_sent(): void
    {
        $this->withoutMiddleware(ThrottleRequests::class);

        foreach (['CLIENTE', 'EMPLEADO', 'ADMINISTRADOR'] as $index => $attemptedRole) {
            $email = 'registro'.$index.'@example.test';
            $response = $this->postJson('/api/register', [
                'nombre_usuario' => 'Cuenta '.$index,
                'correo' => $email,
                'telefono' => '60000000',
                'contrasena' => 'password-segura',
                'rol' => $attemptedRole,
            ]);

            $response->assertCreated()->assertJsonPath('data.usuario.rol', 'CLIENTE');
            $this->assertDatabaseHas('usuario', ['correo' => $email, 'rol' => 'CLIENTE']);
        }
    }

    public function test_user_list_and_role_updates_require_an_active_administrator(): void
    {
        $client = $this->makeUser('CLIENTE');
        $employee = $this->makeUser('EMPLEADO');

        $this->getJson('/api/admin/usuarios')->assertUnauthorized();
        $this->patchJson('/api/admin/usuarios/'.$client->id_usuario.'/rol', ['rol' => 'EMPLEADO'])->assertUnauthorized();

        Sanctum::actingAs($client);
        $this->getJson('/api/admin/usuarios')->assertForbidden();
        $this->patchJson('/api/admin/usuarios/'.$employee->id_usuario.'/rol', ['rol' => 'CLIENTE'])->assertForbidden();

        Sanctum::actingAs($employee);
        $this->getJson('/api/admin/usuarios')->assertForbidden();
        $this->patchJson('/api/admin/usuarios/'.$client->id_usuario.'/rol', ['rol' => 'EMPLEADO'])->assertForbidden();
    }

    public function test_administrator_can_search_filter_and_page_safe_user_fields(): void
    {
        $administrator = $this->makeUser('ADMINISTRADOR');
        $this->makeUser('CLIENTE', 'Ana Pérez', 'ana@example.test');
        $this->makeUser('CLIENTE', 'Ana Medina', 'ana.medina@example.test');
        $this->makeUser('EMPLEADO', 'Otro usuario', 'otro@example.test');
        Sanctum::actingAs($administrator);

        $this->getJson('/api/admin/usuarios?q=ana&rol=CLIENTE&per_page=1')
            ->assertOk()
            ->assertJsonPath('meta.total_filtrado', 2)
            ->assertJsonPath('meta.paginas', 2)
            ->assertJsonPath('data.0.rol', 'CLIENTE')
            ->assertJsonMissingPath('data.0.contrasena_hash')
            ->assertJsonMissingPath('data.0.telefono');
    }

    public function test_administrator_can_change_roles_in_each_supported_direction_and_sessions_are_revoked(): void
    {
        $administrator = $this->makeUser('ADMINISTRADOR');
        Sanctum::actingAs($administrator);

        $transitions = [
            ['CLIENTE', 'EMPLEADO'],
            ['CLIENTE', 'ADMINISTRADOR'],
            ['EMPLEADO', 'CLIENTE'],
            ['EMPLEADO', 'ADMINISTRADOR'],
            ['ADMINISTRADOR', 'EMPLEADO'],
            ['ADMINISTRADOR', 'CLIENTE'],
        ];

        foreach ($transitions as $index => [$oldRole, $newRole]) {
            $target = $this->makeUser($oldRole, 'Cuenta '.$index, 'cuenta'.$index.'@example.test');
            $target->createToken('sesion-anterior');

            $this->patchJson('/api/admin/usuarios/'.$target->id_usuario.'/rol', ['rol' => $newRole])
                ->assertOk()
                ->assertJsonPath('data.rol', $newRole);

            $this->assertSame($newRole, $target->fresh()->rol);
            $this->assertDatabaseCount('personal_access_tokens', 0);
        }
    }

    public function test_administrator_cannot_change_own_role_and_invalid_roles_are_rejected(): void
    {
        $administrator = $this->makeUser('ADMINISTRADOR');
        Sanctum::actingAs($administrator);

        $this->patchJson('/api/admin/usuarios/'.$administrator->id_usuario.'/rol', ['rol' => 'EMPLEADO'])
            ->assertUnprocessable()
            ->assertJsonPath('message', 'No puedes cambiar el rol de tu propia cuenta.');

        $target = $this->makeUser('CLIENTE');
        $this->patchJson('/api/admin/usuarios/'.$target->id_usuario.'/rol', ['rol' => 'SUPERADMIN'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('rol');
    }

    public function test_demoting_an_administrator_keeps_another_active_administrator(): void
    {
        $administrator = $this->makeUser('ADMINISTRADOR');
        $targetAdministrator = $this->makeUser('ADMINISTRADOR', 'Otro administrador', 'otro-admin@example.test');
        Sanctum::actingAs($administrator);

        $this->patchJson('/api/admin/usuarios/'.$targetAdministrator->id_usuario.'/rol', ['rol' => 'EMPLEADO'])
            ->assertOk();

        $this->assertSame(1, Usuario::query()->where('rol', 'ADMINISTRADOR')->where('estado', true)->count());
    }

    public function test_inactive_administrator_and_missing_user_cannot_use_role_management(): void
    {
        $inactiveAdministrator = $this->makeUser('ADMINISTRADOR', 'Admin inactivo', null, false);
        $activeAdministrator = $this->makeUser('ADMINISTRADOR', 'Admin activo');
        Sanctum::actingAs($inactiveAdministrator);

        $this->getJson('/api/admin/usuarios')->assertForbidden();

        Sanctum::actingAs($activeAdministrator);
        $this->patchJson('/api/admin/usuarios/9999/rol', ['rol' => 'EMPLEADO'])->assertNotFound();
    }

    private function makeUser(string $role, string $name = 'Cuenta de prueba', ?string $email = null, bool $active = true): Usuario
    {
        $this->userSequence++;
        $email ??= 'test'.$this->userSequence.'@example.test';

        return Usuario::query()->create([
            'nombre_usuario' => $name,
            'correo' => $email,
            'contrasena_hash' => bcrypt('password-segura'),
            'telefono' => null,
            'rol' => $role,
            'estado' => $active,
        ]);
    }
}
