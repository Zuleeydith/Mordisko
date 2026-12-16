import { reactive } from 'vue'
import type { MenuProduct } from './menu'

export interface CartLine {
  line_id: string
  id_producto: number
  nombre_producto: string
  descripcion: string | null
  imagen: string | null
  precio: number
  cantidad: number
  ingredientes: CartIngredient[]
}

export interface CartIngredient {
  id_ingrediente: number
  nombre_ingrediente: string
  accion: 'AGREGAR' | 'QUITAR'
  cantidad: number
}

const CART_KEY = 'mordisko.cart'

function readCart(): CartLine[] {
  try {
    const parsed = JSON.parse(sessionStorage.getItem(CART_KEY) || '[]') as Partial<CartLine>[]
    if (!Array.isArray(parsed)) return []
    return parsed.filter((item) =>
      Number.isInteger(item.id_producto) && Number.isFinite(Number(item.precio)) && Number(item.cantidad) > 0,
    ).map((item, index) => {
      const ingredients = Array.isArray(item.ingredientes)
        ? item.ingredientes.filter((ingredient): ingredient is CartIngredient => Boolean(ingredient)
          && Number.isInteger(ingredient.id_ingrediente)
          && ['AGREGAR', 'QUITAR'].includes(ingredient.accion)
          && Number.isFinite(ingredient.cantidad)
          && ingredient.cantidad > 0)
          .map((ingredient) => ({
            id_ingrediente: Number(ingredient.id_ingrediente),
            nombre_ingrediente: String(ingredient.nombre_ingrediente || ''),
            accion: ingredient.accion,
            cantidad: Number(ingredient.cantidad),
          }))
        : []
      return {
        line_id: item.line_id || `${item.id_producto}:legacy:${index}`,
        id_producto: Number(item.id_producto),
        nombre_producto: String(item.nombre_producto || ''),
        descripcion: typeof item.descripcion === 'string' ? item.descripcion : null,
        imagen: typeof item.imagen === 'string' ? item.imagen : null,
        precio: Number(item.precio),
        cantidad: Number(item.cantidad),
        ingredientes: ingredients,
      }
    })
  } catch {
    return []
  }
}

export const cartItems = reactive<CartLine[]>(readCart())

function persistCart() {
  sessionStorage.setItem(CART_KEY, JSON.stringify(cartItems))
}

function customizationKey(ingredients: CartIngredient[]) {
  return JSON.stringify([...ingredients].sort((a, b) =>
    a.id_ingrediente - b.id_ingrediente || a.accion.localeCompare(b.accion) || a.cantidad - b.cantidad,
  ).map(({ id_ingrediente, accion, cantidad }) => [id_ingrediente, accion, cantidad]))
}

export function addToCart(product: MenuProduct, ingredients: CartIngredient[] = [], quantity = 1) {
  const id = Number(product.id_producto)
  const price = Number(product.precio)
  const key = customizationKey(ingredients)
  const existing = cartItems.find((item) => item.id_producto === id && customizationKey(item.ingredientes) === key)
  if (existing) {
    existing.cantidad += quantity
    existing.precio = price
    existing.nombre_producto = product.nombre_producto
      existing.descripcion = product.descripcion
      existing.imagen = product.imagen
  } else {
    cartItems.push({
      line_id: `${id}:${Date.now()}:${Math.random().toString(36).slice(2, 8)}`,
      id_producto: id,
      nombre_producto: product.nombre_producto,
      descripcion: product.descripcion,
      imagen: product.imagen,
      precio: price,
      cantidad: quantity,
      ingredientes: ingredients.map((ingredient) => ({ ...ingredient })),
    })
  }
  persistCart()
}

export function removeFromCart(lineId: string) {
  const index = cartItems.findIndex((item) => item.line_id === lineId)
  if (index !== -1) cartItems.splice(index, 1)
  persistCart()
}

export function decreaseCartItem(lineId: string) {
  const existing = cartItems.find((item) => item.line_id === lineId)
  if (!existing) return
  if (existing.cantidad <= 1) removeFromCart(lineId)
  else {
    existing.cantidad -= 1
    persistCart()
  }
}

export function clearCart() {
  cartItems.splice(0, cartItems.length)
  persistCart()
}
