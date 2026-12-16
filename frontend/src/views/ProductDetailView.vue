<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { addToCart, cartItems, type CartIngredient } from '../services/cart'
import { AuthError, getStoredUser, logout } from '../services/auth'
import { getProductDetail, ProductApiError, type ProductDetail } from '../services/product'

const props = defineProps<{ productId: number }>()
const user = getStoredUser()!
const product = ref<ProductDetail | null>(null)
const loading = ref(true)
const adding = ref(false)
const errorMessage = ref('')
const unavailable = ref(false)
const ordersEnabled = ref(false)
const imageFailed = ref(false)
const cartOpen = ref(false)
const feedback = ref('')
const logoutError = ref('')
const loggingOut = ref(false)
const quantity = ref(1)
const removedIngredients = ref<number[]>([])
const addedIngredients = ref<Record<number, number>>({})

const cartCount = computed(() => cartItems.reduce((sum, item) => sum + item.cantidad, 0))
const money = (amount: number) => `$${amount.toFixed(2)}`
const basePrice = computed(() => Number(product.value?.precio || 0))
const subtotal = computed(() => basePrice.value * quantity.value)
const removalSummary = computed(() => product.value?.ingredientes_receta.filter((ingredient) => removedIngredients.value.includes(ingredient.id_ingrediente)) ?? [])
const visibleAddableIngredients = computed(() => product.value?.ingredientes_agregables ?? [])
const additionSummary = computed(() => (product.value?.ingredientes_agregables ?? [])
  .filter((ingredient) => Number(addedIngredients.value[ingredient.id_ingrediente]) > 0))
const validAdditions = computed(() => Object.entries(addedIngredients.value).every(([id, value]) => {
  const ingredient = product.value?.ingredientes_agregables.find((item) => item.id_ingrediente === Number(id))
  if (!ingredient) return false
  const amount = Number(value)
  return Number.isFinite(amount)
    && amount > 0
    && amount <= 9999999.999
    && Math.abs(amount * 1000 - Math.round(amount * 1000)) < 0.000001
}))
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())

function resetCustomization() {
  removedIngredients.value = []
  addedIngredients.value = {}
  quantity.value = 1
}

async function loadProduct() {
  loading.value = true
  errorMessage.value = ''
  unavailable.value = false
  imageFailed.value = false
  try {
    const result = await getProductDetail(props.productId)
    product.value = result.product
    ordersEnabled.value = result.ordersEnabled
    resetCustomization()
  } catch (error) {
    product.value = null
    unavailable.value = error instanceof ProductApiError && error.status === 404
    errorMessage.value = error instanceof ProductApiError
      ? error.message
      : 'Ocurrió un problema al consultar este producto.'
  } finally {
    loading.value = false
  }
}

function toggleRemoved(id: number) {
  if (removedIngredients.value.includes(id)) {
    removedIngredients.value = removedIngredients.value.filter((ingredientId) => ingredientId !== id)
    return
  }

  removedIngredients.value = [...removedIngredients.value, id]
  const nextAdditions = { ...addedIngredients.value }
  delete nextAdditions[id]
  addedIngredients.value = nextAdditions
}

function setAddition(id: number, value: string | number) {
  const parsed = Number(value)
  if (!Number.isFinite(parsed) || parsed <= 0) {
    const next = { ...addedIngredients.value }
    delete next[id]
    addedIngredients.value = next
    return
  }
  addedIngredients.value = { ...addedIngredients.value, [id]: parsed }
}

function handleAdditionInput(id: number, event: Event) {
  if (event.target instanceof HTMLInputElement) {
    setAddition(id, event.target.value)
  }
}

function buildCustomizations(): CartIngredient[] {
  const recipe = product.value?.ingredientes_receta ?? []
  const additions = product.value?.ingredientes_agregables ?? []
  return [
    ...recipe.filter((ingredient) => removedIngredients.value.includes(ingredient.id_ingrediente)).map((ingredient) => ({
      id_ingrediente: ingredient.id_ingrediente,
      nombre_ingrediente: ingredient.nombre_ingrediente,
      accion: 'QUITAR' as const,
      cantidad: Number(ingredient.cantidad),
    })),
    ...additions.filter((ingredient) => Number(addedIngredients.value[ingredient.id_ingrediente]) > 0).map((ingredient) => ({
      id_ingrediente: ingredient.id_ingrediente,
      nombre_ingrediente: ingredient.nombre_ingrediente,
      accion: 'AGREGAR' as const,
      cantidad: Number(addedIngredients.value[ingredient.id_ingrediente]),
    })),
  ]
}

