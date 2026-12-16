import { getAuthToken, handleUnauthorizedResponse } from './auth'
import type { CartLine } from './cart'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export type RequestedPaymentMethod = 'EFECTIVO' | 'YAPPY'

export interface RegisteredOrder {
  id_pedido: number
  numero_pedido: string
  total: number | null
}

export class OrderApiError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.status = status
  }
}

export async function registerOrder(lines: CartLine[], paymentMethod: RequestedPaymentMethod): Promise<RegisteredOrder> {
  const token = getAuthToken()
  if (!token) throw new OrderApiError('Tu sesión expiró. Inicia sesión nuevamente.', 401)

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}/pedidos`, {
      method: 'POST',
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        detalles: lines.map((line) => ({
          id_producto: line.id_producto,
          cantidad: line.cantidad,
          ingredientes: line.ingredientes.map(({ id_ingrediente, accion, cantidad }) => ({
            id_ingrediente,
            accion,
            cantidad,
          })),
        })),
        metodo_pago_solicitado: paymentMethod,
      }),
    })
  } catch {
    throw new OrderApiError('No pudimos conectar con el servidor. Tu carrito se conservó; inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as {
    success?: boolean
    message?: string
    errors?: Record<string, string[]>
    data?: Partial<RegisteredOrder>
  } | null

  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new OrderApiError('Tu sesión expiró. Inicia sesión nuevamente.', response.status)
  }
  if (!response.ok || !result?.success || !result.data?.id_pedido || !result.data.numero_pedido) {
    const validationMessage = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    const fallback = response.status >= 500
      ? 'No fue posible validar el pedido. Tu carrito se conservó; inténtalo nuevamente.'
      : 'No fue posible registrar el pedido. Revisa tu selección e inténtalo de nuevo.'
    throw new OrderApiError(validationMessage || result?.message || fallback, response.status)
  }

  const total = Number(result.data.total)
  return {
    id_pedido: Number(result.data.id_pedido),
    numero_pedido: String(result.data.numero_pedido),
    total: Number.isFinite(total) ? total : null,
  }
}
