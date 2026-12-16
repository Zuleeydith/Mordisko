<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { AuthError, getStoredUser, logout } from '../services/auth'
import {
  CashManagementError,
  closeCash,
  getCashHistory,
  getCashSummary,
  getCurrentCash,
  openCash,
  type CashRegister,
  type CashSummary,
  type DailyCashReport,
} from '../services/cash-management'

const user = getStoredUser()!
const isAdmin = user.rol === 'ADMINISTRADOR'
const isEmployee = user.rol === 'EMPLEADO'
const currentCash = ref<CashRegister | null>(null)
const history = ref<CashRegister[]>([])
const summary = ref<CashSummary | null>(null)
const loading = ref(true)
const refreshing = ref(false)
const historyLoading = ref(false)
const currentError = ref('')
const historyError = ref('')
const summaryError = ref('')
const notice = ref('')
const noticeError = ref(false)
const openDialog = ref(false)
const closeDialog = ref(false)
const openingAmount = ref('')
const closingAmount = ref('')
const operationError = ref('')
const operationBusy = ref(false)
const selectedHistoryId = ref<number | null>(null)
const historySummary = ref<CashSummary | null>(null)
const recentReport = ref<DailyCashReport | null>(null)
const signingOut = ref(false)

const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())
const cashCount = computed(() => summary.value ? Number(summary.value.cantidad_pedidos) : 0)

