<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { AuthError, getStoredUser, logout } from '../services/auth'
import { CustomerOrdersError, getMyOrder, getMyOrders, type CustomerOrder, type CustomerOrderLine, type OrderStatus } from '../services/customer-orders'

const user = getStoredUser()!
const orders = ref<CustomerOrder[]>([])
const loading = ref(true)
const error = ref('')
type MainOrderFilter = 'TODOS' | 'EN_CURSO' | 'HISTORIAL'
const filter = ref<MainOrderFilter>('TODOS')
const stateFilter = ref<'TODOS' | OrderStatus>('TODOS')
const selectedOrder = ref<CustomerOrder | null>(null)
const selectedLines = ref<CustomerOrderLine[]>([])
const detailLoading = ref(false)
const detailError = ref('')
const loggingOut = ref(false)
let refreshTimer: number | undefined
let ordersRequestRunning = false

const statuses: OrderStatus[] = ['RECIBIDO', 'EN_PREPARACION', 'LISTO', 'ENTREGADO', 'CANCELADO']
const activeStatuses: OrderStatus[] = ['RECIBIDO', 'EN_PREPARACION', 'LISTO']
const historyStatuses: OrderStatus[] = ['ENTREGADO', 'CANCELADO']
const activeCount = computed(() => orders.value.filter((order) => activeStatuses.includes(order.estado)).length)
const historyCount = computed(() => orders.value.filter((order) => historyStatuses.includes(order.estado)).length)
const availableStateOptions = computed(() => {
  if (filter.value === 'EN_CURSO') return activeStatuses
  if (filter.value === 'HISTORIAL') return historyStatuses
  return statuses
})
const filteredOrders = computed(() => orders.value.filter((order) => {
  const belongsToTab = filter.value === 'TODOS'
    || (filter.value === 'EN_CURSO' && activeStatuses.includes(order.estado))
    || (filter.value === 'HISTORIAL' && historyStatuses.includes(order.estado))
  return belongsToTab && (stateFilter.value === 'TODOS' || order.estado === stateFilter.value)
}))
const unitCount = (order: CustomerOrder) => order.detalles.reduce((sum, line) => sum + Number(line.cantidad), 0)
const money = (value: number | string) => `$${Number(value).toFixed(2)}`
const date = (value: string) => new Date(value).toLocaleString('es-PA', { dateStyle: 'medium', timeStyle: 'short' })
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())
const statusText: Record<OrderStatus, string> = {
  RECIBIDO: 'Pendiente de confirmación', EN_PREPARACION: 'En preparación', LISTO: 'Listo para retirar o entregar',
  ENTREGADO: 'Pedido entregado', CANCELADO: 'Pedido cancelado',
}
const progressIndex = (status: OrderStatus) => status === 'RECIBIDO' ? 0 : status === 'EN_PREPARACION' ? 1 : status === 'LISTO' ? 2 : status === 'ENTREGADO' ? 3 : -1

function selectMainFilter(next: MainOrderFilter) {
  filter.value = next
  if (stateFilter.value !== 'TODOS' && !availableStateOptions.value.includes(stateFilter.value)) stateFilter.value = 'TODOS'
}

function resetFilters() {
  filter.value = 'TODOS'
  stateFilter.value = 'TODOS'
}

async function loadOrders(showLoader = false) {
  if (ordersRequestRunning) return
  ordersRequestRunning = true
  if (showLoader) loading.value = true
  error.value = ''
  try {
    orders.value = await getMyOrders()
    if (selectedOrder.value) {
      selectedOrder.value = orders.value.find((order) => order.id_pedido === selectedOrder.value?.id_pedido) ?? selectedOrder.value
    }
  }
  catch (cause) { error.value = cause instanceof CustomerOrdersError ? cause.message : 'No fue posible cargar tus pedidos.' }
  finally { loading.value = false; ordersRequestRunning = false }
}

async function openDetails(order: CustomerOrder) {
  selectedOrder.value = order
  selectedLines.value = []
  detailError.value = ''
  detailLoading.value = true
  try {
    const result = await getMyOrder(order.id_pedido)
    selectedOrder.value = result.pedido
    selectedLines.value = result.detalles
  } catch (cause) {
    detailError.value = cause instanceof CustomerOrdersError ? cause.message : 'No fue posible cargar el detalle.'
  } finally { detailLoading.value = false }
}

