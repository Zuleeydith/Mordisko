<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { getStoredUser } from '../services/auth'
import { getMenu, MenuApiError, type MenuProduct } from '../services/menu'
import {
  PresentialOrderError,
  registerPresentialOrder,
  type PresentialPaymentMethod,
  type RegisteredPresentialOrder,
} from '../services/presential-orders'

const products = ref<MenuProduct[]>([])
const failedImages = ref(new Set<number>())
const quantities = ref<Record<number, number>>({})
const customerName = ref('')
const paymentMethod = ref<PresentialPaymentMethod>('EFECTIVO')
const ordersEnabled = ref(false)
const loading = ref(true)
const submitting = ref(false)
const confirmationOpen = ref(false)
const error = ref('')
const success = ref<RegisteredPresentialOrder | null>(null)
const idempotencyKey = ref('')
const idempotencyPayload = ref('')
const returnPath = getStoredUser()?.rol === 'ADMINISTRADOR' ? '/admin' : '/pedidos/gestion'
const returnLabel = returnPath === '/admin' ? 'Panel de administración' : 'Gestión de pedidos'

const selectedProducts = computed(() => products.value
  .filter((product) => (quantities.value[product.id_producto] ?? 0) > 0)
  .map((product) => ({
    product,
    quantity: quantities.value[product.id_producto],
    subtotal: Number(product.precio) * quantities.value[product.id_producto],
  })))
const total = computed(() => selectedProducts.value.reduce((sum, line) => sum + line.subtotal, 0))
const money = (amount: number | string) => `B/. ${Number(amount).toFixed(2)}`

async function loadProducts() {
  loading.value = true
  error.value = ''
  try {
    const menu = await getMenu()
    products.value = menu.products
    failedImages.value = new Set()
    ordersEnabled.value = menu.ordersEnabled
  } catch (cause) {
    error.value = cause instanceof MenuApiError
      ? cause.message
      : 'No fue posible consultar los productos disponibles.'
  } finally {
    loading.value = false
  }
}

function markProductImageFailed(productId: number) {
  failedImages.value = new Set(failedImages.value).add(productId)
}

function updateQuantity(product: MenuProduct, amount: number) {
  const next = Math.max(0, Math.min(2147483647, (quantities.value[product.id_producto] ?? 0) + amount))
  quantities.value = { ...quantities.value, [product.id_producto]: next }
  if (next === 0) delete quantities.value[product.id_producto]
}

function setQuantity(product: MenuProduct, value: string) {
  const parsed = Number.parseInt(value, 10)
  quantities.value = { ...quantities.value, [product.id_producto]: Number.isFinite(parsed) ? Math.max(0, Math.min(parsed, 2147483647)) : 0 }
  if (!quantities.value[product.id_producto]) delete quantities.value[product.id_producto]
}

