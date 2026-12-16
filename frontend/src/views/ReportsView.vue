<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { getStoredUser, logout, AuthError } from '../services/auth'
import { getDailyCashReports, getReportStatistics, type DailyCashReport, type ReportStatistics, type ReportsPeriod } from '../services/reports'

const user = getStoredUser()
const period = ref<ReportsPeriod>('7d')
const customFrom = ref('')
const customTo = ref('')
const stats = ref<ReportStatistics | null>(null)
const dailyReports = ref<DailyCashReport[]>([])
const loading = ref(false)
const reportLoading = ref(false)
const error = ref('')
const dailyError = ref('')
const updatedAt = ref('')
const loggingOut = ref(false)
const logoutError = ref('')
let requestController: AbortController | null = null
let refreshTimer = 0

const periodName = computed(() => ({ hoy: 'Hoy', '7d': 'Últimos 7 días', '30d': 'Últimos 30 días', mes: 'Este mes', mes_anterior: 'Mes anterior', anio: 'Este año', personalizado: 'Periodo personalizado' })[period.value])
const revenueTotalLabel = computed(() => period.value === 'hoy' ? 'Ingresos totales del día' : 'Ingresos totales del periodo')
const currentStateTotal = computed(() => stats.value?.pedidos.estados_actuales.reduce((sum, item) => sum + Number(item.cantidad), 0) ?? 0)
const maxSale = computed(() => Math.max(1, ...(stats.value?.ventas_por_periodo.map(item => Number(item.total)) ?? [])))
const chartPoints = computed(() => {
  const rows = stats.value?.ventas_por_periodo ?? []
  return rows.map((row, index) => {
    const x = rows.length === 1 ? 360 : 36 + index * (648 / (rows.length - 1))
    const y = 202 - (Number(row.total) / maxSale.value) * 166
    return { x, y, ...row }
  })
})
const salesPolyline = computed(() => chartPoints.value.map(point => `${point.x},${point.y}`).join(' '))
const methods = computed(() => ['EFECTIVO', 'YAPPY'].map(name => {
  const row = stats.value?.ventas_por_metodo_pago.find(item => item.metodo_pago === name)
  return { name, total: Number(row?.total ?? 0), count: Number(row?.cantidad_ventas ?? 0) }
}))
const maxProduct = computed(() => Math.max(1, ...(stats.value?.productos_mas_vendidos.map(row => Number(row.unidades_vendidas)) ?? [])))
const states = computed(() => stats.value?.pedidos.estados_actuales ?? [])
const stateLabels: Record<string, string> = { RECIBIDO: 'Recibido', EN_PREPARACION: 'En preparación', LISTO: 'Listo', ENTREGADO: 'Entregado', CANCELADO: 'Cancelado' }

function navigate(path: string) { window.history.pushState({}, '', path); window.dispatchEvent(new PopStateEvent('popstate')) }
function goBack() { navigate('/admin') }
function money(value: number | string) { return `B/. ${Number(value).toFixed(2)}` }
function dateLabel(value: string) { return new Intl.DateTimeFormat('es-PA', { timeZone: 'America/Panama', day: '2-digit', month: 'short', year: 'numeric' }).format(new Date(`${value.slice(0, 10)}T12:00:00-05:00`)) }
function dateTime(value: string) { return new Intl.DateTimeFormat('es-PA', { timeZone: 'America/Panama', dateStyle: 'medium', timeStyle: 'short' }).format(new Date(value)) }
function chartLabel(value: string) {
  if (value.length === 13) return `${value.slice(11, 13)} h`
  if (/^\d{4}-\d{2}$/.test(value)) return new Intl.DateTimeFormat('es-PA', { timeZone: 'America/Panama', month: 'short' }).format(new Date(`${value}-01T12:00:00-05:00`))
  return new Intl.DateTimeFormat('es-PA', { timeZone: 'America/Panama', day: '2-digit', month: 'short' }).format(new Date(`${value}T12:00:00-05:00`))
}

