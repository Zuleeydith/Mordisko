<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import MordiskoLogo from '../components/MordiskoLogo.vue'
import { getStoredUser } from '../services/auth'
import {
  acceptStaffOrder,
  confirmStaffOrderPayment,
  deliverInPersonOrder,
  getStaffOrders,
  markStaffOrderReady,
  rejectStaffOrder,
  StaffOrdersError,
  type PaymentMethod,
  type StaffOrder,
  type StaffOrderFilter,
} from '../services/staff-orders'

const filters: { value: StaffOrderFilter; label: string }[] = [
  { value: 'todos', label: 'Todos' },
  { value: 'RECIBIDO', label: 'Recibidos' },
  { value: 'EN_PREPARACION', label: 'En preparación' },
  { value: 'LISTO', label: 'Listos' },
  { value: 'ENTREGADO', label: 'Entregados' },
  { value: 'CANCELADO', label: 'Cancelados' },
]
const selectedFilter = ref<StaffOrderFilter>('todos')
const isAdmin = getStoredUser()?.rol === 'ADMINISTRADOR'
const searchInput = ref('')
const search = ref('')
const page = ref(1)
const orders = ref<StaffOrder[]>([])
const counts = ref<Record<string, number>>({})
const pages = ref(1)
const total = ref(0)
const loading = ref(true)
const busy = ref(false)
const error = ref('')
const notice = ref('')
const modalOrder = ref<StaffOrder | null>(null)
const modalAction = ref<'reject' | 'payment' | null>(null)
const rejectionReason = ref('')
const paymentMethod = ref<PaymentMethod | ''>('')
let requestSequence = 0

const visibleLabel = computed(() => selectedFilter.value === 'todos' ? 'pedidos' : `pedidos ${filters.find(item => item.value === selectedFilter.value)?.label.toLowerCase()}`)
const money = (amount: number | string | null) => amount === null ? '—' : `B/. ${Number(amount).toFixed(2)}`
const date = (value: string) => new Date(value).toLocaleString('es-PA', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'America/Panama' })
const statusLabel = (status: StaffOrder['estado']) => ({
  RECIBIDO: 'Pendiente de revisión', EN_PREPARACION: 'En preparación', LISTO: 'Listo',
  ENTREGADO: 'Entregado', CANCELADO: 'Cancelado',
})[status]

function navigate(path: string) {
  window.history.pushState({}, '', path)
  window.dispatchEvent(new PopStateEvent('popstate'))
}

async function loadOrders() {
  const sequence = ++requestSequence
  loading.value = true
  error.value = ''
  try {
    const result = await getStaffOrders(selectedFilter.value, search.value, page.value)
    if (sequence !== requestSequence) return
    orders.value = result.items
    counts.value = result.counts
    pages.value = Math.max(result.pages, 1)
    total.value = result.total
    if (page.value > pages.value) {
      page.value = pages.value
      await loadOrders()
    }
  } catch (cause) {
    if (sequence !== requestSequence) return
    error.value = cause instanceof StaffOrdersError ? cause.message : 'No fue posible consultar los pedidos.'
  } finally {
    if (sequence === requestSequence) loading.value = false
  }
}

function applySearch() {
  search.value = searchInput.value.trim()
  page.value = 1
  void loadOrders()
}

function changeFilter(filter: StaffOrderFilter) {
  if (busy.value) return
  notice.value = ''
  selectedFilter.value = filter
  page.value = 1
  void loadOrders()
}

function closeModal() {
  if (busy.value) return
  modalOrder.value = null
  modalAction.value = null
  rejectionReason.value = ''
  paymentMethod.value = ''
}

async function runAction(action: 'accept' | 'ready' | 'reject' | 'payment' | 'deliver', order: StaffOrder) {
  notice.value = ''
  error.value = ''
  if (action === 'reject') {
    modalOrder.value = order
    modalAction.value = 'reject'
    rejectionReason.value = ''
    return
  }
  if (action === 'payment') {
    modalOrder.value = order
    modalAction.value = 'payment'
    paymentMethod.value = ''
    return
  }
  const prompts = {
    accept: '¿Deseas aceptar este pedido? Se aplicará la reserva de ingredientes del sistema.',
    ready: '¿Confirmas que este pedido está listo?',
    deliver: '¿Confirmas la entrega de este pedido presencial?',
  }
  if (!window.confirm(prompts[action])) return
  await submitAction(action, order)
}

