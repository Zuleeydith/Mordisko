<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import FoodTruckIllustration from '../components/FoodTruckIllustration.vue'
import MenuProductCard from '../components/MenuProductCard.vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { addToCart, cartItems, clearCart, decreaseCartItem, removeFromCart, type CartLine } from '../services/cart'
import { AuthError, getStoredUser, logout } from '../services/auth'
import { getMenu, MenuApiError, type MenuProduct } from '../services/menu'
import { getUnreadNotifications, NotificationApiError, type NotificationRecord } from '../services/notifications'

const user = getStoredUser()!
const products = ref<MenuProduct[]>([])
const query = ref('')
const loading = ref(true)
const errorMessage = ref('')
const ordersEnabled = ref(false)
const cartOpen = ref(false)
const notificationsOpen = ref(false)
const notificationsLoading = ref(false)
const notificationsError = ref('')
const notifications = ref<NotificationRecord[]>([])
const unreadCount = ref(0)
const feedback = ref('')
const logoutError = ref('')
const loggingOut = ref(false)

const filteredProducts = computed(() => {
  const normalizedQuery = query.value.trim().toLocaleLowerCase('es')
  if (!normalizedQuery) return products.value
  return products.value.filter((product) => product.nombre_producto.toLocaleLowerCase('es').includes(normalizedQuery))
})
const cartCount = computed(() => cartItems.reduce((count, item) => count + item.cantidad, 0))
const cartDisplay = computed(() => cartItems.map((line) => {
  const liveProduct = products.value.find((product) => product.id_producto === line.id_producto)
  return {
    ...line,
    nombre_producto: liveProduct?.nombre_producto ?? line.nombre_producto,
    precio: liveProduct ? Number(liveProduct.precio) : line.precio,
    available: Boolean(liveProduct),
  }
}))
const cartSubtotal = computed(() => cartDisplay.value.reduce((total, item) => total + item.precio * item.cantidad, 0))
const money = (value: number) => `$${value.toFixed(2)}`
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())

async function loadMenu() {
  loading.value = true
  errorMessage.value = ''
  try {
    const result = await getMenu()
    products.value = result.products
    ordersEnabled.value = result.ordersEnabled
  } catch (error) {
    errorMessage.value = error instanceof MenuApiError
      ? error.message
      : 'Ocurrió un problema al cargar el menú.'
  } finally {
    loading.value = false
  }
}

async function loadNotifications() {
  notificationsLoading.value = true
  notificationsError.value = ''
  try {
    const page = await getUnreadNotifications()
    notifications.value = page.items
    unreadCount.value = page.total
  } catch (error) {
    notificationsError.value = error instanceof NotificationApiError ? error.message : 'No fue posible cargar tus notificaciones.'
  } finally {
    notificationsLoading.value = false
  }
}

function toggleNotifications() {
  notificationsOpen.value = !notificationsOpen.value
  cartOpen.value = false
  if (notificationsOpen.value && !notificationsLoading.value) void loadNotifications()
}

function toggleCart() {
  cartOpen.value = !cartOpen.value
  notificationsOpen.value = false
}

function addProduct(product: MenuProduct) {
  if (!ordersEnabled.value) return
  addToCart(product)
  feedback.value = `${product.nombre_producto} se agregó a tu selección.`
  window.setTimeout(() => { feedback.value = '' }, 2600)
}

function increaseCartItem(line: CartLine) {
  const product = products.value.find((item) => item.id_producto === line.id_producto)
  if (product && ordersEnabled.value) addToCart(product, line.ingredientes)
}

async function signOut() {
  if (loggingOut.value) return
  logoutError.value = ''
  loggingOut.value = true
  try {
    await logout()
    window.location.assign('/')
  } catch (error) {
    logoutError.value = error instanceof AuthError ? error.message : 'No fue posible cerrar la sesión.'
  } finally {
    loggingOut.value = false
  }
}

onMounted(() => {
  void loadMenu()
  void loadNotifications()
})
</script>