async function loadReports() {
  if (period.value === 'personalizado' && (!customFrom.value || !customTo.value || customFrom.value > customTo.value)) {
    error.value = 'Selecciona un rango de fechas válido para consultar.'
    return
  }
  requestController?.abort()
  const controller = new AbortController()
  requestController = controller
  loading.value = true
  reportLoading.value = true
  error.value = ''
  dailyError.value = ''
  try {
    const filters = period.value === 'personalizado'
      ? { periodo: period.value, desde: customFrom.value, hasta: customTo.value }
      : { periodo: period.value }
    const result = await getReportStatistics(filters, controller.signal)
    if (controller.signal.aborted) return
    stats.value = result
    updatedAt.value = result.actualizado_en
    reportLoading.value = false
    try {
      dailyReports.value = await getDailyCashReports({ periodo: period.value, desde: result.desde, hasta: result.hasta }, controller.signal)
    } catch (cause) {
      if (cause instanceof DOMException && cause.name === 'AbortError') return
      dailyReports.value = []
      dailyError.value = cause instanceof Error ? cause.message : 'No se pudieron consultar los reportes diarios.'
    }
  } catch (cause) {
    if (cause instanceof DOMException && cause.name === 'AbortError') return
    error.value = cause instanceof Error ? cause.message : 'No se pudieron consultar las estadísticas.'
    stats.value = null
  } finally {
    if (!controller.signal.aborted) loading.value = false
  }
}

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  logoutError.value = ''
  try { await logout(); navigate('/') }
  catch (cause) { logoutError.value = cause instanceof AuthError ? cause.message : 'No se pudo cerrar la sesión.' }
  finally { loggingOut.value = false }
}
function handleVisibility() { if (document.visibilityState === 'visible') void loadReports() }
watch(period, value => { if (value !== 'personalizado') void loadReports() })
onMounted(() => {
  void loadReports()
  document.addEventListener('visibilitychange', handleVisibility)
  refreshTimer = window.setInterval(() => { if (document.visibilityState === 'visible') void loadReports() }, 60_000)
})
onUnmounted(() => { requestController?.abort(); window.clearInterval(refreshTimer); document.removeEventListener('visibilitychange', handleVisibility) })
</script>

