import { getAuthToken, handleUnauthorizedResponse } from './auth'

export type DashboardPeriod = '7d' | '30d' | 'mes'

export interface DashboardData {
  periodo: DashboardPeriod
  actualizado_en: string
  ventas_hoy: { cantidad: number; total: number }
  pedidos_periodo: number
  pedidos_hoy: number
  estados_pedido: Array<{ estado: string; cantidad: number }>
  ventas_por_dia: Array<{ fecha: string; total: number }>
  ventas_por_metodo_pago: Array<{ metodo_pago: string; cantidad_ventas: number; total: number }>
  productos_mas_vendidos: Array<{ id_producto: number; nombre_producto: string; unidades_vendidas: number }>
  caja_actual: null | { id_caja: number; estado: string; monto_inicial: number; fecha_apertura: string }
  ingredientes_stock_bajo: number
}

interface DashboardResponse {
  success: boolean
  message?: string
  data?: DashboardData
}

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export async function getAdminDashboard(period: DashboardPeriod, signal?: AbortSignal): Promise<DashboardData> {
  const token = getAuthToken()
  if (!token) throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}/admin/dashboard?periodo=${period}`, {
      headers: { Accept: 'application/json', Authorization: `Bearer ${token}` },
      signal,
    })
  } catch (error) {
    if (error instanceof DOMException && error.name === 'AbortError') throw error
    throw new Error('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as DashboardResponse | null
  if (handleUnauthorizedResponse(response.status, result?.message)) throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  if (response.status === 403) throw new Error('Tu cuenta no tiene permisos para consultar el panel administrativo.')
  if (!response.ok || !result?.success || !result.data) {
    throw new Error(result?.message || 'No fue posible cargar el resumen administrativo.')
  }
  return result.data
}
