<script setup>
// S08 · Mis reservas: próximas e historial, con pagos y saldo (RF08, RF09)
import { ref, computed, onMounted } from 'vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseModal from '@/components/base/BaseModal.vue'
import ReservaItem from '@/components/reservas/ReservaItem.vue'
import SenaPendiente from '@/components/reservas/SenaPendiente.vue'
import PagosList from '@/components/reservas/PagosList.vue'
import EstadoBadge from '@/components/reservas/EstadoBadge.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { useCarga } from '@/composables/useCarga'
import { useCambiosEnVivo } from '@/composables/useCambiosEnVivo'
import { ordenarFilas } from '@/utils/orden'
import { listarReservasCliente, cancelarReserva, puedeCancelarCliente, informarSena } from '@/services/reservasService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { useConfirmacion } from '@/composables/useConfirmacion'
import { formatoFechaLarga, formatoFechaCorta, formatoHora } from '@/utils/fechas'
import { REGLAS, ESTADOS_RESERVA } from '@/data/constantes'

const { usuario } = useSesion()
const toast = useToast()
const { confirmar } = useConfirmacion()

const pestana = ref('proximas')
const datos = ref({ proximas: [], historial: [] })
const { cargando, error: errorCarga, ejecutar } = useCarga()
const estadoFiltro = ref('')
const ordenHistorial = ref('desc')
const cancelando = ref('')
const detalle = ref(null)

// Próximas: de la más cercana a la más lejana. Historial: filtro por estado y orden elegido.
const lista = computed(() => {
  if (pestana.value === 'proximas') return datos.value.proximas
  const filtradas = datos.value.historial.filter((r) => !estadoFiltro.value || r.estado === estadoFiltro.value)
  return ordenarFilas(filtradas, (r) => new Date(r.inicio), ordenHistorial.value)
})
const opcionesEstado = Object.entries(ESTADOS_RESERVA).map(([valor, e]) => ({ valor, texto: e.etiqueta }))

async function cargar ({ silenciosa = false } = {}) {
  await ejecutar(async (vigente) => {
    const r = await listarReservasCliente(usuario.value.id)
    if (vigente()) datos.value = r
  }, { silenciosa })
}
onMounted(cargar)
// Cuando el complejo confirma, cancela o registra un pago, la lista se actualiza sola (RF19)
useCambiosEnVivo({ tablas: ['reservas', 'pagos'], filtro: (t) => (t === 'reservas' ? `cliente_id=eq.${usuario.value.id}` : null), alCambiar: () => cargar({ silenciosa: true }), intervalo: 0 })

// Seña anticipada: el cliente avisa que la pagó (script 09)
const informando = ref('')
const errorSena = ref({})
const muestraSena = (r) => r.estado === 'pendiente' && ['pendiente', 'informada'].includes(r.sena_estado)
async function avisarSena (r, comprobante) {
  informando.value = r.id
  errorSena.value = {}
  try {
    await informarSena(r.id, comprobante)
    toast.exito('Le avisamos al complejo', 'Cuando verifique la seña, tu reserva va a quedar confirmada.')
    await cargar({ silenciosa: true })
  } catch (e) {
    errorSena.value = { [r.id]: e.message }
  } finally {
    informando.value = ''
  }
}

async function cancelar (r) {
  const ok = await confirmar({
    titulo: '¿Cancelar la reserva?',
    mensaje: `${r.cancha.nombre} · ${formatoFechaCorta(r.inicio)} de ${formatoHora(r.inicio)} a ${formatoHora(r.fin)}. El horario quedará libre para otros clientes.`,
    textoConfirmar: 'Sí, cancelar',
    textoCancelar: 'Volver'
  })
  if (!ok) return
  cancelando.value = r.id
  try {
    await cancelarReserva(r.id, usuario.value)
    toast.exito('Reserva cancelada', 'El horario quedó libre.')
    await cargar()
  } catch (e) {
    toast.error('No se pudo cancelar', e.message)
  } finally {
    cancelando.value = ''
  }
}
</script>

