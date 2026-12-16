<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { cartItems } from '../services/cart'
import { getStoredUser } from '../services/auth'
import { getUnreadNotifications } from '../services/notifications'

type ActiveSection = 'menu' | 'orders' | 'notifications' | 'profile' | 'cart' | 'checkout' | 'detail' | 'tracking'

const props = withDefaults(defineProps<{ active: ActiveSection; showCart?: boolean }>(), { showCart: true })
const user = getStoredUser()
const unreadCount = ref(0)
const cartCount = computed(() => cartItems.reduce((sum, item) => sum + item.cantidad, 0))
const isClient = user?.rol === 'CLIENTE'

async function refreshUnreadCount() {
  try {
    unreadCount.value = (await getUnreadNotifications()).total
  } catch {
    // The navigation remains usable if this optional badge cannot be refreshed.
  }
}

onMounted(() => {
  document.body.classList.add('client-navigation-visible')
  void refreshUnreadCount()
  window.addEventListener('mordisko:notifications-updated', refreshUnreadCount)
})

onUnmounted(() => {
  document.body.classList.remove('client-navigation-visible')
  window.removeEventListener('mordisko:notifications-updated', refreshUnreadCount)
})
</script>

<template>
  <nav class="client-primary-nav" aria-label="Navegación principal">
    <a v-if="isClient" href="/menu" :class="{ active: props.active === 'menu' || props.active === 'detail' }" :aria-current="props.active === 'menu' || props.active === 'detail' ? 'page' : undefined">
      <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="m3 10 9-7 9 7v10a1 1 0 0 1-1 1h-5v-7H9v7H4a1 1 0 0 1-1-1V10Z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/></svg><span>Menú</span>
    </a>
    <a v-if="isClient" href="/pedidos" :class="{ active: props.active === 'orders' || props.active === 'tracking' }" :aria-current="props.active === 'orders' || props.active === 'tracking' ? 'page' : undefined">
      <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M4 7h16l-1.5 13h-13L4 7ZM8 7V5a4 4 0 0 1 8 0v2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg><span>Mis pedidos</span>
    </a>
    <a href="/notificaciones" :class="{ active: props.active === 'notifications' }" :aria-current="props.active === 'notifications' ? 'page' : undefined">
      <span class="client-nav-icon-wrap"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg><b v-if="unreadCount" class="client-nav-badge">{{ unreadCount > 9 ? '9+' : unreadCount }}</b></span><span>Notificaciones</span>
    </a>
    <a v-if="isClient && props.showCart" href="/carrito" :class="{ active: props.active === 'cart' || props.active === 'checkout' }" :aria-current="props.active === 'cart' || props.active === 'checkout' ? 'page' : undefined">
      <span class="client-nav-icon-wrap"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3 4h2l2.2 11.2a2 2 0 0 0 2 1.6h8.5a2 2 0 0 0 1.9-1.5L21 8H6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/><circle cx="10" cy="20" r="1" fill="currentColor"/><circle cx="18" cy="20" r="1" fill="currentColor"/></svg><b v-if="cartCount" class="client-nav-badge">{{ cartCount > 99 ? '99+' : cartCount }}</b></span><span>Carrito</span>
    </a>
    <a href="/perfil" :class="{ active: props.active === 'profile' }" :aria-current="props.active === 'profile' ? 'page' : undefined">
      <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="12" cy="8" r="4" stroke="currentColor" stroke-width="1.7"/><path d="M4 21a8 8 0 0 1 16 0" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg><span>Perfil</span>
    </a>
  </nav>
</template>

<style scoped>
.client-primary-nav { display: flex; align-items: center; justify-content: center; gap: clamp(14px, 2vw, 28px); min-width: 0; }
.client-primary-nav a { position: relative; display: inline-flex; align-items: center; gap: 7px; color: #aaa9a2; text-decoration: none; white-space: nowrap; font-size: 10px; font-weight: 750; transition: color .18s ease; }
.client-primary-nav a:hover, .client-primary-nav a.active { color: #f4c400; }
.client-primary-nav svg { width: 17px; height: 17px; flex: 0 0 auto; }
.client-nav-icon-wrap { position: relative; display: inline-flex; }
.client-nav-badge { position: absolute; top: -8px; right: -10px; min-width: 15px; height: 15px; padding: 0 4px; display: grid; place-items: center; border: 1px solid #171817; border-radius: 10px; color: #171714; background: #ffc400; font-size: 8px; line-height: 1; }
@media (max-width: 760px) {
  :global(body.client-navigation-visible) { padding-bottom: calc(76px + env(safe-area-inset-bottom)); }
  .client-primary-nav { position: fixed; z-index: 60; right: 0; bottom: 0; left: 0; min-height: calc(64px + env(safe-area-inset-bottom)); padding: 7px 10px calc(7px + env(safe-area-inset-bottom)); display: flex; justify-content: space-around; gap: 2px; border-top: 1px solid rgba(255,255,255,.09); background: rgba(18,19,18,.97); box-shadow: 0 -8px 28px rgba(0,0,0,.3); backdrop-filter: blur(18px); }
  .client-primary-nav a { min-width: 0; flex: 1; flex-direction: column; justify-content: center; gap: 4px; font-size: 9px; }
  .client-primary-nav svg { width: 19px; height: 19px; }
}
</style>
