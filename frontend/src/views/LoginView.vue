<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import FoodTruckIllustration from '../components/FoodTruckIllustration.vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { AuthError, consumeAuthNotice, consumeLogoutNotice, getRoleHomePath, login, type AuthUser } from '../services/auth'

const email = ref('')
const password = ref('')
const showPassword = ref(false)
const isSubmitting = ref(false)
const errorMessage = ref('')
const successMessage = ref('')
function redirectToHome(authenticatedUser: AuthUser) {
  window.location.replace(getRoleHomePath(authenticatedUser))
}

onMounted(() => {
  errorMessage.value = consumeAuthNotice()
  const logoutNotice = consumeLogoutNotice()
  successMessage.value = logoutNotice.message
  logoutWarning.value = logoutNotice.warning
})
const logoutWarning = ref(false)
const formMessage = computed(() => {
  if (!email.value.trim() || !password.value) return 'Completa tu correo y contraseña.'
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.value.trim())) return 'Ingresa un correo electrónico válido.'
  return ''
})

async function submitLogin() {
  errorMessage.value = ''
  successMessage.value = ''
  if (formMessage.value) {
    errorMessage.value = formMessage.value
    return
  }

  isSubmitting.value = true
  try {
    const authenticatedUser = await login(email.value.trim(), password.value)
    redirectToHome(authenticatedUser)
  } catch (error) {
    errorMessage.value = error instanceof AuthError
      ? error.message
      : 'Ocurrió un problema inesperado. Inténtalo de nuevo.'
  } finally {
    isSubmitting.value = false
  }
}
</script>

<template>
  <main class="login-page">
    <section class="login-layout" aria-labelledby="login-title">
      <div class="story-panel">
        <div class="food-pattern" aria-hidden="true">
          <svg class="food-doodle doodle-burger" viewBox="0 0 64 48" fill="none"><path d="M8 21c0-9 10-16 24-16s24 7 24 16H8Z"/><path d="M8 25h48M11 31h42l-4 8H15l-4-8Z"/><path d="M15 44h34"/><path d="m20 14 2 1m8-4 2 1m8 4 2 1"/></svg>
          <svg class="food-doodle doodle-fries" viewBox="0 0 52 64" fill="none"><path d="m12 21 3-15m8 15V4m8 17 2-14m7 14 5-12M8 23h37l-5 35H14L8 23Z"/><path d="M16 30h23M17 37h21M18 44h18"/></svg>
          <svg class="food-doodle doodle-soda" viewBox="0 0 46 62" fill="none"><path d="M13 12h20l4 44H9l4-44Z"/><path d="M13 18h20M11 50h24M17 6h12l2 6H15l2-6Z"/><path d="M21 29h5m-5 6h5"/></svg>
          <svg class="food-doodle doodle-hotdog" viewBox="0 0 72 42" fill="none"><path d="M12 10c8-6 14-3 21 0s13 3 25-2c7-3 12 0 13 6 1 5-3 11-9 15-10 7-18 1-26 0-9-1-16 6-25 1-8-4-7-14 1-20Z"/><path d="M15 17c12-6 18 5 30 1 8-2 12-7 18-4M17 24c10-5 16 4 27 2 8-2 12-6 17-5"/></svg>
          <svg class="food-doodle doodle-star" viewBox="0 0 40 40" fill="none"><path d="M20 2v36M2 20h36M7 7l26 26M33 7 7 33"/></svg>
          <svg class="food-doodle doodle-burger second-burger" viewBox="0 0 64 48" fill="none"><path d="M8 21c0-9 10-16 24-16s24 7 24 16H8ZM8 25h48M11 31h42l-4 8H15l-4-8ZM15 44h34"/><path d="m20 14 2 1m8-4 2 1m8 4 2 1"/></svg>
        </div>
        <MordiskoLogo />

        <div class="story-copy">
          <h1>Comida rápida,<br /><em>¡hecha para ti!</em></h1>
        </div>

        <div class="truck-scene" aria-hidden="true">
          <FoodTruckIllustration />
        </div>
        <span class="story-caption">FOOD TRUCK · MORDISKO</span>
      </div>

      <div class="form-panel">
        <div class="form-topline"><span>INICIO DE SESIÓN</span><span class="topline-mark" aria-hidden="true"><svg viewBox="0 0 32 32" fill="none"><path d="M16 2v28M2 16h28M6 6l20 20M26 6 6 26" stroke="currentColor" stroke-width="2"/></svg></span></div>

          <div class="form-heading">
            <h2 id="login-title">Inicia <em>sesión</em></h2>
            <p>Ingresa tus datos para continuar.</p>
          </div>

          <form class="login-form" @submit.prevent="submitLogin" novalidate>
            <label for="email">Correo electrónico</label>
            <div class="input-wrap" :class="{ 'has-error': errorMessage && !email.trim() }">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><rect x="3" y="5" width="18" height="14" rx="3" stroke="currentColor" stroke-width="1.7"/><path d="m4 7 8 6 8-6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
              <input id="email" v-model="email" type="email" name="email" autocomplete="email" placeholder="nombre@correo.com" required :disabled="isSubmitting" @input="errorMessage = ''" />
            </div>

            <div class="label-row"><label for="password">Contraseña</label></div>
            <div class="input-wrap">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><rect x="4" y="10" width="16" height="11" rx="2.5" stroke="currentColor" stroke-width="1.7"/><path d="M8 10V7a4 4 0 1 1 8 0v3m-4 5v2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
              <input id="password" v-model="password" :type="showPassword ? 'text' : 'password'" name="password" autocomplete="current-password" placeholder="Escribe tu contraseña" required :disabled="isSubmitting" @input="errorMessage = ''" />
              <button class="visibility-button" type="button" :aria-label="showPassword ? 'Ocultar contraseña' : 'Mostrar contraseña'" @click="showPassword = !showPassword">
                <svg v-if="showPassword" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3 3l18 18M10.6 10.6a2 2 0 0 0 2.8 2.8M9.9 5.2A10.8 10.8 0 0 1 12 5c5 0 8.5 4.3 9.5 6-.4.7-1.3 1.9-2.8 3M6.2 6.2C4.3 7.5 3.1 9.4 2.5 11c.6 1.2 3.9 6 9.5 6 1 0 1.9-.2 2.7-.5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/></svg>
                <svg v-else viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" stroke="currentColor" stroke-width="1.6"/><circle cx="12" cy="12" r="3" stroke="currentColor" stroke-width="1.6"/></svg>
              </button>
            </div>

            <p v-if="errorMessage" class="error-message" role="alert"><span>!</span>{{ errorMessage }}</p>
            <p v-if="successMessage" class="login-success-message" :class="{ warning: logoutWarning }" role="status">{{ successMessage }}</p>

            <button class="submit-button" type="submit" :disabled="isSubmitting">
              <span>{{ isSubmitting ? 'Ingresando…' : 'Iniciar sesión' }}</span>
              <svg v-if="!isSubmitting" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M4 12h15m-6-6 6 6-6 6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>
              <span v-else class="spinner" aria-hidden="true"></span>
            </button>
          </form>

          <div class="register-prompt"><span>¿Aún no tienes una cuenta?</span><a href="/registro">Regístrate aquí <span>↗</span></a></div>
        <div class="form-bottom"><span><i></i> TU ANTOJO, EN BUENAS MANOS</span><span>© MORDISKO</span></div>
      </div>
    </section>
  </main>
</template>