<template>
  <div class="contenedor pagina">
    <div class="encabezado-pagina">
      <div>
        <h1>Mis reservas</h1>
        <p>Tus turnos, pagos y saldo pendiente.</p>
      </div>
      <BaseButton :to="{ name: 'catalogo' }" icono="plus">Nueva reserva</BaseButton>
    </div>

    <div class="pestanas" role="tablist" aria-label="Reservas">
      <button
        v-for="p in [{ clave: 'proximas', texto: 'Próximas' }, { clave: 'historial', texto: 'Historial' }]"
        :key="p.clave"
        type="button"
        role="tab"
        class="pestana"
        :class="{ activa: pestana === p.clave }"
        :aria-selected="pestana === p.clave ? 'true' : 'false'"
        @click="pestana = p.clave"
      >
        {{ p.texto }}<span v-if="!cargando" class="cantidad">{{ datos[p.clave].length }}</span>
      </button>
    </div>

    <div v-if="pestana === 'historial' && datos.historial.length" class="filtros-historial">
      <BaseSelect v-model="estadoFiltro" etiqueta="Estado" :opciones="opcionesEstado" placeholder="Todos los estados" />
      <BaseSelect v-model="ordenHistorial" etiqueta="Orden" :opciones="[{ valor: 'desc', texto: 'Más recientes primero' }, { valor: 'asc', texto: 'Más antiguas primero' }]" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar()" />

    <SkeletonLoader v-if="cargando && !datos.proximas.length && !datos.historial.length" :cantidad="3" />

    <div v-else-if="lista.length" class="lista" role="tabpanel">
      <ReservaItem v-for="r in lista" :key="r.id" :reserva="r">
        <template #acciones>
          <BaseButton variante="secundario" tamano="sm" @click="detalle = r">Ver detalle</BaseButton>
          <template v-if="pestana === 'proximas'">
            <BaseButton
              v-if="puedeCancelarCliente(r)"
              variante="secundario"
              tamano="sm"
              :cargando="cancelando === r.id"
              @click="cancelar(r)"
            >
              Cancelar
            </BaseButton>
            <span v-else class="no-disponible" :title="`Faltan menos de ${REGLAS.horasMinimasCancelacion} h. Llamá al complejo: ${r.complejo.telefono}`">
              Cancelación no disponible
            </span>
          </template>
        </template>
        <template v-if="pestana === 'proximas' && muestraSena(r)" #pie>
          <SenaPendiente :reserva="r" :enviando="informando === r.id" :error="errorSena[r.id] || ''" @informar="(c) => avisarSena(r, c)" />
        </template>
      </ReservaItem>
    </div>

    <EmptyState
      v-else-if="pestana === 'proximas'"
      icono="calendar"
      titulo="Todavía no tenés reservas próximas"
      mensaje="Buscá una cancha y reservá tu próximo turno."
    >
      <BaseButton :to="{ name: 'catalogo' }" icono="search">Buscar canchas</BaseButton>
    </EmptyState>
    <EmptyState v-else-if="estadoFiltro" icono="search" titulo="No hay reservas con ese estado" compacto />
    <EmptyState v-else icono="inbox" titulo="Tu historial está vacío" mensaje="Acá vas a ver las reservas pasadas y las canceladas." />

    <BaseModal :abierto="!!detalle" titulo="Detalle de la reserva" @cerrar="detalle = null">
      <template v-if="detalle">
        <p class="fila envolver"><strong>{{ detalle.cancha.nombre }}</strong><EstadoBadge :estado="detalle.estado" /></p>
        <p class="muted pequeno">{{ detalle.complejo.nombre }} · {{ detalle.complejo.direccion }} · Tel. {{ detalle.complejo.telefono }}</p>
        <p>{{ formatoFechaLarga(detalle.inicio) }} · {{ formatoHora(detalle.inicio) }} a {{ formatoHora(detalle.fin) }}</p>
        <p v-if="detalle.motivo_cancelacion" class="muted pequeno">Motivo de cancelación: {{ detalle.motivo_cancelacion }}</p>
        <h3 class="subtitulo">Pagos</h3>
        <PagosList :reserva="detalle" />
        <p v-if="detalle.saldo > 0 && ['pendiente', 'confirmada'].includes(detalle.estado)" class="muted pequeno nota">El saldo se abona en el complejo.</p>
      </template>
    </BaseModal>
  </div>
</template>

<style scoped>
.pestanas { display: flex; border-bottom: 1px solid var(--borde-fuerte); margin-bottom: 16px; }
.pestana {
  border: 0; background: none; padding: 10px 18px; font-weight: 500; color: var(--texto-2);
  display: flex; align-items: center; gap: 8px; margin-bottom: -1px; border-bottom: 3px solid transparent;
}
.pestana.activa { color: var(--pizarra); font-weight: 700; border-bottom-color: var(--verde); }
.cantidad { background: #eef2ef; color: var(--texto-2); font-size: 12px; font-weight: 700; padding: 1px 8px; border-radius: 999px; }
.activa .cantidad { background: var(--verde-claro); color: var(--verde-oscuro); }
.filtros-historial { display: grid; grid-template-columns: repeat(2, minmax(0, 240px)); gap: 12px; margin-bottom: 14px; }
@media (max-width: 639px) { .filtros-historial { grid-template-columns: 1fr 1fr; } }
.lista { display: flex; flex-direction: column; gap: 10px; }
.no-disponible { font-size: 13px; color: var(--texto-2); align-self: center; cursor: help; text-decoration: underline dotted; }
.subtitulo { font-family: var(--fuente); font-size: 15px; margin: 14px 0 2px; }
.nota { margin-top: 10px; }
</style>
