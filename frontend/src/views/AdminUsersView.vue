<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { getStoredUser, logout } from '../services/auth'
import {
  getManagedUsers,
  updateManagedUserRole,
  type ManagedRole,
  type ManagedUser,
} from '../services/admin-users'

const user = getStoredUser()
const users = ref<ManagedUser[]>([])
const search = ref('')
const roleFilter = ref<'TODOS' | ManagedRole>('TODOS')
const page = ref(1)
const pages = ref(1)
const total = ref(0)
const loading = ref(true)
const error = ref('')
const notice = ref('')
const loggingOut = ref(false)
const logoutError = ref('')
const detailsUser = ref<ManagedUser | null>(null)
const roleTarget = ref<ManagedUser | null>(null)
const nextRole = ref<ManagedRole>('CLIENTE')
const reviewingRole = ref(false)
const savingRole = ref(false)
const roleError = ref('')
let requestController: AbortController | null = null
let searchTimer: number | undefined

const roleOptions: ManagedRole[] = ['CLIENTE', 'EMPLEADO', 'ADMINISTRADOR']
const isSelf = computed(() => roleTarget.value?.id_usuario === user?.id_usuario)
const roleChangeAvailable = computed(() => Boolean(roleTarget.value && !isSelf.value && nextRole.value !== roleTarget.value.rol))