async function addProduct() {
  if (!product.value || !ordersEnabled.value || adding.value || quantity.value < 1 || !validAdditions.value) return
  adding.value = true
  feedback.value = ''
  errorMessage.value = ''
  try {
    // Reconsultar el producto para evitar agregar información ya desactualizada.
    const fresh = await getProductDetail(props.productId)
    product.value = fresh.product
    ordersEnabled.value = fresh.ordersEnabled
    if (!fresh.ordersEnabled) {
      feedback.value = 'La caja está cerrada. Puedes seguir consultando el producto.'
      return
    }

    const recipeIds = new Set(fresh.product.ingredientes_receta.map((item) => item.id_ingrediente))
    const addableIds = new Set(fresh.product.ingredientes_agregables.map((item) => item.id_ingrediente))
    if (removedIngredients.value.some((id) => !recipeIds.has(id)) || Object.keys(addedIngredients.value).some((id) => !addableIds.has(Number(id)))) {
      resetCustomization()
      feedback.value = 'Las opciones de personalización cambiaron. Revisa el producto e inténtalo otra vez.'
      return
    }
    if (!validAdditions.value) {
      feedback.value = 'El inventario disponible cambió. Ajusta la cantidad adicional antes de continuar.'
      return
    }

    addToCart(fresh.product, buildCustomizations(), quantity.value)
    feedback.value = `${quantity.value} × ${fresh.product.nombre_producto} se agregó a tu selección.`
  } catch (error) {
    if (error instanceof ProductApiError && error.status === 404) {
      unavailable.value = true
      product.value = null
      errorMessage.value = 'Este producto dejó de estar disponible. Regresa al menú para ver las opciones actuales.'
    } else {
      errorMessage.value = error instanceof ProductApiError
        ? error.message
        : 'No pudimos validar el producto. Inténtalo de nuevo.'
    }
  } finally {
    adding.value = false
  }
}

async function signOut() {
  if (loggingOut.value) return
  loggingOut.value = true
  logoutError.value = ''
  try {
    await logout()
    window.location.assign('/')
  } catch (error) {
    logoutError.value = error instanceof AuthError ? error.message : 'No fue posible cerrar la sesión.'
  } finally {
    loggingOut.value = false
  }
}

onMounted(() => { void loadProduct() })
</script>

