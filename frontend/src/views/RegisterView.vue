<script setup lang="ts">
import { computed, ref } from 'vue'
import FoodTruckIllustration from '../components/FoodTruckIllustration.vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { AuthError, register } from '../services/auth'

const nombre = ref('')
const correo = ref('')
const telefono = ref('')
const contrasena = ref('')
const confirmarContrasena = ref('')
const mostrarContrasena = ref(false)
const mostrarConfirmacion = ref(false)
const enviando = ref(false)
const error = ref('')
const registroCompletado = ref(false)
const nombreCuenta = ref('')

const validacion = computed(() => {
  if (!nombre.value.trim() || !correo.value.trim() || !telefono.value.trim() || !contrasena.value || !confirmarContrasena.value) {
    return 'Completa todos los campos obligatorios.'
  }
  if (nombre.value.trim().length > 100) return 'El nombre no puede superar los 100 caracteres.'
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(correo.value.trim())) return 'Ingresa un correo electrónico válido.'
  if (telefono.value.trim().length > 20) return 'El teléfono no puede superar los 20 caracteres.'
  if (contrasena.value.length < 8) return 'La contraseña debe tener al menos 8 caracteres.'
  if (contrasena.value !== confirmarContrasena.value) return 'Las contraseñas no coinciden.'
  return ''
})

async function submitRegister() {
  error.value = ''
  if (validacion.value) {
    error.value = validacion.value
    return
  }

  enviando.value = true
  try {
    const usuario = await register(nombre.value.trim(), correo.value.trim(), telefono.value.trim(), contrasena.value)
    nombreCuenta.value = usuario.nombre_usuario
    registroCompletado.value = true
  } catch (cause) {
    error.value = cause instanceof AuthError
      ? cause.message
      : 'Ocurrió un problema inesperado. Inténtalo de nuevo.'
  } finally {
    enviando.value = false
  }
}
</script>

