<script setup>
// Navegación de días para el panel: día anterior, fecha, día siguiente y "Hoy"
import { computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { claveDia, hoy, sumarDias, desdeClaveDia, formatoFechaLarga } from '@/utils/fechas'

const modelo = defineModel({ type: String, required: true })
const esHoy = computed(() => modelo.value === claveDia(hoy()))
const mover = (n) => { modelo.value = claveDia(sumarDias(desdeClaveDia(modelo.value), n)) }
</script>

<template>
  <div class="navegador">
    <button type="button" class="flecha" aria-label="Día anterior" @click="mover(-1)"><BaseIcon nombre="chevron-left" :tamano="18" /></button>
    <label class="fecha">
      <span class="oculto-visual">Fecha de la agenda</span>
      <strong>{{ formatoFechaLarga(desdeClaveDia(modelo)) }}</strong>
      <input :value="modelo" type="date" class="selector" required @change="(e) => { if (e.target.value) modelo = e.target.value }">
    </label>
    <button type="button" class="flecha" aria-label="Día siguiente" @click="mover(1)"><BaseIcon nombre="chevron-right" :tamano="18" /></button>
    <span v-if="esHoy" class="chip-hoy">Hoy</span>
    <button v-else type="button" class="ir-hoy" @click="modelo = claveDia(hoy())">Ir a hoy</button>
  </div>
</template>

<style scoped>
.navegador { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.flecha {
  width: 36px; height: 36px; border-radius: 8px; border: 1.5px solid #b9c4bd; background: #fff; color: var(--pizarra);
  display: flex; align-items: center; justify-content: center;
}
.flecha:hover { border-color: var(--pizarra); }
.fecha { position: relative; cursor: pointer; padding: 4px 6px; border-radius: 6px; }
.fecha:hover { background: #eef2ef; }
.fecha strong { font-size: 15.5px; }
/* El input de fecha queda encima del texto, invisible, para abrir el calendario nativo */
.selector { position: absolute; inset: 0; opacity: 0; width: 100%; cursor: pointer; }
.chip-hoy { background: var(--conf-bg); color: var(--conf-tx); font-size: 12.5px; font-weight: 700; padding: 2px 10px; border-radius: 999px; }
.ir-hoy { border: 0; background: none; color: var(--verde); font-weight: 600; font-size: 14px; padding: 4px; }
.ir-hoy:hover { text-decoration: underline; }
</style>
