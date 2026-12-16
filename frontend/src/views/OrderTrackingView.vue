<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { getStoredUser } from '../services/auth'
import { CustomerOrdersError, getMyOrder, type CustomerOrder, type CustomerOrderLine, type OrderHistoryEvent, type OrderStatus } from '../services/customer-orders'

const props = defineProps<{ orderId: number }>()
const user = getStoredUser()!
const order = ref<CustomerOrder | null>(null)
const lines = ref<CustomerOrderLine[]>([])
const history = ref<OrderHistoryEvent[]>([])
const loading = ref(true)
const error = ref('')
const errorStatus = ref<number | undefined>()
const refreshing = ref(false)
let pollTimer: number | undefined
let requestInFlight = false

const steps = [
  { key: 'RECIBIDO', label: 'Recibido' },
  { key: 'EN_PREPARACION', label: 'En preparación' },
  { key: 'LISTO', label: 'Listo' },
  { key: 'ENTREGADO', label: 'Entregado' },
] as const
const statusNames: Record<OrderStatus, string> = {
  RECIBIDO: 'Pedido recibido', EN_PREPARACION: 'En preparación', LISTO: 'Listo para entregar',
  ENTREGADO: 'Pedido entregado', CANCELADO: 'Pedido cancelado',
}
const statusMessages: Record<OrderStatus, string> = {
  RECIBIDO: 'Tu pedido fue recibido y está pendiente de revisión.',
  EN_PREPARACION: 'Tu pedido se está preparando.',
  LISTO: 'Tu pedido está listo para entregar.',
  ENTREGADO: 'Tu pedido fue entregado. El seguimiento ha finalizado.',
  CANCELADO: 'Este pedido fue cancelado. El progreso de preparación no continúa.',
}
const stepIndex = computed(() => order.value ? steps.findIndex((step) => step.key === order.value?.estado) : -1)
const terminal = computed(() => order.value?.estado === 'ENTREGADO' || order.value?.estado === 'CANCELADO')
const money = (value: number | string) => `$${Number(value).toFixed(2)}`
const date = (value: string) => new Date(value).toLocaleString('es-PA', { dateStyle: 'medium', timeStyle: 'short' })
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())

function stopPolling() {
  if (pollTimer !== undefined) window.clearInterval(pollTimer)
  pollTimer = undefined
}

function startPolling() {
  stopPolling()
  if (order.value && !error.value && !terminal.value) pollTimer = window.setInterval(() => {
    if (document.visibilityState === 'visible') void loadOrder()
  }, 30000)
}

async function loadOrder(showLoading = false) {
  if (requestInFlight) return
  requestInFlight = true
  if (showLoading) loading.value = true
  refreshing.value = !showLoading
  error.value = ''
  errorStatus.value = undefined
  try {
    const result = await getMyOrder(props.orderId)
    order.value = result.pedido
    lines.value = result.detalles
    history.value = result.historial ?? []
    if (terminal.value) stopPolling()
  } catch (cause) {
    error.value = cause instanceof CustomerOrdersError ? cause.message : 'No fue posible consultar el seguimiento.'
    errorStatus.value = cause instanceof CustomerOrdersError ? cause.status : undefined
  } finally {
    loading.value = false
    refreshing.value = false
    requestInFlight = false
  }
}

function handleVisibility() {
  if (document.visibilityState === 'visible' && !terminal.value) void loadOrder()
}

onMounted(async () => {
  await loadOrder(true)
  startPolling()
  document.addEventListener('visibilitychange', handleVisibility)
})
onUnmounted(() => {
  stopPolling()
  document.removeEventListener('visibilitychange', handleVisibility)
})
watch(() => props.orderId, async () => {
  stopPolling()
  order.value = null
  lines.value = []
  history.value = []
  await loadOrder(true)
  startPolling()
})
</script>

