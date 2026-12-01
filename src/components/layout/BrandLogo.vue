<script setup>
// Logo de CanchaYa: cancha estilizada con el círculo central en lima
defineProps({
  claro: { type: Boolean, default: false }, // texto blanco sobre fondo oscuro
  tamano: { type: Number, default: 30 },
  soloIcono: { type: Boolean, default: false }
})
</script>

<template>
  <span class="marca" :class="{ claro }">
    <svg :width="tamano" :height="tamano" viewBox="0 0 32 32" aria-hidden="true">
      <rect width="32" height="32" rx="8" fill="#15803D" />
      <rect x="6" y="8" width="20" height="16" rx="2" fill="none" stroke="#fff" stroke-width="2" />
      <path d="M16 8v16" stroke="#fff" stroke-width="2" />
      <circle cx="16" cy="16" r="3.2" fill="none" stroke="#B7E34A" stroke-width="2" />
    </svg>
    <span v-if="!soloIcono" class="nombre">CanchaYa</span>
  </span>
</template>

<style scoped>
.marca { display: inline-flex; align-items: center; gap: 10px; }
.nombre { font-family: var(--fuente-titulos); font-weight: 700; font-size: 21px; color: var(--pizarra); letter-spacing: -0.01em; }
.claro .nombre { color: #fff; }
</style>