<template>
  <div class="admin-dashboard reports-page">
    <aside class="admin-sidebar">
      <a class="admin-brand" href="/admin" @click.prevent="navigate('/admin')"><MordiskoLogo /></a>
      <div class="admin-sidebar-label">ADMINISTRACIÓN</div>
      <nav aria-label="Navegación administrativa">
        <a class="admin-nav-item" href="/admin" @click.prevent="navigate('/admin')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3zM13 3h8v5h-8zM13 10h8v11h-8zM3 13h8v8H3z" /></svg><span>Panel principal</span></a>
        <a class="admin-nav-item" href="/admin/productos" @click.prevent="navigate('/admin/productos')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16" /></svg><span>Productos</span></a>
        <a class="admin-nav-item" href="/admin/inventario" @click.prevent="navigate('/admin/inventario')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v15H4zM8 10h8m-8 4h5" /></svg><span>Inventario</span></a>
        <a class="admin-nav-item active" href="/admin/reportes" aria-current="page"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 19V5m0 14h17M8 15l3-4 3 2 5-7" /></svg><span>Reportes</span></a>
        <a class="admin-nav-item" href="/caja" @click.prevent="navigate('/caja')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4" /></svg><span>Caja</span></a>
      </nav>
      <div class="admin-sidebar-foot"><div class="admin-sidebar-user"><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span><span><b>{{ user?.nombre_usuario || 'Administrador' }}</b><small>Administrador</small></span></div><button class="admin-logout" :disabled="loggingOut" @click="signOut">{{ loggingOut ? 'Cerrando sesión…' : 'Cerrar sesión' }}</button><p v-if="logoutError" class="admin-logout-error" role="alert">{{ logoutError }}</p></div>
    </aside>

    <main class="admin-main"><header class="admin-topbar"><button class="admin-back" aria-label="Regresar al panel" @click="goBack"><span aria-hidden="true">&lt;</span></button><div class="admin-topbar-user"><span>{{ user?.nombre_usuario || 'Administrador' }}</span><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span></div></header>
      <div class="admin-content reports-content">
        <section class="admin-heading"><div><p class="admin-eyebrow">MORDISKO · ANÁLISIS</p><h1>Reportes y estadísticas</h1><p>Consulta el rendimiento de Mordisko y analiza las operaciones del negocio.</p></div><button class="admin-refresh" :disabled="loading" @click="loadReports"><span :class="{ spinning: loading }">↻</span> Actualizar</button></section>
        <section class="reports-filters admin-panel">
          <label>Periodo<select v-model="period"><option value="hoy">Hoy</option><option value="7d">Últimos 7 días</option><option value="30d">Últimos 30 días</option><option value="mes">Este mes</option><option value="mes_anterior">Mes anterior</option><option value="anio">Este año</option><option value="personalizado">Periodo personalizado</option></select></label>
          <template v-if="period === 'personalizado'"><label>Desde<input v-model="customFrom" type="date" :max="customTo || undefined"></label><label>Hasta<input v-model="customTo" type="date" :min="customFrom || undefined"></label><button class="admin-primary-button" :disabled="loading || !customFrom || !customTo" @click="loadReports">Aplicar periodo</button></template>
          <div v-if="stats" class="reports-selected-range">{{ dateLabel(stats.desde) }} — {{ dateLabel(stats.hasta) }} · {{ periodName }}</div>
        </section>
        <div v-if="error" class="admin-alert reports-error" role="alert"><div><strong>No se pudieron cargar los reportes</strong><p>{{ error }}</p></div><button @click="loadReports">Reintentar</button></div>

        <section class="reports-kpis">
          <article class="admin-kpi reports-revenue-total"><span class="admin-kpi-icon yellow">B/.</span><div><span>{{ revenueTotalLabel }}</span><strong v-if="stats">{{ money(stats.ventas.total) }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>{{ periodName }} · ventas confirmadas</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">▤</span><div><span>Cantidad de ventas</span><strong v-if="stats">{{ stats.ventas.cantidad }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Solo ventas CONFIRMADA</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">▧</span><div><span>Pedidos registrados</span><strong v-if="stats">{{ stats.pedidos.registrados }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Fecha de registro en el periodo</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">◷</span><div><span>Entregados en periodo</span><strong v-if="stats">{{ stats.pedidos.entregados_en_periodo }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Transición real en historial</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon warning">!</span><div><span>Cancelados en periodo</span><strong v-if="stats">{{ stats.pedidos.cancelados_en_periodo }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Transición real en historial</small></div></article>
          <article class="admin-kpi"><span class="admin-kpi-icon">◉</span><div><span>Ticket promedio</span><strong v-if="stats">{{ money(stats.ventas.ticket_promedio) }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Ventas confirmadas ÷ cantidad</small></div></article>
        </section>

        <section class="reports-grid">
          <article class="admin-panel reports-sales-panel"><div class="admin-panel-heading"><div><h3>Evolución de ventas</h3><p>Importe confirmado por {{ period === 'hoy' ? 'hora' : period === 'anio' || (stats && (new Date(`${stats.hasta}T12:00:00-05:00`).getTime() - new Date(`${stats.desde}T12:00:00-05:00`).getTime()) / 86400000 > 90) ? 'mes' : 'día' }} · {{ periodName }}</p></div></div>
            <div v-if="loading" class="admin-chart-loading">Consultando ventas…</div><div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div><div v-else-if="stats && !stats.ventas.cantidad" class="admin-chart-empty">No hay ventas confirmadas en este periodo.</div>
            <div v-else-if="stats" class="reports-line-chart"><div class="reports-chart-scale"><span>{{ money(maxSale) }}</span><span>{{ money(maxSale / 2) }}</span><span>B/. 0.00</span></div><svg viewBox="0 0 720 230" preserveAspectRatio="none" role="img" :aria-label="`Ventas confirmadas durante ${periodName}`"><defs><linearGradient id="reportsSalesFill" x1="0" x2="0" y1="0" y2="1"><stop offset="0%" stop-color="#ffc400" stop-opacity=".23"/><stop offset="100%" stop-color="#ffc400" stop-opacity="0"/></linearGradient></defs><path d="M36 36H684M36 119H684M36 202H684" class="reports-grid-lines"/><polygon v-if="chartPoints.length" :points="`36,202 ${salesPolyline} 684,202`" fill="url(#reportsSalesFill)"/><polyline v-if="chartPoints.length" :points="salesPolyline" fill="none" stroke="#ffc400" stroke-width="3" stroke-linejoin="round" stroke-linecap="round"/><circle v-for="point in chartPoints" :key="point.etiqueta" :cx="point.x" :cy="point.y" r="4" fill="#ffc400"><title>{{ point.etiqueta }} · {{ money(point.total) }}</title></circle></svg><div class="reports-chart-labels"><span v-for="(point,index) in chartPoints" v-show="chartPoints.length <= 10 || index % Math.ceil(chartPoints.length / 7) === 0 || index === chartPoints.length - 1" :key="point.etiqueta">{{ chartLabel(point.etiqueta) }}</span></div></div>
          </article>

          <article class="admin-panel"><div class="admin-panel-heading"><div><h3>Ventas por método de pago</h3><p>Pagos confirmados · importe de venta</p></div></div><div v-if="loading" class="admin-chart-loading">Consultando pagos…</div><div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div><div v-else-if="stats" class="reports-method-list"><div v-for="item in methods" :key="item.name" class="reports-method-row"><div><span>{{ item.name }}</span><strong>{{ money(item.total) }}</strong><small>{{ item.count }} ventas · {{ stats.ventas.total ? Math.round(item.total / stats.ventas.total * 100) : 0 }}% del importe de ventas</small></div><div class="admin-bar"><i :style="{ width: `${stats.ventas.total ? item.total / stats.ventas.total * 100 : 0}%` }"></i></div></div></div></article>

          <article class="admin-panel"><div class="admin-panel-heading"><div><h3>Pedidos por estado actual</h3><p>Registrados en el periodo · estado actual, no histórico</p></div></div><div v-if="loading" class="admin-chart-loading">Consultando pedidos…</div><div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta gráfica.</div><div v-else-if="stats && currentStateTotal === 0" class="admin-chart-empty">No hay pedidos registrados en este periodo.</div><div v-else class="reports-states-list"><div v-for="item in states" :key="item.estado"><div><span>{{ stateLabels[item.estado] || item.estado }}</span><b>{{ item.cantidad }}<small>{{ currentStateTotal ? ` · ${Math.round(item.cantidad / currentStateTotal * 100)}%` : '' }}</small></b></div><div class="admin-bar"><i :style="{ width: `${currentStateTotal ? item.cantidad / currentStateTotal * 100 : 0}%` }"></i></div></div></div></article>

          <article class="admin-panel reports-products-panel"><div class="admin-panel-heading"><div><h3>Productos más vendidos</h3><p>Unidades en pedidos con venta confirmada</p></div></div><div v-if="loading" class="admin-chart-loading">Consultando productos…</div><div v-else-if="error" class="admin-chart-empty">No se pudo consultar esta lista.</div><div v-else-if="stats && !stats.productos_mas_vendidos.length" class="admin-chart-empty">No hay productos vendidos en este periodo.</div><div v-else class="admin-product-list"><div v-for="(item,index) in stats?.productos_mas_vendidos" :key="item.id_producto" class="admin-product-row"><span class="admin-product-rank">{{ String(index + 1).padStart(2, '0') }}</span><div class="admin-product-bar-wrap"><div><strong>{{ item.nombre_producto }}</strong><span>{{ item.unidades_vendidas }} unidades · {{ money(item.ingresos) }}</span></div><div class="admin-bar"><i :style="{ width: `${Number(item.unidades_vendidas) / maxProduct * 100}%` }"></i></div></div></div></div><p class="reports-caveat">El nombre corresponde al catálogo actual; el esquema no conserva una etiqueta histórica del producto en la línea de venta.</p></article>
        </section>

        <section class="admin-panel reports-daily-panel"><div class="admin-panel-heading"><div><h3>Reportes diarios de caja</h3><p>Reportes ya almacenados al cerrar caja · no se generan desde esta pantalla</p></div><span class="reports-count">{{ dailyReports.length }} registros</span></div><div v-if="reportLoading" class="admin-chart-loading">Consultando reportes diarios…</div><div v-else-if="dailyError" class="reports-daily-empty" role="alert">{{ dailyError }}</div><div v-else-if="!dailyReports.length" class="reports-daily-empty">No hay cierres con reporte guardado en este periodo.</div><div v-else class="reports-table-wrap"><table class="reports-table"><thead><tr><th>Caja</th><th>Cierre</th><th>Ventas</th><th>Ventas en efectivo</th><th>Ventas por Yappy</th><th>Pedidos vendidos</th></tr></thead><tbody><tr v-for="report in dailyReports" :key="report.id_caja"><td>#{{ report.id_caja }}</td><td>{{ dateTime(report.fecha_cierre) }}</td><td>{{ money(report.total_ventas) }}</td><td>{{ money(report.total_efectivo) }}</td><td>{{ money(report.total_yappy) }}</td><td>{{ report.cantidad_pedidos }}</td></tr></tbody></table></div></section>
        <footer class="admin-dashboard-footer"><span v-if="updatedAt">Última actualización correcta: {{ dateTime(updatedAt) }}</span><span>Actualización automática cada minuto mientras esta pantalla está visible.</span></footer>
      </div>
    </main>
  </div>
</template>

<style scoped>
.reports-revenue-total {
  border: 1px solid rgba(255, 196, 0, .42);
  background: linear-gradient(135deg, rgba(255, 196, 0, .1), rgba(25, 26, 24, .98) 62%);
  box-shadow: 0 10px 30px rgba(0, 0, 0, .16);
}

.reports-revenue-total :deep(strong) {
  color: #ffc400;
  font-size: clamp(1.35rem, 2vw, 1.8rem);
}
</style>
