import { getAuthToken, handleUnauthorizedResponse } from './auth'

export interface InventoryIngredient {
  id_ingrediente: number
  nombre_ingrediente: string
  unidad_medida: string
  activo: boolean
  disponible: boolean
  id_inventario: number | null
  cantidad_actual: number | string | null
  cantidad_reservada: number | string | null
  cantidad_minima: number | string | null
  cantidad_disponible: number | string
  fecha_actualizacion: string | null
  stock_bajo: boolean
  productos_que_usan: string | null
}

interface InventoryIngredientResponse extends Omit<InventoryIngredient, 'activo' | 'disponible' | 'stock_bajo'> {
  activo: unknown
  disponible: unknown
  stock_bajo: unknown
}

export interface InventoryFilters {
  q: string
  estado: 'todos' | 'disponibles' | 'stock_bajo' | 'agotados'
  administrativo: 'todos' | 'activos' | 'inactivos'
  receta: 'todos' | 'habilitados' | 'no_disponibles'
  page: number
  perPage?: number
}

export interface InventorySummary {
  total: number | string
  activos: number | string
  stock_bajo: number | string
  agotados: number | string
}

export interface InventoryPage {
  items: InventoryIngredient[]
  page: number
  pages: number
  totalFiltered: number
  summary: InventorySummary
}

export interface IngredientForm {
  nombre_ingrediente: string
  unidad_medida: string
  activo: boolean
  disponible: boolean
}

interface ApiResponse<T> {
  success: boolean
  message?: string
  errors?: Record<string, string[]>
  data?: T
  id_ingrediente?: number
  meta?: {
    pagina?: number
    paginas?: number
    total_filtrado?: number
    resumen?: InventorySummary
  }
}

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

function parseDatabaseBoolean(value: unknown): boolean {
  if (typeof value === 'boolean') return value
  if (typeof value === 'number') return value === 1
  return ['true', 't', '1'].includes(String(value).toLowerCase())
}

function normalizeIngredient(item: InventoryIngredientResponse): InventoryIngredient {
  return {
    ...item,
    activo: parseDatabaseBoolean(item.activo),
    disponible: parseDatabaseBoolean(item.disponible),
    stock_bajo: parseDatabaseBoolean(item.stock_bajo),
  }
}

async function request<T>(path: string, init: RequestInit = {}): Promise<ApiResponse<T>> {
  const token = getAuthToken()
  if (!token) throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')

  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}${path}`, {
      ...init,
      headers: { Accept: 'application/json', Authorization: `Bearer ${token}`, ...init.headers },
    })
  } catch {
    throw new Error('No pudimos conectar con Laravel. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as ApiResponse<T> | null
  if (handleUnauthorizedResponse(response.status, result?.message)) {
    throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  }
  if (response.status === 403) throw new Error('Solo una cuenta de administrador puede gestionar el inventario.')
  if (!response.ok || !result?.success) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    throw new Error(validation || result?.message || 'No se pudo completar la operación.')
  }
  return result
}

export async function getAdminInventory(filters: InventoryFilters): Promise<InventoryPage> {
  const params = new URLSearchParams({
    q: filters.q.trim(),
    estado: filters.estado,
    administrativo: filters.administrativo,
    receta: filters.receta,
    page: String(filters.page),
    per_page: String(filters.perPage ?? 30),
  })
  const result = await request<InventoryIngredientResponse[]>(`/inventario?${params}`)
  if (!result.data || !result.meta?.resumen) throw new Error('La respuesta de inventario está incompleta. Inténtalo de nuevo.')
  return {
    items: result.data.map(normalizeIngredient),
    page: result.meta?.pagina ?? 1,
    pages: result.meta?.paginas ?? 1,
    totalFiltered: result.meta?.total_filtrado ?? 0,
    summary: result.meta.resumen,
  }
}

export async function getAdminIngredient(id: number): Promise<InventoryIngredient> {
  const result = await request<InventoryIngredientResponse>(`/inventario/${id}`)
  if (!result.data) throw new Error('El servidor no devolvió el ingrediente consultado.')
  return normalizeIngredient(result.data)
}

export async function createIngredient(form: IngredientForm): Promise<void> {
  await request('/ingredientes', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      ...form,
      nombre_ingrediente: form.nombre_ingrediente.trim(),
      unidad_medida: form.unidad_medida.trim(),
    }),
  })
}

export async function updateIngredient(id: number, form: IngredientForm): Promise<void> {
  await request(`/ingredientes/${id}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      ...form,
      nombre_ingrediente: form.nombre_ingrediente.trim(),
      unidad_medida: form.unidad_medida.trim(),
    }),
  })
}

export async function addIngredientStock(id: number, cantidad: string): Promise<void> {
  await request(`/inventario/${id}/ajustar`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ cantidad }),
  })
}

export async function updateIngredientMinimum(id: number, cantidad_minima: string): Promise<void> {
  await request(`/inventario/${id}/minimo`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ cantidad_minima }),
  })
}
