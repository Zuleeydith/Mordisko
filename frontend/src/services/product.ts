import type { MenuProduct } from './menu'

const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export interface ProductIngredient {
  id_ingrediente: number
  nombre_ingrediente: string
  unidad_medida: string
  cantidad: number
  removable: boolean
}

export interface AddableIngredient {
  id_ingrediente: number
  nombre_ingrediente: string
  unidad_medida: string
}

export interface ProductDetail extends MenuProduct {
  ingredientes_receta: ProductIngredient[]
  ingredientes_agregables: AddableIngredient[]
}

export interface ProductDetailData {
  product: ProductDetail
  ordersEnabled: boolean
}

export class ProductApiError extends Error {
  readonly status?: number

  constructor(message: string, status?: number) {
    super(message)
    this.status = status
  }
}

export async function getProductDetail(id: number): Promise<ProductDetailData> {
  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}/productos/${id}`, {
      headers: { Accept: 'application/json' },
      cache: 'no-store',
    })
  } catch {
    throw new ProductApiError('No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as {
    success?: boolean
    message?: string
    data?: Record<string, unknown>
    meta?: { pedidos_habilitados?: boolean }
  } | null

  if (!response.ok || !result?.success || !result.data) {
    throw new ProductApiError(result?.message || 'No fue posible cargar este producto.', response.status)
  }

  const data = result.data
  const recipe = Array.isArray(data.ingredientes_receta)
    ? (data.ingredientes_receta as Partial<ProductIngredient>[]).map((ingredient) => ({
      id_ingrediente: Number(ingredient.id_ingrediente),
      nombre_ingrediente: String(ingredient.nombre_ingrediente || ''),
      unidad_medida: String(ingredient.unidad_medida || ''),
      cantidad: Number(ingredient.cantidad),
      removable: ingredient.removable === true,
    }))
    : []
  const addable = Array.isArray(data.ingredientes_agregables)
    ? (data.ingredientes_agregables as Partial<AddableIngredient>[]).map((ingredient) => ({
      id_ingrediente: Number(ingredient.id_ingrediente),
      nombre_ingrediente: String(ingredient.nombre_ingrediente || ''),
      unidad_medida: String(ingredient.unidad_medida || ''),
    }))
    : []

  return {
    product: {
      id_producto: Number(data.id_producto),
      nombre_producto: String(data.nombre_producto || ''),
      descripcion: typeof data.descripcion === 'string' ? data.descripcion : null,
      precio: Number(data.precio),
      imagen: typeof data.imagen === 'string' ? data.imagen : null,
      ingredientes_receta: recipe,
      ingredientes_agregables: addable,
    },
    ordersEnabled: result.meta?.pedidos_habilitados === true,
  }
}
