const apiBaseUrl = (import.meta.env.VITE_API_BASE_URL || '/api').replace(/\/$/, '')

export interface MenuProduct {
  id_producto: number
  nombre_producto: string
  descripcion: string | null
  precio: number | string
  imagen: string | null
}

export interface MenuData {
  products: MenuProduct[]
  ordersEnabled: boolean
}

export class MenuApiError extends Error {}

export async function getMenu(): Promise<MenuData> {
  let response: Response
  try {
    response = await fetch(`${apiBaseUrl}/productos`, { headers: { Accept: 'application/json' } })
  } catch {
    throw new MenuApiError('No pudimos conectar con el menú. Revisa tu conexión e inténtalo de nuevo.')
  }

  const result = await response.json().catch(() => null) as {
    success?: boolean
    message?: string
    data?: MenuProduct[]
    meta?: { pedidos_habilitados?: boolean }
  } | null

  if (!response.ok || !result?.success || !Array.isArray(result.data)) {
    throw new MenuApiError(result?.message || 'No fue posible cargar el menú.')
  }

  return {
    products: result.data.map((product) => ({
      ...product,
      id_producto: Number(product.id_producto),
    })),
    ordersEnabled: result.meta?.pedidos_habilitados === true,
  }
}

