<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { cartItems, clearCart, type CartLine } from '../services/cart'
import { getStoredUser } from '../services/auth'
import { getMenu, MenuApiError, type MenuProduct } from '../services/menu'
import { OrderApiError, registerOrder, type RegisteredOrder, type RequestedPaymentMethod } from '../services/orders'

const user = getStoredUser()!
const products = ref<MenuProduct[]>([])
const paymentMethod = ref<RequestedPaymentMethod>('EFECTIVO')
const loading = ref(true)
const submitting = ref(false)
const ordersEnabled = ref(false)
const loadError = ref('')
const submitError = ref('')
const successOrder = ref<RegisteredOrder | null>(null)
const clearCartWarning = ref(false)
const failedImages = ref<string[]>([])

const productMap = computed(() => new Map(products.value.map((product) => [product.id_producto, product])))
const orderLines = computed(() => cartItems.map((line) => {
  const current = productMap.value.get(line.id_producto)
  const price = current ? Number(current.precio) : Number(line.precio)
  return {
    ...line,
    nombre_producto: current?.nombre_producto ?? line.nombre_producto,
    descripcion: current?.descripcion ?? line.descripcion,
    imagen: current?.imagen ?? line.imagen,
    precio: Number.isFinite(price) ? price : 0,
    available: Boolean(current),
    lineSubtotalCents: Math.round((Number.isFinite(price) ? price : 0) * 100) * line.cantidad,
  }
}))
const units = computed(() => orderLines.value.reduce((sum, line) => sum + line.cantidad, 0))
const totalCents = computed(() => orderLines.value.reduce((sum, line) => sum + line.lineSubtotalCents, 0))
const allProductsAvailable = computed(() => orderLines.value.length > 0 && orderLines.value.every((line) => line.available))
const canSubmit = computed(() => !loading.value && !submitting.value && ordersEnabled.value && allProductsAvailable.value && units.value > 0)
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())
const money = (cents: number) => `$${(cents / 100).toFixed(2)}`

async function loadCheckoutData() {
  loading.value = true
  loadError.value = ''
  submitError.value = ''
  try {
    const result = await getMenu()
    products.value = result.products
    ordersEnabled.value = result.ordersEnabled
  } catch (error) {
    products.value = []
    ordersEnabled.value = false
    loadError.value = error instanceof MenuApiError
      ? error.message
      : 'No fue posible actualizar los precios y la disponibilidad.'
  } finally {
    loading.value = false
  }
}

function markImageFailed(lineId: string) {
  if (!failedImages.value.includes(lineId)) failedImages.value = [...failedImages.value, lineId]
}

async function confirmOrder() {
  if (!canSubmit.value) return
  submitting.value = true
  submitError.value = ''
  try {
    const result = await registerOrder(cartItems as CartLine[], paymentMethod.value)
    successOrder.value = result
    try {
      clearCart()
    } catch {
      clearCartWarning.value = true
    }
  } catch (error) {
    const message = error instanceof OrderApiError
      ? error.message
      : 'No se pudo confirmar el pedido. Tu carrito sigue guardado.'
    submitError.value = message
    if (error instanceof OrderApiError && [409, 422].includes(error.status ?? 0)) {
      await loadCheckoutData()
      submitError.value = message
    }
  } finally {
    submitting.value = false
  }
}

onMounted(() => {
  void loadCheckoutData()
})
</script>

