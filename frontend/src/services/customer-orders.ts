import { getAuthToken, handleUnauthorizedResponse } from './auth'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export type OrderStatus = 'RECIBIDO' | 'EN_PREPARACION' | 'LISTO' | 'ENTREGADO' | 'CANCELADO'

export interface OrderCustomization {
  id_ingrediente: number
  nombre_ingrediente: string | null
  accion: 'AGREGAR' | 'QUITAR'
  cantidad: number | string
}

export interface CustomerOrderLine {
  id_detalle: number
  nombre_producto: string
  cantidad: number
  precio_unitario: number | string
  subtotal: number | string
  observaciones: string | null
  personalizaciones: OrderCustomization[]
}

export interface CustomerOrder {
  id_pedido: number
  numero_pedido: string
  estado: OrderStatus
  fecha_pedido: string
  total: number | string
  tipo_pedido: string
  metodo_pago_solicitado: 'EFECTIVO' | 'YAPPY' | null
  estado_pago: string | null
  detalles: CustomerOrderLine[]
}

export interface OrderHistoryEvent {
  estado_anterior: OrderStatus | null
  estado_actual: OrderStatus
  fecha: string
}

export class CustomerOrdersError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.status = status
  }
}

async function request<T>(path: string): Promise<T> {
  const token = getAuthToken()
  if (!token) throw new CustomerOrdersError('Tu sesión expiró. Inicia sesión nuevamente.', 401)
  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}${path}`, {
      headers: { Accept: 'application/json', Authorization: `Bearer ${token}` },
    })
  } catch {
    throw new CustomerOrdersError('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }
  const result = await response.json().catch(() => null) as { success?: boolean; message?: string; data?: T } | null
  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new CustomerOrdersError('Tu sesión expiró. Inicia sesión nuevamente.', response.status)
  }
  if (!response.ok || !result?.success || result.data === undefined) {
    throw new CustomerOrdersError(result?.message || 'No fue posible cargar tus pedidos.', response.status)
  }
  return result.data
}

export function getMyOrders(): Promise<CustomerOrder[]> {
  return request<CustomerOrder[]>('/pedidos/mis-pedidos')
}

export async function getMyOrder(id: number): Promise<{ pedido: CustomerOrder; detalles: CustomerOrderLine[]; historial: OrderHistoryEvent[] }> {
  return request<{ pedido: CustomerOrder; detalles: CustomerOrderLine[]; historial: OrderHistoryEvent[] }>(`/pedidos/${id}`)
}