<template>
  <main class="customer-menu-page">
    <header class="customer-menu-header">
      <a class="menu-brand" href="/menu" aria-label="Mordisko, inicio del menú">
        <MordiskoLogo />
      </a>

      <ClientNavigation class="customer-menu-nav" active="menu" :show-cart="false" />

      <div class="menu-header-actions">
        <div class="menu-popover-anchor">
          <button class="header-icon-button notification-button" type="button" aria-label="Notificaciones" :aria-expanded="notificationsOpen" @click="toggleNotifications">
            <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
            <span v-if="unreadCount" class="header-count">{{ unreadCount > 9 ? '9+' : unreadCount }}</span>
          </button>
          <section v-if="notificationsOpen" class="menu-popover notifications-popover" aria-label="Notificaciones pendientes">
            <div class="popover-heading"><strong>Notificaciones</strong><button type="button" aria-label="Cerrar notificaciones" @click="notificationsOpen = false">×</button></div>
            <p v-if="notificationsLoading" class="popover-message">Cargando notificaciones…</p>
            <p v-else-if="notificationsError" class="popover-message popover-error">{{ notificationsError }} <button type="button" @click="loadNotifications">Reintentar</button></p>
            <p v-else-if="!notifications.length" class="popover-message">No tienes notificaciones nuevas.</p>
            <ul v-else class="notification-list">
              <li v-for="notification in notifications" :key="notification.id_notificacion">
                <span class="notification-dot"></span>
                <div><p>{{ notification.mensaje }}</p><time>{{ new Date(notification.fecha).toLocaleString('es-PA', { dateStyle: 'short', timeStyle: 'short' }) }}</time></div>
              </li>
            </ul>
            <a class="notifications-open-page-link" href="/notificaciones">Ver todas las notificaciones <span aria-hidden="true">→</span></a>
          </section>
        </div>

        <a class="menu-user-chip menu-profile-link" href="/perfil" :title="`Perfil de ${user.nombre_usuario}`" aria-label="Abrir perfil de usuario">
          <span class="menu-user-avatar">{{ initials }}</span>
          <span class="menu-user-name">{{ user.nombre_usuario }}</span>
        </a>

        <div class="menu-popover-anchor">
          <button class="header-icon-button cart-button" type="button" aria-label="Ver selección del carrito" :aria-expanded="cartOpen" @click="toggleCart">
            <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3 4h2l2.2 11.2a2 2 0 0 0 2 1.6h8.5a2 2 0 0 0 1.9-1.5L21 8H6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/><circle cx="10" cy="20" r="1.3" fill="currentColor"/><circle cx="18" cy="20" r="1.3" fill="currentColor"/></svg>
            <span class="header-count">{{ cartCount }}</span>
          </button>
          <section v-if="cartOpen" class="menu-popover cart-popover" aria-label="Carrito de selección">
            <div class="popover-heading"><strong>Tu selección</strong><button type="button" aria-label="Cerrar carrito" @click="cartOpen = false">×</button></div>
            <p v-if="!cartDisplay.length" class="popover-message">Todavía no agregas productos.</p>
            <template v-else>
              <ul class="cart-list">
                <li v-for="item in cartDisplay" :key="item.line_id">
                  <div><strong>{{ item.nombre_producto }}</strong><small>{{ item.cantidad }} × {{ money(item.precio) }}</small><small v-for="ingredient in item.ingredientes" :key="`${ingredient.id_ingrediente}-${ingredient.accion}`">{{ ingredient.accion === 'QUITAR' ? 'Sin' : 'Extra' }} {{ ingredient.nombre_ingrediente }} · {{ ingredient.cantidad }}</small><small v-if="!item.available" class="cart-unavailable">Ya no aparece disponible en el menú.</small></div>
                  <div class="cart-line-actions">
                    <button v-if="item.available && ordersEnabled" type="button" :aria-label="`Restar ${item.nombre_producto}`" @click="decreaseCartItem(item.line_id)">−</button>
                    <span v-if="item.available && ordersEnabled" class="cart-line-quantity">{{ item.cantidad }}</span>
                    <button v-if="item.available && ordersEnabled" type="button" :aria-label="`Agregar otro ${item.nombre_producto}`" @click="increaseCartItem(item)">+</button>
                    <button v-else type="button" :aria-label="`Quitar ${item.nombre_producto}`" @click="removeFromCart(item.line_id)">×</button>
                  </div>
                </li>
              </ul>
              <div class="cart-subtotal"><span>Subtotal de selección</span><strong>{{ money(cartSubtotal) }}</strong></div>
              <p class="cart-disclaimer">La selección se conserva en esta sesión. El envío del pedido se habilitará en la siguiente etapa.</p>
              <button class="clear-cart-button" type="button" @click="clearCart">Vaciar selección</button>
            </template>
            <a class="cart-open-page-link" href="/carrito">Abrir mi carrito <span aria-hidden="true">→</span></a>
          </section>
        </div>

        <button class="logout-button" type="button" :disabled="loggingOut" @click="signOut">
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M10 17l5-5-5-5m5 5H3m9-9h6a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
          <span>{{ loggingOut ? 'Saliendo…' : 'Salir' }}</span>
        </button>
      </div>
    </header>

    <p v-if="logoutError" class="menu-global-error" role="alert">{{ logoutError }}</p>

    <section class="menu-hero" aria-labelledby="menu-title">
      <div class="menu-hero-copy">
        <span class="menu-eyebrow"><i></i> SABOR HECHO AL MOMENTO</span>
        <h1 id="menu-title">El sabor que<br /><em>estabas esperando.</em></h1>
        <p>Explora nuestro menú y encuentra tu próximo antojo favorito.</p>
        <a class="hero-menu-link" href="#productos">Explorar menú <span>↓</span></a>
      </div>
      <div class="menu-hero-art" aria-hidden="true">
        <div class="hero-glow"></div>
        <span class="hero-star hero-star-one">✳</span><span class="hero-star hero-star-two">✦</span>
        <FoodTruckIllustration />
      </div>
      <div class="hero-bottom-line"><span>FOOD TRUCK</span><span>MORDISKO · PANAMÁ</span></div>
    </section>

    <section class="menu-catalog" id="productos" aria-labelledby="catalog-title">
      <div v-if="!ordersEnabled && !loading && !errorMessage" class="orders-closed-banner" role="status">
        <span class="closed-indicator"></span>
        <div><strong>Pedidos temporalmente cerrados</strong><p>Puedes explorar el menú; volveremos a aceptar pedidos cuando la caja esté abierta.</p></div>
      </div>

      <div class="catalog-heading-row">
        <div>
          <span class="menu-eyebrow"><i></i> HECHO PARA DISFRUTAR</span>
          <h2 id="catalog-title">Nuestro <em>menú</em></h2>
        </div>
        <span v-if="!loading && !errorMessage" class="catalog-count">{{ filteredProducts.length }} {{ filteredProducts.length === 1 ? 'producto' : 'productos' }}</span>
      </div>

      <div class="catalog-toolbar">
        <label class="product-search">
          <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.8" stroke="currentColor" stroke-width="1.7"/><path d="m16 16 5 5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
          <span class="visually-hidden">Buscar productos por nombre</span>
          <input v-model="query" type="search" placeholder="Buscar en el menú…" autocomplete="off" />
          <button v-if="query" type="button" aria-label="Limpiar búsqueda" @click="query = ''">×</button>
        </label>
        <p class="availability-note"><span></span> Productos disponibles ahora</p>
      </div>

      <p v-if="feedback" class="cart-feedback" role="status">{{ feedback }}</p>

      <div v-if="loading" class="menu-products-grid" aria-label="Cargando productos">
        <div v-for="skeleton in 6" :key="skeleton" class="product-skeleton"><span></span><i></i><i></i></div>
      </div>

      <div v-else-if="errorMessage" class="menu-state-card" role="alert">
        <span class="menu-state-mark">!</span><h3>No pudimos cargar el menú</h3><p>{{ errorMessage }}</p>
        <button class="retry-menu-button" type="button" @click="loadMenu">Intentar de nuevo</button>
      </div>

      <div v-else-if="!products.length" class="menu-state-card">
        <span class="menu-state-mark">M</span><h3>Estamos preparando algo rico</h3><p>Por ahora no hay productos disponibles en el menú. Vuelve pronto.</p>
      </div>

      <div v-else-if="!filteredProducts.length" class="menu-state-card search-empty-state">
        <span class="menu-state-mark"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.8" stroke="currentColor" stroke-width="1.7"/><path d="m16 16 5 5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg></span>
        <h3>No encontramos coincidencias</h3><p>Prueba con otro nombre o limpia la búsqueda para ver todo el menú.</p>
        <button class="retry-menu-button" type="button" @click="query = ''">Limpiar búsqueda</button>
      </div>

      <div v-else class="menu-products-grid">
        <MenuProductCard v-for="product in filteredProducts" :key="product.id_producto" :product="product" :orders-enabled="ordersEnabled" @add="addProduct" />
      </div>
    </section>

    <footer class="customer-menu-footer"><MordiskoLogo /><span>Tu antojo, en buenas manos.</span><span>© MORDISKO FOOD TRUCK</span></footer>
  </main>
</template>