<template>
  <main class="product-detail-page">
    <header class="customer-menu-header detail-header">
      <a class="menu-brand" href="/menu" aria-label="Mordisko, regresar al menú"><MordiskoLogo /></a>
      <ClientNavigation class="customer-menu-nav" active="detail" :show-cart="false" />
      <div class="menu-header-actions">
        <div class="menu-user-chip" :title="user.nombre_usuario"><span class="menu-user-avatar">{{ initials }}</span><span class="menu-user-name">{{ user.nombre_usuario }}</span></div>
        <div class="menu-popover-anchor">
          <button class="header-icon-button cart-button" type="button" aria-label="Ver selección del carrito" :aria-expanded="cartOpen" @click="cartOpen = !cartOpen">
            <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M3 4h2l2.2 11.2a2 2 0 0 0 2 1.6h8.5a2 2 0 0 0 1.9-1.5L21 8H6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/><circle cx="10" cy="20" r="1.3" fill="currentColor"/><circle cx="18" cy="20" r="1.3" fill="currentColor"/></svg>
            <span class="header-count">{{ cartCount }}</span>
          </button>
          <section v-if="cartOpen" class="menu-popover cart-popover detail-cart-popover" aria-label="Selección guardada">
            <div class="popover-heading"><strong>Tu selección</strong><button type="button" aria-label="Cerrar selección" @click="cartOpen = false">×</button></div>
            <p v-if="!cartItems.length" class="popover-message">Todavía no agregas productos.</p>
            <ul v-else class="cart-list">
              <li v-for="line in cartItems" :key="line.line_id">
                <div><strong>{{ line.nombre_producto }}</strong><small>{{ line.cantidad }} × {{ money(line.precio) }}</small><small v-for="ingredient in line.ingredientes" :key="`${ingredient.id_ingrediente}-${ingredient.accion}`">{{ ingredient.accion === 'QUITAR' ? 'Sin' : 'Extra' }} {{ ingredient.nombre_ingrediente }} · {{ ingredient.cantidad }}</small></div>
              </li>
            </ul>
            <a class="detail-cart-menu-link" href="/carrito">Abrir mi carrito</a>
            <a class="detail-cart-menu-link" href="/menu">Seguir explorando el menú</a>
          </section>
        </div>
        <button class="logout-button" type="button" :disabled="loggingOut" @click="signOut"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M10 17l5-5-5-5m5 5H3m9-9h6a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg><span>{{ loggingOut ? 'Saliendo…' : 'Salir' }}</span></button>
      </div>
    </header>

    <p v-if="logoutError" class="menu-global-error" role="alert">{{ logoutError }}</p>

    <section class="product-detail-shell">
      <a class="detail-back-link" href="/menu"><span aria-hidden="true">&lt;</span> Volver al menú</a>

      <div v-if="loading" class="detail-loading" aria-live="polite"><span class="detail-spinner"></span><p>Consultando el producto…</p></div>

      <div v-else-if="errorMessage && !product" class="menu-state-card detail-state" role="alert">
        <span class="menu-state-mark">{{ unavailable ? '!' : 'M' }}</span>
        <h1>{{ unavailable ? 'Producto no disponible' : 'No pudimos cargar el producto' }}</h1>
        <p>{{ errorMessage }}</p>
        <button v-if="!unavailable" class="retry-menu-button" type="button" @click="loadProduct">Intentar de nuevo</button>
        <a class="detail-primary-link" href="/menu">Regresar al menú</a>
      </div>

      <template v-else-if="product">
        <div v-if="!ordersEnabled" class="orders-closed-banner detail-closed-banner" role="status">
          <span class="closed-indicator"></span><div><strong>Pedidos temporalmente cerrados</strong><p>Puedes consultar el producto. La caja debe estar abierta para agregarlo a tu selección.</p></div>
        </div>

        <div class="product-detail-layout">
          <section class="detail-product-visual" aria-label="Fotografía del producto">
            <div class="detail-image-frame">
              <img v-if="product.imagen && !imageFailed" :src="product.imagen" :alt="product.nombre_producto" @error="imageFailed = true" />
              <div v-else class="product-image-fallback detail-image-fallback" aria-label="Fotografía no disponible"><span class="fallback-spark spark-a">✳</span><MordiskoLogo /></div>
              <span class="detail-image-label"><i></i> Producto del menú</span>
            </div>
            <div class="detail-visual-caption"><span>MORDISKO · FOOD TRUCK</span><span>EL SABOR QUE ESTABAS ESPERANDO</span></div>
          </section>

          <section class="detail-product-info">
            <span class="menu-eyebrow"><i></i> PREPARADO PARA DISFRUTAR</span>
            <h1>{{ product.nombre_producto }}</h1>
            <p v-if="product.descripcion" class="detail-description">{{ product.descripcion }}</p>
            <p v-else class="detail-description detail-no-description">Este producto no tiene una descripción adicional.</p>
            <div class="detail-price-row"><strong>{{ money(basePrice) }}</strong><span><i></i> Disponible en menú</span></div>

            <section class="detail-customization-section">
              <div class="detail-section-heading"><div><span class="detail-step">01</span><h2>Ingredientes incluidos</h2></div><small>Elige cuáles quitar</small></div>
              <div v-if="product.ingredientes_receta.length" class="detail-ingredient-list">
                <label v-for="ingredient in product.ingredientes_receta" :key="ingredient.id_ingrediente" class="detail-ingredient-row" :class="{ selected: removedIngredients.includes(ingredient.id_ingrediente), disabled: !ingredient.removable }">
                  <input type="checkbox" :checked="removedIngredients.includes(ingredient.id_ingrediente)" :disabled="!ingredient.removable" @change="toggleRemoved(ingredient.id_ingrediente)" />
                  <span class="detail-checkmark" aria-hidden="true"><svg viewBox="0 0 16 16" fill="none"><path d="m3 8 3.2 3.2L13 4.8" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg></span>
                  <span class="detail-ingredient-name">{{ ingredient.nombre_ingrediente }}<small>{{ Number(ingredient.cantidad) }} {{ ingredient.unidad_medida }}</small></span>
                  <span class="detail-included-tag">{{ removedIngredients.includes(ingredient.id_ingrediente) ? 'Se quitará' : 'Incluido' }}</span>
                </label>
              </div>
              <p v-else class="detail-empty-note">La receta no tiene ingredientes relacionados en el sistema.</p>
            </section>

            <section class="detail-customization-section detail-extra-section">
              <div class="detail-section-heading"><div><span class="detail-step">02</span><h2>Agregar ingredientes</h2></div><small v-if="product.ingredientes_agregables.length">Disponibles ahora</small></div>
              <div v-if="visibleAddableIngredients.length" class="detail-extra-list">
                <label v-for="ingredient in visibleAddableIngredients" :key="ingredient.id_ingrediente" class="detail-extra-row">
                  <span><strong>{{ ingredient.nombre_ingrediente }}</strong><small>Indica cuánto extra deseas · {{ ingredient.unidad_medida }}</small></span>
                  <input :value="addedIngredients[ingredient.id_ingrediente] ?? ''" type="number" min="0.001" max="9999999.999" step="0.001" inputmode="decimal" :disabled="removedIngredients.includes(ingredient.id_ingrediente)" :aria-label="`Cantidad adicional de ${ingredient.nombre_ingrediente}`" placeholder="0" @input="handleAdditionInput(ingredient.id_ingrediente, $event)" />
                </label>
                <p class="detail-addition-note">Los extras no cambian el precio. Su disponibilidad se valida antes de preparar el pedido.</p>
              </div>
              <p v-else class="detail-empty-note">No hay extras disponibles para este producto en este momento.</p>
            </section>

            <section class="detail-summary-card" aria-label="Resumen de selección">
              <div class="detail-summary-top"><div><span class="detail-step">03</span><h2>Tu selección</h2></div><div class="detail-quantity-control" aria-label="Cantidad de productos"><button type="button" aria-label="Disminuir cantidad" :disabled="quantity <= 1" @click="quantity = Math.max(1, quantity - 1)">−</button><span>{{ quantity }}</span><button type="button" aria-label="Aumentar cantidad" :disabled="quantity >= 2147483647" @click="quantity = Math.min(2147483647, quantity + 1)">+</button></div></div>
              <div class="detail-summary-product"><strong>{{ product.nombre_producto }}</strong><span>{{ money(basePrice) }} c/u</span></div>
              <ul v-if="removalSummary.length || additionSummary.length" class="detail-summary-changes">
                <li v-for="ingredient in removalSummary" :key="`remove-${ingredient.id_ingrediente}`"><span>Sin {{ ingredient.nombre_ingrediente }}</span><small>{{ Number(ingredient.cantidad) }} {{ ingredient.unidad_medida }}</small></li>
                <li v-for="ingredient in additionSummary" :key="`add-${ingredient.id_ingrediente}`"><span>Extra {{ ingredient.nombre_ingrediente }}</span><small>{{ addedIngredients[ingredient.id_ingrediente] }} {{ ingredient.unidad_medida }}</small></li>
              </ul>
              <div class="detail-summary-total"><span>Subtotal estimado</span><strong>{{ money(subtotal) }}</strong></div>
              <p class="detail-price-note">Los ingredientes personalizados no cambian el precio del producto según la regla actual del pedido.</p>
              <p v-if="errorMessage" class="detail-inline-error" role="alert">{{ errorMessage }}</p>
              <p v-if="feedback" class="detail-inline-feedback" role="status">{{ feedback }}</p>
              <button class="detail-add-button" type="button" :disabled="!ordersEnabled || adding || !validAdditions" @click="addProduct">
                <svg v-if="!adding" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 5v14M5 12h14" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>
                {{ adding ? 'Validando producto…' : ordersEnabled ? 'Agregar al carrito' : 'Pedidos cerrados' }}
              </button>
            </section>
          </section>
        </div>
      </template>
    </section>

    <footer class="customer-menu-footer"><MordiskoLogo /><span>Tu antojo, en buenas manos.</span><span>© MORDISKO FOOD TRUCK</span></footer>
  </main>
</template>
