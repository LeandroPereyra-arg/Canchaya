<script setup>
// S11 · Detalle de reserva para el personal (RF11, RF13).
// Un encargado solo puede ver las reservas de su complejo (RN08).
import { ref, computed, onMounted } from 'vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import PanelReserva from '@/components/reservas/PanelReserva.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import { obtenerReserva, actualizarObservaciones } from '@/services/reservasService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { claveDia, formatoFecha, formatoHora } from '@/utils/fechas'

const props = defineProps({ id: { type: String, required: true } })
const { usuario, esAdmin } = useSesion()
const toast = useToast()

const reserva = ref(null)
const cargando = ref(true)
const notas = ref('')
const guardandoNotas = ref(false)

const permitido = computed(() => reserva.value && (esAdmin.value || reserva.value.cancha?.complejo_id === usuario.value.complejo_id))

const errorCarga = ref('')
async function cargar () {
  cargando.value = true
  errorCarga.value = ''
  try {
    reserva.value = await obtenerReserva(props.id)
    notas.value = reserva.value?.observaciones || ''
  } catch (e) {
    errorCarga.value = e.message
  } finally {
    cargando.value = false
  }
}
onMounted(cargar)

function actualizar (nueva) {
  reserva.value = nueva
}

async function guardarNotas () {
  guardandoNotas.value = true
  try {
    reserva.value = await actualizarObservaciones(props.id, notas.value)
    toast.exito('Observaciones guardadas')
  } catch (e) {
    toast.error('No se pudieron guardar las observaciones', e.message)
  } finally {
    guardandoNotas.value = false
  }
}
</script>

<template>
  <div class="estrecho">
    <SkeletonLoader v-if="cargando" variante="texto" :cantidad="5" />

    <ErrorCarga v-else-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <EmptyState v-else-if="!reserva" icono="search" titulo="No encontramos esa reserva" mensaje="Puede que el enlace esté mal o que la reserva no exista.">
      <BaseButton :to="{ name: 'agenda' }">Volver a la agenda</BaseButton>
    </EmptyState>

    <EmptyState v-else-if="!permitido" icono="lock" titulo="Esta reserva es de otro complejo" mensaje="Solo podés ver y gestionar las reservas del complejo al que estás asignado.">
      <BaseButton :to="{ name: 'agenda' }">Volver a la agenda</BaseButton>
    </EmptyState>

    <template v-else>
      <nav class="migas" aria-label="Ubicación">
        <RouterLink :to="{ name: 'agenda', query: { fecha: claveDia(reserva.inicio) } }">‹ Agenda del {{ formatoFecha(reserva.inicio) }}</RouterLink>
      </nav>
      <h1 class="titulo">Reserva de las {{ formatoHora(reserva.inicio) }}</h1>

      <div class="tarjeta tarjeta-cuerpo">
        <PanelReserva :reserva="reserva" @actualizada="actualizar" />
      </div>

      <form class="tarjeta tarjeta-cuerpo notas" @submit.prevent="guardarNotas">
        <BaseInput v-model="notas" etiqueta="Observaciones del encargado" multilinea maxlength="300" placeholder="Por ejemplo: traen pelota propia, piden pecheras…" />
        <div class="acciones">
          <BaseButton tipo="submit" variante="secundario" tamano="sm" :cargando="guardandoNotas" :deshabilitado="notas === (reserva.observaciones || '')">Guardar observaciones</BaseButton>
        </div>
      </form>
      <p class="muted pequeno">Creada el {{ formatoFecha(reserva.creada_en) }} · Código {{ reserva.id }}</p>
    </template>
  </div>
</template>

<style scoped>
.estrecho { max-width: 640px; }
.titulo { margin-bottom: 14px; }
.notas { margin-top: 14px; }
.acciones { display: flex; justify-content: flex-end; margin-top: 10px; }
</style>
