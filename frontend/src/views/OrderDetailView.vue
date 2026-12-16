<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import ClientNavigation from '../components/ClientNavigation.vue'
import { getStoredUser } from '../services/auth'
import { CustomerOrdersError, getMyOrder, type CustomerOrder, type CustomerOrderLine, type OrderHistoryEvent, type OrderStatus } from '../services/customer-orders'

const props = defineProps<{ orderId: number }>()
const user = getStoredUser()!
const isClient = user.rol === 'CLIENTE'
const from = new URLSearchParams(window.location.search).get('from')
const returnPath = isClient ? (from === 'historial' ? '/pedidos/historial' : '/pedidos') : '/pedidos/gestion'
const returnLabel = returnPath === '/pedidos/historial' ? 'Historial de pedidos' : isClient ? 'Mis pedidos' : 'Gestión de pedidos'
const homePath = isClient ? '/menu' : '/pedidos/gestion'
const order = ref<CustomerOrder | null>(null)
const lines = ref<CustomerOrderLine[]>([])
const history = ref<OrderHistoryEvent[]>([])
const loading = ref(true)
const refreshing = ref(false)
const error = ref('')
const errorStatus = ref<number | undefined>()
let currentRequest = 0

const statusNames: Record<OrderStatus, string> = {
  RECIBIDO: 'Pendiente de confirmación', EN_PREPARACION: 'En preparación',
  LISTO: 'Listo para retirar o entregar', ENTREGADO: 'Pedido entregado', CANCELADO: 'Pedido cancelado',
}
const paymentNames: Record<string, string> = { PENDIENTE: 'Pendiente', CONFIRMADO: 'Confirmado', RECHAZADO: 'Rechazado', REEMBOLSADO: 'Reembolsado' }
const statusClass = computed(() => order.value?.estado.toLowerCase() ?? '')
const money = (value: number | string) => `B/. ${Number(value).toFixed(2)}`
const date = (value: string) => new Date(value).toLocaleString('es-PA', { dateStyle: 'medium', timeStyle: 'short' })
const initials = computed(() => user.nombre_usuario.split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase())

async function loadOrder(showLoader = false) {
  const requestId = ++currentRequest
  if (showLoader || !order.value) loading.value = true
  else refreshing.value = true
  error.value = ''
  errorStatus.value = undefined
  try {
    const result = await getMyOrder(props.orderId)
    if (requestId !== currentRequest) return
    order.value = result.pedido
    lines.value = result.detalles ?? []
    history.value = result.historial ?? []
  } catch (cause) {
    if (requestId !== currentRequest) return
    error.value = cause instanceof CustomerOrdersError ? cause.message : 'No fue posible cargar el pedido.'
    errorStatus.value = cause instanceof CustomerOrdersError ? cause.status : undefined
  } finally {
    if (requestId === currentRequest) { loading.value = false; refreshing.value = false }
  }
}

onMounted(() => void loadOrder(true))
watch(() => props.orderId, () => {
  order.value = null
  lines.value = []
  history.value = []
  void loadOrder(true)
})
</script>

