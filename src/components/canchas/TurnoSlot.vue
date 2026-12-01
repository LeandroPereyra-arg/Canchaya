<script setup>
// Una franja de 30 minutos del calendario. Su estado se muestra con
// color, texto e ícono para no depender solo del color (RNF08).
import { computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'

const props = defineProps({
  turno: { type: Object, required: true }, // { hora, estado, detalle }
  seleccionado: { type: Boolean, default: false }
})
defineEmits(['elegir'])

const info = computed(() => {
  if (props.seleccionado) return { clase: 'sel', texto: 'Tu selección', icono: 'check-circle' }
  return {
    libre: { clase: 'libre', texto: 'Libre', icono: 'check' },
    reservado: { clase: 'ocupado', texto: 'Reservado', icono: 'user' },
    bloqueado: { clase: 'bloq', texto: `Bloqueado${props.turno.detalle ? ' · ' + props.turno.detalle : ''}`, icono: 'lock' },
    pasado: { clase: 'pasado', texto: 'Ya pasó', icono: 'clock' }
  }[props.turno.estado]
})
const elegible = computed(() => props.turno.estado === 'libre')
</script>

<template>
  <button
    type="button"
    class="turno"
    :class="info.clase"
    :disabled="!elegible"
    :aria-pressed="seleccionado ? 'true' : 'false'"
    @click="$emit('elegir')"
  >
    <b>{{ turno.hora }}</b>
    <BaseIcon :nombre="info.icono" :tamano="15" />
    <span class="estado">{{ info.texto }}</span>
  </button>
</template>

<style scoped>
.turno {
  height: 46px; width: 100%; border-radius: 8px; border: 1px solid; padding: 0 12px;
  display: flex; align-items: center; gap: 8px; font-size: 13.5px; text-align: left;
}
.turno b { font-size: 15px; width: 46px; flex: none; }
.estado { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.libre { background: var(--verde-fondo); border-color: #bfe6cb; color: var(--verde-oscuro); }
.libre:hover { border-color: var(--verde); background: #e6f7ea; }
.ocupado { background: #eef0ef; border-color: var(--borde); color: var(--texto-2); }
.bloq { background: repeating-linear-gradient(135deg, #e9eef3 0 7px, #dde4eb 7px 14px); border-color: #cbd5e1; color: #334155; }
.pasado { background: #f6f7f6; border-color: #eceeed; color: #7d8781; }
.sel { background: var(--lima); border-color: #8db52b; color: var(--pizarra); font-weight: 700; }
.turno:disabled { cursor: not-allowed; }
.sel:disabled { cursor: pointer; }
@media (max-width: 767px) { .turno { height: 48px; } }
</style>
