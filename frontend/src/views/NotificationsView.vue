<script setup lang="ts">
import { onMounted, onUnmounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { getStoredUser, logout } from '../services/auth'
import { getNotifications, getUnreadNotifications, markAllNotificationsRead, markNotificationRead, NotificationApiError, type NotificationPage, type NotificationReadFilter, type NotificationRecord } from '../services/notifications'

const user = getStoredUser()!
const page = ref<NotificationPage>({ items: [], currentPage: 1, lastPage: 1, total: 0 })
const unreadCount = ref(0)
const currentPage = ref(1)
const filter = ref<NotificationReadFilter>('ALL')
const loading = ref(true)
const error = ref('')
const actionError = ref('')
const markingId = ref<number | null>(null)
const markingAll = ref(false)
const loggingOut = ref(false)
let pollTimer: number | undefined
let requestInFlight = false

const initials = user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase()
const date = (value: string) => new Date(value).toLocaleString('es-PA', { dateStyle: 'medium', timeStyle: 'short' })
const notificationKind = (item: NotificationRecord) => item.id_pedido !== null ? 'Pedido' : 'Notificación'
const orderPath = (item: NotificationRecord) => user.rol === 'CLIENTE'
  ? `/pedidos/${item.id_pedido}/seguimiento`
  : `/pedidos/${item.id_pedido}/detalle?from=gestion`

async function loadData(showLoading = false) {
  if (requestInFlight) return
  requestInFlight = true
  if (showLoading) loading.value = true
  error.value = ''
  try {
    const [notifications, unread] = await Promise.all([
      getNotifications(currentPage.value, filter.value),
      filter.value === 'UNREAD' ? Promise.resolve(null) : getUnreadNotifications(),
    ])
    page.value = notifications
    unreadCount.value = filter.value === 'UNREAD' ? notifications.total : unread!.total
  } catch (cause) {
    error.value = cause instanceof NotificationApiError ? cause.message : 'No fue posible cargar tus notificaciones.'
  } finally {
    loading.value = false
    requestInFlight = false
  }
}

async function selectFilter(nextFilter: NotificationReadFilter) {
  if (filter.value === nextFilter) return
  filter.value = nextFilter
  currentPage.value = 1
  await loadData(true)
}

async function changePage(nextPage: number) {
  if (nextPage < 1 || nextPage > page.value.lastPage || nextPage === currentPage.value) return
  currentPage.value = nextPage
  await loadData(true)
}

async function refreshAfterAction() {
  await loadData()
  window.dispatchEvent(new Event('mordisko:notifications-updated'))
  if (!error.value && !page.value.items.length && currentPage.value > page.value.lastPage) {
    currentPage.value = Math.max(1, page.value.lastPage)
    await loadData()
  }
}

async function markRead(item: NotificationRecord) {
  if (item.leida || markingId.value !== null || markingAll.value) return
  actionError.value = ''
  markingId.value = item.id_notificacion
  try {
    await markNotificationRead(item.id_notificacion)
    await refreshAfterAction()
  } catch (cause) {
    actionError.value = cause instanceof NotificationApiError ? cause.message : 'No fue posible actualizar la notificación.'
  } finally { markingId.value = null }
}

async function openRelatedOrder(item: NotificationRecord) {
  if (!item.id_pedido || markingId.value !== null || markingAll.value) return
  actionError.value = ''
  if (!item.leida) {
    markingId.value = item.id_notificacion
    try { await markNotificationRead(item.id_notificacion) }
    catch (cause) {
      actionError.value = cause instanceof NotificationApiError ? cause.message : 'No fue posible actualizar la notificación.'
      markingId.value = null
      return
    }
    markingId.value = null
    await refreshAfterAction()
  }
  window.location.assign(orderPath(item))
}

async function markAllRead() {
  if (!unreadCount.value || markingAll.value || markingId.value !== null) return
  actionError.value = ''
  markingAll.value = true
  try {
    await markAllNotificationsRead()
    unreadCount.value = 0
    if (filter.value === 'UNREAD') currentPage.value = 1
    await loadData()
    window.dispatchEvent(new Event('mordisko:notifications-updated'))
  } catch (cause) {
    actionError.value = cause instanceof NotificationApiError ? cause.message : 'No fue posible marcar todas como leídas.'
  } finally { markingAll.value = false }
}

function onVisibility() {
  if (document.visibilityState === 'visible') void loadData()
}

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  actionError.value = ''
  try { await logout(); window.location.assign('/') }
  catch (cause) { actionError.value = cause instanceof Error ? cause.message : 'No fue posible cerrar la sesión.' }
  finally { loggingOut.value = false }
}

onMounted(() => {
  void loadData(true)
  pollTimer = window.setInterval(() => { if (document.visibilityState === 'visible') void loadData() }, 30000)
  document.addEventListener('visibilitychange', onVisibility)
})
onUnmounted(() => {
  if (pollTimer !== undefined) window.clearInterval(pollTimer)
  document.removeEventListener('visibilitychange', onVisibility)
})
</script>