<template>
  <main class="tracking-page">
    <header class="cart-page-header tracking-header">
      <a class="cart-brand" href="/menu" aria-label="Mordisko, volver al menú"><MordiskoLogo /></a>
      <ClientNavigation active="tracking" />
      <div class="cart-page-user"><span class="cart-page-avatar">{{ initials }}</span><span class="cart-page-user-name">{{ user.nombre_usuario }}</span></div>
    </header>

    <section class="tracking-shell" aria-labelledby="tracking-title">
      <a class="cart-back-link tracking-back" href="/pedidos"><span aria-hidden="true">&lt;</span> Regresar a Mis pedidos</a>
      <div v-if="loading" class="tracking-loading"><span class="orders-spinner"></span><p>Consultando el estado real de tu pedido…</p></div>
      <div v-else-if="error" class="tracking-error" role="alert">
        <span class="orders-state-mark">!</span><h1>{{ errorStatus === 403 || errorStatus === 404 ? 'Pedido no disponible' : 'No pudimos cargar el seguimiento' }}</h1>
        <p>{{ errorStatus === 403 || errorStatus === 404 ? 'No encontramos un pedido que puedas consultar con esta cuenta.' : error }}</p>
        <button v-if="errorStatus !== 403 && errorStatus !== 404" class="cart-primary-button" type="button" @click="loadOrder(true)">Intentar de nuevo</button>
        <a class="cart-secondary-button tracking-return-button" href="/pedidos">Volver a Mis pedidos</a>
      </div>
      <template v-else-if="order">
        <section class="tracking-hero-card">
          <div class="tracking-title-row"><div><span class="cart-eyebrow"><i></i> SEGUIMIENTO DE PEDIDO</span><h1 id="tracking-title">Pedido <em>#{{ order.numero_pedido }}</em></h1><time>{{ date(order.fecha_pedido) }}</time></div><button class="orders-refresh" type="button" :disabled="refreshing" @click="loadOrder()"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M20 7v5h-5M4 17v-5h5m10-1a7 7 0 0 0-12.1-4.8L4 8m16 8-2.9 2.8A7 7 0 0 1 5 13" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>{{ refreshing ? 'Actualizando…' : 'Actualizar' }}</button></div>

          <p class="tracking-current-status" :class="`tracking-${order.estado.toLowerCase()}`">{{ statusNames[order.estado] }}</p>

          <div v-if="order.estado !== 'CANCELADO'" class="tracking-progress" :aria-label="`Estado actual: ${statusNames[order.estado]}`">
            <div v-for="(step, index) in steps" :key="step.key" class="tracking-progress-step" :class="{ reached: index <= stepIndex, current: index === stepIndex }">
              <span class="tracking-step-icon" aria-hidden="true"><svg v-if="index < stepIndex" viewBox="0 0 20 20" fill="none"><path d="m4 10 4 4 8-8" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg><template v-else>{{ index + 1 }}</template></span><small>{{ step.label }}</small>
            </div>
          </div>
          <div v-else class="tracking-cancelled-state"><span>×</span><strong>Pedido cancelado</strong></div>

          <div class="tracking-brand-art" aria-hidden="true">
            <svg viewBox="0 0 260 190" fill="none">
              <path d="M78 102c0-22 23-39 52-39s52 17 52 39v8H78v-8Z" stroke="currentColor" stroke-width="5" stroke-linejoin="round"/>
              <path d="M91 92c8-18 21-28 39-28 17 0 31 10 39 28M106 79c4-16 12-27 24-27s20 11 24 27" stroke="currentColor" stroke-width="5" stroke-linecap="round"/>
              <path d="M118 52v-8m24 8v-8m-12 8V34" stroke="currentColor" stroke-width="4" stroke-linecap="round"/>
              <path d="M73 111h114l-10 15H83l-10-15Z" fill="currentColor" opacity=".9"/>
              <path d="M92 128c8 3 13-3 20 0s13-3 20 0 13-3 20 0 13-3 20 0M83 139c8 3 13-3 20 0s13-3 20 0 13-3 20 0 13-3 20 0 13-3 20 0" stroke="currentColor" stroke-width="4" stroke-linecap="round"/>
              <path d="M39 119h30m123 0h30M59 151h25m91 0h27" stroke="currentColor" stroke-width="3" stroke-linecap="round" opacity=".6"/>
              <path d="m47 76 8 8m160-9-8 8M67 47l3 11m121-11-3 11" stroke="currentColor" stroke-width="3" stroke-linecap="round" opacity=".8"/>
            </svg>
            <span>MORDISKO · FOOD TRUCK</span>
          </div>
          <h2 class="tracking-message">{{ statusMessages[order.estado] }}</h2>
          <p v-if="!terminal" class="tracking-refresh-note">El estado se actualiza desde el sistema. No se muestra un tiempo estimado porque el pedido no incluye uno.</p>
          <p v-else class="tracking-refresh-note">El seguimiento ha finalizado.</p>
        </section>

        <div class="tracking-information-grid">
          <section class="tracking-panel" aria-labelledby="history-title"><div class="tracking-panel-heading"><div><span class="cart-eyebrow"><i></i> ACTIVIDAD REGISTRADA</span><h2 id="history-title">Historial del pedido</h2></div><span class="tracking-event-count">{{ history.length }} {{ history.length === 1 ? 'evento' : 'eventos' }}</span></div>
            <ol v-if="history.length" class="tracking-timeline"><li v-for="(event, index) in history" :key="`${event.fecha}-${index}`" class="tracking-timeline-event"><span class="tracking-timeline-dot"></span><div><strong>{{ statusNames[event.estado_actual] }}</strong><small>{{ date(event.fecha) }}</small><p v-if="event.estado_anterior">Estado anterior: {{ statusNames[event.estado_anterior] }}</p><p v-else>Registro inicial del pedido</p></div></li></ol>
            <p v-else class="tracking-no-history">Todavía no hay eventos de historial registrados para este pedido.</p>
          </section>

          <section class="tracking-panel tracking-order-summary" aria-labelledby="tracking-summary-title"><div class="tracking-panel-heading"><div><span class="cart-eyebrow"><i></i> TU COMPRA</span><h2 id="tracking-summary-title">Resumen del pedido</h2></div></div>
            <article v-for="line in lines" :key="line.id_detalle" class="tracking-product-line"><div><strong>{{ line.cantidad }} × {{ line.nombre_producto }}</strong><small>{{ money(line.precio_unitario) }} por unidad</small><p v-if="line.observaciones">{{ line.observaciones }}</p><ul v-if="line.personalizaciones.length" class="tracking-customizations"><li v-for="(item, index) in line.personalizaciones" :key="`${line.id_detalle}-${item.id_ingrediente}-${index}`" :class="item.accion === 'QUITAR' ? 'removed' : 'added'"><span>{{ item.accion === 'QUITAR' ? '− Sin ' : '+ Extra ' }}</span>{{ item.nombre_ingrediente || `Ingrediente #${item.id_ingrediente}` }} · {{ item.cantidad }}</li></ul></div><b>{{ money(line.subtotal) }}</b></article>
            <div class="tracking-total-row"><span>Total registrado</span><strong>{{ money(order.total) }}</strong></div>
            <div class="tracking-payment-row"><span>Pago solicitado</span><strong>{{ order.metodo_pago_solicitado || 'No disponible' }}</strong></div>
            <div class="tracking-payment-row"><span>Estado del pago</span><strong>{{ order.estado_pago || 'No disponible' }}</strong></div>
          </section>
        </div>
      </template>
    </section>
  </main>
</template>
