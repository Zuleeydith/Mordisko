import { getAuthToken, handleUnauthorizedResponse } from './auth'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export type PresentialPaymentMethod = 'EFECTIVO' | 'YAPPY'

export interface PresentialOrderInput {
  nombre_cliente: string
  metodo_pago: PresentialPaymentMethod
  detalles: Array<{ id_producto: number; cantidad: number }>
}

export interface RegisteredPresentialOrder {
  id_pedido: number
  numero_pedido: string
  tipo_pedido: 'PRESENCIAL'
  estado: string
  fecha_pedido: string
  total: number | string
  metodo_pago: PresentialPaymentMethod | null
  estado_pago: string | null
  monto_pago: number | string | null
}

interface ApiResponse {
  success?: boolean
  message?: string
  errors?: Record<string, string[]>
  data?: RegisteredPresentialOrder
}

export class PresentialOrderError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.status = status
  }
}

export async function registerPresentialOrder(
  input: PresentialOrderInput,
  idempotencyKey: string,
): Promise<RegisteredPresentialOrder> {
  const token = getAuthToken()
  if (!token) throw new PresentialOrderError('Tu sesión expiró. Inicia sesión nuevamente.', 401)

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}/pedidos/presenciales`, {
      method: 'POST',
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
        'Idempotency-Key': idempotencyKey,
      },
      body: JSON.stringify(input),
    })
  } catch {
    throw new PresentialOrderError('No pudimos conectar con el servidor. Puedes reintentar sin volver a registrar el pedido.')
  }

  const result = await response.json().catch(() => null) as ApiResponse | null
  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new PresentialOrderError('Tu sesión expiró. Inicia sesión nuevamente.', response.status)
  }
  if (!response.ok || !result?.success || !result.data) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    const fallback = response.status === 403
      ? 'Solo una cuenta de administrador puede registrar pedidos presenciales.'
      : 'No se pudo registrar el pedido. Revisa los datos e inténtalo nuevamente.'
    throw new PresentialOrderError(validation || result?.message || fallback, response.status)
  }

  return result.data
}
