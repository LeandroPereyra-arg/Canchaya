<script setup>
// S10 · Agenda del día del encargado (RF10, RF11, RF19).
// En la computadora: grilla por cancha y hora con panel de detalle.
// En el celular: pestañas por cancha y lista de turnos.
import { ref, computed, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import StatCard from '@/components/panel/StatCard.vue'
import AgendaGrid from '@/components/panel/AgendaGrid.vue'
import NavegadorFecha from '@/components/panel/NavegadorFecha.vue'
import PanelReserva from '@/components/reservas/PanelReserva.vue'
import EstadoBadge from '@/components/reservas/EstadoBadge.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { useCarga } from '@/composables/useCarga'
import { useCambiosEnVivo } from '@/composables/useCambiosEnVivo'
import { obtenerAgenda } from '@/services/reservasService'
import { listarComplejos } from '@/services/canchasService'
import { useSesion } from '@/composables/useSesion'
import { useEsMovil } from '@/composables/useMediaQuery'
import { claveDia, hoy, formatoHora } from '@/utils/fechas'
import { moneda } from '@/utils/formato'
import { MOTIVOS_BLOQUEO } from '@/data/constantes'

const route = useRoute()
const router = useRouter()
const { usuario, esAdmin } = useSesion()
const esMovil = useEsMovil()

const complejos = ref([])
const complejoId = ref(esAdmin.value ? (route.query.complejo || '') : usuario.value.complejo_id)
const fecha = ref(typeof route.query.fecha === 'string' ? route.query.fecha : claveDia(hoy()))
const agenda = ref(null)
const { cargando, error: errorCarga, ejecutar } = useCarga()
const actualizadaA = ref(null)
const seleccionadaId = ref('')
const canchaMovil = ref('')

const nombreComplejo = computed(() => complejos.value.find((c) => c.id === complejoId.value)?.nombre || '')
const seleccionada = computed(() => agenda.value?.reservas.find((r) => r.id === seleccionadaId.value) || null)
const esHoy = computed(() => fecha.value === claveDia(hoy()))

async function cargar ({ silenciosa = false } = {}) {
  if (!complejoId.value) return
  await ejecutar(async (vigente) => {
    const datos = await obtenerAgenda(complejoId.value, fecha.value)
    if (!vigente()) return // descarta respuestas de pedidos anteriores
    agenda.value = datos
    actualizadaA.value = new Date()
    if (!agenda.value.canchas.some((c) => c.id === canchaMovil.value)) canchaMovil.value = agenda.value.canchas[0]?.id || ''
    if (seleccionadaId.value && !seleccionada.value) seleccionadaId.value = ''
  }, { silenciosa })
}

// RF19: si un cliente reserva o cancela, u otro encargado registra un pago o un bloqueo,
// la agenda se actualiza sola (Realtime de Supabase, con RLS: solo avisos de este complejo)
useCambiosEnVivo({ tablas: ['reservas', 'pagos', 'bloqueos'], alCambiar: () => cargar({ silenciosa: true }), intervalo: 60000 })

onMounted(async () => {
  await ejecutar(async () => { complejos.value = await listarComplejos() })
  if (!complejoId.value) complejoId.value = complejos.value[0]?.id || '' // el watch carga la agenda
  else await cargar()
})

watch([complejoId, fecha], () => {
  seleccionadaId.value = ''
  router.replace({ query: { fecha: fecha.value, ...(esAdmin.value && { complejo: complejoId.value }) } })
  cargar()
})

function seleccionar (r) {
  if (esMovil.value) router.push({ name: 'detalle-reserva', params: { id: r.id } })
  else seleccionadaId.value = r.id
}

// Lista para el celular: reservas y bloqueos de la cancha elegida, por hora
const itemsMovil = computed(() => {
  if (!agenda.value) return []
  const reservas = agenda.value.reservas.filter((r) => r.cancha_id === canchaMovil.value).map((r) => ({ tipo: 'reserva', r }))
  const bloqueos = agenda.value.bloqueos.filter((b) => b.cancha_id === canchaMovil.value).map((b) => ({ tipo: 'bloqueo', r: b }))
  return [...reservas, ...bloqueos].sort((a, b) => new Date(a.r.inicio) - new Date(b.r.inicio))
})
</script>

<template>
  <div>
    <div class="fila-espaciada barra-superior">
      <BaseSelect
        v-if="esAdmin"
        v-model="complejoId"
        etiqueta="Complejo"
        ocultar-etiqueta
        :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre }))"
        icono="building"
        class="selector-complejo"
      />
      <span v-else class="complejo"><BaseIcon nombre="building" :tamano="17" />Complejo {{ nombreComplejo }}</span>
      <span v-if="actualizadaA" class="muted pequeno solo-escritorio" aria-live="polite"><BaseIcon nombre="refresh" :tamano="14" /> Se actualiza sola · {{ formatoHora(actualizadaA) }}</span>
    </div>

    <div class="encabezado-pagina">
      <div>
        <h1>Agenda del día</h1>
        <NavegadorFecha v-model="fecha" class="navegador" />
      </div>
      <div class="fila acciones-agenda solo-escritorio">
        <BaseButton variante="secundario" icono="ban" :to="{ name: 'bloqueos', query: { nuevo: 1, fecha } }">Bloquear horario</BaseButton>
        <BaseButton icono="plus" :to="{ name: 'nueva-reserva', query: { fecha, complejo: complejoId } }">Nueva reserva</BaseButton>
      </div>
    </div>

    <div v-if="agenda" class="indicadores">
      <StatCard icono="calendar" titulo="Reservas del día" :valor="agenda.indicadores.reservas" :detalle="agenda.indicadores.canceladas ? `${agenda.indicadores.canceladas} cancelada(s)` : ''" />
      <StatCard icono="hourglass" titulo="Pendientes de confirmar" :valor="agenda.indicadores.pendientes" color="var(--aviso)" />
      <StatCard icono="money" titulo="Saldo a cobrar" :valor="moneda(agenda.indicadores.saldo)" color="var(--pizarra)" />
      <StatCard icono="chart" titulo="Ocupación" :valor="`${agenda.indicadores.ocupacion} %`" color="var(--info)" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar()" />

    <SkeletonLoader v-if="cargando && !agenda" variante="lista" :cantidad="5" />

    <EmptyState v-else-if="agenda && !agenda.canchas.length" icono="field" titulo="Este complejo no tiene canchas activas" mensaje="Las canchas se configuran desde Administración › Canchas." />

    <template v-else-if="agenda">
      <AlertBanner v-if="!agenda.reservas.length && !agenda.bloqueos.length" tipo="info" titulo="No hay reservas para este día" class="sin-reservas">
        Podés cargar una reserva manual para quien llame o se acerque al complejo.
      </AlertBanner>

      <!-- Computadora: grilla + detalle -->
      <div v-if="!esMovil" class="disposicion" :class="{ atenuada: cargando }">
        <AgendaGrid
          :canchas="agenda.canchas"
          :reservas="agenda.reservas"
          :bloqueos="agenda.bloqueos"
          :rango="agenda.rango"
          :seleccionada-id="seleccionadaId"
          :es-hoy="esHoy"
          @seleccionar="seleccionar"
        />
        <aside class="tarjeta tarjeta-cuerpo detalle">
          <PanelReserva v-if="seleccionada" :reserva="seleccionada" cerrable enlace-detalle @cerrar="seleccionadaId = ''" @actualizada="cargar({ silenciosa: true })" />
          <EmptyState v-else icono="list" titulo="Elegí una reserva" mensaje="Tocá una reserva de la grilla para ver sus datos, registrar pagos o cambiar su estado." compacto />
        </aside>
      </div>

      <!-- Celular: pestañas por cancha -->
      <div v-else :class="{ atenuada: cargando }">
        <div class="pestanas" role="tablist" aria-label="Canchas">
          <button
            v-for="c in agenda.canchas"
            :key="c.id"
            type="button"
            role="tab"
            class="pestana"
            :class="{ activa: canchaMovil === c.id }"
            :aria-selected="canchaMovil === c.id ? 'true' : 'false'"
            @click="canchaMovil = c.id"
          >
            {{ c.nombre.split(' – ').pop() }}
          </button>
        </div>
        <ul v-if="itemsMovil.length" class="lista-movil">
          <li v-for="it in itemsMovil" :key="it.r.id">
            <span class="hora">{{ formatoHora(it.r.inicio) }}</span>
            <button v-if="it.tipo === 'reserva'" type="button" class="tarjeta turno" @click="seleccionar(it.r)">
              <span class="fila-espaciada"><b>{{ it.r.titular }}</b><BaseIcon nombre="chevron-right" :tamano="16" /></span>
              <span class="muted pequeno">{{ formatoHora(it.r.inicio) }}–{{ formatoHora(it.r.fin) }}<template v-if="it.r.saldo > 0"> · Saldo {{ moneda(it.r.saldo) }}</template></span>
              <EstadoBadge :estado="it.r.estado" chico />
            </button>
            <div v-else class="tarjeta turno bloqueado">
              <b>{{ MOTIVOS_BLOQUEO[it.r.motivo] }}</b>
              <span class="muted pequeno">{{ formatoHora(it.r.inicio) }}–{{ formatoHora(it.r.fin) }}<template v-if="it.r.detalle"> · {{ it.r.detalle }}</template></span>
              <EstadoBadge estado="bloqueado" chico />
            </div>
          </li>
        </ul>
        <EmptyState v-else icono="calendar" titulo="Sin reservas en esta cancha" compacto />
        <RouterLink :to="{ name: 'nueva-reserva', query: { fecha, complejo: complejoId } }" class="boton-flotante" aria-label="Nueva reserva">
          <BaseIcon nombre="plus" :tamano="26" />
        </RouterLink>
      </div>
    </template>
  </div>