function navigate(path: string) {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

function backToHome() {
  navigate(isAdmin ? '/admin' : '/perfil')
}

function formatMoney(value: number | string | null | undefined) {
  return value == null ? 'No disponible' : `B/. ${Number(value).toFixed(2)}`
}

function formatDate(value: string | null | undefined) {
  if (!value) return 'No disponible'
  const date = new Date(value)
  return Number.isNaN(date.getTime()) ? 'No disponible' : new Intl.DateTimeFormat('es-PA', { dateStyle: 'medium', timeStyle: 'short' }).format(date)
}

function notify(message: string, isError = false) {
  notice.value = message
  noticeError.value = isError
}

function cashUpdated() {
  window.dispatchEvent(new Event('mordisko:caja-updated'))
}

async function loadData(showLoader = false) {
  if (showLoader || !currentCash.value) loading.value = true
  else refreshing.value = true
  currentError.value = ''
  summaryError.value = ''
  historyError.value = ''

  const [currentResult, historyResult] = await Promise.allSettled([getCurrentCash(), getCashHistory()])
  if (currentResult.status === 'fulfilled') {
    currentCash.value = currentResult.value
    if (currentResult.value) {
      try { summary.value = await getCashSummary(currentResult.value.id_caja) }
      catch (cause) { summary.value = null; summaryError.value = cause instanceof Error ? cause.message : 'No se pudo consultar el resumen.' }
    } else {
      summary.value = null
    }
  } else {
    currentCash.value = null
    summary.value = null
    currentError.value = currentResult.reason instanceof Error ? currentResult.reason.message : 'No se pudo consultar el estado de la caja.'
  }

  if (historyResult.status === 'fulfilled') history.value = historyResult.value
  else {
    history.value = []
    historyError.value = historyResult.reason instanceof Error ? historyResult.reason.message : 'No se pudo cargar el historial de cajas.'
  }

  loading.value = false
  refreshing.value = false
}

function startOpening() {
  operationError.value = ''
  openingAmount.value = ''
  openDialog.value = true
}

function startClosing() {
  operationError.value = ''
  closingAmount.value = ''
  closeDialog.value = true
}

async function submitOpen() {
  const amount = Number(openingAmount.value)
  if (!Number.isFinite(amount) || amount < 0) {
    operationError.value = 'Ingresa un monto inicial válido, igual o mayor que cero.'
    return
  }
  if (currentCash.value) {
    operationError.value = 'Ya existe una caja abierta. Actualiza la información antes de continuar.'
    return
  }

  operationBusy.value = true
  operationError.value = ''
  try {
    const result = await openCash(amount)
    openDialog.value = false
    notify(result.message || 'Caja abierta correctamente.')
    await loadData(true)
    cashUpdated()
  } catch (cause) {
    operationError.value = cause instanceof CashManagementError ? cause.message : 'No fue posible abrir la caja.'
  } finally {
    operationBusy.value = false
  }
}

async function submitClose() {
  if (!currentCash.value) return
  const amount = Number(closingAmount.value)
  if (!Number.isFinite(amount) || amount < 0) {
    operationError.value = 'Ingresa el monto contado al cierre, igual o mayor que cero.'
    return
  }

  operationBusy.value = true
  operationError.value = ''
  try {
    const result = await closeCash(currentCash.value.id_caja, amount)
    recentReport.value = result.report
    closeDialog.value = false
    notify(result.message || 'Caja cerrada correctamente.')
    await loadData(true)
    cashUpdated()
  } catch (cause) {
    operationError.value = cause instanceof CashManagementError ? cause.message : 'No fue posible cerrar la caja.'
  } finally {
    operationBusy.value = false
  }
}

async function toggleHistorySummary(cash: CashRegister) {
  if (selectedHistoryId.value === cash.id_caja) {
    selectedHistoryId.value = null
    historySummary.value = null
    return
  }
  selectedHistoryId.value = cash.id_caja
  historySummary.value = null
  summaryError.value = ''
  historyLoading.value = true
  try { historySummary.value = await getCashSummary(cash.id_caja) }
  catch (cause) { summaryError.value = cause instanceof Error ? cause.message : 'No se pudo consultar el resumen de esta caja.' }
  finally { historyLoading.value = false }
}

async function signOut() {
  if (signingOut.value) return
  signingOut.value = true
  try { await logout(); window.location.assign('/') }
  catch (cause) { notify(cause instanceof AuthError ? cause.message : 'No fue posible cerrar la sesión.', true) }
  finally { signingOut.value = false }
}

onMounted(() => {
  const openFromPanel = new URLSearchParams(window.location.search).get('abrir') === '1'
  if (openFromPanel && (isAdmin || isEmployee)) {
    startOpening()
    window.history.replaceState({}, '', '/caja')
  }
  void loadData(true)
})
</script>

<template>
  <div class="admin-dashboard cash-management-page">
    <aside class="admin-sidebar">
      <a class="admin-brand" :href="isAdmin ? '/admin' : '/perfil'" @click.prevent="backToHome"><MordiskoLogo /></a>
      <div class="admin-sidebar-label">{{ isAdmin ? 'ADMINISTRACIÓN' : 'OPERACIONES' }}</div>
      <nav :aria-label="isAdmin ? 'Navegación administrativa' : 'Navegación operativa'">
        <template v-if="isAdmin">
          <a class="admin-nav-item" href="/admin" @click.prevent="navigate('/admin')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3zM13 3h8v5h-8zM13 10h8v11h-8zM3 13h8v8H3z" /></svg><span>Panel principal</span></a>
          <a class="admin-nav-item" href="/admin/productos" @click.prevent="navigate('/admin/productos')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16M2 7h.01M2 12h.01M2 17h.01" /></svg><span>Productos</span></a>
          <a class="admin-nav-item" href="/admin/inventario" @click.prevent="navigate('/admin/inventario')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v15H4zM8 5V3m8 2V3M8 10h8m-8 4h5" /></svg><span>Inventario</span></a>
        </template>
        <a class="admin-nav-item active" href="/caja" aria-current="page"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4M8 16h8" /></svg><span>Gestión de caja</span></a>
        <a v-if="isEmployee" class="admin-nav-item" href="/perfil" @click.prevent="navigate('/perfil')"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0" /></svg><span>Mi perfil</span></a>
      </nav>
      <div class="admin-sidebar-foot">
        <div class="admin-sidebar-user"><span class="admin-avatar">{{ initials[0] }}</span><span><b>{{ user.nombre_usuario }}</b><small>{{ isAdmin ? 'Administrador' : 'Empleado' }}</small></span></div>
        <button class="admin-logout" :disabled="signingOut" @click="signOut"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 17l5-5-5-5M15 12H3m9-8h7a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-7" /></svg>{{ signingOut ? 'Cerrando sesión…' : 'Cerrar sesión' }}</button>
      </div>
    </aside>

    <main class="admin-main">
      <header class="admin-topbar"><button class="admin-back" aria-label="Regresar" title="Regresar" @click="backToHome"><span aria-hidden="true">&lt;</span></button><div class="admin-topbar-user"><span>{{ user.nombre_usuario }}</span><span class="admin-avatar">{{ initials[0] }}</span></div></header>
      <div class="admin-content">
        <section class="admin-heading cash-page-heading"><div><p class="admin-eyebrow">MORDISKO · OPERACIONES</p><h1>Gestión de caja</h1><p>Administra las aperturas, operaciones y cierres de caja de Mordisko.</p></div><button class="admin-refresh" :disabled="loading || refreshing" @click="loadData()"><span :class="{ spinning: loading || refreshing }">↻</span> Actualizar</button></section>

        <div v-if="notice" class="cash-notice" :class="{ error: noticeError }" role="status">{{ notice }}</div>
        <div v-if="currentError" class="admin-alert" role="alert"><div><strong>No se pudo consultar la caja actual</strong><p>{{ currentError }}</p></div><button @click="loadData(true)">Reintentar</button></div>

        <div v-if="loading" class="cash-state-panel"><span class="cash-spinner"></span><p>Consultando el estado de caja…</p></div>
        <template v-else-if="!currentError">
          <section v-if="currentCash" class="cash-current-panel">
            <div class="cash-current-heading"><div><span class="cash-state-pill open"><i></i> ABIERTA</span><h2>Caja #{{ currentCash.id_caja }}</h2><p>Abierta {{ formatDate(currentCash.fecha_apertura) }}</p></div><div class="cash-current-actions"><button v-if="isAdmin || isEmployee" class="cash-close-button" :disabled="operationBusy" @click="startClosing">Cerrar caja</button></div></div>
            <div class="cash-metrics">
              <article><span>Monto inicial</span><strong>{{ formatMoney(currentCash.monto_inicial) }}</strong></article>
              <article v-if="summary"><span>Ventas confirmadas</span><strong>{{ formatMoney(summary.total_ventas) }}</strong><small>{{ cashCount }} ventas registradas</small></article>
              <article v-if="summary"><span>Efectivo confirmado</span><strong>{{ formatMoney(summary.total_efectivo) }}</strong></article>
              <article v-if="summary"><span>Yappy confirmado</span><strong>{{ formatMoney(summary.total_yappy) }}</strong></article>
            </div>
            <p v-if="summaryError" class="cash-inline-error" role="alert">No se pudo consultar el resumen: {{ summaryError }}</p>
            <p v-if="isEmployee" class="cash-role-note">Puedes abrir, consultar y cerrar la caja. PostgreSQL impedirá el cierre mientras existan pedidos pendientes.</p>
            <p v-if="summary?.reporte_diario" class="cash-report-note">El backend también devuelve un reporte diario para esta caja.</p>
          </section>
          <section v-else class="cash-closed-panel"><div><span class="cash-state-pill closed"><i></i> CERRADA</span><h2>No hay una caja abierta</h2><p>No se pueden registrar operaciones que requieran una caja abierta.</p></div><button v-if="isAdmin || isEmployee" class="cash-open-button" :disabled="operationBusy" @click="startOpening">Abrir caja <span>→</span></button></section>

          <section v-if="recentReport" class="cash-report-panel"><div><p class="admin-eyebrow">CIERRE COMPLETADO</p><h2>Reporte diario recibido</h2></div><div class="cash-report-metrics"><span>{{ recentReport.cantidad_pedidos }} ventas</span><span>Efectivo {{ formatMoney(recentReport.total_efectivo) }}</span><span>Yappy {{ formatMoney(recentReport.total_yappy) }}</span><strong>Total {{ formatMoney(recentReport.total_ventas) }}</strong></div></section>
        </template>

        <section class="cash-history-section"><div class="cash-section-heading"><div><p class="admin-eyebrow">CONSULTA DE CAJAS</p><h2>Historial de cajas</h2></div><span v-if="!historyLoading">{{ history.length }} registros</span></div>
          <p v-if="historyError" class="cash-inline-error" role="alert">{{ historyError }}</p>
          <div v-else-if="!history.length && !loading" class="cash-empty-history">Todavía no hay registros de caja disponibles.</div>
          <div v-else class="cash-history-list">
            <article v-for="cash in history" :key="cash.id_caja" class="cash-history-card">
              <button class="cash-history-toggle" :aria-expanded="selectedHistoryId === cash.id_caja" @click="toggleHistorySummary(cash)"><span><strong>Caja #{{ cash.id_caja }}</strong><small>{{ formatDate(cash.fecha_apertura) }} <template v-if="cash.fecha_cierre">· Cerrada {{ formatDate(cash.fecha_cierre) }}</template></small></span><span class="cash-history-right"><i class="cash-state-pill" :class="cash.estado === 'ABIERTA' ? 'open' : 'closed'"><i></i>{{ cash.estado }}</i><b>{{ selectedHistoryId === cash.id_caja ? '−' : '+' }}</b></span></button>
              <div v-if="selectedHistoryId === cash.id_caja" class="cash-history-details"><div><span>Monto inicial</span><strong>{{ formatMoney(cash.monto_inicial) }}</strong></div><div><span>Monto final registrado</span><strong>{{ formatMoney(cash.monto_final) }}</strong></div><p v-if="historyLoading">Consultando resumen…</p><p v-else-if="summaryError" class="cash-inline-error">{{ summaryError }}</p><template v-else-if="historySummary?.caja.id_caja === cash.id_caja"><div><span>Ventas confirmadas</span><strong>{{ formatMoney(historySummary.total_ventas) }}</strong></div><div><span>Efectivo confirmado</span><strong>{{ formatMoney(historySummary.total_efectivo) }}</strong></div><div><span>Yappy confirmado</span><strong>{{ formatMoney(historySummary.total_yappy) }}</strong></div><div><span>Ventas</span><strong>{{ historySummary.cantidad_pedidos }}</strong></div><p v-if="historySummary.reporte_diario">Reporte diario: {{ formatDate(historySummary.reporte_diario.fecha) }}</p><p v-else>No hay reporte diario disponible para esta caja.</p></template><p v-else>El resumen no está disponible.</p></div>
            </article>
          </div>
        </section>
      </div>
    </main>

    <div v-if="openDialog || closeDialog" class="cash-modal-backdrop" @click.self="!operationBusy && (openDialog = closeDialog = false)">
      <section class="cash-modal" role="dialog" aria-modal="true" :aria-labelledby="openDialog ? 'cash-open-title' : 'cash-close-title'">
        <header><div><p class="admin-eyebrow">CONFIRMACIÓN DE OPERACIÓN</p><h2 :id="openDialog ? 'cash-open-title' : 'cash-close-title'">{{ openDialog ? 'Abrir caja' : 'Cerrar caja' }}</h2></div><button type="button" aria-label="Cerrar" :disabled="operationBusy" @click="openDialog = false; closeDialog = false">×</button></header>
        <template v-if="openDialog"><p>Se registrará una nueva caja con el monto inicial indicado. PostgreSQL impedirá una segunda apertura si ya existe otra caja abierta.</p><label class="cash-form-field">Monto inicial (B/.)<input v-model="openingAmount" type="number" min="0" step="0.01" inputmode="decimal" placeholder="0.00" /></label><div class="cash-confirm-summary"><span>Monto que se registrará</span><strong>{{ openingAmount !== '' && Number.isFinite(Number(openingAmount)) && Number(openingAmount) >= 0 ? formatMoney(openingAmount) : 'Ingresa un monto válido' }}</strong></div><p class="cash-modal-caution">La persona responsable no se guarda en la tabla de caja actual.</p><p v-if="operationError" class="cash-inline-error" role="alert">{{ operationError }}</p><footer><button class="cash-cancel-button" :disabled="operationBusy" @click="openDialog = false">Cancelar</button><button class="cash-open-button" :disabled="operationBusy" @click="submitOpen">{{ operationBusy ? 'Abriendo…' : 'Confirmar apertura' }}</button></footer></template>
        <template v-else><p>Revisa el resumen de operaciones y registra el efectivo contado físicamente al cierre. El backend valida si quedan pedidos pendientes.</p><div class="cash-close-summary"><div><span>Monto inicial</span><strong>{{ formatMoney(currentCash?.monto_inicial) }}</strong></div><div v-if="summary"><span>Ventas confirmadas</span><strong>{{ formatMoney(summary.total_ventas) }}</strong></div><div v-if="summary"><span>Efectivo confirmado</span><strong>{{ formatMoney(summary.total_efectivo) }}</strong></div><div v-if="summary"><span>Yappy confirmado</span><strong>{{ formatMoney(summary.total_yappy) }}</strong></div></div><label class="cash-form-field">Monto contado al cierre (B/.)<input v-model="closingAmount" type="number" min="0" step="0.01" inputmode="decimal" placeholder="0.00" /></label><p class="cash-modal-caution">El monto contado no se calcula ni se sustituye por el total de ventas. No cierres si faltan pedidos por atender.</p><p v-if="operationError" class="cash-inline-error" role="alert">{{ operationError }}<span v-if="operationError.toLowerCase().includes('pedidos pendientes')"> Atiende los pedidos pendientes y vuelve a consultar la caja.</span></p><footer><button class="cash-cancel-button" :disabled="operationBusy" @click="closeDialog = false">Cancelar</button><button class="cash-close-button" :disabled="operationBusy" @click="submitClose">{{ operationBusy ? 'Cerrando…' : 'Confirmar cierre' }}</button></footer></template>
      </section>
    </div>
  </div>
</template>
