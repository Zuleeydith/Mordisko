<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { getStoredUser } from '../services/auth'
import { CustomerOrdersError, getMyOrders, type CustomerOrder } from '../services/customer-orders'

type HistoryFilter = 'TODOS' | 'ENTREGADO' | 'CANCELADO'

const user = getStoredUser()!
const orders = ref<CustomerOrder[]>([])
const loading = ref(true)
const error = ref('')
const errorStatus = ref<number | undefined>()
const refreshing = ref(false)
const filter = ref<HistoryFilter>('TODOS')
const search = ref('')

const historicalOrders = computed(() => orders.value
  .filter((order) => order.estado === 'ENTREGADO' || order.estado === 'CANCELADO')
  .sort((a, b) => new Date(b.fecha_pedido).getTime() - new Date(a.fecha_pedido).getTime()))
const deliveredCount = computed(() => historicalOrders.value.filter((order) => order.estado === 'ENTREGADO').length)
const cancelledCount = computed(() => historicalOrders.value.filter((order) => order.estado === 'CANCELADO').length)
const filteredOrders = computed(() => {
  const query = search.value.trim().toLocaleLowerCase('es-PA')
  return historicalOrders.value.filter((order) => {
    const matchesFilter = filter.value === 'TODOS' || order.estado === filter.value
    const matchesSearch = !query || order.numero_pedido.toLocaleLowerCase('es-PA').includes(query)
    return matchesFilter && matchesSearch
  })
})

const statusNames: Record<'ENTREGADO' | 'CANCELADO', string> = {
  ENTREGADO: 'Pedido entregado',
  CANCELADO: 'Pedido cancelado',
}
const date = (value: string | null | undefined) => {
  if (!value) return 'Fecha no disponible'
  const parsed = new Date(value)
  return Number.isNaN(parsed.getTime()) ? 'Fecha no disponible' : parsed.toLocaleString('es-PA', { dateStyle: 'medium', timeStyle: 'short' })
}
const money = (value: number | string | null | undefined) => value == null ? 'No disponible' : `B/. ${Number(value).toFixed(2)}`
const itemCount = (order: CustomerOrder) => order.detalles.reduce((sum, line) => sum + Number(line.cantidad || 0), 0)
const productSummary = (order: CustomerOrder) => {
  const lines = order.detalles
  if (!lines.length) return 'Resumen de productos no disponible'
  const first = lines[0]
  const additional = lines.length - 1
  return `${first.nombre_producto} × ${first.cantidad}${additional ? ` y ${additional} ${additional === 1 ? 'producto más' : 'productos más'}` : ''}`
}
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())

async function loadOrders(showLoader = false) {
  if (showLoader) loading.value = true
  else refreshing.value = true
  error.value = ''
  errorStatus.value = undefined
  try {
    orders.value = await getMyOrders()
  } catch (cause) {
    error.value = cause instanceof CustomerOrdersError ? cause.message : 'No fue posible cargar tu historial.'
    errorStatus.value = cause instanceof CustomerOrdersError ? cause.status : undefined
  } finally {
    loading.value = false
    refreshing.value = false
  }
}

onMounted(() => void loadOrders(true))
</script>

