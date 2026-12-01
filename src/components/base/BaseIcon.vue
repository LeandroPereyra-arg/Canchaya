<script setup>
// Ícono de trazo. Uso: <BaseIcon nombre="calendar" :tamano="18" />
import { computed } from 'vue'
import { iconos } from '@/assets/iconos'

const props = defineProps({
  nombre: { type: String, required: true },
  tamano: { type: [Number, String], default: 18 },
  trazo: { type: [Number, String], default: 2 },
  etiqueta: { type: String, default: '' } // si tiene significado propio, texto para lectores de pantalla
})

const contenido = computed(() => iconos[props.nombre] || iconos.info)
</script>

<template>
  <svg
    class="icono"
    :width="tamano"
    :height="tamano"
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    :stroke-width="trazo"
    stroke-linecap="round"
    stroke-linejoin="round"
    :role="etiqueta ? 'img' : null"
    :aria-label="etiqueta || null"
    :aria-hidden="etiqueta ? null : 'true'"
    focusable="false"
    v-html="contenido"
  />
</template>

<style scoped>
.icono { flex: none; display: inline-block; vertical-align: middle; }
</style>