function onVisibility() {
  if (document.visibilityState === 'visible') void loadOrders()
}

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  try { await logout(); window.location.assign('/') }
  catch (cause) { error.value = cause instanceof AuthError ? cause.message : 'No fue posible cerrar la sesión.' }
  finally { loggingOut.value = false }
}

onMounted(() => {
  void loadOrders(true)
  refreshTimer = window.setInterval(() => { if (document.visibilityState === 'visible') void loadOrders() }, 30000)
  document.addEventListener('visibilitychange', onVisibility)
})
onUnmounted(() => {
  if (refreshTimer !== undefined) window.clearInterval(refreshTimer)
  document.removeEventListener('visibilitychange', onVisibility)
})
</script>

<template>
  <main class="orders-page">
    <header class="cart-page-header orders-page-header">
      <a class="cart-brand" href="/menu" aria-label="Mordisko, volver al menú"><MordiskoLogo /></a>
      <ClientNavigation active="orders" />
      <div class="cart-page-user"><span class="cart-page-avatar">{{ initials }}</span><span class="cart-page-user-name">{{ user.nombre_usuario }}</span><button type="button" :disabled="loggingOut" @click="signOut">{{ loggingOut ? 'Saliendo…' : 'Salir' }}</button></div>
    </header>

    <section class="orders-content" aria-labelledby="orders-title">
      <a class="cart-back-link" href="/menu"><span aria-hidden="true">&lt;</span> Volver al menú</a>
      <div class="orders-heading">
        <div><span class="cart-eyebrow"><i></i> TU HISTORIAL MORDISKO</span><h1 id="orders-title">Mis <em>pedidos</em></h1><p>Consulta tus compras y sigue su preparación.</p></div>
        <div class="orders-heading-actions"><a class="history-open-link" href="/pedidos/historial">Historial completo <span aria-hidden="true">→</span></a><button class="orders-refresh" type="button" :disabled="loading" @click="loadOrders(true)"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M20 7v5h-5M4 17v-5h5m10-1a7 7 0 0 0-12.1-4.8L4 8m16 8-2.9 2.8A7 7 0 0 1 5 13" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>Actualizar</button></div>
      </div>

      <div class="orders-filter-toolbar">
        <div class="orders-filter-tabs" role="tablist" aria-label="Categoría de pedidos">
          <button type="button" role="tab" :aria-selected="filter === 'TODOS'" :class="{ selected: filter === 'TODOS' }" @click="selectMainFilter('TODOS')">Todos <b>{{ orders.length }}</b></button>
          <button type="button" role="tab" :aria-selected="filter === 'EN_CURSO'" :class="{ selected: filter === 'EN_CURSO' }" @click="selectMainFilter('EN_CURSO')">En curso <b>{{ activeCount }}</b></button>
          <button type="button" role="tab" :aria-selected="filter === 'HISTORIAL'" :class="{ selected: filter === 'HISTORIAL' }" @click="selectMainFilter('HISTORIAL')">Historial <b>{{ historyCount }}</b></button>
        </div>
        <label class="orders-state-filter"><span>Estado</span><select v-model="stateFilter" aria-label="Filtrar por estado del pedido">
          <option value="TODOS">Todos los estados</option>
          <option v-for="status in availableStateOptions" :key="status" :value="status">{{ statusText[status] }}</option>
        </select></label>
      </div>

      <div v-if="loading" class="orders-state-card"><span class="orders-spinner"></span><p>Cargando tus pedidos…</p></div>
      <div v-else-if="error" class="orders-state-card" role="alert"><span class="orders-state-mark">!</span><h2>No pudimos cargar tus pedidos</h2><p>{{ error }}</p><button class="cart-primary-button" type="button" @click="loadOrders(true)">Intentar de nuevo</button></div>
      <div v-else-if="!orders.length" class="orders-state-card"><span class="orders-state-mark">M</span><h2>Aún no tienes pedidos</h2><p>Cuando realices un pedido, aquí podrás consultar su estado y sus detalles.</p><a class="cart-primary-button" href="/menu">Explorar el menú <span>→</span></a></div>
      <div v-else-if="!filteredOrders.length" class="orders-state-card"><span class="orders-state-mark">—</span><h2>No hay pedidos en este filtro</h2><p>Prueba con otra opción para consultar tus pedidos.</p><button class="cart-secondary-button orders-filter-reset" type="button" @click="resetFilters">Ver todos</button></div>
      <div v-else class="orders-list">
        <article v-for="order in filteredOrders" :key="order.id_pedido" class="order-card">
          <div class="order-card-top"><div><span class="order-number-label">PEDIDO</span><h2>{{ order.numero_pedido }}</h2><time>{{ date(order.fecha_pedido) }}</time></div><span class="order-status" :class="`status-${order.estado.toLowerCase()}`"><i></i>{{ statusText[order.estado] }}</span></div>
          <div v-if="order.estado !== 'CANCELADO'" class="order-progress" :aria-label="`Estado: ${statusText[order.estado]}`"><div v-for="(step, index) in ['Recibido', 'En preparación', 'Listo', 'Entregado']" :key="step" class="order-progress-step" :class="{ reached: index <= progressIndex(order.estado) }"><span>{{ index < progressIndex(order.estado) ? '✓' : index + 1 }}</span><small>{{ step }}</small></div></div>
          <p v-else class="order-cancelled-note">Este pedido fue cancelado.</p>
          <div class="order-card-summary"><span>{{ unitCount(order) }} {{ unitCount(order) === 1 ? 'unidad' : 'unidades' }} <b>·</b> {{ order.detalles.map((line) => line.nombre_producto).join(', ') }}</span><strong>{{ money(order.total) }}</strong></div>
          <div class="order-card-bottom"><span>{{ order.metodo_pago_solicitado || 'Método de pago no disponible' }} <i>·</i> Pago {{ order.estado_pago || 'no disponible' }}</span><div class="order-card-actions"><button type="button" @click="openDetails(order)">Vista rápida</button><a class="order-detail-link" :href="`/pedidos/${order.id_pedido}/detalle`">Ver pedido</a><a class="order-track-link" :href="`/pedidos/${order.id_pedido}/seguimiento`">Seguimiento <span>→</span></a></div></div>
        </article>
      </div>
    </section>

    <div v-if="selectedOrder" class="orders-modal-backdrop" @click.self="selectedOrder = null">
      <section class="orders-detail-modal" role="dialog" aria-modal="true" :aria-labelledby="'detail-title'">
        <header><div><span class="cart-eyebrow"><i></i> DETALLE DEL PEDIDO</span><h2 id="detail-title">{{ selectedOrder.numero_pedido }}</h2></div><button type="button" aria-label="Cerrar detalle" @click="selectedOrder = null">×</button></header>
        <p class="orders-detail-date">{{ date(selectedOrder.fecha_pedido) }} <span>·</span> {{ statusText[selectedOrder.estado] }}</p>
        <p v-if="detailLoading" class="orders-detail-message">Cargando el detalle…</p>
        <div v-else-if="detailError" class="orders-detail-message" role="alert">{{ detailError }} <button type="button" @click="openDetails(selectedOrder!)">Reintentar</button></div>
        <template v-else>
          <article v-for="line in selectedLines" :key="line.id_detalle" class="order-detail-line"><div class="order-detail-line-top"><strong>{{ line.cantidad }} × {{ line.nombre_producto }}</strong><b>{{ money(line.subtotal) }}</b></div><small>{{ money(line.precio_unitario) }} por unidad</small><p v-if="line.observaciones">{{ line.observaciones }}</p><ul v-if="line.personalizaciones.length" class="order-customizations"><li v-for="(customization, index) in line.personalizaciones" :key="`${line.id_detalle}-${customization.id_ingrediente}-${index}`" :class="customization.accion === 'QUITAR' ? 'removed' : 'added'"><span>{{ customization.accion === 'QUITAR' ? '− Sin ' : '+ Extra ' }}</span>{{ customization.nombre_ingrediente || `Ingrediente #${customization.id_ingrediente}` }} · {{ customization.cantidad }}</li></ul><small v-else class="order-original-recipe">Sin cambios de ingredientes registrados</small></article>
          <div class="order-detail-total"><span>Total</span><strong>{{ money(selectedOrder.total) }}</strong></div>
          <div class="order-detail-payment"><span>Pago solicitado</span><strong>{{ selectedOrder.metodo_pago_solicitado || 'No disponible' }} · {{ selectedOrder.estado_pago || 'Estado no disponible' }}</strong></div>
        </template>
      </section>
    </div>
  </main>
</template>