<template>
  <main class="orders-page history-page">
    <header class="cart-page-header orders-page-header">
      <a class="cart-brand" href="/menu" aria-label="Mordisko, volver al menú"><MordiskoLogo /></a>
      <ClientNavigation active="orders" />
      <div class="cart-page-user"><span class="cart-page-avatar">{{ initials }}</span><span class="cart-page-user-name">{{ user.nombre_usuario }}</span></div>
    </header>

    <section class="orders-content" aria-labelledby="history-title">
      <a class="cart-back-link" href="/pedidos"><span aria-hidden="true">&lt;</span> Volver a Mis pedidos</a>
      <div class="orders-heading history-heading">
        <div>
          <span class="cart-eyebrow"><i></i> TUS COMPRAS ANTERIORES</span>
          <h1 id="history-title">Historial de <em>pedidos</em></h1>
          <p>Consulta tus pedidos anteriores y revisa sus detalles.</p>
        </div>
        <button class="orders-refresh" type="button" :disabled="loading || refreshing" @click="loadOrders()">
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M20 7v5h-5M4 17v-5h5m10-1a7 7 0 0 0-12.1-4.8L4 8m16 8-2.9 2.8A7 7 0 0 1 5 13" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
          {{ refreshing ? 'Actualizando…' : 'Actualizar' }}
        </button>
      </div>

      <div class="history-toolbar">
        <div class="history-filter-tabs" role="tablist" aria-label="Filtrar pedidos históricos">
          <button type="button" role="tab" :aria-selected="filter === 'TODOS'" :class="{ selected: filter === 'TODOS' }" @click="filter = 'TODOS'">Todos <b>{{ historicalOrders.length }}</b></button>
          <button type="button" role="tab" :aria-selected="filter === 'ENTREGADO'" :class="{ selected: filter === 'ENTREGADO' }" @click="filter = 'ENTREGADO'">Entregados <b>{{ deliveredCount }}</b></button>
          <button type="button" role="tab" :aria-selected="filter === 'CANCELADO'" :class="{ selected: filter === 'CANCELADO' }" @click="filter = 'CANCELADO'">Cancelados <b>{{ cancelledCount }}</b></button>
        </div>
        <label class="history-search">
          <span class="visually-hidden">Buscar por número de pedido</span>
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.8" stroke="currentColor" stroke-width="1.7"/><path d="m16 16 4.5 4.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
          <input v-model="search" type="search" placeholder="Buscar número de pedido" />
          <button v-if="search" type="button" aria-label="Limpiar búsqueda" @click="search = ''">×</button>
        </label>
      </div>

      <div v-if="loading" class="orders-state-card"><span class="orders-spinner"></span><p>Cargando historial…</p></div>
      <div v-else-if="error" class="orders-state-card" role="alert">
        <span class="orders-state-mark">!</span>
        <h2>{{ errorStatus === 403 ? 'Acceso no autorizado' : 'No pudimos cargar tu historial' }}</h2>
        <p>{{ errorStatus === 403 ? 'Esta consulta solo está disponible para el cliente autenticado.' : error }}</p>
        <button v-if="errorStatus !== 403" class="cart-primary-button" type="button" @click="loadOrders(true)">Intentar de nuevo</button>
        <a v-else class="cart-secondary-button" href="/">Volver al inicio de sesión</a>
      </div>
      <div v-else-if="!historicalOrders.length" class="orders-state-card">
        <span class="orders-state-mark">M</span><h2>Aún no tienes pedidos anteriores</h2>
        <p>Los pedidos entregados o cancelados aparecerán aquí para que puedas consultar sus detalles.</p>
        <a class="cart-primary-button" href="/menu">Explorar el menú <span>→</span></a>
      </div>
      <div v-else-if="!filteredOrders.length" class="orders-state-card">
        <span class="orders-state-mark">—</span><h2>No encontramos coincidencias</h2>
        <p>Prueba con otro número de pedido o selecciona otro filtro.</p>
        <button class="cart-secondary-button history-reset" type="button" @click="search = ''; filter = 'TODOS'">Ver todo el historial</button>
      </div>
      <div v-else class="history-list">
        <article v-for="order in filteredOrders" :key="order.id_pedido" class="history-order-card">
          <div class="history-order-main">
            <div class="history-order-top">
              <div class="history-order-id"><span class="order-number-label">PEDIDO</span><h2>{{ order.numero_pedido }}</h2></div>
              <span class="order-status" :class="`status-${order.estado.toLowerCase()}`"><i></i>{{ statusNames[order.estado as 'ENTREGADO' | 'CANCELADO'] }}</span>
            </div>
            <div class="history-order-meta"><time>{{ date(order.fecha_pedido) }}</time><span class="history-type-badge">{{ order.tipo_pedido === 'PRESENCIAL' ? 'Presencial' : 'Plataforma' }}</span></div>
            <div class="history-order-summary"><span>{{ itemCount(order) }} {{ itemCount(order) === 1 ? 'unidad' : 'unidades' }} <i>·</i> {{ productSummary(order) }}</span><strong>{{ money(order.total) }}</strong></div>
          </div>
          <div class="history-order-footer">
            <span>{{ order.metodo_pago_solicitado || 'Método de pago no disponible' }} <i>·</i> Pago {{ order.estado_pago || 'no disponible' }}</span>
            <a :href="`/pedidos/${order.id_pedido}/detalle?from=historial`">Ver detalle <b aria-hidden="true">→</b></a>
          </div>
        </article>
      </div>
    </section>
  </main>
</template>
