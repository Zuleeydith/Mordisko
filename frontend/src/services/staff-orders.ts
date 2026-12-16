import { getAuthToken, handleUnauthorizedResponse } from './auth'
import type { OrderCustomization, OrderStatus } from './customer-orders'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export type StaffOrderFilter = 'todos' | OrderStatus
export type PaymentMethod = 'EFECTIVO' | 'YAPPY'

export interface StaffOrderLine {
  id_detalle: number
  nombre_producto: string
  cantidad: number
  precio_unitario: number | string
  subtotal: number | string
  observaciones: string | null
  personalizaciones: OrderCustomization[]
}

export interface StaffOrder {
  id_pedido: number
  numero_pedido: string
  tipo_pedido: 'PLATAFORMA' | 'PRESENCIAL'
  estado: OrderStatus
  fecha_pedido: string
  total: number | string
  nombre_cliente: string
  id_usuario_registra: number
  nombre_usuario_registra: string | null
  id_pago: number | null
  metodo_pago_solicitado: PaymentMethod | null
  metodo_pago: PaymentMethod | null
  estado_pago: string | null
  monto_pago: number | string | null
  fecha_pago: string | null
  detalles: StaffOrderLine[]
}

export interface StaffOrdersResult {
  items: StaffOrder[]
  page: number
  pages: number
  total: number
  perPage: number
  counts: Record<OrderStatus, number>
}

export class StaffOrdersError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.status = status
  }
}

interface ApiResponse<T> {
  success?: boolean
  message?: string
  errors?: Record<string, string[]>
  data?: T
  meta?: {
    pagina?: number
    paginas?: number
    total?: number
    por_pagina?: number
    contadores?: Partial<Record<OrderStatus, number>>
  }
}

async function request<T>(path: string, init: RequestInit = {}, allowNoData = false): Promise<{ data: T; message: string; meta?: ApiResponse<T>['meta'] }> {
  const token = getAuthToken()
  if (!token) throw new StaffOrdersError('Tu sesión expiró. Inicia sesión nuevamente.', 401)

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}${path}`, {
      ...init,
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${token}`,
        ...(init.body ? { 'Content-Type': 'application/json' } : {}),
        ...init.headers,
      },
    })
  } catch {
    throw new StaffOrdersError('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as ApiResponse<T> | null
  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new StaffOrdersError('Tu sesión expiró. Inicia sesión nuevamente.', response.status)
  }
  if (!response.ok || !result?.success || (!allowNoData && result.data === undefined)) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    const fallback = response.status === 403
      ? 'No tienes permisos para gestionar pedidos.'
      : 'No se pudo completar la operación. Actualiza los pedidos e inténtalo nuevamente.'
    throw new StaffOrdersError(validation || result?.message || fallback, response.status)
  }

  return { data: result.data as T, message: result.message || 'Operación completada.', meta: result.meta }
}

export async function getStaffOrders(
  filter: StaffOrderFilter,
  search: string,
  page: number,
  signal?: AbortSignal,
): Promise<StaffOrdersResult> {
  const params = new URLSearchParams({ estado: filter, q: search.trim(), page: String(page) })
  const result = await request<StaffOrder[]>(`/pedidos/gestion?${params}`, { signal })
  const counts = result.data
  const metadata = result.meta
  return {
    items: counts,
    page: metadata?.pagina ?? 1,
    pages: metadata?.paginas ?? 1,
    total: metadata?.total ?? counts.length,
    perPage: metadata?.por_pagina ?? 20,
    counts: {
      RECIBIDO: metadata?.contadores?.RECIBIDO ?? 0,
      EN_PREPARACION: metadata?.contadores?.EN_PREPARACION ?? 0,
      LISTO: metadata?.contadores?.LISTO ?? 0,
      ENTREGADO: metadata?.contadores?.ENTREGADO ?? 0,
      CANCELADO: metadata?.contadores?.CANCELADO ?? 0,
    },
  }
}

async function mutate(path: string, method: string, body?: Record<string, string>): Promise<string> {
  const result = await request<null>(path, {
    method,
    ...(body ? { body: JSON.stringify(body) } : {}),
  }, true)
  return result.message
}

export function acceptStaffOrder(id: number): Promise<string> {
  return mutate(`/pedidos/${id}/aceptar`, 'POST')
}

export function rejectStaffOrder(id: number, motivo: string): Promise<string> {
  return mutate(`/pedidos/${id}/rechazar`, 'POST', { motivo })
}

export function markStaffOrderReady(id: number): Promise<string> {
  return mutate(`/pedidos/${id}/estado`, 'PUT', { nuevo_estado: 'LISTO' })
}

export function confirmStaffOrderPayment(idPago: number, metodoPago: PaymentMethod): Promise<string> {
  return mutate(`/pagos/${idPago}/confirmar`, 'POST', { metodo_pago: metodoPago })
}

export function deliverInPersonOrder(id: number): Promise<string> {
  return mutate(`/pedidos/${id}/entregar-presencial`, 'POST')
}
