<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { AuthError, getStoredUser, logout, type AuthUser } from '../services/auth'

const profile = ref<AuthUser | null>(null)
const loading = ref(true)
const error = ref('')
const loggingOut = ref(false)
const initials = computed(() => profile.value?.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase() ?? '')
const roleLabel = computed(() => profile.value?.rol === 'ADMINISTRADOR' ? 'Administrador' : profile.value?.rol === 'EMPLEADO' ? 'Empleado' : 'Cliente')

onMounted(() => {
  profile.value = getStoredUser()
  if (!profile.value) error.value = 'No encontramos información de sesión. Inicia sesión nuevamente.'
  loading.value = false
})

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  error.value = ''
  try {
    await logout()
    window.location.assign('/')
  } catch (cause) {
    error.value = cause instanceof AuthError ? cause.message : 'No fue posible cerrar la sesión. Inténtalo de nuevo.'
  } finally {
    loggingOut.value = false
  }
}
</script>

<template>
  <main class="profile-page">
    <header class="cart-page-header profile-header">
      <a class="cart-brand" :href="profile?.rol === 'CLIENTE' ? '/menu' : '/perfil'" aria-label="Mordisko"><MordiskoLogo /></a>
      <ClientNavigation active="profile" />
      <a v-if="profile?.rol === 'CLIENTE'" class="profile-header-back" href="/menu">Volver al menú <span aria-hidden="true">→</span></a>
    </header>

    <section class="profile-content" aria-labelledby="profile-title">
      <a v-if="profile?.rol === 'CLIENTE'" class="cart-back-link" href="/menu"><span aria-hidden="true">&lt;</span> Regresar al menú</a>
      <div class="profile-heading"><span class="cart-eyebrow"><i></i> TU CUENTA MORDISKO</span><h1 id="profile-title">Perfil de <em>usuario</em></h1><p>Consulta la información asociada a tu sesión.</p></div>

      <div v-if="loading" class="profile-state-card"><span class="orders-spinner"></span><p>Cargando tu perfil…</p></div>
      <div v-else-if="error && !profile" class="profile-state-card" role="alert"><span class="orders-state-mark">!</span><h2>No pudimos cargar tu perfil</h2><p>{{ error }}</p><a class="cart-primary-button" href="/">Ir al inicio de sesión <span>→</span></a></div>
      <template v-else-if="profile">
        <p v-if="error" class="profile-error" role="alert">{{ error }}</p>
        <div class="profile-layout">
          <section class="profile-identity-card" aria-label="Identidad del usuario">
            <div class="profile-avatar" aria-hidden="true">{{ initials }}</div>
            <h2>{{ profile.nombre_usuario }}</h2>
            <p>{{ profile.correo }}</p>
            <span class="profile-role-badge"><i></i>{{ roleLabel }}</span>
            <div class="profile-brand-rule"><span></span><small>MORDISKO · FOOD TRUCK</small><span></span></div>
          </section>

          <section class="profile-details-card" aria-labelledby="profile-details-title">
            <div class="profile-section-title"><div><span class="cart-eyebrow"><i></i> INFORMACIÓN PERSONAL</span><h2 id="profile-details-title">Datos de la cuenta</h2></div><span class="profile-readonly-badge">Solo lectura</span></div>
            <dl class="profile-data-list">
              <div><dt><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="12" cy="8" r="4" stroke="currentColor" stroke-width="1.7"/><path d="M4 21a8 8 0 0 1 16 0" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>Nombre</dt><dd>{{ profile.nombre_usuario }}</dd></div>
              <div><dt><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><rect x="3" y="5" width="18" height="14" rx="2" stroke="currentColor" stroke-width="1.7"/><path d="m4 7 8 6 8-6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>Correo electrónico</dt><dd>{{ profile.correo }}</dd></div>
              <div><dt><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M7 3h3l2 5-2 2a14 14 0 0 0 4 4l2-2 5 2v3c0 1.1-.9 2-2 2C10.3 19 5 13.7 5 7c0-2.2.9-4 2-4Z" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>Teléfono</dt><dd>{{ profile.telefono || 'No registrado' }}</dd></div>
              <div><dt><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 3 20 6v5c0 5-3.4 8-8 10-4.6-2-8-5-8-10V6l8-3Z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/><path d="m9 12 2 2 4-4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>Rol de cuenta</dt><dd>{{ roleLabel }}</dd></div>
            </dl>
            <p class="profile-data-note">Estos datos fueron proporcionados por el servidor al iniciar sesión. La edición no está disponible desde el backend actual.</p>
          </section>
        </div>

        <section class="profile-shortcuts" aria-label="Accesos de cuenta">
          <a v-if="profile.rol === 'EMPLEADO'" href="/caja"><span class="profile-shortcut-icon"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4M8 16h8" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></span><span><strong>Gestión de caja</strong><small>Consulta el estado y las operaciones de caja</small></span><b aria-hidden="true">›</b></a>
          <a v-if="profile.rol === 'CLIENTE'" href="/pedidos"><span class="profile-shortcut-icon"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M4 7h16l-1.5 13h-13L4 7ZM8 7V5a4 4 0 0 1 8 0v2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></span><span><strong>Mis pedidos</strong><small>Consulta tus pedidos y su estado</small></span><b aria-hidden="true">›</b></a>
          <a href="/notificaciones"><span class="profile-shortcut-icon"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></span><span><strong>Mis notificaciones</strong><small>Revisa las novedades de tu cuenta</small></span><b aria-hidden="true">›</b></a>
          <button type="button" class="profile-logout-button" :disabled="loggingOut" @click="signOut"><span class="profile-shortcut-icon"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M10 17l5-5-5-5m5 5H3m9-9h6a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></span><span><strong>{{ loggingOut ? 'Cerrando sesión…' : 'Cerrar sesión' }}</strong><small>Salir de tu cuenta de Mordisko</small></span><b aria-hidden="true">›</b></button>
        </section>
      </template>
    </section>
  </main>
</template>
