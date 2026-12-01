<script setup>
// Tarjeta de indicador: ícono, título y valor
import BaseIcon from '@/components/base/BaseIcon.vue'

defineProps({
  icono: { type: String, default: 'chart' },
  titulo: { type: String, required: true },
  valor: { type: [String, Number], required: true },
  detalle: { type: String, default: '' },
  color: { type: String, default: 'var(--verde)' }
})
</script>

<template>
  <div class="tarjeta indicador">
    <p class="titulo"><span :style="{ color }"><BaseIcon :nombre="icono" :tamano="16" /></span>{{ titulo }}</p>
    <p class="valor">{{ valor }}</p>
    <p v-if="detalle" class="detalle">{{ detalle }}</p>
  </div>
</template>

<style scoped>
.indicador { padding: 12px 14px; min-width: 0; }
.titulo { display: flex; align-items: center; gap: 6px; font-size: 12.5px; color: var(--texto-2); margin: 0; }
.valor { font-family: var(--fuente-titulos); font-size: 24px; font-weight: 700; margin: 2px 0 0; color: var(--texto); }
.detalle { font-size: 12px; color: var(--texto-2); margin: 0; }
@media (max-width: 639px) { .valor { font-size: 20px; } }
</style>
