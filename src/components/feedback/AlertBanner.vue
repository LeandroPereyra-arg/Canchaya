<script setup>
// Aviso fijo dentro de la pantalla: errores del servidor, avisos e información.
import { computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'

const props = defineProps({
  tipo: { type: String, default: 'error', validator: (v) => ['error', 'aviso', 'info', 'exito'].includes(v) },
  titulo: { type: String, default: '' },
  textoAccion: { type: String, default: '' },
  cerrable: { type: Boolean, default: false }
})
const emit = defineEmits(['accion', 'cerrar'])
const icono = computed(() => ({ error: 'x-circle', aviso: 'alert-triangle', info: 'info', exito: 'check-circle' })[props.tipo])
</script>

<template>
  <div class="alerta" :class="tipo" :role="tipo === 'error' ? 'alert' : 'status'">
    <BaseIcon :nombre="icono" :tamano="20" class="icono" />
    <div class="texto">
      <strong v-if="titulo">{{ titulo }}</strong>
      <div v-if="$slots.default" class="detalle"><slot /></div>
      <button v-if="textoAccion" type="button" class="accion" @click="emit('accion')">{{ textoAccion }}</button>
    </div>
    <button v-if="cerrable" type="button" class="cerrar" aria-label="Cerrar" @click="emit('cerrar')">
      <BaseIcon nombre="x" :tamano="16" />
    </button>
  </div>
</template>

<style scoped>
.alerta { display: flex; gap: 10px; align-items: flex-start; border: 1px solid; border-radius: 10px; padding: 12px 14px; font-size: 14px; }
.error { background: var(--error-fondo); border-color: var(--error-borde); color: #991b1b; }
.aviso { background: var(--aviso-fondo); border-color: var(--aviso-borde); color: #92400e; }
.info { background: var(--info-fondo); border-color: #bfdbfe; color: #1e40af; }
.exito { background: var(--verde-fondo); border-color: #bfe6cb; color: var(--verde-oscuro); }
.icono { margin-top: 1px; }
.texto { flex: 1; min-width: 0; }
.detalle { margin-top: 2px; }
.detalle :deep(p) { margin: 0; }
.accion { margin-top: 6px; border: 0; background: none; padding: 0; color: inherit; font-weight: 700; text-decoration: underline; }
.cerrar { border: 0; background: none; color: inherit; opacity: .7; padding: 2px; }
.cerrar:hover { opacity: 1; }
</style>