</template>

<style scoped>
.barra-superior { margin-bottom: 10px; min-height: 36px; }
.complejo { display: inline-flex; align-items: center; gap: 6px; font-weight: 600; color: var(--pizarra); }
.selector-complejo { width: 260px; }
.navegador { margin-top: 6px; }
.indicadores { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin-bottom: 16px; }
.sin-reservas { margin-bottom: 14px; }
.disposicion { display: grid; grid-template-columns: minmax(0, 1fr) 280px; gap: 16px; align-items: start; transition: opacity .15s; }
.detalle { position: sticky; top: 16px; }
.atenuada { opacity: .55; }
.pestanas { display: flex; overflow-x: auto; border-bottom: 1px solid var(--borde-fuerte); margin-bottom: 12px; }
.pestana { border: 0; background: none; padding: 10px 14px; white-space: nowrap; color: var(--texto-2); font-weight: 500; border-bottom: 3px solid transparent; margin-bottom: -1px; }
.pestana.activa { color: var(--verde); font-weight: 700; border-bottom-color: var(--verde); }
.lista-movil { list-style: none; padding: 0; margin: 0; display: flex; flex-direction: column; gap: 8px; }
.lista-movil li { display: flex; gap: 10px; align-items: flex-start; }
.hora { width: 44px; font-weight: 700; font-size: 13.5px; padding-top: 10px; flex: none; }
.turno { flex: 1; display: flex; flex-direction: column; align-items: flex-start; gap: 3px; padding: 10px 12px; text-align: left; border: 1px solid var(--borde); }
.turno .fila-espaciada { width: 100%; }
.bloqueado { background: repeating-linear-gradient(135deg, #f4f6f9 0 7px, #eaeef3 7px 14px); }
.boton-flotante {
  position: fixed; right: 16px; bottom: 84px; z-index: 41; width: 56px; height: 56px; border-radius: 50%;
  background: var(--verde); color: #fff; display: flex; align-items: center; justify-content: center;
  box-shadow: 0 6px 14px rgba(21, 128, 61, .4);
}
@media (max-width: 1200px) { .disposicion { grid-template-columns: 1fr; } .detalle { position: static; } }
@media (max-width: 767px) {
  /* 2 × 2 en el celular: en una tira horizontal los importes largos quedaban cortados */
  .indicadores { grid-template-columns: 1fr 1fr; gap: 8px; margin-bottom: 12px; }
}
</style>
