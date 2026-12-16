<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { AuthError, getStoredUser, logout } from '../services/auth'
import { getAdminDashboard, type DashboardData, type DashboardPeriod } from '../services/admin-dashboard'
import { getUnreadNotifications, NotificationApiError } from '../services/notifications'
import MordiskoLogo from '../components/MordiskoLogo.vue'

const user = getStoredUser()
const period = ref<DashboardPeriod>('7d')
const data = ref<DashboardData | null>(null)
const loading = ref(true)
const error = ref('')
const loggingOut = ref(false)
const logoutError = ref('')
let controller: AbortController | null = null
const unreadNotifications = ref(0)
let notificationPoll: number | undefined

const stateLabels: Record<string, string> = {
  RECIBIDO: 'Pendientes',
  EN_PREPARACION: 'En preparación',
  LISTO: 'Listos',
  ENTREGADO: 'Entregados',
  CANCELADO: 'Cancelados',
}

const periodLabel = computed(() => ({ '7d': 'Últimos 7 días', '30d': 'Últimos 30 días', mes: 'Este mes' })[period.value])
const salesPoints = computed(() => {
  const rows = data.value?.ventas_por_dia ?? []
  if (!rows.length) return ''
  const max = Math.max(...rows.map(row => Number(row.total)), 1)
  return rows.map((row, index) => {
    const x = 20 + (index * 560) / Math.max(rows.length - 1, 1)
    const y = 174 - (Number(row.total) / max) * 144
    return `${x},${y}`
  }).join(' ')
})
const statusRows = computed(() => data.value?.estados_pedido ?? [])
const statusTotal = computed(() => statusRows.value.reduce((sum, row) => sum + Number(row.cantidad), 0))
const paymentTotal = computed(() => (data.value?.ventas_por_metodo_pago ?? []).reduce((sum, row) => sum + Number(row.total), 0))
const paymentRing = computed(() => {
  const rows = data.value?.ventas_por_metodo_pago ?? []
  const cash = rows.find(row => row.metodo_pago === 'EFECTIVO')?.total ?? 0
  const yappy = rows.find(row => row.metodo_pago === 'YAPPY')?.total ?? 0
  const total = Number(cash) + Number(yappy)
  const cashEnd = total ? (Number(cash) / total) * 100 : 0
  return `conic-gradient(#ffc400 0 ${cashEnd}%, #f4e7ae ${cashEnd}% 100%, #343532 100%)`
})
const maxProductUnits = computed(() => Math.max(1, ...(data.value?.productos_mas_vendidos ?? []).map(row => Number(row.unidades_vendidas))))

async function loadDashboard() {
  controller?.abort()
  controller = new AbortController()
  loading.value = true
  error.value = ''
  data.value = null
  try {
    data.value = await getAdminDashboard(period.value, controller.signal)
  } catch (cause) {
    if (cause instanceof DOMException && cause.name === 'AbortError') return
    error.value = cause instanceof Error ? cause.message : 'No fue posible cargar el panel.'
    data.value = null
  } finally {
    loading.value = false
  }
}

function navigate(path: string) {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

function goBack() {
  const referrer = document.referrer
  if (window.history.length > 1 && referrer && new URL(referrer).origin === window.location.origin) {
    window.history.back()
    return
  }
  navigate('/')
}

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  logoutError.value = ''
  try {
    await logout()
    navigate('/')
  } catch (cause) {
    logoutError.value = cause instanceof AuthError ? cause.message : 'No se pudo cerrar la sesión.'
  } finally {
    loggingOut.value = false
  }
}

function formatMoney(value: number | string) {
  return `B/. ${Number(value).toFixed(2)}`
}

function formatDate(value: string) {
  return new Intl.DateTimeFormat('es-PA', { day: '2-digit', month: 'short' }).format(new Date(`${value}T12:00:00`))
}

watch(period, loadDashboard)
onMounted(loadDashboard)
async function loadNotificationCount() {
  try {
    unreadNotifications.value = (await getUnreadNotifications()).total
  } catch (error) {
    if (!(error instanceof NotificationApiError)) return
  }
}
onMounted(() => {
  void loadNotificationCount()
  notificationPoll = window.setInterval(() => {
    if (document.visibilityState === 'visible') void loadNotificationCount()
  }, 30000)
})
function onCashUpdated() { void loadDashboard() }
onMounted(() => window.addEventListener('mordisko:caja-updated', onCashUpdated))
onUnmounted(() => {
  controller?.abort()
  if (notificationPoll !== undefined) window.clearInterval(notificationPoll)
  window.removeEventListener('mordisko:caja-updated', onCashUpdated)
})
</script>