<template>
  <main class="notifications-page">
    <header class="cart-page-header notifications-header">
      <a class="cart-brand" :href="user.rol === 'ADMINISTRADOR' ? '/admin' : user.rol === 'EMPLEADO' ? '/pedidos/gestion' : '/menu'" aria-label="Mordisko, regresar"><MordiskoLogo /></a>
      <nav v-if="user.rol !== 'CLIENTE'" class="notifications-staff-nav" aria-label="Navegación del personal"><a v-if="user.rol === 'ADMINISTRADOR'" href="/admin">Panel</a><a href="/pedidos/gestion">Pedidos</a></nav>
      <ClientNavigation v-else active="notifications" />
      <div class="cart-page-user"><span class="cart-page-avatar">{{ initials }}</span><span class="cart-page-user-name">{{ user.nombre_usuario }}</span><button type="button" :disabled="loggingOut" @click="signOut">{{ loggingOut ? 'Saliendo…' : 'Salir' }}</button></div>
    </header>

    <section class="notifications-content" aria-labelledby="notifications-title">
      <div class="notifications-heading"><div><span class="cart-eyebrow"><i></i> AVISOS DE MORDISKO</span><h1 id="notifications-title">Notificaciones</h1><p>Información importante sobre tus pedidos y actividad.</p></div><button v-if="unreadCount" class="notifications-mark-all" type="button" :disabled="markingAll || markingId !== null" @click="markAllRead">{{ markingAll ? 'Actualizando…' : 'Marcar todas como leídas' }}</button></div>
      <div class="notifications-summary"><span>{{ page.total }} {{ page.total === 1 ? 'notificación' : 'notificaciones' }}</span><strong>{{ unreadCount }} sin leer</strong></div>
      <div class="notifications-filters" role="group" aria-label="Filtrar notificaciones">
        <button type="button" :class="{ selected: filter === 'ALL' }" @click="selectFilter('ALL')">Todas</button>
        <button type="button" :class="{ selected: filter === 'UNREAD' }" @click="selectFilter('UNREAD')">No leídas <b v-if="unreadCount">{{ unreadCount }}</b></button>
        <button type="button" :class="{ selected: filter === 'READ' }" @click="selectFilter('READ')">Leídas</button>
      </div>

      <p v-if="actionError" class="notifications-action-error" role="alert">{{ actionError }}</p>
      <div v-if="loading" class="notifications-state-card"><span class="orders-spinner"></span><p>Cargando notificaciones…</p></div>
      <div v-else-if="error" class="notifications-state-card" role="alert"><span class="orders-state-mark">!</span><h2>No pudimos cargar las notificaciones</h2><p>{{ error }}</p><button class="cart-primary-button" type="button" @click="loadData(true)">Intentar de nuevo</button></div>
      <div v-else-if="!page.total" class="notifications-state-card"><span class="notification-empty-icon"><svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><path d="M24 12a8 8 0 0 0-16 0c0 8-3 8-3 10h22c0-2-3-2-3-10ZM13 26h6" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M16 3V1M4 7 2 5m26 2 2-2" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></span><h2>{{ filter === 'ALL' ? 'Aún no tienes notificaciones' : filter === 'UNREAD' ? 'Todo está al día' : 'No hay notificaciones leídas' }}</h2><p>{{ filter === 'ALL' ? 'Cuando haya novedades importantes, aparecerán aquí.' : 'No hay notificaciones que coincidan con este filtro.' }}</p></div>
      <div v-else-if="!page.items.length" class="notifications-state-card"><span class="notification-empty-icon"><svg viewBox="0 0 32 32" fill="none" aria-hidden="true"><path d="M24 12a8 8 0 0 0-16 0c0 8-3 8-3 10h22c0-2-3-2-3-10ZM13 26h6" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></span><h2>No hay resultados en esta página</h2><p>Prueba otra página o cambia el filtro.</p></div>
      <div v-else class="notifications-list">
        <article v-for="item in page.items" :key="item.id_notificacion" class="notification-card" :class="{ unread: !item.leida }">
          <div class="notification-type-icon" :class="item.id_pedido ? 'for-order' : ''" aria-hidden="true"><svg v-if="item.id_pedido" viewBox="0 0 24 24" fill="none"><path d="M4 7h16l-1.5 13h-13L4 7ZM8 7V5a4 4 0 0 1 8 0v2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg><svg v-else viewBox="0 0 24 24" fill="none"><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></div>
          <div class="notification-card-body"><div class="notification-card-meta"><span>{{ notificationKind(item) }}<template v-if="item.numero_pedido"> · {{ item.numero_pedido }}</template></span><time>{{ date(item.fecha) }}</time></div><p>{{ item.mensaje }}</p><span class="notification-read-state"><i></i>{{ item.leida ? 'Leída' : 'No leída' }}</span></div>
          <div class="notification-card-actions"><button v-if="!item.leida" class="notification-read-button" type="button" :disabled="markingId === item.id_notificacion || markingAll" @click="markRead(item)">{{ markingId === item.id_notificacion ? 'Guardando…' : 'Marcar leída' }}</button><a v-if="item.id_pedido" class="notification-order-link" :href="orderPath(item)" @click.prevent="openRelatedOrder(item)">{{ user.rol === 'CLIENTE' ? 'Ver pedido' : 'Gestionar pedido' }} <span>→</span></a></div>
        </article>
      </div>

      <nav v-if="page.lastPage > 1 && !loading && !error" class="notifications-pagination" aria-label="Paginación de notificaciones"><button type="button" :disabled="currentPage <= 1" @click="changePage(currentPage - 1)">← Anterior</button><span>Página {{ currentPage }} de {{ page.lastPage }}</span><button type="button" :disabled="currentPage >= page.lastPage" @click="changePage(currentPage + 1)">Siguiente →</button></nav>
    </section>
  </main>
</template>

<style scoped>
.notifications-staff-nav{display:flex;align-items:center;gap:18px;flex:1}.notifications-staff-nav a{color:#aaa99f;text-decoration:none;font-size:10px;font-weight:750}.notifications-staff-nav a:hover{color:var(--yellow)}
@media(max-width:620px){.notifications-staff-nav{justify-content:flex-end;gap:10px}.notifications-staff-nav a{font-size:9px}}
</style>
