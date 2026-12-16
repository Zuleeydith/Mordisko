<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class NotificacionController extends Controller
{
    // Consultar todas las notificaciones del usuario autenticado.
    public function index(Request $request)
    {
        $filters = $request->validate([
            'leida' => ['sometimes', 'in:0,1'],
        ]);
        $idUsuario = auth()->user()->id_usuario;

        $query = DB::table('notificacion as n')
            ->leftJoin('pedido as p', 'p.id_pedido', '=', 'n.id_pedido')
            ->where('n.id_usuario', $idUsuario)
            ->orderByDesc('n.fecha')
            ->select('n.*', 'p.numero_pedido');

        if (array_key_exists('leida', $filters)) {
            $query->where('n.leida', $filters['leida'] === '1');
        }

        $notificaciones = $query->paginate(15);

        return response()->json($notificaciones);
    }

    // Consultar solamente las notificaciones no leídas.
    public function noLeidas()
    {
        $idUsuario = auth()->user()->id_usuario;

        $notificaciones = DB::table('notificacion as n')
            ->leftJoin('pedido as p', 'p.id_pedido', '=', 'n.id_pedido')
            ->where('n.id_usuario', $idUsuario)
            ->where('n.leida', false)
            ->orderByDesc('n.fecha')
            ->select('n.*', 'p.numero_pedido')
            ->paginate(15);

        return response()->json($notificaciones);
    }

    // Marcar una notificación como leída.
    public function marcarLeida($id)
    {
        $idUsuario = auth()->user()->id_usuario;

        $notificacion = DB::table('notificacion')
            ->where('id_notificacion', $id)
            ->where('id_usuario', $idUsuario)
            ->first();

        if (! $notificacion) {
            return response()->json([
                'mensaje' => 'Notificación no encontrada.',
            ], 404);
        }

        if (! $notificacion->leida) {
            DB::table('notificacion')
                ->where('id_notificacion', $id)
                ->where('id_usuario', $idUsuario)
                ->update(['leida' => true]);
        }

        return response()->json([
            'mensaje' => 'Notificación marcada como leída.',
        ]);
    }

    // Marcar todas las notificaciones como leídas.
    public function marcarTodasLeidas()
    {
        $idUsuario = auth()->user()->id_usuario;

        $cantidad = DB::table('notificacion')
            ->where('id_usuario', $idUsuario)
            ->where('leida', false)
            ->update(['leida' => true]);

        return response()->json([
            'mensaje' => 'Notificaciones actualizadas correctamente.',
            'cantidad_actualizada' => $cantidad,
        ]);
    }
}
