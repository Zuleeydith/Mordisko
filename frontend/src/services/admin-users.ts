import { getAuthToken, handleUnauthorizedResponse } from './auth'

export type ManagedRole = 'CLIENTE' | 'EMPLEADO' | 'ADMINISTRADOR'

export interface ManagedUser {
  id_usuario: number
  nombre_usuario: string
  correo: string
  rol: ManagedRole
  estado: boolean
  fecha_registro: string | null
}

export interface UserListFilters {
  q: string
  rol: 'TODOS' | ManagedRole
  page: number
}

export interface UserListResult {
  items: ManagedUser[]
  page: number
  pages: number
  totalFiltered: number
}

interface ApiResponse<T> {
  success: boolean
  message?: string
  errors?: Record<string, string[]>
  data?: T
  meta?: {
    pagina?: number
    paginas?: number
    total_filtrado?: number
  }
}

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

async function request<T>(path: string, init: RequestInit = {}, signal?: AbortSignal): Promise<ApiResponse<T>> {
  const token = getAuthToken()
  if (!token) {
    throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  }

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}${path}`, {
      ...init,
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${token}`,
        ...init.headers,
      },
      signal,
    })
  } catch (error) {
    if (error instanceof DOMException && error.name === 'AbortError') {
      throw error
    }
    throw new Error('No pudimos conectar con Laravel. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as ApiResponse<T> | null
  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  }
  if (response.status === 403) {
    throw new Error('No tienes permisos para administrar las cuentas de usuario.')
  }
  if (!response.ok || !result?.success) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    throw new Error(validation || result?.message || 'No se pudo completar la operación.')
  }

  return result
}

export async function getManagedUsers(filters: UserListFilters, signal?: AbortSignal): Promise<UserListResult> {
  const params = new URLSearchParams({
    q: filters.q.trim(),
    page: String(filters.page),
    per_page: '15',
  })
  if (filters.rol !== 'TODOS') {
    params.set('rol', filters.rol)
  }

  const result = await request<ManagedUser[]>(`/admin/usuarios?${params}`, {}, signal)
  return {
    items: result.data ?? [],
    page: result.meta?.pagina ?? 1,
    pages: result.meta?.paginas ?? 1,
    totalFiltered: result.meta?.total_filtrado ?? 0,
  }
}

export async function updateManagedUserRole(id: number, rol: ManagedRole): Promise<ManagedUser> {
  const result = await request<ManagedUser>(`/admin/usuarios/${id}/rol`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ rol }),
  })

  if (!result.data) {
    throw new Error('El servidor no devolvió la cuenta actualizada.')
  }
  return result.data
}
