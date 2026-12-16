<?php

namespace App\Models;

use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

class Usuario extends Authenticatable
{
    use HasApiTokens;

    // Tabla personalizada de Mordisko
    protected $table = 'usuario';

    // Clave primaria
    protected $primaryKey = 'id_usuario';

    // PostgreSQL genera el identificador automáticamente
    public $incrementing = true;

    protected $keyType = 'int';

    // Nuestra tabla no utiliza created_at y updated_at
    public $timestamps = false;

    // Campos que Laravel puede asignar
    protected $fillable = [
        'nombre_usuario',
        'correo',
        'contrasena_hash',
        'telefono',
        'rol',
        'estado'
    ];

    // Información que nunca debe exponerse en respuestas
    protected $hidden = [
        'contrasena_hash'
    ];

    // Adaptar el campo de contraseña de Mordisko
    public function getAuthPassword(): string
    {
        return $this->contrasena_hash;
    }

    protected function casts(): array
    {
        return [
            'estado' => 'boolean',
            'fecha_registro' => 'datetime'
        ];
    }
}
