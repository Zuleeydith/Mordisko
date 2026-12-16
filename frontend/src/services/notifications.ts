import { getAuthToken, handleUnauthorizedResponse } from './auth'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export interface NotificationRecord {
  id_notificacion: number
  id_pedido: number | null
  numero_pedido: string | null
  id_ingrediente: number | null
  mensaje: string
  fecha: string
  leida: boolean
}

export interface NotificationPage {
  items: NotificationRecord[]
  currentPage: number
  lastPage: number
  total: number
}

export class NotificationApiError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.name = 'NotificationApiError'
    this.status = status
  }
}

async function request<T>(path: string, method = 'GET'): Promise<T> {
  const token = getAuthToken()
  if (!token) throw new NotificationApiError('Tu sesión expiró. Inicia sesión nuevamente.', 401)

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}${path}`, {
      method,
      headers: { Accept: 'application/json', Authorization: `Bearer ${token}` },
    })
  } catch {
    throw new NotificationApiError('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as Record<string, unknown> | null
  if (handleUnauthorizedResponse(response.status, typeof result?.message === 'string' ? result.message : undefined)) {
    throw new NotificationApiError('Tu sesión expiró. Inicia sesión nuevamente.', response.status)
  }
  if (!response.ok) {
    const message = typeof result?.mensaje === 'string' ? result.mensaje
      : typeof result?.message === 'string' ? result.message
        : 'No fue posible completar la operación de notificaciones.'
    throw new NotificationApiError(message, response.status)
  }
  return result as T
}

function parsePage(result: unknown): NotificationPage {
  if (!result || typeof result !== 'object') throw new NotificationApiError('El servidor devolvió un formato de notificaciones inesperado.')
  const page = result as { data?: unknown; current_page?: unknown; last_page?: unknown; total?: unknown }
  if (!Array.isArray(page.data)) throw new NotificationApiError('El servidor devolvió un formato de notificaciones inesperado.')
  const items = page.data.map((item) => {
    const row = item as Record<string, unknown>
    return {
      id_notificacion: Number(row.id_notificacion),
      id_pedido: row.id_pedido === null || row.id_pedido === undefined ? null : Number(row.id_pedido),
      numero_pedido: typeof row.numero_pedido === 'string' ? row.numero_pedido : null,
      id_ingrediente: row.id_ingrediente === null || row.id_ingrediente === undefined ? null : Number(row.id_ingrediente),
      mensaje: String(row.mensaje ?? ''),
      fecha: String(row.fecha ?? ''),
      leida: row.leida === true || row.leida === 'true' || row.leida === 1 || row.leida === '1',
    }
  })
  return {
    items,
    currentPage: Number(page.current_page) || 1,
    lastPage: Number(page.last_page) || 1,
    total: Number(page.total) || 0,
  }
}

export type NotificationReadFilter = 'ALL' | 'UNREAD' | 'READ'

export async function getNotifications(page = 1, filter: NotificationReadFilter = 'ALL'): Promise<NotificationPage> {
  const query = new URLSearchParams({ page: String(page) })
  if (filter === 'UNREAD') query.set('leida', '0')
  if (filter === 'READ') query.set('leida', '1')
  return parsePage(await request<unknown>(`/notificaciones?${query.toString()}`))
}

export async function getUnreadNotifications(): Promise<NotificationPage> {
  return parsePage(await request<unknown>('/notificaciones/no-leidas'))
}

export async function markNotificationRead(id: number): Promise<void> {
  await request(`/notificaciones/${id}/leer`, 'PUT')
}

export async function markAllNotificationsRead(): Promise<void> {
  await request('/notificaciones/leer-todas', 'PUT')
}