function navigate(path: string): void {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

function goBack(): void {
  if (document.referrer && new URL(document.referrer).origin === window.location.origin && window.history.length > 1) {
    window.history.back()
  } else {
    navigate('/admin')
  }
}

function formatDate(value: string | null): string {
  if (!value) return 'No disponible'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return 'No disponible'
  return new Intl.DateTimeFormat('es-PA', { dateStyle: 'medium', timeStyle: 'short' }).format(date)
}

async function loadUsers(targetPage = page.value): Promise<void> {
  requestController?.abort()
  const controller = new AbortController()
  requestController = controller
  loading.value = true
  error.value = ''

  try {
    const result = await getManagedUsers({ q: search.value, rol: roleFilter.value, page: targetPage }, controller.signal)
    if (controller.signal.aborted) return
    users.value = result.items
    page.value = result.page
    pages.value = result.pages
    total.value = result.totalFiltered
  } catch (cause) {
    if (cause instanceof DOMException && cause.name === 'AbortError') return
    error.value = cause instanceof Error ? cause.message : 'No se pudieron cargar las cuentas.'
    users.value = []
    total.value = 0
  } finally {
    if (!controller.signal.aborted) loading.value = false
  }
}

function scheduleSearch(): void {
  window.clearTimeout(searchTimer)
  page.value = 1
  searchTimer = window.setTimeout(() => { void loadUsers(1) }, 300)
}

function openRoleChange(account: ManagedUser): void {
  roleTarget.value = account
  nextRole.value = account.rol
  reviewingRole.value = false
  roleError.value = ''
}

function closeRoleChange(): void {
  if (savingRole.value) return
  roleTarget.value = null
  reviewingRole.value = false
  roleError.value = ''
}

async function saveRoleChange(): Promise<void> {
  if (!roleTarget.value || !roleChangeAvailable.value || savingRole.value || !reviewingRole.value) return
  savingRole.value = true
  roleError.value = ''
  notice.value = ''

  try {
    const updated = await updateManagedUserRole(roleTarget.value.id_usuario, nextRole.value)
    roleTarget.value = null
    reviewingRole.value = false
    notice.value = `${updated.nombre_usuario}: rol actualizado a ${updated.rol}. La cuenta deberá iniciar sesión nuevamente.`
    await loadUsers(page.value)
  } catch (cause) {
    roleError.value = cause instanceof Error ? cause.message : 'No se pudo actualizar el rol.'
  } finally {
    savingRole.value = false
  }
}

async function signOut(): Promise<void> {
  if (loggingOut.value) return
  loggingOut.value = true
  logoutError.value = ''
  try {
    await logout()
    window.location.assign('/')
  } catch (cause) {
    logoutError.value = cause instanceof Error ? cause.message : 'No se pudo cerrar la sesión.'
  } finally {
    loggingOut.value = false
  }
}

watch([search, roleFilter], scheduleSearch)
onMounted(() => { void loadUsers(1) })
onUnmounted(() => {
  requestController?.abort()
  window.clearTimeout(searchTimer)
})
</script>

<template>
  <div class="admin-dashboard admin-users-page">
    <aside class="admin-sidebar">
      <a class="admin-brand" href="/admin" aria-label="Panel de Mordisko" @click.prevent="navigate('/admin')"><MordiskoLogo /></a>
      <div class="admin-sidebar-label">ADMINISTRACIÓN</div>
      <nav aria-label="Navegación administrativa">
        <a class="admin-nav-item" href="/admin" @click.prevent="navigate('/admin')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3zM13 3h8v5h-8zM13 10h8v11h-8zM3 13h8v8H3z" /></svg><span>Panel principal</span></a>
        <a class="admin-nav-item" href="/pedidos/gestion" @click.prevent="navigate('/pedidos/gestion')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 6h16v14H4zM8 3v6m8-6v6M7 13h4m2 0h4m-10 4h4" /></svg><span>Pedidos</span></a>
        <a class="admin-nav-item" href="/pedidos/presenciales" @click.prevent="navigate('/pedidos/presenciales')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 4h16v16H4zM8 8h8m-8 4h8m-8 4h4M17 16v4m-2-2h4" /></svg><span>Pedido presencial</span></a>
        <a class="admin-nav-item" href="/admin/productos" @click.prevent="navigate('/admin/productos')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16" /></svg><span>Productos</span></a>
        <a class="admin-nav-item" href="/admin/inventario" @click.prevent="navigate('/admin/inventario')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v15H4zM8 5V3m8 2V3M8 10h8m-8 4h5" /></svg><span>Inventario</span></a>
        <a class="admin-nav-item" href="/admin/reportes" @click.prevent="navigate('/admin/reportes')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 19V5m0 14h17M8 15l3-4 3 2 5-7" /></svg><span>Reportes</span></a>
        <a class="admin-nav-item" href="/caja" @click.prevent="navigate('/caja')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 8h18v12H3zM3 8l2-5h14l2 5M7 12h4m2 0h4" /></svg><span>Caja</span></a>
        <a class="admin-nav-item active" href="/admin/usuarios" aria-current="page"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="9" cy="8" r="3" /><path d="M3 20a6 6 0 0 1 12 0M17 11a3 3 0 1 0 0-6m1 9a5 5 0 0 1 3 5" /></svg><span>Gestión de usuarios</span></a>
      </nav>
      <div class="admin-sidebar-foot">
        <div class="admin-sidebar-user"><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span><span><b>{{ user?.nombre_usuario || 'Administrador' }}</b><small>Administrador</small></span></div>
        <button class="admin-logout" :disabled="loggingOut" @click="signOut"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 17l5-5-5-5M15 12H3m9-8h7a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-7" /></svg>{{ loggingOut ? 'Cerrando sesión…' : 'Cerrar sesión' }}</button>
        <p v-if="logoutError" class="admin-logout-error" role="alert">{{ logoutError }}</p>
      </div>
    </aside>

    <main class="admin-main">
      <header class="admin-topbar">
        <button class="admin-back" aria-label="Regresar al panel" title="Regresar al panel" @click="goBack"><span aria-hidden="true">&lt;</span></button>
        <div class="admin-topbar-user"><span>{{ user?.nombre_usuario || 'Administrador' }}</span><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span></div>
      </header>

      <div class="admin-content">
        <section class="admin-heading">
          <div><p class="admin-eyebrow">MORDISKO · CUENTAS</p><h1>Gestión de usuarios</h1><p>Consulta las cuentas registradas y administra sus roles.</p></div>
          <button class="admin-refresh" :disabled="loading" @click="loadUsers(page)"><span :class="{ spinning: loading }">↻</span> Actualizar</button>
        </section>

        <p v-if="notice" class="users-notice" role="status">{{ notice }}</p>
        <section class="users-toolbar" aria-label="Buscar y filtrar cuentas">
          <label class="users-search"><span>Buscar cuenta</span><input v-model="search" type="search" placeholder="Nombre o correo electrónico" autocomplete="off"></label>
          <label class="users-role-filter"><span>Filtrar por rol</span><select v-model="roleFilter"><option value="TODOS">Todos los roles</option><option value="CLIENTE">Cliente</option><option value="EMPLEADO">Empleado</option><option value="ADMINISTRADOR">Administrador</option></select></label>
          <span class="users-total">{{ total }} {{ total === 1 ? 'cuenta' : 'cuentas' }}</span>
        </section>

        <div v-if="error" class="admin-alert users-error" role="alert"><div><strong>No se pudieron cargar las cuentas</strong><p>{{ error }}</p></div><button @click="loadUsers(page)">Reintentar</button></div>
        <section v-else class="users-panel" aria-live="polite">
          <div v-if="loading" class="users-state"><span class="users-spinner" aria-hidden="true"></span><p>Cargando cuentas…</p></div>
          <div v-else-if="!users.length" class="users-state"><span class="users-empty-icon" aria-hidden="true">◎</span><h2>{{ search || roleFilter !== 'TODOS' ? 'No encontramos cuentas' : 'Aún no hay cuentas registradas' }}</h2><p>{{ search || roleFilter !== 'TODOS' ? 'Prueba con otra búsqueda o cambia el filtro.' : 'Las cuentas nuevas aparecerán aquí.' }}</p></div>
          <template v-else>
            <div class="users-table-scroll">
              <table class="users-table">
                <thead><tr><th>Usuario</th><th>Rol</th><th>Estado</th><th>Registro</th><th><span class="sr-only">Acciones</span></th></tr></thead>
                <tbody>
                  <tr v-for="account in users" :key="account.id_usuario">
                    <td><strong>{{ account.nombre_usuario }}</strong><small>{{ account.correo }}</small></td>
                    <td><span class="users-role-badge" :class="`role-${account.rol.toLowerCase()}`">{{ account.rol }}</span></td>
                    <td><span class="users-status" :class="account.estado ? 'is-active' : 'is-inactive'"><i></i>{{ account.estado ? 'Activa' : 'Inactiva' }}</span></td>
                    <td>{{ formatDate(account.fecha_registro) }}</td>
                    <td class="users-actions"><button type="button" @click="detailsUser = account">Ver cuenta</button><button type="button" :disabled="account.id_usuario === user?.id_usuario" :title="account.id_usuario === user?.id_usuario ? 'No puedes cambiar el rol de tu cuenta' : 'Cambiar rol'" @click="openRoleChange(account)">Cambiar rol</button></td>
                  </tr>
                </tbody>
              </table>
            </div>
            <div class="users-mobile-list">
              <article v-for="account in users" :key="account.id_usuario" class="users-mobile-card">
                <div class="users-mobile-card-heading"><div><strong>{{ account.nombre_usuario }}</strong><small>{{ account.correo }}</small></div><span class="users-role-badge" :class="`role-${account.rol.toLowerCase()}`">{{ account.rol }}</span></div>
                <div class="users-mobile-meta"><span class="users-status" :class="account.estado ? 'is-active' : 'is-inactive'"><i></i>{{ account.estado ? 'Activa' : 'Inactiva' }}</span><span>Registro: {{ formatDate(account.fecha_registro) }}</span></div>
                <div class="users-mobile-actions"><button type="button" @click="detailsUser = account">Ver cuenta</button><button type="button" :disabled="account.id_usuario === user?.id_usuario" @click="openRoleChange(account)">Cambiar rol</button></div>
              </article>
            </div>
          </template>
        </section>

        <nav v-if="!loading && pages > 1" class="users-pagination" aria-label="Paginación de usuarios">
          <button type="button" :disabled="page <= 1" @click="loadUsers(page - 1)">Anterior</button><span>Página {{ page }} de {{ pages }}</span><button type="button" :disabled="page >= pages" @click="loadUsers(page + 1)">Siguiente</button>
        </nav>
      </div>
    </main>

    <div v-if="detailsUser" class="users-modal-backdrop" @click.self="detailsUser = null">
      <section class="users-modal" role="dialog" aria-modal="true" aria-labelledby="user-details-title">
        <button class="users-modal-close" type="button" aria-label="Cerrar detalle" @click="detailsUser = null">×</button>
        <p class="admin-eyebrow">CUENTA DE MORDISKO</p><h2 id="user-details-title">{{ detailsUser.nombre_usuario }}</h2>
        <dl class="users-details"><div><dt>Correo electrónico</dt><dd>{{ detailsUser.correo }}</dd></div><div><dt>Rol actual</dt><dd>{{ detailsUser.rol }}</dd></div><div><dt>Estado de la cuenta</dt><dd>{{ detailsUser.estado ? 'Activa' : 'Inactiva' }}</dd></div><div><dt>Fecha de registro</dt><dd>{{ formatDate(detailsUser.fecha_registro) }}</dd></div></dl>
        <button class="users-primary-button" type="button" :disabled="detailsUser.id_usuario === user?.id_usuario" @click="openRoleChange(detailsUser); detailsUser = null">Cambiar rol</button>
      </section>
    </div>

    <div v-if="roleTarget" class="users-modal-backdrop" @click.self="closeRoleChange">
      <section class="users-modal" role="dialog" aria-modal="true" aria-labelledby="role-modal-title">
        <button class="users-modal-close" type="button" aria-label="Cerrar" :disabled="savingRole" @click="closeRoleChange">×</button>
        <p class="admin-eyebrow">ADMINISTRAR CUENTA</p><h2 id="role-modal-title">Cambiar rol</h2>
        <p class="users-modal-description">{{ roleTarget.nombre_usuario }} · {{ roleTarget.correo }}</p>
        <div class="users-role-summary"><span>Rol actual<strong>{{ roleTarget.rol }}</strong></span><label>Nuevo rol<select v-model="nextRole" :disabled="savingRole"><option v-for="role in roleOptions" :key="role" :value="role">{{ role }}</option></select></label></div>
        <div v-if="reviewingRole" class="users-confirm-role" role="alert"><strong>¿Confirmas este cambio?</strong><p>{{ roleTarget.nombre_usuario }} pasará de <b>{{ roleTarget.rol }}</b> a <b>{{ nextRole }}</b>. La cuenta cerrará sus sesiones y deberá iniciar sesión nuevamente.</p></div>
        <p v-if="roleError" class="users-modal-error" role="alert">{{ roleError }}</p>
        <div class="users-modal-actions"><button type="button" class="users-secondary-button" :disabled="savingRole" @click="reviewingRole ? reviewingRole = false : closeRoleChange">{{ reviewingRole ? 'Volver' : 'Cancelar' }}</button><button v-if="!reviewingRole" type="button" class="users-primary-button" :disabled="!roleChangeAvailable" @click="reviewingRole = true">Revisar cambio</button><button v-else type="button" class="users-primary-button" :disabled="savingRole" @click="saveRoleChange">{{ savingRole ? 'Guardando…' : 'Confirmar cambio' }}</button></div>
      </section>
    </div>
  </div>
</template>

<style scoped>
.users-toolbar { display: flex; align-items: end; gap: 14px; margin: 0 0 18px; padding: 16px; border: 1px solid var(--admin-line); border-radius: 12px; background: #171816; }
.users-toolbar label { display: grid; gap: 7px; color: #aaa99f; font-size: 11px; }
.users-search { flex: 1; min-width: 180px; }
.users-role-filter { width: min(230px, 30%); }
.users-toolbar input, .users-toolbar select, .users-role-summary select { width: 100%; min-height: 42px; padding: 0 12px; border: 1px solid rgba(255,255,255,.12); border-radius: 8px; outline: 0; color: #f4f3ec; background: #20211e; }
.users-toolbar input:focus, .users-toolbar select:focus, .users-role-summary select:focus { border-color: #ffc400; }
.users-total { padding: 0 2px 12px; color: #d3d2ca; font-size: 11px; white-space: nowrap; }
.users-panel { min-height: 180px; overflow: hidden; border: 1px solid var(--admin-line); border-radius: 12px; background: #171816; }
.users-table-scroll { overflow-x: auto; }
.users-table { width: 100%; border-collapse: collapse; text-align: left; }
.users-table th { padding: 13px 16px; border-bottom: 1px solid var(--admin-line); color: #85857c; font-size: 9px; letter-spacing: .8px; text-transform: uppercase; }
.users-table td { padding: 15px 16px; border-bottom: 1px solid rgba(255,255,255,.055); color: #c9c8c0; font-size: 11px; }
.users-table tr:last-child td { border-bottom: 0; }
.users-table td:first-child strong, .users-table td:first-child small { display: block; }
.users-table td:first-child strong { color: #f1f0e9; font-size: 12px; }
.users-table td:first-child small { margin-top: 5px; color: #96958c; }
.users-role-badge { display: inline-flex; align-items: center; min-height: 25px; padding: 0 9px; border: 1px solid rgba(255,196,0,.2); border-radius: 999px; color: #f3d36e; background: rgba(255,196,0,.07); font-size: 9px; font-weight: 800; white-space: nowrap; }
.users-role-badge.role-administrador { color: #ffe28a; border-color: rgba(255,196,0,.4); background: rgba(255,196,0,.12); }
.users-role-badge.role-empleado { color: #dddcd4; border-color: rgba(255,255,255,.18); background: rgba(255,255,255,.055); }
.users-status { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; }
.users-status i { width: 7px; height: 7px; border-radius: 50%; background: #a9cb7d; }
.users-status.is-inactive i { background: #d78f80; }
.users-actions { display: flex; justify-content: flex-end; gap: 7px; white-space: nowrap; }
.users-actions button, .users-mobile-actions button { min-height: 32px; padding: 0 10px; border: 1px solid rgba(255,255,255,.12); border-radius: 7px; color: #d5d4cc; background: transparent; font-size: 10px; cursor: pointer; }
.users-actions button:last-child, .users-mobile-actions button:last-child { color: #171713; border-color: #ffc400; background: #ffc400; font-weight: 800; }
.users-actions button:disabled, .users-mobile-actions button:disabled { opacity: .45; cursor: not-allowed; }
.users-state { display: grid; min-height: 180px; align-content: center; justify-items: center; padding: 26px; color: #aaa99f; text-align: center; }
.users-state h2 { margin: 12px 0 5px; color: #f2f1eb; font-size: 16px; }
.users-state p { margin: 0; font-size: 11px; }
.users-spinner { width: 25px; height: 25px; border: 2px solid rgba(255,196,0,.2); border-top-color: #ffc400; border-radius: 50%; animation: users-spin .8s linear infinite; }
.users-empty-icon { color: #ffc400; font-size: 30px; }
.users-mobile-list { display: none; }
.users-pagination { display: flex; align-items: center; justify-content: center; gap: 14px; padding: 18px 0; color: #aaa99f; font-size: 11px; }
.users-pagination button { min-height: 35px; padding: 0 13px; border: 1px solid var(--admin-line); border-radius: 8px; color: #eee; background: #1a1b19; cursor: pointer; }
.users-pagination button:disabled { opacity: .4; cursor: not-allowed; }
.users-notice { margin: 0 0 14px; padding: 11px 13px; border: 1px solid rgba(173,205,126,.25); border-radius: 8px; color: #d8e7c2; background: rgba(125,160,82,.1); font-size: 11px; }
.users-modal-backdrop { position: fixed; z-index: 20; inset: 0; display: grid; place-items: center; padding: 18px; background: rgba(0,0,0,.72); }
.users-modal { position: relative; width: min(460px, 100%); max-height: min(90vh, 720px); overflow-y: auto; padding: 28px; border: 1px solid rgba(255,255,255,.12); border-radius: 14px; color: #f1f0e9; background: #191a18; box-shadow: 0 24px 80px rgba(0,0,0,.45); }
.users-modal h2 { margin: 0 30px 8px 0; font: 800 22px/1.15 'Arial Black', Arial, sans-serif; }
.users-modal .admin-eyebrow { margin: 0 0 9px; color: #ffc400; font-size: 9px; font-weight: 800; letter-spacing: 1px; }
.users-modal-close { position: absolute; top: 13px; right: 13px; width: 34px; height: 34px; border: 1px solid rgba(255,255,255,.1); border-radius: 8px; color: #eee; background: transparent; font-size: 22px; cursor: pointer; }
.users-details { margin: 20px 0; }
.users-details div { padding: 12px 0; border-bottom: 1px solid rgba(255,255,255,.075); }
.users-details dt { margin-bottom: 5px; color: #96958c; font-size: 10px; }
.users-details dd { margin: 0; overflow-wrap: anywhere; color: #f1f0e9; font-size: 12px; }
.users-modal-description { margin: 0 0 20px; color: #aaa99f; font-size: 11px; overflow-wrap: anywhere; }
.users-role-summary { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; margin: 18px 0; }
.users-role-summary > span, .users-role-summary label { display: grid; gap: 8px; color: #99988f; font-size: 10px; }
.users-role-summary strong { display: flex; min-height: 42px; align-items: center; padding: 0 12px; border: 1px solid rgba(255,255,255,.1); border-radius: 8px; color: #f1f0e9; background: #20211e; font-size: 12px; }
.users-confirm-role { margin: 14px 0; padding: 12px; border: 1px solid rgba(255,196,0,.2); border-radius: 8px; background: rgba(255,196,0,.055); }
.users-confirm-role strong { color: #ffe28a; font-size: 11px; }
.users-confirm-role p { margin: 6px 0 0; color: #cfcec6; font-size: 11px; line-height: 1.55; }
.users-modal-error { color: #efa99d; font-size: 11px; }
.users-modal-actions { display: flex; justify-content: flex-end; gap: 9px; margin-top: 20px; }
.users-primary-button, .users-secondary-button { min-height: 40px; padding: 0 14px; border: 1px solid transparent; border-radius: 8px; font-size: 11px; font-weight: 800; cursor: pointer; }
.users-primary-button { color: #171713; background: #ffc400; }
.users-secondary-button { border-color: rgba(255,255,255,.13); color: #e2e1d9; background: transparent; }
.users-primary-button:disabled, .users-secondary-button:disabled { opacity: .45; cursor: not-allowed; }
.sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0, 0, 0, 0); white-space: nowrap; }
@keyframes users-spin { to { transform: rotate(360deg); } }

@media (max-width: 800px) {
  .users-table-scroll { display: none; }
  .users-mobile-list { display: grid; gap: 9px; padding: 11px; }
  .users-mobile-card { padding: 13px; border: 1px solid rgba(255,255,255,.08); border-radius: 10px; background: #1c1d1a; }
  .users-mobile-card-heading { display: flex; align-items: flex-start; justify-content: space-between; gap: 9px; }
  .users-mobile-card-heading strong, .users-mobile-card-heading small { display: block; overflow-wrap: anywhere; }
  .users-mobile-card-heading strong { color: #f1f0e9; font-size: 12px; }
  .users-mobile-card-heading small { margin-top: 5px; color: #96958c; font-size: 10px; }
  .users-mobile-meta { display: flex; flex-wrap: wrap; justify-content: space-between; gap: 8px; margin-top: 12px; color: #aaa99f; font-size: 10px; }
  .users-mobile-actions { display: flex; gap: 8px; margin-top: 12px; }
  .users-mobile-actions button { flex: 1; }
}

@media (max-width: 560px) {
  .users-toolbar { display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 10px; padding: 12px; }
  .users-search { grid-column: 1 / -1; }
  .users-role-filter { width: auto; }
  .users-total { justify-self: end; align-self: end; padding-bottom: 12px; }
  .users-toolbar input, .users-toolbar select { min-height: 40px; font-size: 11px; }
  .users-modal { padding: 23px 18px; }
  .users-role-summary { grid-template-columns: 1fr; }
}
</style>