async function submitAction(action: 'accept' | 'ready' | 'reject' | 'payment' | 'deliver', order: StaffOrder) {
  if (busy.value) return
  if (action === 'reject' && !rejectionReason.value.trim()) {
    error.value = 'Escribe el motivo del rechazo.'
    return
  }
  if (action === 'payment' && !paymentMethod.value) {
    error.value = 'Selecciona el método de pago confirmado.'
    return
  }
  busy.value = true
  error.value = ''
  try {
    let message = ''
    if (action === 'accept') message = await acceptStaffOrder(order.id_pedido)
    if (action === 'ready') message = await markStaffOrderReady(order.id_pedido)
    if (action === 'reject') message = await rejectStaffOrder(order.id_pedido, rejectionReason.value.trim())
    if (action === 'payment' && order.id_pago && paymentMethod.value) message = await confirmStaffOrderPayment(order.id_pago, paymentMethod.value)
    if (action === 'deliver') message = await deliverInPersonOrder(order.id_pedido)
    notice.value = message
    modalOrder.value = null
    modalAction.value = null
    rejectionReason.value = ''
    paymentMethod.value = ''
    await loadOrders()
  } catch (cause) {
    error.value = cause instanceof StaffOrdersError ? cause.message : 'No se pudo completar la operación.'
  } finally {
    busy.value = false
  }
}

onMounted(() => void loadOrders())
</script>