<template>
  <main class="confirm-order-page">
    <header class="confirm-order-header">
      <a class="confirm-order-brand" href="/menu" aria-label="Mordisko, volver al menú"><MordiskoLogo /></a>
      <ClientNavigation active="checkout" />
      <div class="confirm-order-user"><span class="confirm-order-avatar">{{ initials }}</span><span>{{ user.nombre_usuario }}</span></div>
    </header>

    <section class="confirm-order-shell" aria-labelledby="confirm-order-title">
      <a v-if="!successOrder" class="confirm-back-link" href="/carrito"><span aria-hidden="true">&lt;</span> Volver al carrito para modificar</a>

      <div v-if="successOrder" class="order-success-state" role="status">
        <div class="order-success-check" aria-hidden="true"><svg viewBox="0 0 48 48" fill="none"><path d="m11 24 9 9 18-19" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/></svg></div>
        <span class="confirm-eyebrow"><i></i> PEDIDO RECIBIDO</span>
        <h1 id="confirm-order-title">¡Pedido confirmado!</h1>
        <p>Tu pedido <strong>#{{ successOrder.numero_pedido }}</strong> fue recibido correctamente.</p>
        <div class="order-success-details">
          <span>Estado <strong>RECIBIDO</strong></span>
          <span>Pago solicitado <strong>{{ paymentMethod }}</strong></span>
          <span>Pago <strong>PENDIENTE</strong></span>
          <span v-if="successOrder.total !== null">Total <strong>{{ money(Math.round(successOrder.total * 100)) }}</strong></span>
        </div>
        <p class="order-payment-pending-note">El pago no se ha confirmado. El personal de Mordisko lo verificará según el método seleccionado.</p>
        <p v-if="clearCartWarning" class="confirm-warning" role="alert">El pedido sí se registró, pero no pudimos limpiar el carrito guardado. Revisa tu selección antes de intentar otro pedido.</p>
        <a class="confirm-primary-button order-success-menu-button" href="/menu">Volver al menú</a>
      </div>

      <template v-else>
        <div class="confirm-order-heading">
          <div><span class="confirm-eyebrow"><i></i> ÚLTIMO PASO</span><h1 id="confirm-order-title">Confirmar <em>pedido</em></h1><p>Revisa tus productos y selecciona cómo deseas pagar.</p></div>
          <span class="confirm-order-unit-count"><strong>{{ units }}</strong> {{ units === 1 ? 'unidad' : 'unidades' }}</span>
        </div>

        <div v-if="loading" class="confirm-state-card" aria-label="Actualizando pedido"><span class="confirm-spinner"></span><p>Actualizando precios y disponibilidad…</p></div>
        <div v-else-if="loadError" class="confirm-state-card" role="alert"><span class="confirm-state-mark">!</span><h2>No pudimos actualizar tu pedido</h2><p>{{ loadError }}</p><button class="confirm-secondary-button" type="button" @click="loadCheckoutData">Intentar de nuevo</button></div>
        <div v-else-if="!orderLines.length" class="confirm-state-card"><span class="confirm-state-mark"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3 4h2l2.2 11.2a2 2 0 0 0 2 1.6h8.5a2 2 0 0 0 1.9-1.5L21 8H6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></span><h2>Tu carrito está vacío</h2><p>Agrega productos antes de confirmar un pedido.</p><a class="confirm-primary-button" href="/menu">Explorar el menú</a></div>
        <template v-else>
          <div v-if="!ordersEnabled" class="confirm-closed-banner" role="status"><span class="confirm-closed-dot"></span><div><strong>Pedidos temporalmente cerrados</strong><p>La caja está cerrada. Tu selección se conserva, pero no se puede registrar el pedido ahora.</p></div><button class="confirm-refresh-button" type="button" :disabled="loading" @click="loadCheckoutData">Actualizar</button></div>
          <div v-if="!allProductsAvailable" class="confirm-closed-banner confirm-unavailable-banner" role="alert"><span class="confirm-closed-dot"></span><div><strong>Revisa los productos no disponibles</strong><p>Uno o más productos ya no aparecen disponibles. Regresa al carrito para modificar tu selección.</p></div></div>

          <div class="confirm-order-grid">
            <section class="confirm-order-products" aria-label="Resumen de productos">
              <div class="confirm-panel-heading"><h2>Tu pedido</h2><span>{{ orderLines.length }} {{ orderLines.length === 1 ? 'producto' : 'productos' }}</span></div>
              <article v-for="line in orderLines" :key="line.line_id" class="confirm-order-line" :class="{ 'confirm-line-unavailable': !line.available }">
                <div class="confirm-line-image">
                  <img v-if="line.imagen && !failedImages.includes(line.line_id)" :src="line.imagen" :alt="line.nombre_producto" @error="markImageFailed(line.line_id)" />
                  <div v-else class="confirm-image-fallback"><MordiskoLogo /></div>
                </div>
                <div class="confirm-line-content">
                  <div class="confirm-line-title"><div><span class="confirm-line-id">PRODUCTO #{{ line.id_producto }}</span><h3>{{ line.nombre_producto }}</h3></div><strong>{{ money(line.lineSubtotalCents) }}</strong></div>
                  <p v-if="line.descripcion">{{ line.descripcion }}</p>
                  <div class="confirm-line-meta"><span>{{ line.cantidad }} × {{ money(Math.round(line.precio * 100)) }}</span><span :class="line.available ? 'confirm-available' : 'confirm-unavailable'">{{ line.available ? 'Disponible' : 'No disponible' }}</span></div>
                  <ul v-if="line.ingredientes.length" class="confirm-customizations">
                    <li v-for="(ingredient, index) in line.ingredientes" :key="`${line.line_id}-${ingredient.id_ingrediente}-${ingredient.accion}-${index}`" :class="ingredient.accion === 'QUITAR' ? 'confirm-custom-remove' : 'confirm-custom-add'">
                      {{ ingredient.accion === 'QUITAR' ? 'Sin' : 'Extra' }} {{ ingredient.nombre_ingrediente }}<small v-if="ingredient.accion === 'AGREGAR'"> · {{ ingredient.cantidad }}</small>
                    </li>
                  </ul>
                </div>
              </article>
            </section>

            <aside class="confirm-order-sidebar">
              <section class="confirm-payment-panel" aria-labelledby="payment-title">
                <span class="confirm-eyebrow"><i></i> MÉTODO SOLICITADO</span>
                <h2 id="payment-title">¿Cómo deseas pagar?</h2>
                <label class="confirm-payment-option" :class="{ selected: paymentMethod === 'EFECTIVO' }">
                  <input v-model="paymentMethod" type="radio" name="metodo-pago" value="EFECTIVO" />
                  <span class="confirm-payment-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none"><rect x="3" y="5" width="18" height="14" rx="2" stroke="currentColor" stroke-width="1.7"/><circle cx="12" cy="12" r="3" stroke="currentColor" stroke-width="1.5"/><path d="M6 9h.01M18 15h.01" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></span>
                  <span><strong>Efectivo</strong><small>Pago pendiente de confirmación</small></span><i class="confirm-radio-mark"></i>
                </label>
                <label class="confirm-payment-option" :class="{ selected: paymentMethod === 'YAPPY' }">
                  <input v-model="paymentMethod" type="radio" name="metodo-pago" value="YAPPY" />
                  <span class="confirm-payment-icon confirm-yappy-icon" aria-hidden="true">Y</span>
                  <span><strong>Yappy</strong><small>Pago pendiente de confirmación</small></span><i class="confirm-radio-mark"></i>
                </label>
              </section>

              <section class="confirm-total-panel" aria-label="Totales">
                <span class="confirm-eyebrow"><i></i> RESUMEN</span>
                <h2>Detalle de compra</h2>
                <div class="confirm-total-row"><span>Cantidad de unidades</span><strong>{{ units }}</strong></div>
                <div class="confirm-total-row"><span>Subtotal</span><strong>{{ money(totalCents) }}</strong></div>
                <div class="confirm-total-final"><span>Total</span><strong>{{ money(totalCents) }}</strong></div>
                <p class="confirm-total-note">El importe final se calcula en el servidor con los precios vigentes. No se agregan impuestos ni cargos.</p>
                <p v-if="submitError" class="confirm-submit-error" role="alert">{{ submitError }}</p>
                <button class="confirm-primary-button confirm-submit-button" type="button" :disabled="!canSubmit" @click="confirmOrder">
                  <span v-if="submitting" class="confirm-button-spinner"></span>{{ submitting ? 'Registrando pedido…' : 'Confirmar pedido' }}
                </button>
                <p v-if="!ordersEnabled" class="confirm-submit-hint">La caja debe estar abierta para confirmar.</p>
                <p v-else-if="!allProductsAvailable" class="confirm-submit-hint">Quita o reemplaza los productos no disponibles antes de continuar.</p>
                <p v-else class="confirm-submit-hint">El pago quedará pendiente hasta que el personal lo confirme.</p>
              </section>
            </aside>
          </div>
        </template>
      </template>
    </section>

    <footer class="customer-menu-footer"><MordiskoLogo /><span>Tu antojo, en buenas manos.</span><span>© MORDISKO FOOD TRUCK</span></footer>
  </main>
</template>
