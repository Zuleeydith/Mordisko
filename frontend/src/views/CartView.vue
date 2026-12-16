<script setup lang="ts">
import { computed, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { cartItems, decreaseCartItem, addToCart, removeFromCart, type CartLine } from '../services/cart'
import { AuthError, getStoredUser, logout } from '../services/auth'

const user = getStoredUser()!
const failedImages = ref<string[]>([])
const actionError = ref('')
const loggingOut = ref(false)

const units = computed(() => cartItems.reduce((sum, line) => sum + line.cantidad, 0))
const lines = computed(() => cartItems.map((line) => ({
  ...line,
  lineSubtotal: Math.round(Number(line.precio) * 100) * line.cantidad,
})))
const totalCents = computed(() => lines.value.reduce((sum, line) => sum + line.lineSubtotal, 0))
const money = (cents: number) => `$${(cents / 100).toFixed(2)}`
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())

function runCartAction(action: () => void) {
  actionError.value = ''
  try {
    action()
  } catch {
    actionError.value = 'No se pudo guardar el cambio en esta sesión. Inténtalo de nuevo.'
  }
}

function increase(line: CartLine) {
  runCartAction(() => addToCart(line, line.ingredientes, 1))
}

function decrease(lineId: string) {
  runCartAction(() => decreaseCartItem(lineId))
}

function remove(lineId: string) {
  runCartAction(() => removeFromCart(lineId))
}

function markImageFailed(lineId: string) {
  if (!failedImages.value.includes(lineId)) failedImages.value = [...failedImages.value, lineId]
}

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  actionError.value = ''
  try {
    await logout()
    window.location.assign('/')
  } catch (error) {
    actionError.value = error instanceof AuthError ? error.message : 'No fue posible cerrar la sesión.'
  } finally {
    loggingOut.value = false
  }
}
</script>