<template>
  <main class="order-detail-page">
    <header class="cart-page-header order-detail-header">
      <a class="cart-brand" :href="homePath" aria-label="Mordisko, volver"><MordiskoLogo /></a>
      <ClientNavigation v-if="isClient" active="orders" />
      <nav v-else class="staff-detail-nav" aria-label="Navegación del personal"><a class="active" href="/pedidos/gestion">Pedidos</a><a href="/caja">Gestión de caja</a></nav>
      <div class="cart-page-user"><span class="cart-page-avatar">{{ initials }}</span><span class="cart-page-user-name">{{ user.nombre_usuario }}</span></div>
    </header>

    <section class="order-detail-shell" aria-labelledby="order-detail-title">
      <a class="cart-back-link" :href="returnPath"><span aria-hidden="true">&lt;</span> {{ returnLabel }}</a>
      <div v-if="loading" class="order-detail-state"><span class="orders-spinner"></span><p>Consultando la información del pedido…</p></div>
      <div v-else-if="error" class="order-detail-state" role="alert">
        <span class="orders-state-mark">!</span><h1>{{ errorStatus === 403 || errorStatus === 404 ? 'Pedido no disponible' : 'No pudimos cargar el pedido' }}</h1>
        <p>{{ errorStatus === 403 || errorStatus === 404 ? 'No encontramos un pedido que puedas consultar con esta cuenta.' : error }}</p>
        <button v-if="errorStatus !== 403 && errorStatus !== 404" class="cart-primary-button" @click="loadOrder(true)">Intentar de nuevo</button>
        <a class="cart-secondary-button" :href="returnPath">Volver a {{ returnLabel }}</a>
      </div>
      <template v-else-if="order">
        <div class="order-detail-heading">
          <div><span class="cart-eyebrow"><i></i> INFORMACIÓN DE COMPRA</span><h1 id="order-detail-title">Detalle del <em>pedido</em></h1><p>{{ order.numero_pedido }} <span>·</span> {{ date(order.fecha_pedido) }}</p></div>
          <div class="order-detail-heading-actions"><span class="order-status" :class="`status-${statusClass}`"><i></i>{{ statusNames[order.estado] }}</span><button class="orders-refresh" :disabled="refreshing" @click="loadOrder()">{{ refreshing ? 'Actualizando…' : 'Actualizar' }}</button></div>
        </div>

        <div class="order-detail-layout">
          <div class="order-detail-main-column">
            <section class="order-detail-panel order-detail-overview">
              <div class="order-detail-panel-heading"><div><span class="cart-eyebrow"><i></i> RESUMEN</span><h2>Datos del pedido</h2></div><span class="order-type-badge">{{ order.tipo_pedido === 'PLATAFORMA' ? 'Pedido de plataforma' : 'Pedido presencial' }}</span></div>
              <dl class="order-detail-facts"><div><dt>Número</dt><dd>{{ order.numero_pedido }}</dd></div><div><dt>Registrado</dt><dd>{{ date(order.fecha_pedido) }}</dd></div><div><dt>Estado</dt><dd><span class="order-status" :class="`status-${statusClass}`"><i></i>{{ statusNames[order.estado] }}</span></dd></div><div><dt>Total registrado</dt><dd class="order-detail-total-value">{{ money(order.total) }}</dd></div></dl>
              <p v-if="order.tipo_pedido === 'PRESENCIAL'" class="order-detail-limitation">El endpoint actual no devuelve el nombre del cliente presencial ni el usuario que registró el pedido.</p>
            </section>

            <section class="order-detail-panel" aria-labelledby="order-items-title">
              <div class="order-detail-panel-heading"><div><span class="cart-eyebrow"><i></i> PRODUCTOS</span><h2 id="order-items-title">Artículos del pedido</h2></div><span class="order-type-badge">{{ lines.reduce((total, line) => total + Number(line.cantidad), 0) }} unidades</span></div>
              <p v-if="!lines.length" class="order-detail-muted">Este pedido no tiene líneas de detalle disponibles.</p>
              <article v-for="line in lines" :key="line.id_detalle" class="order-detail-item"><div class="order-detail-item-title"><div><h3>{{ line.cantidad }} × {{ line.nombre_producto }}</h3><small>{{ money(line.precio_unitario) }} por unidad</small></div><strong>{{ money(line.subtotal) }}</strong></div><p v-if="line.observaciones" class="order-detail-observations">{{ line.observaciones }}</p><ul v-if="line.personalizaciones?.length" class="order-detail-customizations"><li v-for="(item, index) in line.personalizaciones" :key="`${line.id_detalle}-${item.id_ingrediente}-${index}`" :class="item.accion === 'QUITAR' ? 'removed' : 'added'"><b>{{ item.accion === 'QUITAR' ? '− Retirado' : '+ Agregado' }}</b><span>{{ item.nombre_ingrediente || `Ingrediente #${item.id_ingrediente}` }} · {{ item.cantidad }}</span></li></ul><p v-else class="order-detail-muted">Sin modificaciones</p></article>
            </section>
          </div>

          <aside class="order-detail-side-column">
            <section class="order-detail-panel" aria-labelledby="payment-title"><div class="order-detail-panel-heading"><div><span class="cart-eyebrow"><i></i> PAGO</span><h2 id="payment-title">Resumen de pago</h2></div></div><dl class="order-detail-payment-facts"><div><dt>Método solicitado</dt><dd>{{ order.metodo_pago_solicitado || 'No disponible' }}</dd></div><div><dt>Estado del pago</dt><dd>{{ order.estado_pago ? (paymentNames[order.estado_pago] || order.estado_pago) : 'Sin pago asociado' }}</dd></div><div><dt>Total del pedido</dt><dd class="order-detail-total-value">{{ money(order.total) }}</dd></div></dl><p class="order-detail-limitation">El endpoint actual no incluye el monto del pago ni su fecha de confirmación.</p></section>

            <section class="order-detail-panel" aria-labelledby="order-history-title"><div class="order-detail-panel-heading"><div><span class="cart-eyebrow"><i></i> ACTIVIDAD</span><h2 id="order-history-title">Historial de estados</h2></div><span class="order-type-badge">{{ history.length }}</span></div><ol v-if="history.length" class="order-detail-timeline"><li v-for="(event, index) in history" :key="`${event.fecha}-${index}`" :class="{ current: index === history.length - 1 }"><span class="order-detail-timeline-dot"></span><div><strong>{{ statusNames[event.estado_actual] || event.estado_actual }}</strong><time>{{ date(event.fecha) }}</time><small>{{ event.estado_anterior ? `Anterior: ${statusNames[event.estado_anterior] || event.estado_anterior}` : 'Registro inicial' }}</small></div></li></ol><p v-else class="order-detail-muted">Todavía no hay cambios de estado registrados.</p><p class="order-detail-limitation">El historial disponible no incluye al usuario responsable ni observaciones.</p></section>
            <a v-if="isClient" class="order-detail-track-link" :href="`/pedidos/${order.id_pedido}/seguimiento`">Ver seguimiento del pedido <span>→</span></a>
          </aside>
        </div>
      </template>
    </section>
  </main>
