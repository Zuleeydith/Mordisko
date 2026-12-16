<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { getAuthToken, getRoleHomePath, getStoredUser } from './services/auth'
import LoginView from './views/LoginView.vue'
import MenuView from './views/MenuView.vue'
import RegisterView from './views/RegisterView.vue'
import ProductDetailView from './views/ProductDetailView.vue'
import CartView from './views/CartView.vue'
import ConfirmOrderView from './views/ConfirmOrderView.vue'
import MyOrdersView from './views/MyOrdersView.vue'
import OrderTrackingView from './views/OrderTrackingView.vue'
import NotificationsView from './views/NotificationsView.vue'
import ProfileView from './views/ProfileView.vue'
import AdminDashboardView from './views/AdminDashboardView.vue'
import AdminProductsView from './views/AdminProductsView.vue'
import AdminInventoryView from './views/AdminInventoryView.vue'
import OrderDetailView from './views/OrderDetailView.vue'
import OrderHistoryView from './views/OrderHistoryView.vue'
import CashManagementView from './views/CashManagementView.vue'
import ReportsView from './views/ReportsView.vue'
import StaffOrdersView from './views/StaffOrdersView.vue'
import PresentialOrderView from './views/PresentialOrderView.vue'
import AdminUsersView from './views/AdminUsersView.vue'

const currentPath = ref(window.location.pathname)
const isRegister = () => currentPath.value.replace(/\/$/, '') === '/registro'
const isMenu = () => currentPath.value.replace(/\/$/, '') === '/menu'
const isCart = () => currentPath.value.replace(/\/$/, '') === '/carrito'
const isOrderConfirmation = () => currentPath.value.replace(/\/$/, '') === '/confirmar-pedido'
const isMyOrders = () => currentPath.value.replace(/\/$/, '') === '/pedidos'
const isOrderHistory = () => currentPath.value.replace(/\/$/, '') === '/pedidos/historial'
const isStaffOrders = () => currentPath.value.replace(/\/$/, '') === '/pedidos/gestion'
const trackingMatch = () => currentPath.value.match(/^\/pedidos\/(\d+)\/seguimiento\/?$/)
const orderDetailMatch = () => currentPath.value.match(/^\/pedidos\/(\d+)\/detalle\/?$/)
const isOrderTracking = () => Boolean(trackingMatch())
const trackedOrderId = () => Number(trackingMatch()?.[1])
const isOrderDetail = () => Boolean(orderDetailMatch())
const detailedOrderId = () => Number(orderDetailMatch()?.[1])
const isNotifications = () => currentPath.value.replace(/\/$/, '') === '/notificaciones'
const isProfile = () => currentPath.value.replace(/\/$/, '') === '/perfil'
const isAdminDashboard = () => currentPath.value.replace(/\/$/, '') === '/admin'
const isAdminProducts = () => currentPath.value.replace(/\/$/, '') === '/admin/productos'
const isAdminInventory = () => currentPath.value.replace(/\/$/, '') === '/admin/inventario'
const isPresentialOrder = () => currentPath.value.replace(/\/$/, '') === '/pedidos/presenciales'
const isCashManagement = () => currentPath.value.replace(/\/$/, '') === '/caja'
const isReports = () => currentPath.value.replace(/\/$/, '') === '/admin/reportes'
const isAdminUsers = () => currentPath.value.replace(/\/$/, '') === '/admin/usuarios'
const detailMatch = () => currentPath.value.match(/^\/menu\/(\d+)\/?$/)
const isProductDetail = () => Boolean(detailMatch())
const productId = () => Number(detailMatch()?.[1])
const authRevision = ref(0)
const storedUser = computed(() => { authRevision.value; return getStoredUser() })
const hasSession = computed(() => { authRevision.value; return Boolean(getAuthToken()) })
const canUseClientMenu = computed(() => hasSession.value && storedUser.value?.rol === 'CLIENTE')
const canAccessNotifications = computed(() => hasSession.value && ['CLIENTE', 'EMPLEADO', 'ADMINISTRADOR'].includes(storedUser.value?.rol ?? ''))
const canAccessProfile = computed(() => canAccessNotifications.value)
const canAccessAdminDashboard = computed(() => hasSession.value && storedUser.value?.rol === 'ADMINISTRADOR')
const canAccessCashManagement = computed(() => hasSession.value && (storedUser.value?.rol === 'ADMINISTRADOR' || storedUser.value?.rol === 'EMPLEADO'))
const canManageOrders = computed(() => hasSession.value && (storedUser.value?.rol === 'ADMINISTRADOR' || storedUser.value?.rol === 'EMPLEADO'))
const syncPath = () => { currentPath.value = window.location.pathname; authRevision.value += 1 }
const syncAuth = () => { authRevision.value += 1 }

function handleSessionExpired() {
  if (window.location.pathname !== '/') window.location.replace('/')
}

function redirectAuthenticatedLogin() {
  const user = getStoredUser()
  if (window.location.pathname === '/' && getAuthToken() && user) {
    window.location.replace(getRoleHomePath(user))
  }
}

function redirectLegacyHome() {
  if (window.location.pathname.replace(/\/$/, '') !== '/inicio') return
  const user = getStoredUser()
  window.location.replace(getAuthToken() && user ? getRoleHomePath(user) : '/')
}