<template>
  <main class="staff-orders-page">
    <header class="staff-orders-header">
      <a class="staff-orders-brand" href="/pedidos/gestion" aria-label="Mordisko, gestión de pedidos"><MordiskoLogo /></a>
      <nav aria-label="Navegación del personal">
        <a class="active" href="/pedidos/gestion" aria-current="page">Pedidos</a>
        <a href="/pedidos/presenciales" @click.prevent="navigate('/pedidos/presenciales')">Pedido presencial</a>
        <a href="/caja">Gestión de caja</a>
        <a href="/perfil">Perfil</a>
      </nav>
      <a v-if="isAdmin" class="staff-orders-back" href="/admin">Panel</a>
    </header>

    <section class="staff-orders-shell">
      <div class="staff-orders-title-row">
        <div><span class="staff-orders-eyebrow">OPERACIÓN DEL FOOD TRUCK</span><h1>Gestión de <em>pedidos</em></h1><p>Consulta los pedidos y realiza las acciones permitidas para su estado.</p></div>
        <button class="staff-orders-refresh" :disabled="loading || busy" @click="loadOrders">{{ loading ? 'Consultando…' : '↻ Actualizar' }}</button>
      </div>

      <div class="staff-orders-filter-bar">
        <div class="staff-orders-tabs" role="tablist" aria-label="Filtrar pedidos por estado">
          <button v-for="filter in filters" :key="filter.value" :disabled="busy" :class="{ active: selectedFilter === filter.value }" role="tab" :aria-selected="selectedFilter === filter.value" @click="changeFilter(filter.value)">
            {{ filter.label }} <span>{{ filter.value === 'todos' ? Object.values(counts).reduce((sum, value) => sum + value, 0) : counts[filter.value] ?? 0 }}</span>
          </button>
        </div>
        <form class="staff-orders-search" @submit.prevent="applySearch"><input v-model="searchInput" type="search" maxlength="30" placeholder="Buscar número de pedido" aria-label="Buscar por número de pedido"><button type="submit">Buscar</button></form>
      </div>

      <p v-if="notice" class="staff-orders-notice" role="status">{{ notice }}</p>
      <div v-if="error" class="staff-orders-error" role="alert"><span>{{ error }}</span><button @click="loadOrders">Reintentar</button></div>
      <div v-if="loading" class="staff-orders-loading"><span class="staff-orders-spinner"></span><p>Consultando {{ visibleLabel }}…</p></div>
      <div v-else-if="!error && orders.length === 0" class="staff-orders-empty"><span>▤</span><h2>No hay {{ visibleLabel }}</h2><p>{{ search ? 'Prueba con otro número de pedido o cambia el filtro.' : 'Los pedidos que correspondan aparecerán aquí cuando estén registrados.' }}</p></div>

      <div v-else-if="!error" class="staff-orders-list">
        <article v-for="order in orders" :key="order.id_pedido" class="staff-order-card">
          <div class="staff-order-main">
            <div class="staff-order-heading"><div><span class="staff-order-number">{{ order.numero_pedido }}</span><span class="staff-order-type">{{ order.tipo_pedido === 'PLATAFORMA' ? 'Plataforma' : 'Presencial' }}</span></div><span class="staff-order-status" :class="`status-${order.estado.toLowerCase()}`"><i></i>{{ statusLabel(order.estado) }}</span></div>
            <div class="staff-order-meta"><span>{{ date(order.fecha_pedido) }}</span><span>Cliente: {{ order.nombre_cliente || 'No disponible' }}</span><span v-if="order.nombre_usuario_registra">Registró: {{ order.nombre_usuario_registra }}</span></div>
            <div class="staff-order-items">
              <div v-for="line in order.detalles" :key="line.id_detalle" class="staff-order-line"><div><strong>{{ line.cantidad }} × {{ line.nombre_producto }}</strong><small v-if="line.observaciones">{{ line.observaciones }}</small><ul v-if="line.personalizaciones?.length"><li v-for="(custom, index) in line.personalizaciones" :key="`${line.id_detalle}-${index}`" :class="custom.accion.toLowerCase()">{{ custom.accion === 'AGREGAR' ? '+ Agregado: ' : '− Retirado: ' }}{{ custom.nombre_ingrediente || 'Ingrediente' }}<template v-if="Number(custom.cantidad) !== 1"> · {{ custom.cantidad }}</template></li></ul></div><span>{{ money(line.subtotal) }}</span></div>
              <p v-if="!order.detalles.length" class="staff-order-no-lines">El backend no devolvió líneas para este pedido.</p>
            </div>
          </div>
          <aside class="staff-order-aside">
            <div class="staff-order-total"><small>Total</small><strong>{{ money(order.total) }}</strong></div>
            <dl class="staff-order-payment"><div><dt>Pago</dt><dd>{{ order.estado_pago || 'Sin registro' }}</dd></div><div><dt>Solicitado</dt><dd>{{ order.metodo_pago_solicitado || '—' }}</dd></div><div v-if="order.metodo_pago"><dt>Confirmado</dt><dd>{{ order.metodo_pago }}</dd></div></dl>
            <div class="staff-order-actions">
              <a class="staff-order-details" :href="`/pedidos/${order.id_pedido}/detalle?from=gestion`">Ver detalle</a>
              <button v-if="order.tipo_pedido === 'PLATAFORMA' && order.estado === 'RECIBIDO'" class="staff-action-primary" :disabled="busy" @click="runAction('accept', order)">Aceptar</button>
              <button v-if="order.tipo_pedido === 'PLATAFORMA' && order.estado === 'RECIBIDO'" class="staff-action-danger" :disabled="busy" @click="runAction('reject', order)">Rechazar</button>
              <button v-if="order.tipo_pedido === 'PLATAFORMA' && order.estado === 'EN_PREPARACION'" class="staff-action-primary" :disabled="busy" @click="runAction('ready', order)">Marcar listo</button>
              <button v-if="order.tipo_pedido === 'PLATAFORMA' && order.estado === 'LISTO' && order.estado_pago === 'PENDIENTE' && order.id_pago" class="staff-action-primary" :disabled="busy" @click="runAction('payment', order)">Confirmar pago y registrar venta</button>
              <button v-if="order.tipo_pedido === 'PRESENCIAL' && order.estado === 'LISTO' && order.estado_pago === 'CONFIRMADO'" class="staff-action-primary" :disabled="busy" @click="runAction('deliver', order)">Entregar pedido</button>
            </div>
          </aside>
        </article>
      </div>

      <footer v-if="!loading && !error && total" class="staff-orders-pagination"><span>{{ total }} pedidos · página {{ page }} de {{ pages }}</span><div><button :disabled="page <= 1" @click="page--; loadOrders()">Anterior</button><button :disabled="page >= pages" @click="page++; loadOrders()">Siguiente</button></div></footer>
    </section>

    <div v-if="modalOrder && modalAction" class="staff-modal-backdrop" @click.self="closeModal">
      <section class="staff-modal" role="dialog" aria-modal="true" :aria-labelledby="'staff-modal-title'">
        <button class="staff-modal-close" aria-label="Cerrar" :disabled="busy" @click="closeModal">×</button>
        <span class="staff-orders-eyebrow">{{ modalOrder.numero_pedido }}</span>
        <h2 id="staff-modal-title">{{ modalAction === 'reject' ? 'Rechazar pedido' : 'Confirmar pago de plataforma' }}</h2>
        <template v-if="modalAction === 'reject'"><p>Indica el motivo. El backend aplicará la regla existente para liberar reservas.</p><label>Motivo<textarea v-model="rejectionReason" maxlength="500" rows="3" required></textarea></label></template>
        <template v-else><p>El pago confirmado registra la venta y completa la entrega de este pedido de plataforma. Elige el método recibido.</p><label>Método confirmado<select v-model="paymentMethod"><option value="" disabled>Selecciona un método</option><option value="EFECTIVO">EFECTIVO</option><option value="YAPPY">YAPPY</option></select></label></template>
        <p v-if="error" class="staff-modal-error" role="alert">{{ error }}</p>
        <div class="staff-modal-actions"><button class="staff-orders-refresh" :disabled="busy" @click="closeModal">Cancelar</button><button class="staff-action-primary" :disabled="busy || (modalAction === 'reject' && !rejectionReason.trim()) || (modalAction === 'payment' && !paymentMethod)" @click="submitAction(modalAction, modalOrder)">{{ busy ? 'Procesando…' : modalAction === 'reject' ? 'Confirmar rechazo' : 'Confirmar pago' }}</button></div>
      </section>
    </div>
  </main>