</template>

<style scoped>
.order-detail-shell{width:min(1120px,100%);margin:0 auto;padding:28px clamp(16px,4vw,50px) 70px}.order-detail-heading{display:flex;align-items:flex-end;justify-content:space-between;gap:18px;margin:17px 0 20px}.order-detail-heading h1{margin:8px 0 0;color:#f5f3eb;font:900 clamp(24px,3vw,34px)/1.1 'Arial Black',Arial,sans-serif;letter-spacing:-.7px}.order-detail-heading h1 em{color:var(--yellow);font-style:normal}.order-detail-heading p{margin:8px 0 0;color:#9a9991;font-size:11px}.order-detail-heading p span{padding:0 5px;color:var(--yellow)}.order-detail-heading-actions{display:flex;align-items:center;gap:9px}.order-detail-layout{display:grid;grid-template-columns:minmax(0,1.3fr) minmax(280px,.75fr);align-items:start;gap:14px}.order-detail-main-column,.order-detail-side-column{display:grid;gap:14px;min-width:0}.order-detail-panel{min-width:0;padding:18px;border:1px solid rgba(255,255,255,.09);border-radius:12px;background:linear-gradient(145deg,#1b1c1b,#141515)}.order-detail-panel-heading{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:14px}.order-detail-panel-heading h2{margin:6px 0 0;color:#f0eee6;font-size:14px}.order-type-badge{padding:6px 9px;border:1px solid rgba(255,196,0,.18);border-radius:99px;color:#d7bd62;background:rgba(255,196,0,.045);font-size:8px;white-space:nowrap}.order-detail-facts,.order-detail-payment-facts{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:14px;margin:0}.order-detail-facts div,.order-detail-payment-facts div{min-width:0}.order-detail-facts dt,.order-detail-payment-facts dt{margin-bottom:5px;color:#8e8d85;font-size:8px}.order-detail-facts dd,.order-detail-payment-facts dd{margin:0;color:#e8e6de;font-size:10px;overflow-wrap:anywhere}.order-detail-facts dd .order-status{font-size:8px}.order-detail-total-value{color:var(--yellow)!important;font-weight:900}.order-detail-item{padding:13px 0;border-top:1px solid rgba(255,255,255,.07)}.order-detail-item:first-of-type{padding-top:2px;border-top:0}.order-detail-item-title{display:flex;justify-content:space-between;align-items:flex-start;gap:12px}.order-detail-item-title h3{margin:0;color:#eeece4;font-size:11px}.order-detail-item-title small{display:block;margin-top:5px;color:#929188;font-size:8px}.order-detail-item-title>strong{color:var(--yellow);font-size:10px;white-space:nowrap}.order-detail-observations{margin:8px 0 0;color:#aaa99f;font-size:9px;line-height:1.5}.order-detail-customizations{display:grid;gap:6px;margin:9px 0 0;padding:0;list-style:none}.order-detail-customizations li{display:flex;flex-wrap:wrap;gap:6px;color:#b9b8af;font-size:8px}.order-detail-customizations b{min-width:70px;color:#b9d88a;font-size:8px}.order-detail-customizations .removed b{color:#e49a8f}.order-detail-muted,.order-detail-limitation{margin:10px 0 0;color:#85847c;font-size:8px;line-height:1.55}.order-detail-limitation{padding-top:9px;border-top:1px solid rgba(255,255,255,.055)}.order-detail-timeline{display:grid;gap:0;margin:0;padding:0;list-style:none}.order-detail-timeline li{position:relative;display:grid;grid-template-columns:12px minmax(0,1fr);gap:10px;min-height:60px}.order-detail-timeline li:not(:last-child)::before{position:absolute;top:12px;bottom:-2px;left:5px;width:1px;content:'';background:rgba(255,255,255,.12)}.order-detail-timeline-dot{position:relative;z-index:1;width:11px;height:11px;margin-top:2px;border:2px solid #77766e;border-radius:50%;background:#191a18}.order-detail-timeline .current .order-detail-timeline-dot{border-color:var(--yellow);background:var(--yellow);box-shadow:0 0 0 4px rgba(255,196,0,.09)}.order-detail-timeline strong,.order-detail-timeline time,.order-detail-timeline small{display:block}.order-detail-timeline strong{color:#eae8e0;font-size:9px}.order-detail-timeline .current strong{color:var(--yellow)}.order-detail-timeline time{margin-top:4px;color:#99988f;font-size:8px}.order-detail-timeline small{margin-top:4px;color:#77776f;font-size:7px}.order-detail-track-link{display:flex;justify-content:space-between;align-items:center;min-height:42px;padding:0 13px;border:1px solid rgba(255,196,0,.35);border-radius:9px;color:#171713;background:var(--yellow);font-size:10px;font-weight:800;text-decoration:none}.order-detail-track-link span{font-size:17px}.order-detail-state{display:grid;justify-items:center;gap:10px;padding:55px 20px;border:1px solid rgba(255,255,255,.08);border-radius:13px;background:#191a18;text-align:center}.order-detail-state h1{margin:0;color:#f2f0e8;font-size:18px}.order-detail-state p{max-width:420px;margin:0 0 5px;color:#99988f;font-size:10px;line-height:1.6}.order-detail-state .cart-primary-button,.order-detail-state .cart-secondary-button{display:inline-flex;align-items:center;justify-content:center;min-height:36px;padding:0 13px;border-radius:8px;font-size:9px;text-decoration:none}.order-detail-state .cart-primary-button{border:1px solid #ffd22e;color:#171713;background:var(--yellow);cursor:pointer}.order-detail-state .cart-secondary-button{border:1px solid rgba(255,255,255,.12);color:#e8e6de}
.staff-detail-nav{display:flex;align-items:center;gap:20px;flex:1}.staff-detail-nav a{color:#aaa99f;text-decoration:none;font-size:10px;font-weight:750}.staff-detail-nav a.active,.staff-detail-nav a:hover{color:var(--yellow)}
@media(max-width:760px){.order-detail-layout{grid-template-columns:1fr}.order-detail-heading{align-items:flex-start;flex-direction:column}.order-detail-heading-actions{width:100%;justify-content:space-between}.order-detail-shell{padding-top:20px}}@media(max-width:480px){.order-detail-shell{padding:17px 13px 65px}.order-detail-panel{padding:14px}.order-detail-facts,.order-detail-payment-facts{gap:12px 9px}.order-detail-facts dd,.order-detail-payment-facts dd{font-size:9px}.order-detail-heading-actions{flex-wrap:wrap}.order-detail-heading-actions .orders-refresh{margin-left:auto}}
</style>
