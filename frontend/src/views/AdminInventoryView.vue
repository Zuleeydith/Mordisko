<script setup lang="ts">
import { computed, onMounted, onUnmounted, reactive, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { getStoredUser, logout } from '../services/auth'
import {
  addIngredientStock,
  createIngredient,
  getAdminIngredient,
  getAdminInventory,
  updateIngredient,
  updateIngredientMinimum,
  type IngredientForm,
  type InventoryFilters,
  type InventoryIngredient,
  type InventorySummary,
} from '../services/admin-inventory'

const user = getStoredUser()
const ingredients = ref<InventoryIngredient[]>([])
const summary = ref<InventorySummary | null>(null)
const query = ref('')
const stockFilter = ref<InventoryFilters['estado']>('todos')
const adminFilter = ref<InventoryFilters['administrativo']>('todos')
const recipeFilter = ref<InventoryFilters['receta']>('todos')
const page = ref(1)
const pages = ref(1)
const totalFiltered = ref(0)
const loading = ref(true)
const error = ref('')
const toast = ref('')
const toastError = ref(false)
let searchTimer = 0
let toastTimer = 0

const ingredientFormOpen = ref(false)
const ingredientSaving = ref(false)
const ingredientLoading = ref(false)
const ingredientError = ref('')
const editingIngredient = ref<InventoryIngredient | null>(null)
const ingredientForm = reactive<IngredientForm>({ nombre_ingrediente: '', unidad_medida: '', activo: true, disponible: true })
const ingredientSnapshot = ref('')
const ingredientDirty = computed(() => JSON.stringify(ingredientForm) !== ingredientSnapshot.value)

const stockDialogOpen = ref(false)
const stockIngredient = ref<InventoryIngredient | null>(null)
const stockAmount = ref('')
const stockError = ref('')
const stockSaving = ref(false)

const minimumDialogOpen = ref(false)
const minimumIngredient = ref<InventoryIngredient | null>(null)
const minimumAmount = ref('')
const minimumError = ref('')
const minimumSaving = ref(false)

const summaryValues = computed(() => summary.value ? {
  total: Number(summary.value.total),
  active: Number(summary.value.activos),
  low: Number(summary.value.stock_bajo),
  empty: Number(summary.value.agotados),
} : null)

function navigate(path: string) {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

function goBack() {
  try {
    const previous = document.referrer ? new URL(document.referrer) : null
    if (window.history.length > 1 && previous?.origin === window.location.origin) {
      window.history.back()
      return
    }
  } catch { /* Use the known administrative landing route below. */ }
  navigate('/admin')
}

async function signOut() {
  try {
    await logout()
    window.location.assign('/')
  } catch (cause) {
    notify(cause instanceof Error ? cause.message : 'No se pudo cerrar la sesión.', true)
  }
}

function notify(message: string, isError = false) {
  toast.value = message
  toastError.value = isError
  window.clearTimeout(toastTimer)
  toastTimer = window.setTimeout(() => { toast.value = '' }, 3800)
}

async function loadInventory() {
  loading.value = true
  error.value = ''
  try {
    const filters: InventoryFilters = {
      q: query.value,
      estado: stockFilter.value,
      administrativo: adminFilter.value,
      receta: recipeFilter.value,
      page: page.value,
      perPage: 30,
    }
    const result = await getAdminInventory(filters)
    ingredients.value = result.items
    summary.value = result.summary
    page.value = result.page
    pages.value = result.pages
    totalFiltered.value = result.totalFiltered
  } catch (cause) {
    error.value = cause instanceof Error ? cause.message : 'No se pudo cargar el inventario.'
    summary.value = null
    ingredients.value = []
  } finally {
    loading.value = false
  }
}

watch([query, stockFilter, adminFilter, recipeFilter], () => {
  page.value = 1
  window.clearTimeout(searchTimer)
  searchTimer = window.setTimeout(() => void loadInventory(), 250)
})

function amount(value: number | string | null | undefined): number | null {
  if (value === null || value === undefined || value === '') return null
  const parsed = Number(value)
  return Number.isFinite(parsed) ? parsed : null
}

function formatQuantity(value: number | string | null | undefined): string {
  const parsed = amount(value)
  return parsed === null ? 'Sin registro' : parsed.toLocaleString('es-PA', { maximumFractionDigits: 3 })
}

function statusLabel(item: InventoryIngredient): string {
  const available = amount(item.cantidad_disponible) ?? 0
  if (available < 0) return 'Inconsistencia'
  if (available === 0) return 'Agotado'
  if (item.stock_bajo) return 'Stock bajo'
  return 'Disponible'
}

function statusClass(item: InventoryIngredient): string {
  const label = statusLabel(item)
  if (label === 'Inconsistencia' || label === 'Agotado') return 'danger'
  if (label === 'Stock bajo') return 'warning'
  return 'ok'
}

function openCreateIngredient() {
  editingIngredient.value = null
  Object.assign(ingredientForm, { nombre_ingrediente: '', unidad_medida: '', activo: true, disponible: true })
  ingredientSnapshot.value = JSON.stringify(ingredientForm)
  ingredientError.value = ''
  ingredientFormOpen.value = true
}

async function openEditIngredient(item: InventoryIngredient) {
  ingredientLoading.value = true
  ingredientError.value = ''
  try {
    const current = await getAdminIngredient(item.id_ingrediente)
    editingIngredient.value = current
    Object.assign(ingredientForm, {
      nombre_ingrediente: current.nombre_ingrediente,
      unidad_medida: current.unidad_medida,
      activo: current.activo,
      disponible: current.disponible,
    })
    ingredientSnapshot.value = JSON.stringify(ingredientForm)
    ingredientFormOpen.value = true
  } catch (cause) {
    notify(cause instanceof Error ? cause.message : 'No se pudo consultar el ingrediente.', true)
  } finally {
    ingredientLoading.value = false
  }
}

function closeIngredientForm() {
  if (ingredientDirty.value && !window.confirm('Hay cambios sin guardar. ¿Deseas cerrar el formulario y descartarlos?')) return
  ingredientFormOpen.value = false
  editingIngredient.value = null
}

async function saveIngredient() {
  if (ingredientSaving.value) return
  ingredientError.value = ''
  if (!ingredientForm.nombre_ingrediente.trim()) {
    ingredientError.value = 'Escribe el nombre del ingrediente.'
    return
  }
  if (!ingredientForm.unidad_medida.trim()) {
    ingredientError.value = 'Escribe la unidad de medida.'
    return
  }

  ingredientSaving.value = true
  try {
    if (editingIngredient.value) {
      await updateIngredient(editingIngredient.value.id_ingrediente, ingredientForm)
      notify('Ingrediente actualizado correctamente.')
    } else {
      await createIngredient(ingredientForm)
      notify('Ingrediente registrado correctamente. Agrega existencias para crear su ficha de inventario.')
    }
    ingredientFormOpen.value = false
    editingIngredient.value = null
    await loadInventory()
  } catch (cause) {
    ingredientError.value = cause instanceof Error ? cause.message : 'No se pudo guardar el ingrediente.'
  } finally {
    ingredientSaving.value = false
  }
}

function openStockDialog(item: InventoryIngredient) {
  stockIngredient.value = item
  stockAmount.value = ''
  stockError.value = ''
  stockDialogOpen.value = true
}

function validDatabaseQuantity(value: string, allowZero = false): boolean {
  const normalized = value.trim()
  if (!/^(?:\d+)(?:\.\d{1,3})?$/.test(normalized)) return false
  const parsed = Number(normalized)
  return Number.isFinite(parsed) && parsed <= 999999999.999 && (allowZero ? parsed >= 0 : parsed > 0)
}

async function submitStockAdjustment() {
  const item = stockIngredient.value
  if (!item || stockSaving.value) return
  stockError.value = ''
  if (!validDatabaseQuantity(stockAmount.value)) {
    stockError.value = 'Ingresa una cantidad mayor que cero, con hasta tres decimales.'
    return
  }
  const current = amount(item.cantidad_actual) ?? 0
  const resulting = current + Number(stockAmount.value)
  const approved = window.confirm(
    `Confirmar entrada para ${item.nombre_ingrediente}: agregar ${formatQuantity(stockAmount.value)} ${item.unidad_medida}. La cantidad física pasaría de ${formatQuantity(item.cantidad_actual)} a ${resulting.toLocaleString('es-PA', { maximumFractionDigits: 3 })} ${item.unidad_medida}. Las reservas no cambiarán.`,
  )
  if (!approved) return

  stockSaving.value = true
  try {
    await addIngredientStock(item.id_ingrediente, stockAmount.value.trim())
    stockDialogOpen.value = false
    notify('Entrada de existencias registrada correctamente.')
    await loadInventory()
  } catch (cause) {
    stockError.value = cause instanceof Error ? cause.message : 'No se pudo registrar la entrada.'
  } finally {
    stockSaving.value = false
  }
}

function openMinimumDialog(item: InventoryIngredient) {
  minimumIngredient.value = item
  minimumAmount.value = item.cantidad_minima === null ? '' : String(item.cantidad_minima)
  minimumError.value = ''
  minimumDialogOpen.value = true
}

async function submitMinimum() {
  const item = minimumIngredient.value
  if (!item || minimumSaving.value) return
  minimumError.value = ''
  if (!validDatabaseQuantity(minimumAmount.value, true)) {
    minimumError.value = 'Ingresa un mínimo igual o mayor que cero, con hasta tres decimales.'
    return
  }
  if (!window.confirm(`¿Guardar ${minimumAmount.value} ${item.unidad_medida} como mínimo para ${item.nombre_ingrediente}? Esto no modifica las existencias.`)) return

  minimumSaving.value = true
  try {
    await updateIngredientMinimum(item.id_ingrediente, minimumAmount.value.trim())
    minimumDialogOpen.value = false
    notify('Mínimo de inventario actualizado correctamente.')
    await loadInventory()
  } catch (cause) {
    minimumError.value = cause instanceof Error ? cause.message : 'No se pudo actualizar el mínimo.'
  } finally {
    minimumSaving.value = false
  }
}

function changePage(nextPage: number) {
  if (nextPage < 1 || nextPage > pages.value || nextPage === page.value) return
  page.value = nextPage
  void loadInventory()
}

function showLowStock() {
  query.value = ''
  adminFilter.value = 'activos'
  recipeFilter.value = 'todos'
  stockFilter.value = 'stock_bajo'
  page.value = 1
}

onMounted(() => void loadInventory())
onUnmounted(() => {
  window.clearTimeout(searchTimer)
  window.clearTimeout(toastTimer)
})
</script>

<template>
  <div class="admin-dashboard admin-inventory-page">
    <aside class="admin-sidebar">
      <a class="admin-brand" href="/admin" @click.prevent="navigate('/admin')"><MordiskoLogo /></a>
      <div class="admin-sidebar-label">ADMINISTRACIÓN</div>
      <nav aria-label="Navegación administrativa">
        <a class="admin-nav-item" href="/admin" @click.prevent="navigate('/admin')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3zM13 3h8v5h-8zM13 10h8v11h-8zM3 13h8v8H3z" /></svg><span>Panel principal</span></a>
        <a class="admin-nav-item" href="/admin/productos" @click.prevent="navigate('/admin/productos')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16M2 7h.01M2 12h.01M2 17h.01" /></svg><span>Productos</span></a>
        <a class="admin-nav-item active" href="/admin/inventario" aria-current="page" @click.prevent="navigate('/admin/inventario')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v15H4zM8 5V3m8 2V3M8 10h8m-8 4h5" /></svg><span>Inventario</span></a>
      </nav>
      <div class="admin-sidebar-foot">
        <div class="admin-sidebar-user"><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span><span><b>{{ user?.nombre_usuario || 'Administrador' }}</b><small>Administrador</small></span></div>
        <button class="admin-logout" @click="signOut"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 17l5-5-5-5M15 12H3m9-8h7a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-7" /></svg>Cerrar sesión</button>
      </div>
    </aside>

    <main class="admin-main">
      <header class="admin-topbar">
        <button class="admin-back" aria-label="Regresar" title="Regresar" @click="goBack"><span aria-hidden="true">&lt;</span></button>
        <div class="admin-topbar-user"><span>{{ user?.nombre_usuario || 'Administrador' }}</span><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span></div>
      </header>

      <div class="admin-content">
        <section class="admin-heading inventory-heading">
          <div><p class="admin-eyebrow">EXISTENCIAS · ADMINISTRACIÓN</p><h1>Gestionar inventario</h1><p>Controla las existencias y reservas de tus ingredientes.</p></div>
          <div class="inventory-heading-actions"><button class="admin-refresh" :disabled="loading" @click="loadInventory"><span :class="{ spinning: loading }">↻</span> Actualizar</button><button class="admin-primary-button" @click="openCreateIngredient"><span aria-hidden="true">＋</span> Registrar ingrediente</button></div>
        </section>

        <div v-if="toast" class="admin-toast" :class="{ error: toastError }" role="status">{{ toast }}</div>

        <section class="inventory-kpis" aria-label="Resumen del inventario" aria-live="polite">
          <article><span class="inventory-kpi-icon">∷</span><div><small>Ingredientes registrados</small><strong v-if="summaryValues">{{ summaryValues.total }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong></div></article>
          <article><span class="inventory-kpi-icon">✓</span><div><small>Activos</small><strong v-if="summaryValues">{{ summaryValues.active }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong></div></article>
          <article class="inventory-kpi-warning"><span class="inventory-kpi-icon">!</span><div><small>Stock bajo · activos</small><strong v-if="summaryValues">{{ summaryValues.low }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong></div></article>
          <article class="inventory-kpi-empty"><span class="inventory-kpi-icon">−</span><div><small>Agotados · activos</small><strong v-if="summaryValues">{{ summaryValues.empty }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong></div></article>
        </section>

        <section v-if="summaryValues" class="inventory-alert-strip" :class="{ clear: summaryValues.low === 0 }">
          <span class="inventory-alert-symbol" aria-hidden="true">{{ summaryValues.low ? '!' : '✓' }}</span>
          <div><strong>{{ summaryValues.low ? `${summaryValues.low} ingrediente${summaryValues.low === 1 ? '' : 's'} requiere${summaryValues.low === 1 ? '' : 'n'} atención` : 'Sin alertas de stock bajo' }}</strong><p>La alerta usa las existencias disponibles (actuales menos reservadas) comparadas con el mínimo registrado.</p></div>
          <button v-if="summaryValues.low" @click="showLowStock">Ver stock bajo</button>
        </section>

        <div v-if="error" class="admin-alert" role="alert"><div><strong>No se pudo cargar el inventario</strong><p>{{ error }}</p></div><button @click="loadInventory">Reintentar</button></div>

        <section class="inventory-toolbar" aria-label="Buscar y filtrar ingredientes">
          <label class="inventory-search"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.5"/><path d="m16 16 5 5"/></svg><input v-model="query" type="search" placeholder="Buscar ingrediente…" aria-label="Buscar ingrediente por nombre"></label>
          <label>Existencias<select v-model="stockFilter"><option value="todos">Todos los estados</option><option value="disponibles">Disponibles</option><option value="stock_bajo">Stock bajo</option><option value="agotados">Agotados</option></select></label>
          <label>Estado administrativo<select v-model="adminFilter"><option value="todos">Todos</option><option value="activos">Activos</option><option value="inactivos">Inactivos</option></select></label>
          <label>Uso en recetas<select v-model="recipeFilter"><option value="todos">Todos</option><option value="habilitados">Habilitado</option><option value="no_disponibles">No disponible</option></select></label>
        </section>

        

        <section v-if="loading" class="inventory-loading" aria-label="Cargando inventario"><div v-for="item in 5" :key="item" class="inventory-loading-row"><i class="admin-skeleton"></i><i class="admin-skeleton"></i><i class="admin-skeleton"></i></div></section>
        <section v-else-if="error" class="inventory-error-placeholder" aria-hidden="true"></section>
        <section v-else-if="!ingredients.length" class="inventory-empty">
          <span aria-hidden="true">M</span><h2>{{ query || stockFilter !== 'todos' || adminFilter !== 'todos' || recipeFilter !== 'todos' ? 'No encontramos ingredientes' : 'Aún no hay ingredientes registrados' }}</h2><p>{{ query || stockFilter !== 'todos' || adminFilter !== 'todos' || recipeFilter !== 'todos' ? 'Prueba con otra búsqueda o cambia los filtros.' : 'Registra un ingrediente para comenzar a organizar las existencias.' }}</p>
          <button v-if="!Number(summary?.total || 0)" class="admin-primary-button" @click="openCreateIngredient">＋ Registrar ingrediente</button>
        </section>
        <section v-else class="inventory-list" aria-label="Ingredientes y existencias">
          <div class="inventory-list-head"><span>Ingrediente</span><span>Actual</span><span>Reservada</span><span>Disponible</span><span>Mínimo</span><span>Estado</span><span>Acciones</span></div>
          <article v-for="item in ingredients" :key="item.id_ingrediente" class="inventory-row">
            <div class="inventory-name"><strong>{{ item.nombre_ingrediente }}</strong><small>{{ item.unidad_medida }} <i :class="item.activo ? 'enabled' : 'disabled'">{{ item.activo ? 'Activo' : 'Inactivo' }}</i></small><small><i :class="item.disponible ? 'enabled' : 'disabled'">{{ item.disponible ? 'Habilitado para recetas' : 'No disponible para recetas' }}</i></small><small v-if="item.productos_que_usan" class="inventory-used-in">Usado en: {{ item.productos_que_usan }}</small><small v-else class="inventory-used-in">Sin productos activos disponibles que usen este ingrediente</small></div>
            <div class="inventory-quantity" data-label="Actual"><strong>{{ formatQuantity(item.cantidad_actual) }}</strong><small v-if="!item.id_inventario">Sin ficha de inventario</small></div>
            <div class="inventory-quantity" data-label="Reservada"><strong>{{ formatQuantity(item.cantidad_reservada) }}</strong></div>
            <div class="inventory-quantity" data-label="Disponible"><strong :class="{ 'inventory-negative': (amount(item.cantidad_disponible) ?? 0) < 0 }">{{ formatQuantity(item.cantidad_disponible) }}</strong></div>
            <div class="inventory-quantity" data-label="Mínimo"><strong>{{ formatQuantity(item.cantidad_minima) }}</strong></div>
            <div class="inventory-state"><span :class="`state-${statusClass(item)}`">{{ statusLabel(item) }}</span><small v-if="item.fecha_actualizacion">{{ new Date(item.fecha_actualizacion).toLocaleString('es-PA', { dateStyle: 'short', timeStyle: 'short' }) }}</small></div>
            <div class="inventory-actions">
              <button :disabled="ingredientLoading" @click="openEditIngredient(item)">Editar</button>
              <button :disabled="!item.activo" title="El procedimiento solo permite agregar existencias" @click="openStockDialog(item)">Agregar</button>
              <button :disabled="!item.id_inventario" :title="item.id_inventario ? 'Modificar mínimo' : 'Agrega existencias para crear la ficha de inventario'" @click="openMinimumDialog(item)">Mínimo</button>
            </div>
          </article>
          <footer v-if="pages > 1" class="inventory-pagination"><span>{{ totalFiltered }} ingrediente{{ totalFiltered === 1 ? '' : 's' }} · página {{ page }} de {{ pages }}</span><div><button :disabled="page <= 1 || loading" @click="changePage(page - 1)">Anterior</button><button :disabled="page >= pages || loading" @click="changePage(page + 1)">Siguiente</button></div></footer>
          <footer v-else class="inventory-results-count">{{ totalFiltered }} ingrediente{{ totalFiltered === 1 ? '' : 's' }} en esta consulta</footer>
        </section>

      </div>
    </main>

    <div v-if="ingredientFormOpen" class="inventory-modal-backdrop" @click.self="closeIngredientForm">
      <section class="inventory-modal" role="dialog" aria-modal="true" :aria-labelledby="editingIngredient ? 'edit-ingredient-title' : 'create-ingredient-title'">
        <button class="inventory-modal-close" aria-label="Cerrar formulario" @click="closeIngredientForm">×</button>
        <p class="admin-eyebrow">INGREDIENTES · ADMINISTRACIÓN</p><h2 :id="editingIngredient ? 'edit-ingredient-title' : 'create-ingredient-title'">{{ editingIngredient ? 'Editar ingrediente' : 'Registrar ingrediente' }}</h2>
        <form @submit.prevent="saveIngredient">
          <label>Nombre<input v-model="ingredientForm.nombre_ingrediente" maxlength="100" required autocomplete="off"></label>
          <label>Unidad de medida<input v-model="ingredientForm.unidad_medida" maxlength="20" required placeholder="Ej. g, ml, unidad"></label>
          <div class="inventory-toggle-fields"><label><input v-model="ingredientForm.activo" type="checkbox"> Activo</label><label><input v-model="ingredientForm.disponible" type="checkbox"> Disponible para recetas</label></div>
          <p class="inventory-modal-hint">La cantidad inicial y el mínimo no forman parte del registro del ingrediente. Usa «Agregar» para registrar una entrada de existencias.</p>
          <p v-if="ingredientError" class="inventory-form-error" role="alert">{{ ingredientError }}</p>
          <div class="inventory-modal-actions"><button type="button" class="inventory-secondary-button" @click="closeIngredientForm">Cancelar</button><button type="submit" class="admin-primary-button" :disabled="ingredientSaving">{{ ingredientSaving ? 'Guardando…' : editingIngredient ? 'Guardar cambios' : 'Registrar ingrediente' }}</button></div>
        </form>
      </section>
    </div>

    <div v-if="stockDialogOpen && stockIngredient" class="inventory-modal-backdrop" @click.self="stockDialogOpen = false">
      <section class="inventory-modal" role="dialog" aria-modal="true" aria-labelledby="stock-dialog-title">
        <button class="inventory-modal-close" aria-label="Cerrar formulario" @click="stockDialogOpen = false">×</button>
        <p class="admin-eyebrow">MOVIMIENTO PERMITIDO · ENTRADA</p><h2 id="stock-dialog-title">Agregar existencias</h2>
        <div class="inventory-dialog-summary"><strong>{{ stockIngredient.nombre_ingrediente }}</strong><span>Actual: {{ formatQuantity(stockIngredient.cantidad_actual) }} {{ stockIngredient.unidad_medida }}</span><span>Reservada: {{ formatQuantity(stockIngredient.cantidad_reservada) }} {{ stockIngredient.unidad_medida }}</span><span>Disponible: {{ formatQuantity(stockIngredient.cantidad_disponible) }} {{ stockIngredient.unidad_medida }}</span></div>
        <form @submit.prevent="submitStockAdjustment"><label>Cantidad de entrada ({{ stockIngredient.unidad_medida }})<input v-model="stockAmount" type="number" min="0.001" max="999999999.999" step="0.001" inputmode="decimal" required></label><p class="inventory-modal-hint">Al confirmar, el backend ejecutará el procedimiento almacenado. La cantidad reservada no cambiará.</p><p v-if="stockError" class="inventory-form-error" role="alert">{{ stockError }}</p><div class="inventory-modal-actions"><button type="button" class="inventory-secondary-button" @click="stockDialogOpen = false">Cancelar</button><button class="admin-primary-button" :disabled="stockSaving">{{ stockSaving ? 'Registrando…' : 'Revisar y confirmar entrada' }}</button></div></form>
      </section>
    </div>

    <div v-if="minimumDialogOpen && minimumIngredient" class="inventory-modal-backdrop" @click.self="minimumDialogOpen = false">
      <section class="inventory-modal" role="dialog" aria-modal="true" aria-labelledby="minimum-dialog-title">
        <button class="inventory-modal-close" aria-label="Cerrar formulario" @click="minimumDialogOpen = false">×</button>
        <p class="admin-eyebrow">REPOSICIÓN · UMBRAL</p><h2 id="minimum-dialog-title">Modificar mínimo</h2><p class="inventory-modal-description">{{ minimumIngredient.nombre_ingrediente }} · Disponible: {{ formatQuantity(minimumIngredient.cantidad_disponible) }} {{ minimumIngredient.unidad_medida }}</p>
        <form @submit.prevent="submitMinimum"><label>Nuevo mínimo ({{ minimumIngredient.unidad_medida }})<input v-model="minimumAmount" type="number" min="0" max="999999999.999" step="0.001" inputmode="decimal" required></label><p class="inventory-modal-hint">Cambiar este umbral no modifica las existencias físicas ni las reservas.</p><p v-if="minimumError" class="inventory-form-error" role="alert">{{ minimumError }}</p><div class="inventory-modal-actions"><button type="button" class="inventory-secondary-button" @click="minimumDialogOpen = false">Cancelar</button><button class="admin-primary-button" :disabled="minimumSaving">{{ minimumSaving ? 'Guardando…' : 'Guardar mínimo' }}</button></div></form>
      </section>
    </div>
  </div>
</template>

<style scoped>
.inventory-heading { align-items: center; }
.inventory-heading-actions { display: flex; align-items: center; gap: 9px; flex: 0 0 auto; }
.inventory-heading-actions .admin-primary-button, .inventory-modal-actions .admin-primary-button, .inventory-empty .admin-primary-button { display: inline-flex; align-items: center; justify-content: center; gap: 7px; min-height: 37px; padding: 0 14px; border: 1px solid #ffd22e; border-radius: 8px; color: #171713; background: linear-gradient(#ffd125,#f6ba00); font-size: 10px; font-weight: 800; cursor: pointer; }
.inventory-heading-actions .admin-primary-button:disabled, .inventory-modal-actions .admin-primary-button:disabled { opacity: .6; cursor: wait; }
.inventory-kpis { display: grid; grid-template-columns: repeat(4,minmax(0,1fr)); gap: 12px; margin-bottom: 15px; }
.inventory-kpis article { display: flex; align-items: center; gap: 12px; min-width: 0; min-height: 83px; padding: 13px 15px; border: 1px solid var(--admin-line); border-radius: 11px; background: linear-gradient(145deg,#1b1c1a,#171816); }
.inventory-kpi-icon { display: grid; flex: 0 0 auto; place-items: center; width: 34px; height: 34px; border: 1px solid rgba(255,196,0,.16); border-radius: 9px; color: var(--admin-yellow); background: #25251f; font-size: 17px; font-weight: 800; }
.inventory-kpis small { display: block; color: #aaa99f; font-size: 9px; }
.inventory-kpis strong { display: block; margin-top: 5px; color: #f5f4ed; font: 800 20px/1 'Arial Black',Arial,sans-serif; }
.inventory-kpi-warning .inventory-kpi-icon { color: #ffca68; }
.inventory-kpi-empty .inventory-kpi-icon { color: #e3a19a; }
.inventory-alert-strip { display: flex; align-items: center; gap: 12px; margin: 0 0 17px; padding: 12px 14px; border: 1px solid rgba(255,196,0,.2); border-radius: 10px; background: rgba(255,196,0,.045); }
.inventory-alert-strip.clear { border-color: rgba(255,255,255,.08); background: #171816; }
.inventory-alert-symbol { display: grid; flex: 0 0 auto; place-items: center; width: 28px; height: 28px; border-radius: 8px; color: #191812; background: var(--admin-yellow); font-weight: 900; }
.inventory-alert-strip.clear .inventory-alert-symbol { color: #b9d88a; background: rgba(148,183,103,.12); }
.inventory-alert-strip div { min-width: 0; flex: 1; }
.inventory-alert-strip strong { font-size: 10px; }
.inventory-alert-strip p { margin: 4px 0 0; color: #99988f; font-size: 9px; line-height: 1.4; }
.inventory-alert-strip button { min-height: 31px; padding: 0 11px; border: 1px solid rgba(255,196,0,.3); border-radius: 7px; color: var(--admin-yellow); background: #201f19; font-size: 9px; font-weight: 700; cursor: pointer; }
.inventory-toolbar { display: grid; grid-template-columns: minmax(200px,1fr) repeat(3,minmax(145px,.45fr)); gap: 10px; margin-bottom: 11px; }
.inventory-toolbar label { display: grid; gap: 6px; color: #8f8e86; font-size: 9px; }
.inventory-toolbar select, .inventory-search input { width: 100%; min-width: 0; height: 36px; padding: 0 10px; border: 1px solid var(--admin-line); border-radius: 8px; outline: none; color: #e9e8e0; background: #1a1b19; font-size: 10px; }
.inventory-toolbar select:focus, .inventory-search:focus-within { border-color: rgba(255,196,0,.48); }
.inventory-search { position: relative; display: flex !important; align-items: end; }
.inventory-search svg { position: absolute; z-index: 1; left: 11px; bottom: 9px; width: 16px; height: 16px; fill: none; stroke: #8d8c83; stroke-width: 1.8; stroke-linecap: round; }
.inventory-search input { padding-left: 35px; }
.inventory-explainer { display: flex; justify-content: space-between; gap: 12px; margin: 0 0 11px; color: #929188; font-size: 9px; line-height: 1.5; }
.inventory-explainer strong { color: #d1cba9; font-weight: 700; }
.inventory-list { overflow: hidden; border: 1px solid var(--admin-line); border-radius: 12px; background: #191a18; }
.inventory-list-head, .inventory-row { display: grid; grid-template-columns: minmax(170px,1.55fr) repeat(4,minmax(68px,.64fr)) minmax(92px,.82fr) minmax(180px,1.45fr); align-items: center; gap: 10px; }
.inventory-list-head { min-height: 39px; padding: 0 15px; border-bottom: 1px solid var(--admin-line); color: #828178; background: #171816; font-size: 8px; font-weight: 800; text-transform: uppercase; letter-spacing: .55px; }
.inventory-row { min-height: 83px; padding: 11px 15px; border-bottom: 1px solid rgba(255,255,255,.055); }
.inventory-row:last-of-type { border-bottom: 0; }
.inventory-name { min-width: 0; }
.inventory-name > strong { display: block; overflow-wrap: anywhere; color: #f1efe7; font-size: 10px; }
.inventory-name small { display: block; margin-top: 5px; color: #89887f; font-size: 8px; }
.inventory-name small i { margin-left: 5px; font-style: normal; }
.inventory-name small i.enabled { color: #b9d88a; }
.inventory-name small i.disabled { color: #d09a91; }
.inventory-name .inventory-used-in { max-width: 250px; overflow: hidden; color: #77776f; text-overflow: ellipsis; white-space: nowrap; }
.inventory-quantity strong { color: #e5e3da; font-size: 10px; font-variant-numeric: tabular-nums; }
.inventory-quantity small { display: block; margin-top: 4px; color: #77776f; font-size: 7px; }
.inventory-quantity .inventory-negative { color: #f18d82; }
.inventory-state > span { display: inline-flex; align-items: center; min-height: 22px; padding: 0 7px; border: 1px solid rgba(148,183,103,.22); border-radius: 999px; color: #b9d88a; background: rgba(148,183,103,.07); font-size: 8px; white-space: nowrap; }
.inventory-state .state-warning { border-color: rgba(255,196,0,.22); color: #ffd064; background: rgba(255,196,0,.06); }
.inventory-state .state-danger { border-color: rgba(225,120,105,.24); color: #e6a198; background: rgba(225,120,105,.07); }
.inventory-state small { display: block; margin-top: 5px; color: #77776f; font-size: 7px; }
.inventory-actions { display: flex; flex-wrap: wrap; gap: 5px; }
.inventory-actions button, .inventory-pagination button { min-height: 27px; padding: 0 8px; border: 1px solid var(--admin-line); border-radius: 6px; color: #deddd5; background: #20211e; font-size: 8px; cursor: pointer; }
.inventory-actions button:hover:not(:disabled), .inventory-pagination button:hover:not(:disabled) { border-color: rgba(255,196,0,.38); color: var(--admin-yellow); }
.inventory-actions button:disabled, .inventory-pagination button:disabled { opacity: .38; cursor: not-allowed; }
.inventory-pagination, .inventory-results-count { display: flex; align-items: center; justify-content: space-between; gap: 10px; min-height: 43px; padding: 7px 14px; border-top: 1px solid var(--admin-line); color: #88877f; font-size: 8px; }
.inventory-pagination > div { display: flex; align-items: center; gap: 7px; }
.inventory-results-count { justify-content: flex-start; }
.inventory-procedure-note { margin: 10px 0 0; color: #77776f; font-size: 8px; line-height: 1.55; }
.inventory-procedure-note code { color: #d7bd62; }
.inventory-loading { display: grid; gap: 8px; }
.inventory-loading-row { display: grid; grid-template-columns: repeat(3,1fr); gap: 12px; align-items: center; min-height: 60px; padding: 12px; border: 1px solid var(--admin-line); border-radius: 9px; background: #191a18; }
.inventory-loading-row .admin-skeleton { width: 75%; height: 14px; margin: 0; }
.inventory-error-placeholder { display: none; }
.inventory-empty { display: grid; justify-items: center; gap: 8px; padding: 45px 18px; border: 1px dashed rgba(255,255,255,.13); border-radius: 12px; text-align: center; background: #171816; }
.inventory-empty > span { display: grid; place-items: center; width: 43px; height: 43px; border: 1px solid rgba(255,196,0,.28); border-radius: 12px; color: var(--admin-yellow); font: 900 18px 'Arial Black',Arial,sans-serif; }
.inventory-empty h2 { margin: 5px 0 0; font: 800 15px 'Arial Black',Arial,sans-serif; }
.inventory-empty p { max-width: 390px; margin: 0 0 7px; color: #96958c; font-size: 10px; line-height: 1.5; }
.inventory-modal-backdrop { position: fixed; z-index: 20; inset: 0; display: grid; place-items: center; overflow-y: auto; padding: 20px; background: rgba(0,0,0,.74); backdrop-filter: blur(4px); }
.inventory-modal { position: relative; width: min(460px,100%); max-height: min(92vh,760px); overflow-y: auto; padding: 25px; border: 1px solid rgba(255,255,255,.12); border-radius: 14px; color: #f2f0e8; background: #191a18; box-shadow: 0 24px 70px rgba(0,0,0,.5); }
.inventory-modal-close { position: absolute; top: 13px; right: 14px; width: 31px; height: 31px; border: 1px solid var(--admin-line); border-radius: 8px; color: #d7d5cd; background: #222320; font-size: 20px; cursor: pointer; }
.inventory-modal h2 { margin: 0 30px 19px 0; font: 900 21px/1.15 'Arial Black',Arial,sans-serif; }
.inventory-modal form { display: grid; gap: 13px; }
.inventory-modal form > label { display: grid; gap: 6px; color: #c1c0b7; font-size: 9px; }
.inventory-modal form > label input { width: 100%; min-height: 39px; padding: 0 11px; border: 1px solid var(--admin-line); border-radius: 8px; outline: none; color: #f2f0e8; background: #121311; font-size: 11px; }
.inventory-modal form > label input:focus { border-color: rgba(255,196,0,.5); }
.inventory-toggle-fields { display: flex; flex-wrap: wrap; gap: 14px; }
.inventory-toggle-fields label { display: flex; align-items: center; gap: 7px; color: #b4b3aa; font-size: 9px; }
.inventory-toggle-fields input { accent-color: var(--admin-yellow); }
.inventory-modal-hint, .inventory-modal-description { margin: 0; color: #929188; font-size: 9px; line-height: 1.55; }
.inventory-dialog-summary { display: grid; gap: 7px; margin-bottom: 16px; padding: 12px; border: 1px solid var(--admin-line); border-radius: 9px; background: #141512; }
.inventory-dialog-summary strong { margin-bottom: 3px; color: var(--admin-yellow); font-size: 11px; }
.inventory-dialog-summary span { color: #b8b7ae; font-size: 9px; }
.inventory-form-error { margin: 0; color: #f0978c; font-size: 9px; line-height: 1.45; }
.inventory-modal-actions { display: flex; justify-content: flex-end; flex-wrap: wrap; gap: 8px; margin-top: 5px; }
.inventory-secondary-button { min-height: 37px; padding: 0 13px; border: 1px solid var(--admin-line); border-radius: 8px; color: #deddd5; background: #222320; font-size: 9px; cursor: pointer; }

@media (max-width: 1050px) {
  .inventory-kpis { grid-template-columns: repeat(2,minmax(0,1fr)); }
  .inventory-toolbar { grid-template-columns: minmax(180px,1fr) repeat(2,minmax(135px,.7fr)); }
  .inventory-list-head, .inventory-row { grid-template-columns: minmax(140px,1.25fr) repeat(4,minmax(56px,.58fr)) minmax(82px,.72fr) minmax(145px,1.3fr); gap: 7px; padding-left: 10px; padding-right: 10px; }
  .inventory-actions { gap: 4px; }
  .inventory-actions button { padding: 0 6px; }
}
@media (max-width: 760px) {
  .inventory-heading { align-items: flex-start; }
  .inventory-heading-actions { flex-direction: column-reverse; align-items: stretch; }
  .inventory-heading-actions > button { white-space: nowrap; }
  .inventory-toolbar { grid-template-columns: 1fr 1fr; }
  .inventory-search { grid-column: 1 / -1; }
  .inventory-explainer { display: grid; gap: 3px; }
  .inventory-list { overflow: visible; border: 0; background: transparent; }
  .inventory-list-head { display: none; }
  .inventory-row { grid-template-columns: repeat(2,minmax(0,1fr)); gap: 10px 14px; margin-bottom: 9px; padding: 13px; border: 1px solid var(--admin-line); border-radius: 11px; background: #191a18; }
  .inventory-name { grid-column: 1 / -1; padding-bottom: 9px; border-bottom: 1px solid rgba(255,255,255,.06); }
  .inventory-name > strong { font-size: 12px; }
  .inventory-name .inventory-used-in { max-width: none; white-space: normal; }
  .inventory-quantity::before { display: block; margin-bottom: 4px; color: #85847c; content: attr(data-label); font-size: 8px; }
  .inventory-quantity strong { font-size: 10px; }
  .inventory-state { grid-column: 1 / -1; }
  .inventory-actions { grid-column: 1 / -1; padding-top: 8px; border-top: 1px solid rgba(255,255,255,.06); }
  .inventory-actions button { flex: 1; min-height: 34px; font-size: 9px; }
  .inventory-results-count, .inventory-pagination { border: 1px solid var(--admin-line); border-radius: 9px; background: #191a18; }
}
@media (max-width: 480px) {
  .inventory-heading { display: grid; }
  .inventory-heading-actions { width: 100%; flex-direction: row; }
  .inventory-heading-actions > button { flex: 1; min-width: 0; padding: 0 8px; font-size: 9px; }
  .inventory-kpis { gap: 7px; }
  .inventory-kpis article { min-height: 72px; gap: 8px; padding: 9px; }
  .inventory-kpi-icon { width: 28px; height: 28px; }
  .inventory-kpis small { font-size: 8px; }
  .inventory-kpis strong { font-size: 16px; }
  .inventory-alert-strip { align-items: flex-start; flex-wrap: wrap; }
  .inventory-alert-strip div { min-width: calc(100% - 45px); }
  .inventory-alert-strip button { margin-left: 40px; }
  .inventory-toolbar { grid-template-columns: 1fr; }
  .inventory-search { grid-column: auto; }
  .inventory-pagination { align-items: flex-start; flex-direction: column; }
  .inventory-pagination > div { width: 100%; }
  .inventory-pagination button { flex: 1; min-height: 32px; }
  .inventory-modal { padding: 22px 17px; }
}
</style>
