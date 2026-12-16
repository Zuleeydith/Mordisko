import { getAuthToken, handleUnauthorizedResponse } from './auth'

export interface AdminProduct {
  id_producto: number
  nombre_producto: string
  descripcion: string | null
  precio: number | string
  activo: boolean
  disponible: boolean
  imagen: string | null
}

export interface ProductListFilters {
  q: string
  estado: 'todos' | 'activos' | 'inactivos'
  disponibilidad: 'todas' | 'disponibles' | 'no_disponibles'
  orden: 'nombre' | 'precio_asc' | 'precio_desc'
  page: number
}

export interface ProductListResult {
  items: AdminProduct[]
  page: number
  pages: number
  totalFiltered: number
  summary: { total: number; activos: number; inactivos: number; visiblesEnMenu: number }
}

export interface ProductFormData {
  nombre_producto: string
  descripcion: string
  precio: string
  activo: boolean
  disponible: boolean
  imagen: File | null
}

export interface RecipeIngredient {
  id_ingrediente: number
  nombre_ingrediente: string
  unidad_medida: string
  activo: boolean
  disponible: boolean
  cantidad?: number | string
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
    resumen?: { total: number; activos: number; inactivos: number; visibles_en_menu: number }
  }
}

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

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
  if (handleUnauthorizedResponse(response.status, result?.message)) throw new Error('Tu sesión expiró. Inicia sesión nuevamente.')
  if (response.status === 403) throw new Error('No tienes permisos para administrar productos.')
  if (!response.ok || !result?.success) {
    const validation = result?.errors ? Object.values(result.errors).flat().join(' ') : ''
    throw new Error(validation || result?.message || 'No se pudo completar la operación.')
  }
  return result
}

function toFormData(form: ProductFormData): FormData {
  const body = new FormData()
  body.append('nombre_producto', form.nombre_producto.trim())
  body.append('descripcion', form.descripcion)
  body.append('precio', form.precio)
  body.append('activo', form.activo ? '1' : '0')
  body.append('disponible', form.disponible ? '1' : '0')
  if (form.imagen) body.append('imagen', form.imagen)
  return body
}

export async function getAdminProducts(filters: ProductListFilters): Promise<ProductListResult> {
  const params = new URLSearchParams({
    q: filters.q,
    estado: filters.estado,
    disponibilidad: filters.disponibilidad,
    orden: filters.orden,
    page: String(filters.page),
  })
  const result = await request<AdminProduct[]>(`/admin/productos?${params}`)
  return {
    items: result.data ?? [],
    page: result.meta?.pagina ?? 1,
    pages: result.meta?.paginas ?? 1,
    totalFiltered: result.meta?.total_filtrado ?? 0,
    summary: {
      total: result.meta?.resumen?.total ?? 0,
      activos: result.meta?.resumen?.activos ?? 0,
      inactivos: result.meta?.resumen?.inactivos ?? 0,
      visiblesEnMenu: result.meta?.resumen?.visibles_en_menu ?? 0,
    },
  }
}

export async function createAdminProduct(form: ProductFormData): Promise<AdminProduct> {
  const result = await request<AdminProduct>('/admin/productos', { method: 'POST', body: toFormData(form) })
  if (!result.data) throw new Error('El servidor no devolvió el producto guardado.')
  return result.data
}

export async function updateAdminProduct(id: number, form: ProductFormData): Promise<AdminProduct> {
  const body = toFormData(form)
  body.append('_method', 'PUT')
  const result = await request<AdminProduct>(`/admin/productos/${id}`, { method: 'POST', body })
  if (!result.data) throw new Error('El servidor no devolvió el producto actualizado.')
  return result.data
}

export async function setAdminProductActive(id: number, activo: boolean): Promise<AdminProduct> {
  const result = await request<AdminProduct>(`/admin/productos/${id}/estado`, {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ activo }),
  })
  if (!result.data) throw new Error('El servidor no devolvió el producto actualizado.')
  return result.data
}

export async function getProductRecipe(id: number): Promise<{ recipe: RecipeIngredient[]; ingredients: RecipeIngredient[] }> {
  const result = await request<{ receta: RecipeIngredient[]; ingredientes: RecipeIngredient[] }>(`/admin/productos/${id}/receta`)
  return { recipe: result.data?.receta ?? [], ingredients: result.data?.ingredientes ?? [] }
}

export async function saveProductRecipe(id: number, recipe: Array<{ id_ingrediente: number; cantidad: number }>): Promise<void> {
  await request(`/admin/productos/${id}/receta`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ingredientes: recipe }),
  })
}