watch(currentPath, redirectAuthenticatedLogin)

onMounted(() => {
  window.addEventListener('popstate', syncPath)
  window.addEventListener('mordisko:session-expired', handleSessionExpired)
  window.addEventListener('mordisko:auth-changed', syncAuth)
  redirectLegacyHome()
  redirectAuthenticatedLogin()
})
onUnmounted(() => {
  window.removeEventListener('popstate', syncPath)
  window.removeEventListener('mordisko:session-expired', handleSessionExpired)
  window.removeEventListener('mordisko:auth-changed', syncAuth)
})
</script>

<template>
  <AdminDashboardView v-if="isAdminDashboard() && canAccessAdminDashboard" />
  <main v-else-if="isAdminDashboard()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso administrativo</h1><p>Esta sección está disponible únicamente para una cuenta de administrador.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <AdminProductsView v-else-if="isAdminProducts() && canAccessAdminDashboard" />
  <main v-else-if="isAdminProducts()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso a productos</h1><p>Esta sección está disponible únicamente para una cuenta de administrador.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <AdminInventoryView v-else-if="isAdminInventory() && canAccessAdminDashboard" />
  <main v-else-if="isAdminInventory()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al inventario</h1><p>Esta sección está disponible únicamente para una cuenta de administrador.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <PresentialOrderView v-else-if="isPresentialOrder() && canManageOrders" />
  <main v-else-if="isPresentialOrder()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Registro presencial</h1><p>Esta función está disponible únicamente para personal autorizado.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <CashManagementView v-else-if="isCashManagement() && canAccessCashManagement" />
  <main v-else-if="isCashManagement()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso a Gestión de caja</h1><p>Esta sección está disponible únicamente para cuentas de empleado o administrador.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <StaffOrdersView v-else-if="isStaffOrders() && canManageOrders" />
  <main v-else-if="isStaffOrders()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Gestión de pedidos</h1><p>Esta sección está disponible únicamente para cuentas de empleado o administrador.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <ReportsView v-else-if="isReports() && canAccessAdminDashboard" />
  <main v-else-if="isReports()" class="menu-access-denied"><div><span class="access-denied-mark">M</span><h1>Acceso a reportes</h1><p>Esta sección está disponible únicamente para una cuenta de administrador.</p><a href="/">Volver al inicio de sesión</a></div></main>
  <AdminUsersView v-else-if="isAdminUsers() && canAccessAdminDashboard" />
  <main v-else-if="isAdminUsers()" class="menu-access-denied"><div><span class="access-denied-mark">M</span><h1>Gestión de usuarios</h1><p>Esta sección está disponible únicamente para una cuenta de administrador.</p><a href="/">Volver al inicio de sesión</a></div></main>
  <ProductDetailView v-else-if="isProductDetail() && canUseClientMenu" :product-id="productId()" />
  <CartView v-else-if="isCart() && canUseClientMenu" />
  <main v-else-if="isCart()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al carrito</h1><p>Inicia sesión con una cuenta de cliente para consultar tu carrito.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <ConfirmOrderView v-else-if="isOrderConfirmation() && canUseClientMenu" />
  <main v-else-if="isOrderConfirmation()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso a la confirmación</h1><p>Inicia sesión con una cuenta de cliente para confirmar tu pedido.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <MyOrdersView v-else-if="isMyOrders() && canUseClientMenu" />
  <main v-else-if="isMyOrders()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso a Mis pedidos</h1><p>Inicia sesión con una cuenta de cliente para consultar tus pedidos.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <OrderHistoryView v-else-if="isOrderHistory() && canUseClientMenu" />
  <main v-else-if="isOrderHistory()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al historial</h1><p>Inicia sesión con una cuenta de cliente para consultar tus pedidos anteriores.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <OrderDetailView v-else-if="isOrderDetail() && (canUseClientMenu || canManageOrders)" :order-id="detailedOrderId()" />
  <main v-else-if="isOrderDetail()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al pedido</h1><p>Inicia sesión con una cuenta autorizada para consultar este pedido.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <OrderTrackingView v-else-if="isOrderTracking() && canUseClientMenu" :order-id="trackedOrderId()" />
  <main v-else-if="isOrderTracking()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al seguimiento</h1><p>Inicia sesión con una cuenta de cliente para consultar este pedido.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <NotificationsView v-else-if="isNotifications() && canAccessNotifications" />
  <main v-else-if="isNotifications()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso a notificaciones</h1><p>Inicia sesión para consultar las notificaciones de tu cuenta.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <ProfileView v-else-if="isProfile() && canAccessProfile" />
  <main v-else-if="isProfile()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al perfil</h1><p>Inicia sesión para consultar la información de tu cuenta.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <main v-else-if="isProductDetail()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al producto</h1><p>Inicia sesión con una cuenta de cliente para consultar el producto.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <MenuView v-else-if="isMenu() && canUseClientMenu" />
  <main v-else-if="isMenu()" class="menu-access-denied">
    <div><span class="access-denied-mark">M</span><h1>Acceso al menú</h1><p>Inicia sesión con una cuenta de cliente para consultar el menú.</p><a href="/">Volver al inicio de sesión</a></div>
  </main>
  <RegisterView v-else-if="isRegister()" />
  <LoginView v-else />
</template>