</template>

<style scoped>
.staff-orders-page{min-height:100vh;color:#eee;border-top:3px solid #ffc400;background:#111210}.staff-orders-header{height:68px;padding:0 clamp(16px,4vw,58px);display:flex;align-items:center;gap:35px;border-bottom:1px solid rgba(255,255,255,.08);background:#171817}.staff-orders-brand{display:flex;align-items:center;text-decoration:none}.staff-orders-header nav{display:flex;align-items:center;gap:25px;flex:1}.staff-orders-header nav a,.staff-orders-back{color:#aaa99f;text-decoration:none;font-size:12px;font-weight:700}.staff-orders-header nav a.active,.staff-orders-header nav a:hover,.staff-orders-back:hover{color:#ffc400}.staff-orders-back{margin-left:auto}.staff-orders-shell{width:min(1240px,100%);margin:auto;padding:35px clamp(16px,4vw,54px) 70px}.staff-orders-title-row{display:flex;justify-content:space-between;align-items:flex-end;gap:20px}.staff-orders-eyebrow{color:#c5a730;font-size:9px;font-weight:800;letter-spacing:1.5px}.staff-orders-title-row h1{margin:8px 0;color:#f4f2e9;font:900 clamp(25px,3vw,36px)/1.1 'Arial Black',Arial,sans-serif}.staff-orders-title-row h1 em{color:#ffc400;font-style:normal}.staff-orders-title-row p{margin:0;color:#93928a;font-size:13px}.staff-orders-refresh,.staff-orders-search button,.staff-orders-pagination button{min-height:36px;padding:0 13px;border:1px solid rgba(255,255,255,.13);border-radius:8px;color:#e9e7df;background:#222320;font-size:11px;font-weight:700;cursor:pointer}.staff-orders-refresh:disabled,.staff-orders-pagination button:disabled{opacity:.5;cursor:default}.staff-orders-filter-bar{display:flex;align-items:center;justify-content:space-between;gap:16px;margin:25px 0 17px;padding-bottom:13px;border-bottom:1px solid rgba(255,255,255,.08)}.staff-orders-tabs{display:flex;align-items:center;gap:5px;overflow:auto}.staff-orders-tabs button{display:flex;align-items:center;gap:7px;min-height:36px;padding:0 11px;border:0;border-radius:7px;color:#aaa99f;background:transparent;white-space:nowrap;font-size:10px;font-weight:750;cursor:pointer}.staff-orders-tabs button.active{color:#171713;background:#ffc400}.staff-orders-tabs button span{font-size:9px;opacity:.75}.staff-orders-search{display:flex;gap:7px;flex:0 0 310px}.staff-orders-search input{width:100%;min-width:0;height:36px;padding:0 11px;border:1px solid rgba(255,255,255,.12);border-radius:8px;outline:none;color:#f2f0e8;background:#1b1c1a;font-size:11px}.staff-orders-search input:focus{border-color:#ffc400}.staff-orders-search button,.staff-action-primary{border-color:#ffc400;color:#191a17;background:#ffc400}.staff-orders-list{display:grid;gap:12px}.staff-order-card{display:grid;grid-template-columns:minmax(0,1fr) 218px;gap:20px;padding:17px;border:1px solid rgba(255,255,255,.085);border-radius:12px;background:linear-gradient(145deg,#1c1d1b,#171817)}.staff-order-main{min-width:0}.staff-order-heading{display:flex;align-items:center;justify-content:space-between;gap:12px}.staff-order-heading>div{display:flex;align-items:center;gap:9px;flex-wrap:wrap}.staff-order-number{color:#f4f1e7;font-size:14px;font-weight:900}.staff-order-type{padding:4px 7px;border:1px solid rgba(255,196,0,.19);border-radius:20px;color:#d4bb64;font-size:8px}.staff-order-status{display:inline-flex;align-items:center;gap:6px;padding:6px 8px;border-radius:30px;color:#d4d2ca;background:#ffffff0a;font-size:9px;white-space:nowrap}.staff-order-status i{width:6px;height:6px;border-radius:50%;background:#ffc400}.status-entregado i{background:#a9ce76}.status-cancelado i{background:#d37d71}.staff-order-meta{display:flex;gap:14px;flex-wrap:wrap;margin:9px 0 13px;color:#97968d;font-size:9px}.staff-order-items{display:grid;gap:8px;padding-top:10px;border-top:1px solid rgba(255,255,255,.065)}.staff-order-line{display:flex;justify-content:space-between;gap:12px;color:#dcdad1;font-size:10px}.staff-order-line>div{min-width:0}.staff-order-line>span{color:#e7c52c;white-space:nowrap}.staff-order-line strong{font-size:10px}.staff-order-line small{display:block;margin-top:4px;color:#8d8c84;font-size:9px}.staff-order-line ul{display:flex;flex-wrap:wrap;gap:4px 12px;margin:5px 0 0;padding:0;list-style:none}.staff-order-line li{color:#a6a49b;font-size:8px}.staff-order-line li.agregar{color:#b8d18e}.staff-order-line li.quitar{color:#da9a8d}.staff-order-no-lines{margin:0;color:#8b8981;font-size:9px}.staff-order-aside{display:flex;flex-direction:column;gap:11px;padding-left:16px;border-left:1px solid rgba(255,255,255,.07)}.staff-order-total small,.staff-order-payment dt{display:block;color:#88877f;font-size:8px}.staff-order-total strong{display:block;margin-top:4px;color:#ffc400;font-size:19px}.staff-order-payment{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin:0}.staff-order-payment dd{margin:3px 0 0;color:#cfcdc5;font-size:9px}.staff-order-actions{display:grid;gap:6px;margin-top:auto}.staff-order-actions button,.staff-order-actions a,.staff-modal-actions button{display:flex;align-items:center;justify-content:center;min-height:33px;padding:0 9px;border:1px solid rgba(255,255,255,.13);border-radius:7px;color:#e6e4dc;background:#242522;text-decoration:none;font-size:9px;font-weight:800;cursor:pointer}.staff-order-actions .staff-action-primary,.staff-modal-actions .staff-action-primary{border-color:#ffc400;color:#171713;background:#ffc400}.staff-order-actions .staff-action-danger{border-color:#77433d;color:#e3a69b;background:#35201e}.staff-order-actions button:disabled,.staff-modal-actions button:disabled{opacity:.5;cursor:default}.staff-orders-empty,.staff-orders-loading{display:grid;justify-items:center;gap:9px;padding:60px 15px;border:1px solid rgba(255,255,255,.08);border-radius:12px;color:#aaa99f;background:#191a18;text-align:center}.staff-orders-empty>span{color:#ffc400;font-size:26px}.staff-orders-empty h2{margin:0;color:#eeeae0;font-size:16px}.staff-orders-empty p,.staff-orders-loading p{margin:0;font-size:11px}.staff-orders-spinner{width:22px;height:22px;border:2px solid #48473f;border-top-color:#ffc400;border-radius:50%;animation:staff-spin .8s linear infinite}@keyframes staff-spin{to{transform:rotate(360deg)}}.staff-orders-error,.staff-orders-notice{display:flex;justify-content:space-between;align-items:center;gap:12px;margin:12px 0;padding:11px 13px;border:1px solid #814d44;border-radius:8px;color:#e6b0a6;background:#2c1d1b;font-size:10px}.staff-orders-error button{border:0;color:#ffc400;background:transparent;font-weight:800;cursor:pointer}.staff-orders-notice{justify-content:flex-start;border-color:#54653d;color:#c5dea1;background:#1e271a}.staff-orders-pagination{display:flex;justify-content:space-between;align-items:center;gap:12px;margin-top:17px;color:#a7a59c;font-size:10px}.staff-orders-pagination div{display:flex;gap:7px}.staff-modal-backdrop{position:fixed;z-index:100;inset:0;display:grid;place-items:center;padding:18px;background:#000b}.staff-modal{position:relative;width:min(440px,100%);padding:25px;border:1px solid rgba(255,196,0,.2);border-radius:14px;background:#1c1d1a;box-shadow:0 20px 80px #0009}.staff-modal h2{margin:8px 0;color:#f0eee6;font-size:19px}.staff-modal p{color:#aaa89e;font-size:11px;line-height:1.6}.staff-modal label{display:grid;gap:7px;margin-top:16px;color:#d8d6cd;font-size:10px;font-weight:700}.staff-modal textarea,.staff-modal select{width:100%;padding:10px;border:1px solid #45453e;border-radius:8px;outline:none;color:#f2f0e8;background:#141513;font:inherit}.staff-modal textarea:focus,.staff-modal select:focus{border-color:#ffc400}.staff-modal-close{position:absolute;top:10px;right:12px;border:0;color:#aaa;background:transparent;font-size:24px;cursor:pointer}.staff-modal-error{color:#e6a49a!important}.staff-modal-actions{display:flex;justify-content:flex-end;gap:8px;margin-top:19px}.staff-modal-actions .staff-action-primary{border:1px solid #ffc400}.staff-modal-actions .staff-orders-refresh{min-height:34px}
@media(max-width:850px){.staff-orders-filter-bar{align-items:flex-start;flex-direction:column}.staff-orders-search{flex-basis:auto;width:min(420px,100%)}.staff-order-card{grid-template-columns:minmax(0,1fr) 190px;gap:13px}.staff-order-aside{padding-left:12px}}
@media(max-width:620px){.staff-orders-header{height:auto;min-height:60px;padding:10px 14px;gap:12px}.staff-orders-header nav{justify-content:flex-end;gap:12px}.staff-orders-header nav a{font-size:9px}.staff-orders-back{display:none}.staff-orders-shell{padding:23px 13px 45px}.staff-orders-title-row{align-items:flex-start}.staff-orders-title-row p{max-width:310px;font-size:11px}.staff-orders-refresh{flex:0 0 auto;padding:0 9px;font-size:9px}.staff-order-card{grid-template-columns:1fr;padding:14px}.staff-order-aside{padding:12px 0 0;border-top:1px solid rgba(255,255,255,.07);border-left:0}.staff-order-heading{align-items:flex-start;flex-direction:column}.staff-order-meta{gap:7px 11px}.staff-order-payment{grid-template-columns:repeat(3,minmax(0,1fr))}.staff-orders-tabs{max-width:calc(100vw - 26px)}.staff-orders-pagination{align-items:flex-start;flex-direction:column}}
</style>