<template>
  <main class="cart-page">
    <header class="cart-page-header">
      <a class="cart-brand" href="/menu" aria-label="Mordisko, volver al menú"><MordiskoLogo /></a>
      <ClientNavigation active="cart" />
      <div class="cart-page-user">
        <span class="cart-page-avatar">{{ initials }}</span>
        <span class="cart-page-user-name">{{ user.nombre_usuario }}</span>
        <button type="button" :disabled="loggingOut" @click="signOut">{{ loggingOut ? 'Saliendo…' : 'Salir' }}</button>
      </div>
    </header>

    <section class="cart-page-content" aria-labelledby="cart-title">
      <a class="cart-back-link" href="/menu"><span aria-hidden="true">&lt;</span> Regresar al menú</a>
      <div class="cart-page-heading">
        <div><span class="cart-eyebrow"><i></i> TU SELECCIÓN MORDISKO</span><h1 id="cart-title">Mi <em>carrito</em></h1><p>Revisa tus productos y personalizaciones antes de continuar.</p></div>
        <span class="cart-unit-counter"><strong>{{ units }}</strong> {{ units === 1 ? 'unidad' : 'unidades' }}</span>
      </div>

      <p v-if="actionError" class="cart-action-error" role="alert">{{ actionError }}</p>

      <section v-if="!cartItems.length" class="cart-empty-state" aria-labelledby="cart-empty-title">
        <div class="cart-empty-art" aria-hidden="true">
          <span class="cart-empty-glow"></span>
          <svg viewBox="0 0 180 150" fill="none"><path d="M42 60h96l-8 73H50l-8-73Z" stroke="currentColor" stroke-width="3" stroke-linejoin="round"/><path d="M65 61V45a25 25 0 0 1 50 0v16M67 91h46M74 106h32" stroke="currentColor" stroke-width="3" stroke-linecap="round"/><path d="m32 37 5 5m106-16 4-7M24 84h7m122 24h7" stroke="currentColor" stroke-width="3" stroke-linecap="round"/><path d="m90 12 3 8 8 3-8 3-3 8-3-8-8-3 8-3 3-8Z" fill="currentColor"/></svg>
          <MordiskoLogo />
        </div>
        <span class="cart-eyebrow"><i></i> TODAVÍA HAY ESPACIO</span>
        <h2 id="cart-empty-title">Tu carrito está vacío</h2>
        <p>Explora el menú y agrega algo rico para empezar tu selección.</p>
        <a class="cart-primary-button" href="/menu">Volver al menú <span aria-hidden="true">→</span></a>
      </section>

      <div v-else class="cart-content-grid">
        <section class="cart-lines-panel" aria-label="Productos agregados">
          <div class="cart-lines-heading"><h2>Productos seleccionados</h2><span>{{ cartItems.length }} {{ cartItems.length === 1 ? 'línea' : 'líneas' }}</span></div>
          <article v-for="line in lines" :key="line.line_id" class="cart-product-line">
            <div class="cart-product-image">
              <img v-if="line.imagen && !failedImages.includes(line.line_id)" :src="line.imagen" :alt="line.nombre_producto" @error="markImageFailed(line.line_id)" />
              <div v-else class="cart-product-image-fallback" aria-label="Imagen del producto no disponible">
                <MordiskoLogo />
              </div>
            </div>
            <div class="cart-product-info">
              <div class="cart-product-title-row"><div><span class="cart-product-id">PRODUCTO #{{ line.id_producto }}</span><h3>{{ line.nombre_producto }}</h3></div><strong class="cart-line-subtotal">{{ money(line.lineSubtotal) }}</strong></div>
              <p v-if="line.descripcion" class="cart-product-description">{{ line.descripcion }}</p>
              <p class="cart-unit-price">{{ money(Math.round(Number(line.precio) * 100)) }} <span>por unidad</span></p>
              <ul v-if="line.ingredientes.length" class="cart-customizations" aria-label="Personalizaciones del producto">
                <li v-for="(ingredient, index) in line.ingredientes" :key="`${line.line_id}-${ingredient.id_ingrediente}-${ingredient.accion}-${index}`" :class="ingredient.accion === 'QUITAR' ? 'customization-remove' : 'customization-add'">
                  <span aria-hidden="true">{{ ingredient.accion === 'QUITAR' ? '−' : '+' }}</span>
                  {{ ingredient.accion === 'QUITAR' ? 'Sin' : 'Extra' }} {{ ingredient.nombre_ingrediente }}
                  <small v-if="ingredient.accion === 'AGREGAR'">{{ ingredient.cantidad }}</small>
                </li>
              </ul>
              <div v-else class="cart-no-customizations">Receta original</div>
              <div class="cart-line-controls">
                <div class="cart-quantity-control" :aria-label="`Cantidad de ${line.nombre_producto}`">
                  <button type="button" :aria-label="`Disminuir cantidad de ${line.nombre_producto}`" @click="decrease(line.line_id)">−</button>
                  <span>{{ line.cantidad }}</span>
                  <button type="button" :aria-label="`Aumentar cantidad de ${line.nombre_producto}`" @click="increase(line)">+</button>
                </div>
                <button class="cart-remove-button" type="button" @click="remove(line.line_id)"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M4 7h16m-10 4v7m4-7v7M6 7l1 14h10l1-14M9 7V4h6v3" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg> Quitar</button>
              </div>
            </div>
          </article>
        </section>

        <aside class="cart-summary-panel" aria-label="Resumen de compra">
          <span class="cart-eyebrow"><i></i> RESUMEN</span>
          <h2>Tu compra</h2>
          <div class="cart-summary-row"><span>Cantidad total</span><strong>{{ units }} {{ units === 1 ? 'unidad' : 'unidades' }}</strong></div>
          <div class="cart-summary-row"><span>Subtotal de productos</span><strong>{{ money(totalCents) }}</strong></div>
          <div class="cart-summary-total"><span>Total</span><strong>{{ money(totalCents) }}</strong></div>
          <p class="cart-summary-note">El importe corresponde a los precios de los productos seleccionados. No incluye cargos adicionales.</p>
          <a class="cart-primary-button cart-continue-button" href="/confirmar-pedido">Continuar con la compra <span aria-hidden="true">→</span></a>
          <p class="cart-next-step-note">Revisarás los productos y elegirás el método de pago antes de enviar el pedido.</p>
          <a class="cart-secondary-button" href="/menu">Seguir explorando el menú</a>
        </aside>
      </div>
    </section>

    <footer class="customer-menu-footer"><MordiskoLogo /><span>Tu antojo, en buenas manos.</span><span>© MORDISKO FOOD TRUCK</span></footer>
  </main>
</template>