<template>
  <div class="admin-dashboard">
    <aside class="admin-sidebar">
      <a class="admin-brand" href="/admin" @click.prevent="navigate('/admin')">
        <MordiskoLogo />
      </a>
      <div class="admin-sidebar-label">ADMINISTRACIÓN</div>
      <nav aria-label="Navegación administrativa">
        <a class="admin-nav-item active" href="/admin" aria-current="page" @click.prevent="navigate('/admin')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3zM13 3h8v5h-8zM13 10h8v11h-8zM3 13h8v8H3z" /></svg>
          <span>Panel principal</span>
        </a>
        <a class="admin-nav-item" href="/pedidos/gestion" @click.prevent="navigate('/pedidos/gestion')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 6h16v14H4zM8 3v6m8-6v6M7 13h4m2 0h4m-10 4h4" /></svg>
          <span>Pedidos</span>
        </a>
        <a class="admin-nav-item" href="/notificaciones" @click.prevent="navigate('/notificaciones')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4" /></svg>
          <span>Notificaciones</span><b v-if="unreadNotifications" class="admin-notification-count">{{ unreadNotifications > 99 ? '99+' : unreadNotifications }}</b>
        </a>
        <a class="admin-nav-item" href="/pedidos/presenciales" @click.prevent="navigate('/pedidos/presenciales')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 4h16v16H4zM8 8h8m-8 4h8m-8 4h4M17 16v4m-2-2h4" /></svg>
          <span>Pedido presencial</span>
        </a>
        <a class="admin-nav-item" href="/admin/productos" @click.prevent="navigate('/admin/productos')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16M2 7h.01M2 12h.01M2 17h.01" /></svg>
          <span>Productos</span>
        </a>
        <a class="admin-nav-item" href="/admin/inventario" @click.prevent="navigate('/admin/inventario')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v15H4zM8 5V3m8 2V3M8 10h8m-8 4h5" /></svg>
          <span>Inventario</span>
        </a>
        <a class="admin-nav-item" href="/admin/reportes" @click.prevent="navigate('/admin/reportes')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 19V5m0 14h17M8 15l3-4 3 2 5-7" /></svg>
          <span>Reportes</span>
        </a>
        <a class="admin-nav-item" href="/admin/usuarios" @click.prevent="navigate('/admin/usuarios')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="9" cy="8" r="3" /><path d="M3 20a6 6 0 0 1 12 0M17 11a3 3 0 1 0 0-6m1 9a5 5 0 0 1 3 5" /></svg>
          <span>Gestión de usuarios</span>
        </a>
        <a class="admin-nav-item" href="/caja" @click.prevent="navigate('/caja')">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4M8 16h8" /></svg>
          <span>Caja</span>
        </a>
      </nav>
      <div class="admin-sidebar-foot">
        <div class="admin-sidebar-user"><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span><span><b>{{ user?.nombre_usuario || 'Administrador' }}</b><small>Administrador</small></span></div>
        <button class="admin-logout" :disabled="loggingOut" @click="signOut">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 17l5-5-5-5M15 12H3m9-8h7a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-7" /></svg>
          {{ loggingOut ? 'Cerrando sesión…' : 'Cerrar sesión' }}
        </button>
        <p v-if="logoutError" class="admin-logout-error" role="alert">{{ logoutError }}</p>
      </div>
    </aside>

    <main class="admin-main">
      <header class="admin-topbar">
        <button class="admin-back" aria-label="Regresar" title="Regresar" @click="goBack">
          <span aria-hidden="true">&lt;</span>
        </button>
        <div class="admin-topbar-user"><span>{{ user?.nombre_usuario || 'Administrador' }}</span><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span></div>
      </header>

      <div class="admin-content">
        <section class="admin-heading">
          <div><p class="admin-eyebrow">MORDISKO · RESUMEN GENERAL</p><h1>Panel de administración</h1><p>Hola, {{ user?.nombre_usuario || 'administrador' }}. Aquí tienes el estado actual del negocio.</p></div>
          <button class="admin-refresh" :disabled="loading" @click="loadDashboard"><span :class="{ spinning: loading }">↻</span> Actualizar</button>
        </section>

        <section v-if="data && !data.caja_actual" class="admin-cash-context closed" aria-live="polite">
          <span class="admin-cash-context-icon"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4M8 16h8" /></svg></span>
          <div><strong>¿Deseas abrir la caja?</strong><p>La caja se encuentra cerrada. Ábrela para comenzar las operaciones del día.</p></div>
          <button type="button" @click="navigate('/caja?abrir=1')">Abrir caja <span aria-hidden="true">→</span></button>
        </section>
        <section v-else-if="data?.caja_actual" class="admin-cash-context open" aria-live="polite">
          <span class="admin-cash-context-icon"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4M8 16h8" /></svg></span>
          <div><strong>Caja abierta</strong><p>Desde {{ new Intl.DateTimeFormat('es-PA', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(data.caja_actual.fecha_apertura)) }} · Inicial {{ formatMoney(data.caja_actual.monto_inicial) }}</p></div>
          <button type="button" @click="navigate('/caja')">Gestión de caja <span aria-hidden="true">→</span></button>
        </section>

        <div v-if="error" class="admin-alert" role="alert">
          <div><strong>No se pudo cargar el resumen</strong><p>{{ error }}</p></div>
          <button @click="loadDashboard">Reintentar</button>
        </div>

        <div class="admin-kpis" aria-live="polite">
          <article class="admin-kpi"><span class="admin-kpi-icon yellow">B/.</span><div><span>Ventas de hoy</span><strong v-if="data">{{ formatMoney(data.ventas_hoy.total) }}</strong><i v-else class="admin-skeleton"></i><small v-if="data">{{ data.ventas_hoy.cantidad }} ventas confirmadas</small><small v-else>Desde ventas registradas</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">▤</span><div><span>Pedidos de hoy</span><strong v-if="data">{{ data.pedidos_hoy }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Pedidos registrados hoy</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">▧</span><div><span>Pedidos en el período</span><strong v-if="data">{{ data.pedidos_periodo }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>{{ periodLabel }}</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">◷</span><div><span>Pendientes</span><strong v-if="data">{{ statusRows.find(row => row.estado === 'RECIBIDO')?.cantidad ?? 0 }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Estado RECIBIDO · total</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">⌁</span><div><span>En preparación</span><strong v-if="data">{{ statusRows.find(row => row.estado === 'EN_PREPARACION')?.cantidad ?? 0 }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Pedidos activos · total</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">✓</span><div><span>Listos</span><strong v-if="data">{{ statusRows.find(row => row.estado === 'LISTO')?.cantidad ?? 0 }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Esperando entrega · total</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">▣</span><div><span>Caja actual</span><strong v-if="data" class="admin-kpi-status" :class="data.caja_actual ? 'open' : 'closed'">{{ data.caja_actual?.estado || 'CERRADA' }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small v-if="data?.caja_actual">Inicial {{ formatMoney(data.caja_actual.monto_inicial) }}</small><small v-else-if="data">Sin caja abierta</small><small v-else>Consulta no disponible</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon warning">!</span><div><span>Stock bajo</span><strong v-if="data">{{ data.ingredientes_stock_bajo }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Ingredientes para reponer</small></div></article>
        </div>

        <section class="admin-analytics-heading">
          <div><h2>Rendimiento del negocio</h2><p>Ventas confirmadas y actividad de pedidos</p></div>
          <label class="admin-period">Período <select v-model="period" aria-label="Seleccionar período"><option value="7d">Últimos 7 días</option><option value="30d">Últimos 30 días</option><option value="mes">Este mes</option></select></label>
        </section>

        <div class="admin-chart-grid">
          <article class="admin-panel admin-sales-panel">
            <div class="admin-panel-heading"><div><h3>Evolución de ventas</h3><p>Importe de ventas confirmadas · {{ periodLabel }}</p></div><span v-if="data" class="admin-live-dot">Datos reales</span></div>
            <div v-if="loading" class="admin-chart-loading">Consultando ventas…</div>
            <div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div>
            <div v-else-if="data?.ventas_por_dia.every(row => row.total === 0)" class="admin-chart-empty">No hay ventas confirmadas en este período.</div>
            <div v-else-if="data" class="admin-sales-chart">
              <div class="admin-chart-y"><span>B/. {{ Math.max(...data.ventas_por_dia.map(row => row.total)).toFixed(0) }}</span><span>B/. {{ (Math.max(...data.ventas_por_dia.map(row => row.total)) / 2).toFixed(0) }}</span><span>B/. 0</span></div>
              <svg viewBox="0 0 600 190" preserveAspectRatio="none" role="img" :aria-label="`Ventas confirmadas, ${periodLabel}`">
                <defs><linearGradient id="adminSalesFill" x1="0" x2="0" y1="0" y2="1"><stop offset="0%" stop-color="#ffc400" stop-opacity=".24"/><stop offset="100%" stop-color="#ffc400" stop-opacity="0"/></linearGradient></defs>
                <path class="admin-chart-gridline" d="M20 30H580M20 102H580M20 174H580" />
                <polygon v-if="salesPoints" :points="`20,174 ${salesPoints} 580,174`" fill="url(#adminSalesFill)" />
                <polyline v-if="salesPoints" :points="salesPoints" fill="none" stroke="#ffc400" stroke-width="3" stroke-linejoin="round" stroke-linecap="round" />
                <circle v-for="(point, index) in salesPoints.split(' ').filter(Boolean)" :key="index" :cx="Number(point.split(',')[0])" :cy="Number(point.split(',')[1])" r="3" fill="#ffc400" />
              </svg>
              <div class="admin-chart-x"><span v-for="(row, index) in data.ventas_por_dia" :key="row.fecha" v-show="data.ventas_por_dia.length <= 10 || index % Math.ceil(data.ventas_por_dia.length / 7) === 0 || index === data.ventas_por_dia.length - 1">{{ formatDate(row.fecha) }}</span></div>
            </div>
          </article>

          <article class="admin-panel">
            <div class="admin-panel-heading"><div><h3>Pedidos por estado</h3><p>Pedidos registrados · todos los períodos</p></div></div>
            <div v-if="loading" class="admin-chart-loading">Consultando pedidos…</div>
            <div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div>
            <div v-else-if="data && statusTotal === 0" class="admin-chart-empty">Todavía no hay pedidos registrados.</div>
            <div v-else class="admin-state-list"><div v-for="row in statusRows" :key="row.estado" class="admin-state-row"><div><span>{{ stateLabels[row.estado] || row.estado }}</span><b>{{ row.cantidad }}</b></div><div class="admin-bar"><i :style="{ width: `${statusTotal ? (row.cantidad / statusTotal) * 100 : 0}%` }"></i></div></div></div>
          </article>

          <article class="admin-panel">
            <div class="admin-panel-heading"><div><h3>Ventas por método</h3><p>Pagos confirmados · {{ periodLabel }}</p></div></div>
            <div v-if="loading" class="admin-chart-loading">Consultando pagos…</div>
            <div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div>
            <div v-else-if="data && paymentTotal === 0" class="admin-chart-empty">No hay ventas con pagos confirmados en este período.</div>
            <div v-else class="admin-payment-chart"><div class="admin-donut" :style="{ background: paymentRing }"><div><strong>{{ formatMoney(paymentTotal) }}</strong><span>Total</span></div></div><div class="admin-payment-legend"><div v-for="method in ['EFECTIVO', 'YAPPY']" :key="method"><i :class="method.toLowerCase()"></i><span>{{ method }}</span><b>{{ formatMoney(data?.ventas_por_metodo_pago.find(row => row.metodo_pago === method)?.total ?? 0) }}</b></div></div></div>
          </article>

          <article class="admin-panel admin-products-panel">
            <div class="admin-panel-heading"><div><h3>Productos más vendidos</h3><p>Unidades en ventas confirmadas · {{ periodLabel }}</p></div></div>
            <div v-if="loading" class="admin-chart-loading">Consultando productos…</div>
            <div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div>
            <div v-else-if="!data?.productos_mas_vendidos.length" class="admin-chart-empty">No hay productos vendidos en este período.</div>
            <div v-else class="admin-product-list"><div v-for="(product, index) in data.productos_mas_vendidos" :key="product.id_producto" class="admin-product-row"><span class="admin-product-rank">{{ String(index + 1).padStart(2, '0') }}</span><div class="admin-product-bar-wrap"><div><strong>{{ product.nombre_producto }}</strong><span>{{ product.unidades_vendidas }} unidades</span></div><div class="admin-bar"><i :style="{ width: `${(product.unidades_vendidas / maxProductUnits) * 100}%` }"></i></div></div></div></div>
          </article>
        </div>

        <footer class="admin-dashboard-footer"><span v-if="data">Última actualización: {{ new Intl.DateTimeFormat('es-PA', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(data.actualizado_en)) }}</span><span v-else>Los indicadores se consultan desde Laravel y PostgreSQL.</span><span>Las ventas incluyen únicamente registros CONFIRMADA.</span></footer>
      </div>
    </main>
  </div>
</template>
