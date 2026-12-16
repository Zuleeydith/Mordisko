import { getAuthToken, handleUnauthorizedResponse } from './auth'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export interface CashRegister {
  id_caja: number
  monto_inicial: number | string
  monto_final: number | string | null
  fecha_apertura: string
  fecha_cierre: string | null
  estado: 'ABIERTA' | 'CERRADA'
}

export interface DailyCashReport {
  id_reporte?: number
  id_caja?: number
  cantidad_pedidos: number | string
  total_efectivo: number | string
  total_yappy: number | string
  total_ventas: number | string
  fecha: string
}

export interface CashSummary {
  caja: CashRegister
  cantidad_pedidos: number | string
  total_efectivo: number | string
  total_yappy: number | string
  total_ventas: number | string
  reporte_diario: DailyCashReport | null
}

interface ApiEnvelope<T> {
  success?: boolean
  message?: string
  errors?: Record<string, string[]>
  data?: T
}

export class CashManagementError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.status = status
  }
}

async function request<T>(path: string, init: RequestInit = {}): Promise<{ data: T; message: string }> {
  const token = getAuthToken()
  if (!token) throw new CashManagementError('Tu sesión expiró. Inicia sesión nuevamente.', 401)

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
    throw new CashManagementError('No pudimos conectar con Laravel. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as ApiEnvelope<T> | null
  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new CashManagementError('Tu sesión expiró. Inicia sesión nuevamente.', response.status)
  }
  if (!response.ok || !result?.success || result.data === undefined) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    throw new CashManagementError(validation || result?.message || 'No fue posible completar la operación.', response.status)
  }
  return { data: result.data, message: result.message || '' }
}

export async function getCurrentCash(): Promise<CashRegister | null> {
  return (await request<CashRegister | null>('/caja/actual')).data
}

export async function getCashHistory(): Promise<CashRegister[]> {
  return (await request<CashRegister[]>('/caja')).data
}

export async function getCashSummary(id: number): Promise<CashSummary> {
  return (await request<CashSummary>(`/caja/${id}/resumen`)).data
}

export async function openCash(montoInicial: number): Promise<{ cash: CashRegister; message: string }> {
  const result = await request<CashRegister>('/caja/abrir', {
    method: 'POST',
    body: JSON.stringify({ monto_inicial: montoInicial }),
  })
  return { cash: result.data, message: result.message }
}

export async function closeCash(id: number, montoFinal: number): Promise<{ cash: CashRegister; report: DailyCashReport | null; message: string }> {
  const result = await request<{ caja: CashRegister; reporte_diario: DailyCashReport | null }>(`/caja/${id}/cerrar`, {
    method: 'POST',
    body: JSON.stringify({ monto_final: montoFinal }),
  })
  return { cash: result.data.caja, report: result.data.reporte_diario, message: result.message }
}
