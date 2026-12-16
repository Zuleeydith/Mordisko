<script setup lang="ts">
import { ref } from 'vue'
import MordiskoLogo from './MordiskoLogo.vue'
import type { MenuProduct } from '../services/menu'

defineProps<{
  product: MenuProduct
  ordersEnabled: boolean
}>()

const emit = defineEmits<{ add: [product: MenuProduct] }>()
const imageFailed = ref(false)
const formatPrice = (price: string | number) => `$${Number(price).toFixed(2)}`
</script>

<template>
  <article class="menu-product-card">
    <div class="menu-product-image">
      <img
        v-if="product.imagen && !imageFailed"
        :src="product.imagen"
        :alt="product.nombre_producto"
        loading="lazy"
        @error="imageFailed = true"
      />
      <div v-else class="product-image-fallback" aria-label="Fotografía no disponible">
        <span class="fallback-spark spark-a">✳</span>
        <MordiskoLogo />
      </div>
      <span class="product-availability"><i></i> Disponible</span>
    </div>

    <div class="menu-product-copy">
      <div class="menu-product-heading">
        <h3><a :href="`/menu/${product.id_producto}`">{{ product.nombre_producto }}</a></h3>
        <strong>{{ formatPrice(product.precio) }}</strong>
      </div>
      <p v-if="product.descripcion">{{ product.descripcion }}</p>
      <button class="product-add-button" type="button" :disabled="!ordersEnabled" @click="emit('add', product)">
        <svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 5v14M5 12h14" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>
        {{ ordersEnabled ? 'Agregar al carrito' : 'Pedidos cerrados' }}
      </button>
    </div>
  </article>
</template>