<template>
  <main class="login-page register-page">
    <section class="login-layout register-layout" aria-labelledby="register-title">
      <div class="story-panel register-story">
        <div class="food-pattern" aria-hidden="true">
          <svg class="food-doodle doodle-burger" viewBox="0 0 64 48" fill="none"><path d="M8 21c0-9 10-16 24-16s24 7 24 16H8ZM8 25h48M11 31h42l-4 8H15l-4-8ZM15 44h34"/></svg>
          <svg class="food-doodle doodle-fries" viewBox="0 0 52 64" fill="none"><path d="m12 21 3-15m8 15V4m8 17 2-14m7 14 5-12M8 23h37l-5 35H14L8 23Z"/></svg>
          <svg class="food-doodle doodle-star" viewBox="0 0 40 40" fill="none"><path d="M20 2v36M2 20h36M7 7l26 26M33 7 7 33"/></svg>
        </div>

        <MordiskoLogo />

        <div class="register-story-copy">
          <span class="eyebrow">BIENVENIDO A LA FAMILIA</span>
          <h1>Tu próxima<br />hamburguesa <em>te espera.</em></h1>
          <p>Crea tu cuenta y disfruta tus favoritos, novedades y mucho sabor en cada pedido.</p>
        </div>

        <div class="truck-scene register-truck-scene" aria-hidden="true">
          <FoodTruckIllustration />
        </div>
      </div>

      <div class="form-panel register-form-panel">
        <div class="form-topline"><span>REGISTRO DE USUARIO</span><span class="topline-mark" aria-hidden="true"><svg viewBox="0 0 32 32" fill="none"><path d="M16 2v28M2 16h28M6 6l20 20M26 6 6 26" stroke="currentColor" stroke-width="2"/></svg></span></div>

        <div v-if="registroCompletado" class="success-state register-success" role="status">
          <span class="success-icon"><svg viewBox="0 0 24 24" fill="none"><path d="m5 12 4.5 4.5L19 7" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg></span>
          <span class="eyebrow">CUENTA CREADA</span>
          <h2>¡Bienvenido,<br /><em>{{ nombreCuenta }}!</em></h2>
          <p>Tu cuenta de cliente está lista. Ya puedes disfrutar de Mordisko.</p>
          <a class="submit-button success-continue" href="/">Continuar</a>
        </div>

        <template v-else>
          <div class="form-heading register-heading">
            <h2 id="register-title">Crea tu <em>cuenta</em></h2>
            <p>Regístrate para disfrutar de tus hamburguesas favoritas.</p>
          </div>

          <form class="login-form register-form" @submit.prevent="submitRegister" novalidate>
            <label for="register-name">Nombre completo <span class="required-mark">*</span></label>
            <div class="input-wrap" :class="{ 'has-error': error && !nombre.trim() }">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><circle cx="12" cy="8" r="3.5" stroke="currentColor" stroke-width="1.7"/><path d="M4.5 20c.6-4 3.3-6 7.5-6s6.9 2 7.5 6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
              <input id="register-name" v-model="nombre" type="text" name="nombre_usuario" autocomplete="name" maxlength="100" placeholder="Tu nombre completo" required :disabled="enviando" @input="error = ''" />
            </div>

            <label for="register-email"><span>Correo electrónico</span> <span class="required-mark">*</span></label>
            <div class="input-wrap">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><rect x="3" y="5" width="18" height="14" rx="3" stroke="currentColor" stroke-width="1.7"/><path d="m4 7 8 6 8-6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>
              <input id="register-email" v-model="correo" type="email" name="correo" autocomplete="email" placeholder="nombre@correo.com" required :disabled="enviando" @input="error = ''" />
            </div>

            <label for="register-phone">Número de teléfono <span class="required-mark">*</span></label>
            <div class="input-wrap">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2Z" stroke="currentColor" stroke-width="1.7"/><path d="M10 18h4" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
              <input id="register-phone" v-model="telefono" type="tel" name="telefono" autocomplete="tel" maxlength="20" placeholder="Tu número de contacto" required :disabled="enviando" @input="error = ''" />
            </div>

            <label for="register-password">Contraseña <span class="required-mark">*</span></label>
            <div class="input-wrap">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><rect x="4" y="10" width="16" height="11" rx="2.5" stroke="currentColor" stroke-width="1.7"/><path d="M8 10V7a4 4 0 1 1 8 0v3" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
              <input id="register-password" v-model="contrasena" :type="mostrarContrasena ? 'text' : 'password'" name="contrasena" autocomplete="new-password" placeholder="Mínimo 8 caracteres" required :disabled="enviando" @input="error = ''" />
              <button class="visibility-button" type="button" :aria-label="mostrarContrasena ? 'Ocultar contraseña' : 'Mostrar contraseña'" @click="mostrarContrasena = !mostrarContrasena"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" stroke="currentColor" stroke-width="1.6"/><circle cx="12" cy="12" r="3" stroke="currentColor" stroke-width="1.6"/></svg></button>
            </div>

            <label for="register-confirm">Confirmar contraseña <span class="required-mark">*</span></label>
            <div class="input-wrap">
              <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true"><rect x="4" y="10" width="16" height="11" rx="2.5" stroke="currentColor" stroke-width="1.7"/><path d="M8 10V7a4 4 0 1 1 8 0v3" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>
              <input id="register-confirm" v-model="confirmarContrasena" :type="mostrarConfirmacion ? 'text' : 'password'" name="confirmar_contrasena" autocomplete="new-password" placeholder="Repite tu contraseña" required :disabled="enviando" @input="error = ''" />
              <button class="visibility-button" type="button" :aria-label="mostrarConfirmacion ? 'Ocultar confirmación' : 'Mostrar confirmación'" @click="mostrarConfirmacion = !mostrarConfirmacion"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12Z" stroke="currentColor" stroke-width="1.6"/><circle cx="12" cy="12" r="3" stroke="currentColor" stroke-width="1.6"/></svg></button>
            </div>

            <p v-if="error" class="error-message" role="alert"><span>!</span>{{ error }}</p>

            <button class="submit-button" type="submit" :disabled="enviando">
              <span>{{ enviando ? 'Creando cuenta…' : 'Crear cuenta' }}</span>
              <svg v-if="!enviando" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M4 12h15m-6-6 6 6-6 6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>
              <span v-else class="spinner" aria-hidden="true"></span>
            </button>
          </form>

          <div class="register-prompt"><span>¿Ya tienes una cuenta?</span><a href="/">Inicia sesión</a></div>
        </template>

        <div class="form-bottom"><span><i></i> TU ANTOJO, EN BUENAS MANOS</span><span>© MORDISKO</span></div>
      </div>
    </section>
  </main>
</template>
