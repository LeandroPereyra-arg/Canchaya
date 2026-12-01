<script setup>
// Etiqueta de estado de una reserva (o de una franja bloqueada) con color, texto e ícono
import { computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { ESTADOS_RESERVA } from '@/data/constantes'

const props = defineProps({
  estado: { type: String, required: true },
  chico: { type: Boolean, default: false },
  // Solo el ícono (el texto queda para lectores de pantalla y como título al pasar el mouse)
  soloIcono: { type: Boolean, default: false }
})
const info = computed(() => props.estado === 'bloqueado'
  ? { etiqueta: 'Bloqueado', icono: 'lock', clase: 'bloq' }
  : ESTADOS_RESERVA[props.estado] || { etiqueta: props.estado, icono: 'info', clase: 'bloq' })
</script>

<template>
  <span class="estado" :class="[info.clase, { chico, 'solo-icono': soloIcono }]" :title="soloIcono ? info.etiqueta : undefined">
    <BaseIcon :nombre="info.icono" :tamano="chico ? 12 : 13" /><span :class="{ 'oculto-visual': soloIcono }">{{ info.etiqueta }}</span>
  </span>
</template>

<style scoped>
.estado {
  display: inline-flex; align-items: center; gap: 5px; white-space: nowrap;
  padding: 3px 10px 3px 8px; border-radius: 999px; font-size: 12.5px; font-weight: 600;
}
.chico { font-size: 11.5px; padding: 2px 8px 2px 6px; }
.solo-icono { padding: 3px; gap: 0; }
.pend { background: var(--pend-bg); color: var(--pend-tx); }
.conf { background: var(--conf-bg); color: var(--conf-tx); }
.canc { background: var(--canc-bg); color: var(--canc-tx); }
.comp { background: var(--comp-bg); color: var(--comp-tx); }
.aus { background: var(--aus-bg); color: var(--aus-tx); }
.bloq { background: var(--bloq-bg); color: var(--bloq-tx); }
</style>
