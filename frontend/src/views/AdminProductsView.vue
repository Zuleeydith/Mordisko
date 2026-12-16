<script setup lang="ts">
import { computed, onMounted, onUnmounted, reactive, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { AuthError, getStoredUser, logout } from '../services/auth'
import {
  createAdminProduct,
  getAdminProducts,
  getProductRecipe,
  saveProductRecipe,
  setAdminProductActive,
  updateAdminProduct,
  type AdminProduct,
  type ProductFormData,
  type ProductListFilters,
  type RecipeIngredient,
} from '../services/admin-products'

const user = getStoredUser()
const products = ref<AdminProduct[]>([])
const summary = ref({ total: 0, activos: 0, inactivos: 0, visiblesEnMenu: 0 })
const query = ref('')
const statusFilter = ref<ProductListFilters['estado']>('todos')
const availabilityFilter = ref<ProductListFilters['disponibilidad']>('todas')
const sort = ref<ProductListFilters['orden']>('nombre')
const page = ref(1)
const pages = ref(1)
const totalFiltered = ref(0)
const loading = ref(true)
const listError = ref('')
const failedImages = ref(new Set<number>())
const toast = ref('')
const toastError = ref(false)

const productFormOpen = ref(false)
const editingProduct = ref<AdminProduct | null>(null)
const savingProduct = ref(false)
const productError = ref('')
const form = reactive<ProductFormData>({ nombre_producto: '', descripcion: '', precio: '', activo: true, disponible: true, imagen: null })
const imagePreview = ref('')
let formSnapshot = ''

const recipeProduct = ref<AdminProduct | null>(null)
const recipeIngredients = ref<RecipeIngredient[]>([])
const ingredientOptions = ref<RecipeIngredient[]>([])
const recipeLoading = ref(false)
const recipeReady = ref(false)
const recipeSaving = ref(false)
const recipeError = ref('')
const recipeSuccess = ref('')
const selectedIngredientId = ref('')
const selectedIngredientAmount = ref('')
const recipeSnapshot = ref('')
let searchTimer = 0

const formDirty = computed(() => formSnapshot !== JSON.stringify({
  nombre_producto: form.nombre_producto,
  descripcion: form.descripcion,
  precio: form.precio,
  activo: form.activo,
  disponible: form.disponible,
  image: form.imagen?.name ?? null,
}))
const recipeDirty = computed(() => recipeSnapshot.value !== JSON.stringify(recipeIngredients.value.map(item => ({
  id_ingrediente: item.id_ingrediente,
  cantidad: String(item.cantidad),
}))))
const availableIngredientChoices = computed(() => ingredientOptions.value.filter(item => item.activo && item.disponible && !recipeIngredients.value.some(recipe => recipe.id_ingrediente === item.id_ingrediente)))

function navigate(path: string) {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

function goBack() {
  const referrer = document.referrer
  if (window.history.length > 1 && referrer && new URL(referrer).origin === window.location.origin) {
    window.history.back()
    return
  }
  navigate('/admin')
}

async function loadProducts() {
  loading.value = true
  listError.value = ''
  try {
    const filters: ProductListFilters = {
      q: query.value.trim(), estado: statusFilter.value,
      disponibilidad: availabilityFilter.value, orden: sort.value, page: page.value,
    }
    const result = await getAdminProducts(filters)
    products.value = result.items
    pages.value = result.pages
    page.value = result.page
    totalFiltered.value = result.totalFiltered
    summary.value = result.summary
    failedImages.value = new Set()
  } catch (cause) {
    listError.value = cause instanceof Error ? cause.message : 'No se pudo cargar el catálogo.'
    products.value = []
  } finally {
    loading.value = false
  }
}

watch([query, statusFilter, availabilityFilter, sort], () => {
  page.value = 1
  window.clearTimeout(searchTimer)
  searchTimer = window.setTimeout(() => void loadProducts(), 250)
})

function notify(message: string, isError = false) {
  toast.value = message
  toastError.value = isError
  window.setTimeout(() => { toast.value = '' }, 3500)
}

function showProductImage(product: AdminProduct) {
  return Boolean(product.imagen && !failedImages.value.has(product.id_producto))
}

function failProductImage(product: AdminProduct) {
  failedImages.value = new Set(failedImages.value).add(product.id_producto)
}

function setFormSnapshot() {
  formSnapshot = JSON.stringify({
    nombre_producto: form.nombre_producto,
    descripcion: form.descripcion,
    precio: form.precio,
    activo: form.activo,
    disponible: form.disponible,
    image: form.imagen?.name ?? null,
  })
}

function clearPreview() {
  if (imagePreview.value.startsWith('blob:')) URL.revokeObjectURL(imagePreview.value)
  imagePreview.value = ''
}

function openCreateForm() {
  editingProduct.value = null
  Object.assign(form, { nombre_producto: '', descripcion: '', precio: '', activo: true, disponible: true, imagen: null })
  clearPreview()
  productError.value = ''
  setFormSnapshot()
  productFormOpen.value = true
}

function openEditForm(product: AdminProduct) {
  editingProduct.value = product
  Object.assign(form, {
    nombre_producto: product.nombre_producto,
    descripcion: product.descripcion ?? '',
    precio: String(product.precio),
    activo: product.activo,
    disponible: product.disponible,
    imagen: null,
  })
  clearPreview()
  imagePreview.value = product.imagen ?? ''
  productError.value = ''
  setFormSnapshot()
  productFormOpen.value = true
}

function closeProductForm() {
  if (formDirty.value && !window.confirm('Hay cambios sin guardar. ¿Deseas cerrar el formulario y descartarlos?')) return
  productFormOpen.value = false
  editingProduct.value = null
  clearPreview()
}

function selectImage(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  const accepted = ['image/jpeg', 'image/png', 'image/webp']
  if (!accepted.includes(file.type)) {
    productError.value = 'Usa una imagen JPG, PNG o WEBP.'
    input.value = ''
    return
  }
  if (file.size > 5 * 1024 * 1024) {
    productError.value = 'La imagen debe pesar 5 MB o menos.'
    input.value = ''
    return
  }
  productError.value = ''
  clearPreview()
  form.imagen = file
  imagePreview.value = URL.createObjectURL(file)
}

async function submitProduct() {
  if (savingProduct.value) return
  productError.value = ''
  if (!form.nombre_producto.trim()) {
    productError.value = 'Escribe el nombre del producto.'
    return
  }
  if (form.nombre_producto.trim().length > 100) {
    productError.value = 'El nombre admite hasta 100 caracteres.'
    return
  }
  const price = Number(form.precio)
  if (!Number.isFinite(price) || price <= 0 || price > 99999999.99) {
    productError.value = 'El precio debe ser un número mayor que cero y válido para el sistema.'
    return
  }

  savingProduct.value = true
  try {
    if (editingProduct.value) {
      await updateAdminProduct(editingProduct.value.id_producto, form)
      notify('Producto actualizado correctamente.')
    } else {
      await createAdminProduct(form)
      notify('Producto registrado correctamente.')
    }
    setFormSnapshot()
    closeProductForm()
    await loadProducts()
  } catch (cause) {
    productError.value = cause instanceof Error ? cause.message : 'No se pudo guardar el producto.'
  } finally {
    savingProduct.value = false
  }
}

async function toggleActive(product: AdminProduct) {
  const next = !product.activo
  const action = next ? 'activar' : 'desactivar'
  if (!window.confirm(`¿Deseas ${action} «${product.nombre_producto}»? El registro, la receta y el historial se conservarán.`)) return
  try {
    await setAdminProductActive(product.id_producto, next)
    notify(next ? 'Producto activado.' : 'Producto desactivado.')
    await loadProducts()
  } catch (cause) {
    notify(cause instanceof Error ? cause.message : 'No se pudo cambiar el estado.', true)
  }
}

async function openRecipe(product: AdminProduct) {
  recipeProduct.value = product
  recipeLoading.value = true
  recipeReady.value = false
  recipeError.value = ''
  recipeSuccess.value = ''
  selectedIngredientId.value = ''
  try {
    const result = await getProductRecipe(product.id_producto)
    recipeIngredients.value = result.recipe.map(item => ({ ...item, cantidad: String(item.cantidad) }))
    ingredientOptions.value = result.ingredients
    snapshotRecipe()
    recipeReady.value = true
  } catch (cause) {
    recipeError.value = cause instanceof Error ? cause.message : 'No se pudo consultar la receta.'
  } finally {
    recipeLoading.value = false
  }
}

function snapshotRecipe() {
  recipeSnapshot.value = JSON.stringify(recipeIngredients.value.map(item => ({ id_ingrediente: item.id_ingrediente, cantidad: String(item.cantidad) })))
}

function retryRecipe() {
  if (recipeProduct.value) void openRecipe(recipeProduct.value)
}

function closeRecipe() {
  if (recipeDirty.value && !window.confirm('Hay cambios sin guardar en la receta. ¿Deseas descartarlos?')) return
  recipeProduct.value = null
  recipeIngredients.value = []
  ingredientOptions.value = []
}

function addRecipeIngredient() {
  const ingredient = availableIngredientChoices.value.find(item => item.id_ingrediente === Number(selectedIngredientId.value))
  const quantity = Number(selectedIngredientAmount.value)
  if (!ingredient || !Number.isFinite(quantity) || quantity <= 0 || quantity > 9999999.999) {
    recipeError.value = 'Selecciona un ingrediente disponible y una cantidad mayor que cero.'
    return
  }
  recipeError.value = ''
  recipeIngredients.value.push({ ...ingredient, cantidad: String(quantity) })
  selectedIngredientId.value = ''
  selectedIngredientAmount.value = ''
}

function removeRecipeIngredient(id: number) {
  recipeIngredients.value = recipeIngredients.value.filter(item => item.id_ingrediente !== id)
}

async function submitRecipe() {
  const invalid = recipeIngredients.value.some(item => {
    const amount = Number(item.cantidad)
    return !Number.isFinite(amount) || amount <= 0 || amount > 9999999.999 || !/^\d+(\.\d{1,3})?$/.test(String(item.cantidad))
  })
  if (invalid) {
    recipeError.value = 'Las cantidades deben ser mayores que cero y admitir hasta tres decimales.'
    return
  }
  recipeSaving.value = true
  recipeError.value = ''
  recipeSuccess.value = ''
  try {
    await saveProductRecipe(recipeProduct.value!.id_producto, recipeIngredients.value.map(item => ({
      id_ingrediente: item.id_ingrediente,
      cantidad: Number(item.cantidad),
    })))
    snapshotRecipe()
    recipeSuccess.value = 'Receta guardada. El inventario físico no fue modificado.'
  } catch (cause) {
    recipeError.value = cause instanceof Error ? cause.message : 'No se pudo guardar la receta.'
  } finally {
    recipeSaving.value = false
  }
}

async function signOut() {
  try {
    await logout()
    navigate('/')
  } catch (cause) {
    notify(cause instanceof AuthError ? cause.message : 'No se pudo cerrar la sesión.', true)
  }
}

function formatMoney(value: number | string) {
  return `B/. ${Number(value).toFixed(2)}`
}

onMounted(() => void loadProducts())
onUnmounted(() => {
  window.clearTimeout(searchTimer)
  clearPreview()
})
</script>

<template>
  <div class="admin-dashboard admin-products-page">
    <aside class="admin-sidebar">
      <a class="admin-brand" href="/admin" @click.prevent="navigate('/admin')"><MordiskoLogo /></a>
      <div class="admin-sidebar-label">ADMINISTRACIÓN</div>
      <nav aria-label="Navegación administrativa">
        <a class="admin-nav-item" href="/admin" @click.prevent="navigate('/admin')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 3h8v8H3zM13 3h8v5h-8zM13 10h8v11h-8zM3 13h8v8H3z" /></svg><span>Panel principal</span></a>
        <a class="admin-nav-item active" href="/admin/productos" aria-current="page" @click.prevent="navigate('/admin/productos')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M4 12h16M4 17h16M2 7h.01M2 12h.01M2 17h.01" /></svg><span>Productos</span></a>
        <a class="admin-nav-item" href="/admin/inventario" @click.prevent="navigate('/admin/inventario')"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v15H4zM8 5V3m8 2V3M8 10h8m-8 4h5" /></svg><span>Inventario</span></a>
      </nav>
      <div class="admin-sidebar-foot"><div class="admin-sidebar-user"><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span><span><b>{{ user?.nombre_usuario || 'Administrador' }}</b><small>Administrador</small></span></div><button class="admin-logout" @click="signOut"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M10 17l5-5-5-5M15 12H3m9-8h7a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-7" /></svg>Cerrar sesión</button></div>
    </aside>

    <main class="admin-main">
      <header class="admin-topbar"><button class="admin-back" aria-label="Regresar al panel" title="Regresar al panel" @click="goBack"><span aria-hidden="true">&lt;</span></button><div class="admin-topbar-user"><span>{{ user?.nombre_usuario || 'Administrador' }}</span><span class="admin-avatar">{{ user?.nombre_usuario?.slice(0, 1).toUpperCase() || 'A' }}</span></div></header>

      <div class="admin-content">
        <section class="admin-heading admin-products-heading"><div><p class="admin-eyebrow">CATÁLOGO · ADMINISTRACIÓN</p><h1>Gestionar productos</h1><p>Administra los productos de tu menú.</p></div><button class="admin-primary-button" @click="openCreateForm"><span aria-hidden="true">＋</span> Agregar producto</button></section>

        <div v-if="toast" class="admin-toast" :class="{ error: toastError }" role="status">{{ toast }}</div>

        <section class="product-summary-cards" aria-label="Resumen de productos">
          <article><span>Total registrados</span><strong v-if="!loading && !listError">{{ summary.total }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong></article>
          <article><span>Activos</span><strong v-if="!loading && !listError">{{ summary.activos }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Estado administrativo</small></article>
          <article><span>Inactivos</span><strong v-if="!loading && !listError">{{ summary.inactivos }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Se conservan en PostgreSQL</small></article>
          <article><span>Visibles en menú</span><strong v-if="!loading && !listError">{{ summary.visiblesEnMenu }}</strong><i v-else-if="loading" class="admin-skeleton"></i><strong v-else>—</strong><small>Activo y disponible = sí</small></article>
        </section>

        <section class="product-toolbar" aria-label="Buscar y filtrar productos">
          <label class="product-search"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.5"/><path d="m16 16 5 5"/></svg><input v-model="query" type="search" placeholder="Buscar por nombre…" aria-label="Buscar producto por nombre"></label>
          <label>Estado<select v-model="statusFilter"><option value="todos">Todos</option><option value="activos">Activos</option><option value="inactivos">Inactivos</option></select></label>
          <label>Menú<select v-model="availabilityFilter"><option value="todas">Todos</option><option value="disponibles">Disponible en menú</option><option value="no_disponibles">No disponible</option></select></label>
          <label>Ordenar<select v-model="sort"><option value="nombre">Nombre</option><option value="precio_asc">Precio menor</option><option value="precio_desc">Precio mayor</option></select></label>
        </section>

        <div v-if="listError" class="admin-alert" role="alert"><div><strong>No se pudo cargar el catálogo</strong><p>{{ listError }}</p></div><button @click="loadProducts">Reintentar</button></div>
        <div v-else-if="loading" class="product-grid" aria-label="Cargando productos"><article v-for="item in 6" :key="item" class="product-admin-card loading"><div class="admin-skeleton product-card-skeleton"></div><div class="admin-skeleton product-text-skeleton"></div><div class="admin-skeleton product-text-skeleton short"></div></article></div>
        <section v-else-if="!products.length" class="product-empty"><span class="product-empty-mark">M</span><h2>{{ query || statusFilter !== 'todos' || availabilityFilter !== 'todas' ? 'No encontramos productos' : 'Aún no hay productos' }}</h2><p>{{ query || statusFilter !== 'todos' || availabilityFilter !== 'todas' ? 'Prueba cambiando la búsqueda o los filtros.' : 'Registra el primer producto para comenzar a construir tu menú.' }}</p><button v-if="!summary.total" class="admin-primary-button" @click="openCreateForm">＋ Agregar producto</button></section>
        <section v-else class="product-grid" aria-label="Catálogo de productos">
          <article v-for="product in products" :key="product.id_producto" class="product-admin-card">
            <div class="product-admin-image">
              <img v-if="showProductImage(product)" :src="product.imagen || ''" :alt="product.nombre_producto" loading="lazy" @error="failProductImage(product)">
              <div v-else class="product-admin-fallback"><MordiskoLogo /><span>IMAGEN NO DISPONIBLE</span></div>
              <span class="product-card-status" :class="product.activo ? 'is-active' : 'is-inactive'">{{ product.activo ? 'Activo' : 'Inactivo' }}</span>
            </div>
            <div class="product-admin-copy"><div class="product-admin-title"><h2>{{ product.nombre_producto }}</h2><strong>{{ formatMoney(product.precio) }}</strong></div><p>{{ product.descripcion || 'Sin descripción registrada.' }}</p><div class="product-menu-status" :class="product.disponible ? 'menu-on' : 'menu-off'"><i></i>{{ product.disponible ? 'Disponible en menú' : 'No disponible en menú' }}</div>
              <div class="product-admin-actions"><button class="product-action-edit" @click="openEditForm(product)"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m4 16.5-.8 4.3 4.3-.8L20 7.5 16.5 4 4 16.5ZM14.8 5.7l3.5 3.5" /></svg>Editar</button><button class="product-action-recipe" @click="openRecipe(product)"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 4h14v16H5zM8 8h8M8 12h8M8 16h5" /></svg>Receta</button><button class="product-action-toggle" :class="{ destructive: product.activo }" @click="toggleActive(product)">{{ product.activo ? 'Desactivar' : 'Activar' }}</button></div>
            </div>
          </article>
        </section>

        <div v-if="!loading && !listError && pages > 1" class="product-pagination"><span>{{ totalFiltered }} resultado{{ totalFiltered === 1 ? '' : 's' }}</span><div><button :disabled="page <= 1" @click="page--; loadProducts()">Anterior</button><span>Página {{ page }} de {{ pages }}</span><button :disabled="page >= pages" @click="page++; loadProducts()">Siguiente</button></div></div>
      </div>
    </main>

    <div v-if="productFormOpen" class="product-modal-backdrop" @mousedown.self="closeProductForm()">
      <section class="product-modal" role="dialog" aria-modal="true" :aria-labelledby="'product-form-title'">
        <header><div><p class="admin-eyebrow">CATÁLOGO MORDISKO</p><h2 id="product-form-title">{{ editingProduct ? 'Editar producto' : 'Agregar producto' }}</h2></div><button class="product-modal-close" aria-label="Cerrar" @click="closeProductForm">×</button></header>
        <form @submit.prevent="submitProduct">
          <label class="product-field">Nombre del producto <b>*</b><input v-model="form.nombre_producto" maxlength="100" required placeholder="Nombre visible para el cliente"></label>
          <label class="product-field">Descripción<textarea v-model="form.descripcion" rows="3" placeholder="Descripción del producto"></textarea></label>
          <label class="product-field">Precio (B/.) <b>*</b><input v-model="form.precio" type="number" min="0.01" max="99999999.99" step="0.01" required placeholder="0.00"></label>
          <div class="product-form-toggles"><label><input v-model="form.activo" type="checkbox"><span><b>Activo</b><small>Habilitado administrativamente</small></span></label><label><input v-model="form.disponible" type="checkbox"><span><b>Disponible en menú</b><small>Se combina con activo en el catálogo público</small></span></label></div>
          <label class="product-field">Fotografía del producto <input type="file" accept="image/jpeg,image/png,image/webp" @change="selectImage"><small>JPG, PNG o WEBP · máximo 5 MB. {{ editingProduct && !form.imagen ? 'Deja el campo vacío para conservar la imagen actual.' : '' }}</small></label>
          <div v-if="imagePreview" class="product-upload-preview"><img :src="imagePreview" alt="Vista previa de la fotografía"><span>Vista previa</span></div>
          <p v-if="productError" class="product-form-error" role="alert">{{ productError }}</p>
          <footer><button type="button" class="product-secondary-button" :disabled="savingProduct" @click="closeProductForm">Cancelar</button><button type="submit" class="admin-primary-button" :disabled="savingProduct">{{ savingProduct ? 'Guardando…' : editingProduct ? 'Guardar cambios' : 'Registrar producto' }}</button></footer>
        </form>
      </section>
    </div>

    <div v-if="recipeProduct" class="product-modal-backdrop" @mousedown.self="closeRecipe()">
      <section class="product-modal recipe-modal" role="dialog" aria-modal="true" aria-labelledby="recipe-title">
        <header><div><p class="admin-eyebrow">RECETA BASE</p><h2 id="recipe-title">{{ recipeProduct.nombre_producto }}</h2><p>Ingredientes y cantidades por producto.</p></div><button class="product-modal-close" aria-label="Cerrar" @click="closeRecipe">×</button></header>
        <div v-if="recipeLoading" class="recipe-loading">Consultando ingredientes registrados…</div>
        <div v-else-if="!recipeReady" class="recipe-load-error" role="alert"><p>{{ recipeError || 'No se pudo cargar la receta.' }}</p><button class="product-secondary-button" @click="retryRecipe">Reintentar</button></div>
        <template v-else>
          <div v-if="recipeIngredients.length" class="recipe-ingredient-list"><div v-for="ingredient in recipeIngredients" :key="ingredient.id_ingrediente" class="recipe-ingredient-row"><div><strong>{{ ingredient.nombre_ingrediente }}</strong><small>{{ ingredient.unidad_medida }}<span v-if="!ingredient.activo || !ingredient.disponible" class="recipe-ingredient-warning"> · ingrediente no disponible para agregar</span></small></div><label><span>Cantidad</span><input v-model="ingredient.cantidad" type="number" min="0.001" max="9999999.999" step="0.001" :aria-label="`Cantidad de ${ingredient.nombre_ingrediente}`"></label><button aria-label="Quitar ingrediente de la receta" @click="removeRecipeIngredient(ingredient.id_ingrediente)">×</button></div></div>
          <p v-else class="recipe-no-ingredients">Esta receta no tiene ingredientes asociados.</p>
          <form class="recipe-add-form" @submit.prevent="addRecipeIngredient"><label>Agregar ingrediente<select v-model="selectedIngredientId"><option value="">Seleccionar ingrediente</option><option v-for="ingredient in availableIngredientChoices" :key="ingredient.id_ingrediente" :value="String(ingredient.id_ingrediente)">{{ ingredient.nombre_ingrediente }} · {{ ingredient.unidad_medida }}</option></select></label><label>Cantidad<input v-model="selectedIngredientAmount" type="number" min="0.001" max="9999999.999" step="0.001"></label><button type="submit" class="product-secondary-button" :disabled="!selectedIngredientId">Agregar</button></form>
          <p class="recipe-inventory-note">Editar la receta actualiza solamente <code>producto_ingrediente</code>; no suma ni descuenta existencias y no cambia personalizaciones de pedidos anteriores.</p>
          <p v-if="recipeError" class="product-form-error" role="alert">{{ recipeError }}</p><p v-if="recipeSuccess" class="product-form-success" role="status">{{ recipeSuccess }}</p>
          <footer><button class="product-secondary-button" :disabled="recipeSaving" @click="closeRecipe">Cerrar</button><button class="admin-primary-button" :disabled="recipeSaving || recipeLoading" @click="submitRecipe">{{ recipeSaving ? 'Guardando…' : 'Guardar receta' }}</button></footer>
        </template>
      </section>
    </div>
  </div>
</template>
