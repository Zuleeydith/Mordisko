import { getAuthToken, handleUnauthorizedResponse } from './auth'

export type ReportsPeriod = 'hoy' | '7d' | '30d' | 'mes' | 'mes_anterior' | 'anio' | 'personalizado'
export interface ReportsFilters { periodo: ReportsPeriod; desde?: string; hasta?: string }
export interface ReportStatistics {
  periodo: ReportsPeriod
  desde: string
  hasta: string
  actualizado_en: string
  ventas: { cantidad: number; total: number; ticket_promedio: number }
  pedidos: {
    registrados: number
    estados_actuales: Array<{ estado: string; cantidad: number }>
    entregados_en_periodo: number
    cancelados_en_periodo: number
  }
  ventas_por_periodo: Array<{ etiqueta: string; total: number }>
  ventas_por_metodo_pago: Array<{ metodo_pago: string; cantidad_ventas: number; total: number }>
  productos_mas_vendidos: Array<{ id_producto: number; nombre_producto: string; unidades_vendidas: number; ingresos: number }>
}
export interface DailyCashReport {
  id_caja: number; fecha_apertura: string; fecha_cierre: string; monto_inicial: number | string
  monto_final: number | string | null; cantidad_pedidos: number | string; total_efectivo: number | string
  total_yappy: number | string; total_ventas: number | string; pedidos_pendientes: number | string
}
interface ApiResponse<T> { success: boolean; message?: string; data?: T; errors?: Record<string, string[]> }

const apiBase = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

async function get<T>(path: string, signal?: AbortSignal): Promise<T> {
  const token = getAuthToken()
  if (!token) throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  let response: Response
  try {
    response = await fetch(`${apiBase}${path}`, { headers: { Accept: 'application/json', Authorization: `Bearer ${token}` }, signal })
  } catch (cause) {
    if (cause instanceof DOMException && cause.name === 'AbortError') throw cause
    throw new Error('No pudimos conectar con el servidor. Inténtalo de nuevo.')
  }
  const result = await response.json().catch(() => null) as ApiResponse<T> | null
  if (handleUnauthorizedResponse(response.status, result?.message)) throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  if (response.status === 403) throw new Error('Tu cuenta no tiene permisos para consultar los reportes.')
  if (!response.ok || !result?.success || result.data === undefined) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    throw new Error(validation || result?.message || 'No fue posible cargar la información.')
  }
  return result.data
}

function query(filters: ReportsFilters): string {
  const params = new URLSearchParams({ periodo: filters.periodo })
  if (filters.periodo === 'personalizado') {
    if (filters.desde) params.set('desde', filters.desde)
    if (filters.hasta) params.set('hasta', filters.hasta)
  }
  return params.toString()
}

export function getReportStatistics(filters: ReportsFilters, signal?: AbortSignal) {
  return get<ReportStatistics>(`/reportes/estadisticas?${query(filters)}`, signal)
}

export function getDailyCashReports(filters: ReportsFilters, signal?: AbortSignal) {
  const params = new URLSearchParams()
  if (filters.desde) params.set('desde', filters.desde)
  if (filters.hasta) params.set('hasta', filters.hasta)
  return get<DailyCashReport[]>(`/reportes${params.size ? `?${params.toString()}` : ''}`, signal)
}
