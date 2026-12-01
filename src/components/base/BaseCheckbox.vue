<script setup>
// Casilla de verificación con texto y mensaje de error opcional
import { useId } from 'vue'
import BaseIcon from './BaseIcon.vue'

const modelo = defineModel({ type: Boolean, default: false })
defineProps({
  etiqueta: { type: String, required: true },
  error: { type: String, default: '' },
  ayuda: { type: String, default: '' }
})
const id = useId()
</script>

<template>
  <div class="casilla" :class="{ 'con-error': error }">
    <label :for="id" class="fila-casilla">
      <input :id="id" v-model="modelo" type="checkbox" :aria-invalid="error ? 'true' : 'false'" :aria-describedby="error || ayuda ? `${id}-mensaje` : undefined">
      <span>{{ etiqueta }}</span>
    </label>
    <p v-if="error" :id="`${id}-mensaje`" class="mensaje error" role="alert"><BaseIcon nombre="alert-circle" :tamano="14" />{{ error }}</p>
    <p v-else-if="ayuda" :id="`${id}-mensaje`" class="mensaje">{{ ayuda }}</p>
  </div>
</template>

<style scoped>
.fila-casilla { display: flex; gap: 10px; align-items: flex-start; font-size: 14px; cursor: pointer; }
input { width: 20px; height: 20px; margin: 1px 0 0; accent-color: var(--verde); flex: none; }
.mensaje { font-size: 12.5px; color: var(--texto-2); margin: 5px 0 0 30px; display: flex; gap: 5px; }
.mensaje.error { color: var(--error); font-weight: 500; }
</style>