function makeIdempotencyKey(): string {
  if (typeof crypto.randomUUID === 'function') return crypto.randomUUID()
  const bytes = crypto.getRandomValues(new Uint8Array(16))
  bytes[6] = (bytes[6] & 0x0f) | 0x40
  bytes[8] = (bytes[8] & 0x3f) | 0x80
  const hex = [...bytes].map((byte) => byte.toString(16).padStart(2, '0')).join('')
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`
}

const requestPayload = computed(() => ({
  nombre_cliente: customerName.value.trim(),
  metodo_pago: paymentMethod.value,
  detalles: selectedProducts.value.map(({ product, quantity }) => ({
    id_producto: product.id_producto,
    cantidad: quantity,
  })),
}))

async function submitOrder() {
  if (submitting.value || !ordersEnabled.value) return
  error.value = ''
  if (!customerName.value.trim()) {
    error.value = 'Escribe el nombre del cliente.'
    return
  }
  if (selectedProducts.value.length === 0) {
    error.value = 'Agrega al menos un producto al pedido.'
    return
  }

  const payloadSignature = JSON.stringify(requestPayload.value)
  if (!idempotencyKey.value || idempotencyPayload.value !== payloadSignature) {
    idempotencyKey.value = makeIdempotencyKey()
    idempotencyPayload.value = payloadSignature
  }

  submitting.value = true
  try {
    success.value = await registerPresentialOrder(requestPayload.value, idempotencyKey.value)
    window.dispatchEvent(new CustomEvent('mordisko:orders-updated'))
  } catch (cause) {
    error.value = cause instanceof PresentialOrderError
      ? cause.message
      : 'No se pudo registrar el pedido. Vuelve a intentarlo.'
  } finally {
    submitting.value = false
  }
}

function requestOrderConfirmation() {
  if (submitting.value || !ordersEnabled.value) return
  error.value = ''
  if (!customerName.value.trim()) {
    error.value = 'Escribe el nombre del cliente.'
    return
  }
  if (selectedProducts.value.length === 0) {
    error.value = 'Agrega al menos un producto al pedido.'
    return
  }
  confirmationOpen.value = true
}

async function confirmPresentialOrder() {
  if (submitting.value || !confirmationOpen.value) return
  confirmationOpen.value = false
  await submitOrder()
}

function navigate(path: string) {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

function startAnotherOrder() {
  success.value = null
  quantities.value = {}
  customerName.value = ''
  paymentMethod.value = 'EFECTIVO'
  idempotencyKey.value = ''
  idempotencyPayload.value = ''
  error.value = ''
}

watch([customerName, paymentMethod, quantities], () => {
  error.value = ''
}, { deep: true })

onMounted(() => { void loadProducts() })
</script>

<template>
  <div class="presential-page">
    <header class="presential-topbar">
      <a href="/admin" class="presential-brand" @click.prevent="navigate('/admin')"><MordiskoLogo /></a>
      <button class="presential-back" type="button" @click="navigate(returnPath)">&lt; <span>{{ returnLabel }}</span></button>
    </header>

    <main class="presential-content">
      <section class="presential-heading">
        <div><span class="presential-eyebrow">VENTA EN EL LOCAL</span><h1>Registrar pedido presencial</h1><p>Selecciona los productos y registra el pago del cliente.</p></div>
        <span class="presential-status" :class="ordersEnabled ? 'is-open' : 'is-closed'">{{ ordersEnabled ? 'Caja abierta' : 'Caja cerrada' }}</span>
      </section>

      <div v-if="loading" class="presential-message" role="status">Consultando productos disponibles…</div>
      <div v-else-if="error && products.length === 0" class="presential-message is-error" role="alert">
        <p>{{ error }}</p><button type="button" @click="loadProducts">Reintentar</button>
      </div>
      <section v-else-if="success" class="presential-success" aria-live="polite">
        <span class="presential-success-mark" aria-hidden="true">✓</span>
        <p class="presential-eyebrow">PEDIDO REGISTRADO</p>
        <h2>{{ success.numero_pedido }}</h2>
        <p>El pedido quedó registrado como <strong>{{ success.estado.replaceAll('_', ' ') }}</strong>.</p>
        <dl><div><dt>Total registrado</dt><dd>{{ money(success.total) }}</dd></div><div><dt>Pago</dt><dd>{{ success.metodo_pago || paymentMethod }} · {{ success.estado_pago || 'CONFIRMADO' }}</dd></div><div><dt>Cliente</dt><dd>{{ customerName }}</dd></div></dl>
        <div class="presential-success-actions"><button type="button" class="presential-primary" @click="navigate('/pedidos/gestion')">Ver en Gestión de pedidos</button><button type="button" class="presential-secondary" @click="startAnotherOrder">Registrar otro pedido</button></div>
      </section>
      <template v-else>
        <div v-if="!ordersEnabled" class="presential-message is-warning" role="status">La caja está cerrada. No se pueden registrar ventas presenciales hasta que un usuario autorizado la abra.</div>
        <div class="presential-layout">
          <section class="presential-products-panel">
            <div class="presential-section-heading"><div><h2>Productos disponibles</h2><p>Precios actuales del menú de Mordisko</p></div><button type="button" class="presential-refresh" :disabled="loading" @click="loadProducts">↻ Actualizar</button></div>
            <div v-if="products.length === 0" class="presential-message">No hay productos disponibles en el menú.</div>
            <div v-else class="presential-product-grid">
              <article v-for="product in products" :key="product.id_producto" class="presential-product-card">
                <img v-if="product.imagen && !failedImages.has(product.id_producto)" :src="product.imagen" :alt="product.nombre_producto" loading="lazy" @error="markProductImageFailed(product.id_producto)">
                <div v-else class="presential-product-placeholder" aria-hidden="true">M</div>
                <div class="presential-product-info"><h3>{{ product.nombre_producto }}</h3><p v-if="product.descripcion">{{ product.descripcion }}</p><strong>{{ money(product.precio) }}</strong></div>
                <div class="presential-quantity" :aria-label="`Cantidad de ${product.nombre_producto}`">
                  <button type="button" :disabled="!ordersEnabled || !(quantities[product.id_producto] > 0)" :aria-label="`Quitar ${product.nombre_producto}`" @click="updateQuantity(product, -1)">−</button>
                  <input type="number" min="0" max="2147483647" :disabled="!ordersEnabled" :value="quantities[product.id_producto] || 0" :aria-label="`Unidades de ${product.nombre_producto}`" @change="setQuantity(product, ($event.target as HTMLInputElement).value)">
                  <button type="button" :disabled="!ordersEnabled || (quantities[product.id_producto] || 0) >= 2147483647" :aria-label="`Agregar ${product.nombre_producto}`" @click="updateQuantity(product, 1)">+</button>
                </div>
              </article>
            </div>
          </section>

          <aside class="presential-summary">
            <h2>Resumen del pedido</h2>
            <p v-if="selectedProducts.length === 0" class="presential-empty-summary">Selecciona productos para comenzar.</p>
            <ul v-else class="presential-summary-list"><li v-for="line in selectedProducts" :key="line.product.id_producto"><div><strong>{{ line.product.nombre_producto }}</strong><small>{{ line.quantity }} × {{ money(line.product.precio) }}</small></div><b>{{ money(line.subtotal) }}</b><button type="button" :disabled="submitting" :aria-label="`Quitar ${line.product.nombre_producto} del pedido`" @click="quantities[line.product.id_producto] = 0">×</button></li></ul>
            <div class="presential-total"><span>Total estimado</span><strong>{{ money(total) }}</strong></div>
            <p class="presential-note">El total definitivo lo calcula PostgreSQL al registrar el pedido.</p>

            <form class="presential-form" @submit.prevent="requestOrderConfirmation">
              <label for="presential-customer">Nombre del cliente</label>
              <input id="presential-customer" v-model.trim="customerName" maxlength="100" autocomplete="off" placeholder="Nombre para identificar el pedido" :disabled="submitting">
              <label for="presential-payment">Método de pago</label>
              <select id="presential-payment" v-model="paymentMethod" :disabled="submitting"><option value="EFECTIVO">Efectivo</option><option value="YAPPY">Yappy</option></select>
              <p v-if="error" class="presential-inline-error" role="alert">{{ error }}</p>
              <button class="presential-primary presential-submit" type="submit" :disabled="submitting || loading || !ordersEnabled || selectedProducts.length === 0">
                {{ submitting ? 'Registrando…' : 'Registrar pedido presencial' }}
              </button>
            </form>
          </aside>
        </div>
      </template>
    </main>

    <div v-if="confirmationOpen" class="presential-confirm-backdrop" @click.self="confirmationOpen = false">
      <section class="presential-confirm-dialog" role="dialog" aria-modal="true" aria-labelledby="presential-confirm-title">
        <span class="presential-eyebrow">CONFIRMACIÓN DE OPERACIÓN</span>
        <h2 id="presential-confirm-title">Registrar pedido presencial</h2>
        <p>Se registrará el pedido por <strong>{{ money(total) }}</strong> con <strong>{{ paymentMethod === 'YAPPY' ? 'Yappy' : 'efectivo' }}</strong>.</p>
        <div class="presential-confirm-actions"><button class="presential-secondary" type="button" @click="confirmationOpen = false">Cancelar</button><button class="presential-primary" type="button" :disabled="submitting" @click="confirmPresentialOrder">{{ submitting ? 'Registrando…' : 'Confirmar pedido' }}</button></div>
      </section>
    </div>
  </div>
</template>

<style scoped>
.presential-page{--yellow:#ffc400;--surface:#191a18;min-height:100vh;background:#111212;color:#f5f4ed;padding-bottom:40px}.presential-topbar{height:72px;padding:0 clamp(18px,5vw,72px);display:flex;align-items:center;justify-content:space-between;border-bottom:1px solid rgba(255,255,255,.08)}.presential-brand{display:flex;align-items:center;text-decoration:none}.presential-back{border:0;background:none;color:#d6d5cd;font:600 13px inherit;cursor:pointer}.presential-back:hover{color:var(--yellow)}.presential-content{width:min(1320px,calc(100% - 36px));margin:0 auto;padding:38px 0}.presential-heading{display:flex;justify-content:space-between;align-items:center;gap:18px;margin-bottom:28px}.presential-eyebrow{color:var(--yellow);font-size:10px;font-weight:850;letter-spacing:.15em}.presential-heading h1{margin:8px 0;font-size:clamp(26px,3vw,38px);letter-spacing:-.04em}.presential-heading p,.presential-section-heading p{margin:0;color:#9c9c93;font-size:13px}.presential-status{border:1px solid rgba(255,255,255,.1);border-radius:99px;padding:9px 14px;font-size:11px;font-weight:800;white-space:nowrap}.presential-status:before{content:'';display:inline-block;width:7px;height:7px;border-radius:50%;margin-right:8px;background:currentColor}.is-open{color:#a9d49d;background:#182119}.is-closed{color:#e6c35a;background:#292516}.presential-layout{display:grid;grid-template-columns:minmax(0,1fr) 370px;align-items:start;gap:22px}.presential-products-panel,.presential-summary,.presential-success{border:1px solid rgba(255,255,255,.08);border-radius:15px;background:var(--surface);padding:22px}.presential-section-heading{display:flex;align-items:center;justify-content:space-between;gap:15px;margin-bottom:18px}.presential-section-heading h2,.presential-summary h2{margin:0 0 5px;font-size:17px}.presential-refresh,.presential-secondary{border:1px solid rgba(255,255,255,.13);border-radius:8px;background:transparent;color:#dddcd4;padding:9px 12px;font-size:11px;font-weight:750;cursor:pointer}.presential-product-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:13px}.presential-product-card{overflow:hidden;display:grid;grid-template-columns:76px minmax(0,1fr) auto;align-items:center;gap:11px;min-height:104px;padding:10px;border:1px solid rgba(255,255,255,.08);border-radius:11px;background:#141513}.presential-product-card img,.presential-product-placeholder{width:76px;height:76px;border-radius:8px;object-fit:cover}.presential-product-placeholder{display:grid;place-items:center;background:#292a26;color:var(--yellow);font-size:24px;font-weight:900}.presential-product-info{min-width:0}.presential-product-info h3{margin:0 0 4px;font-size:13px;overflow-wrap:anywhere}.presential-product-info p{margin:0 0 6px;color:#92928a;font-size:10px;line-height:1.4;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}.presential-product-info strong{color:var(--yellow);font-size:12px}.presential-quantity{display:flex;align-items:center;border:1px solid rgba(255,255,255,.1);border-radius:7px;overflow:hidden}.presential-quantity button{width:27px;height:30px;border:0;background:#242521;color:#fff;font-size:17px;cursor:pointer}.presential-quantity input{width:30px;height:30px;padding:0;border:0;background:#191a18;color:#fff;text-align:center;font-size:11px}.presential-summary{position:sticky;top:16px}.presential-empty-summary{padding:20px 0;color:#96968e;font-size:12px}.presential-summary-list{list-style:none;padding:0;margin:16px 0}.presential-summary-list li{display:grid;grid-template-columns:minmax(0,1fr) auto 20px;align-items:center;gap:9px;padding:10px 0;border-bottom:1px solid rgba(255,255,255,.07)}.presential-summary-list li div{display:grid;gap:4px;min-width:0}.presential-summary-list strong{font-size:12px}.presential-summary-list small{color:#999990;font-size:10px}.presential-summary-list b{font-size:11px}.presential-summary-list button{border:0;background:none;color:#b9b8b0;font-size:18px;cursor:pointer}.presential-total{display:flex;justify-content:space-between;align-items:center;padding:15px 0;border-top:1px solid rgba(255,255,255,.1);font-size:12px}.presential-total strong{color:var(--yellow);font-size:22px}.presential-note{margin:-8px 0 17px;color:#8d8d85;font-size:10px}.presential-form{display:grid;gap:9px}.presential-form label{margin-top:6px;color:#c9c8c0;font-size:11px;font-weight:700}.presential-form input,.presential-form select{width:100%;height:42px;border:1px solid rgba(255,255,255,.12);border-radius:8px;background:#121311;color:#f5f4ed;padding:0 12px;font:inherit;font-size:12px}.presential-form input:focus,.presential-form select:focus{outline:2px solid rgba(255,196,0,.5);border-color:var(--yellow)}.presential-primary{min-height:43px;border:0;border-radius:8px;background:var(--yellow);color:#171713;padding:0 16px;font-size:12px;font-weight:850;cursor:pointer}.presential-primary:disabled,.presential-secondary:disabled,.presential-refresh:disabled{opacity:.5;cursor:not-allowed}.presential-submit{margin-top:8px;width:100%}.presential-inline-error{margin:4px 0;color:#ff9b88;font-size:11px;line-height:1.5}.presential-message{padding:15px 17px;border:1px solid rgba(255,255,255,.1);border-radius:10px;background:#1a1b19;color:#cac9c1;font-size:12px}.presential-message p{margin:0}.presential-message button{margin-top:11px;border:0;background:none;color:var(--yellow);font-weight:800;cursor:pointer}.presential-message.is-warning{margin-bottom:20px;border-color:rgba(255,196,0,.22);color:#e5d7a2}.presential-message.is-error{border-color:rgba(255,120,100,.25);color:#ffb7a9}.presential-success{max-width:620px;margin:55px auto;text-align:center;padding:34px}.presential-success-mark{display:grid;place-items:center;width:48px;height:48px;margin:0 auto 14px;border-radius:50%;background:#243322;color:#a9d49d;font-size:24px}.presential-success h2{margin:7px 0;color:var(--yellow);font-size:30px}.presential-success>p:not(.presential-eyebrow){color:#c3c2bb;font-size:13px}.presential-success dl{margin:23px 0;text-align:left}.presential-success dl div{display:flex;justify-content:space-between;gap:12px;padding:11px 0;border-bottom:1px solid rgba(255,255,255,.08);font-size:12px}.presential-success dt{color:#999990}.presential-success dd{margin:0;text-align:right}.presential-success-actions{display:flex;justify-content:center;flex-wrap:wrap;gap:10px}.presential-success-actions .presential-primary,.presential-success-actions .presential-secondary{min-height:42px}@media(max-width:980px){.presential-layout{grid-template-columns:minmax(0,1fr) 320px}.presential-product-grid{grid-template-columns:repeat(auto-fill,minmax(200px,1fr))}}@media(max-width:760px){.presential-layout{grid-template-columns:minmax(0,1fr)}.presential-summary{position:static;grid-row:1}.presential-topbar{height:62px}.presential-content{padding-top:25px}.presential-product-grid{grid-template-columns:repeat(2,minmax(0,1fr))}}@media(max-width:540px){.presential-content{width:calc(100% - 24px)}.presential-heading{align-items:flex-start;flex-direction:column}.presential-products-panel,.presential-summary{padding:15px}.presential-product-grid{grid-template-columns:minmax(0,1fr)}.presential-product-card{grid-template-columns:68px minmax(0,1fr) auto}.presential-product-card img,.presential-product-placeholder{width:68px;height:68px}.presential-success{margin:30px auto;padding:24px 17px}.presential-back span{font-size:11px}}
.presential-confirm-backdrop{position:fixed;z-index:100;inset:0;display:grid;place-items:center;padding:18px;background:#000b}.presential-confirm-dialog{width:min(460px,100%);padding:25px;border:1px solid rgba(255,196,0,.2);border-radius:14px;background:#1c1d1a;box-shadow:0 20px 80px #0009}.presential-confirm-dialog h2{margin:9px 0;color:#f0eee6;font-size:19px}.presential-confirm-dialog p{color:#aaa89e;font-size:12px;line-height:1.65}.presential-confirm-dialog p strong{color:#f1eee3}.presential-confirm-actions{display:flex;justify-content:flex-end;gap:9px;margin-top:20px}.presential-confirm-actions button{min-height:40px}.presential-back{min-width:42px;min-height:42px;padding:0 10px;border:1px solid rgba(255,255,255,.1);border-radius:9px;background:#191a18;color:#d6d5cd;font:600 13px inherit;cursor:pointer;transition:border-color .18s,color .18s}.presential-back:hover{border-color:rgba(255,196,0,.5);color:var(--yellow)}
@media(max-width:420px){.presential-confirm-actions{flex-direction:column-reverse}.presential-confirm-actions button{width:100%}}
</style>
