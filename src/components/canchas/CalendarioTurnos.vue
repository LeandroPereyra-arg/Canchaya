<script setup>
// Calendario de turnos de un día (RF05). Permite elegir un rango continuo
// de franjas libres: el primer toque marca 1 hora; tocando un turno posterior
// se extiende la selección; tocando dentro de ella se acorta.
import { computed } from 'vue'
import TurnoSlot from './TurnoSlot.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'

const seleccion = defineModel('seleccion', { type: Object, default: null }) // { inicio, fin } en ISO
const props = defineProps({
  turnos: { type: Array, default: () => [] },
  abierto: { type: Boolean, default: true },
  cargando: { type: Boolean, default: false },
  mostrarPasados: { type: Boolean, default: false }
})

const visibles = computed(() => props.mostrarPasados ? props.turnos : props.turnos.filter((t) => t.estado !== 'pasado'))
const hayLibres = computed(() => props.turnos.some((t) => t.estado === 'libre'))

// Posición de la selección dentro de la lista de turnos
const rango = computed(() => {
  if (!seleccion.value) return null
  const t = visibles.value
  const i = t.findIndex((x) => x.inicio === seleccion.value.inicio)
  const j = t.findIndex((x) => x.fin === seleccion.value.fin)
  return i >= 0 && j >= i ? [i, j] : null
})

const estaSeleccionado = (k) => !!rango.value && k >= rango.value[0] && k <= rango.value[1]
const libresEntre = (a, b) => visibles.value.slice(a, b + 1).every((t) => t.estado === 'libre')

function elegir (k) {
  const t = visibles.value
  const r = rango.value
  if (r && k >= r[0] && k <= r[1]) {
    // Dentro de la selección: el primero la quita, otro la acorta hasta ese turno
    seleccion.value = k === r[0] ? null : { inicio: t[r[0]].inicio, fin: t[k].fin }
    return
  }
  if (r && k > r[1] && libresEntre(r[1] + 1, k)) {
    seleccion.value = { inicio: t[r[0]].inicio, fin: t[k].fin }
    return
  }
  // Nueva selección: 1 hora si el turno siguiente está libre (RN02, mínimo 1 h)
  const fin = t[k + 1]?.estado === 'libre' ? t[k + 1].fin : t[k].fin
  seleccion.value = { inicio: t[k].inicio, fin }
}
</script>

<template>
  <div class="calendario">
    <div class="leyenda" aria-hidden="true">
      <span><i class="m libre"><BaseIcon nombre="check" :tamano="11" /></i>Libre</span>
      <span><i class="m ocupado"><BaseIcon nombre="user" :tamano="11" /></i>Reservado</span>
      <span><i class="m bloq"><BaseIcon nombre="lock" :tamano="11" /></i>Bloqueado</span>
      <span><i class="m sel"><BaseIcon nombre="check-circle" :tamano="11" /></i>Tu selección</span>
    </div>

    <SkeletonLoader v-if="cargando" variante="grilla" :cantidad="12" />

    <EmptyState v-else-if="!abierto" icono="lock" titulo="La cancha no abre este día" mensaje="Elegí otra fecha para ver los horarios." compacto />

    <EmptyState
      v-else-if="!visibles.length || !hayLibres"
      icono="calendar"
      titulo="No quedan horarios libres este día"
      mensaje="Probá con otra fecha o con otra cancha del mismo deporte."
      compacto
    />

    <template v-else>
      <p class="ayuda">Tocá un horario libre para empezar (1 hora). Para alargar el turno, tocá el último horario que querés.</p>
      <div class="grilla" role="group" aria-label="Horarios del día">
        <TurnoSlot
          v-for="(t, k) in visibles"
          :key="t.inicio"
          :turno="t"
          :seleccionado="estaSeleccionado(k)"
          @elegir="elegir(k)"
        />
      </div>
    </template>
  </div>
</template>

<style scoped>
.leyenda { display: flex; flex-wrap: wrap; gap: 6px 16px; font-size: 12.5px; color: var(--texto-2); margin-bottom: 10px; }
.leyenda span { display: inline-flex; align-items: center; gap: 5px; }
.m { width: 18px; height: 18px; border-radius: 5px; border: 1px solid; display: inline-flex; align-items: center; justify-content: center; }
.m.libre { background: var(--verde-fondo); border-color: #bfe6cb; color: var(--verde-oscuro); }
.m.ocupado { background: #eef0ef; border-color: var(--borde); color: var(--texto-2); }
.m.bloq { background: #e2e8f0; border-color: #cbd5e1; color: #334155; }
.m.sel { background: var(--lima); border-color: #8db52b; color: var(--pizarra); }
.ayuda { font-size: 13px; color: var(--texto-2); margin: 0 0 10px; }
.grilla { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
@media (max-width: 639px) { .grilla { grid-template-columns: 1fr; gap: 7px; } }
</style>
