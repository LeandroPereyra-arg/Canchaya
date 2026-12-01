<script setup>
// Aviso cuando no se pudo traer información de la base, con botón para reintentar.
import AlertBanner from './AlertBanner.vue'

defineProps({
  mensaje: { type: String, required: true },
  titulo: { type: String, default: 'No pudimos cargar la información' }
})
const emit = defineEmits(['reintentar'])
</script>

<template>
  <AlertBanner tipo="error" :titulo="titulo" texto-accion="Reintentar" class="error-carga" @accion="emit('reintentar')">
    {{ mensaje }}
  </AlertBanner>
</template>

<style scoped>
.error-carga { margin-bottom: 14px; }
</style>
