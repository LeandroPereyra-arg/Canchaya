<script setup>
// Selector de día: tira de 7 días con flechas para avanzar o retroceder una semana.
// v-model con la fecha en formato "AAAA-MM-DD".
import { computed, ref, watch } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { hoy, sumarDias, claveDia, desdeClaveDia, nombreDia, formatoMesAnio } from '@/utils/fechas'

const modelo = defineModel({ type: String, required: true })
const props = defineProps({
  dias: { type: Number, default: 7 },
  permitirPasado: { type: Boolean, default: false }
})

const minimo = claveDia(hoy())
// Primer día visible de la tira
const desde = ref(claveDia(modelo.value < minimo && !props.permitirPasado ? hoy() : modelo.value))
watch(modelo, (v) => {
  const fin = claveDia(sumarDias(desdeClaveDia(desde.value), props.dias - 1))
  if (v < desde.value || v > fin) desde.value = v
})

const tira = computed(() => Array.from({ length: props.dias }, (_, i) => {
  const d = sumarDias(desdeClaveDia(desde.value), i)
  const clave = claveDia(d)
  return { clave, corto: nombreDia(d, true), numero: d.getDate(), esHoy: clave === minimo, pasado: !props.permitirPasado && clave < minimo }
}))

const puedeRetroceder = computed(() => props.permitirPasado || desde.value > minimo)

function mover (dias) {
  let nuevo = sumarDias(desdeClaveDia(desde.value), dias)
  if (!props.permitirPasado && claveDia(nuevo) < minimo) nuevo = hoy()
  desde.value = claveDia(nuevo)
}
</script>

<template>
  <div class="selector">
    <div class="fila-espaciada cabecera">
      <span class="mes"><BaseIcon nombre="calendar" :tamano="16" />{{ formatoMesAnio(desdeClaveDia(modelo)) }}</span>
      <div class="flechas">
        <button type="button" class="flecha" :disabled="!puedeRetroceder" aria-label="Semana anterior" @click="mover(-dias)">
          <BaseIcon nombre="chevron-left" :tamano="18" />
        </button>
        <button type="button" class="flecha" aria-label="Semana siguiente" @click="mover(dias)">
          <BaseIcon nombre="chevron-right" :tamano="18" />
        </button>
      </div>
    </div>
    <div class="dias" role="radiogroup" aria-label="Elegí el día">
      <button
        v-for="d in tira"
        :key="d.clave"
        type="button"
        role="radio"
        class="dia"
        :class="{ activo: d.clave === modelo }"
        :aria-checked="d.clave === modelo ? 'true' : 'false'"
        :disabled="d.pasado"
        @click="modelo = d.clave"
      >
        <span class="corto">{{ d.esHoy ? 'Hoy' : d.corto }}</span>
        <span class="numero">{{ d.numero }}</span>
      </button>
    </div>
  </div>
</template>

<style scoped>
.cabecera { margin-bottom: 8px; }
.mes { display: inline-flex; align-items: center; gap: 6px; font-size: 13.5px; color: var(--texto-2); text-transform: capitalize; }
.flechas { display: flex; gap: 6px; }
.flecha {
  width: 34px; height: 34px; border-radius: 8px; border: 1.5px solid #b9c4bd; background: #fff; color: var(--pizarra);
  display: flex; align-items: center; justify-content: center;
}
.flecha:disabled { opacity: .4; cursor: not-allowed; }
.dias { display: grid; grid-template-columns: repeat(7, 1fr); gap: 8px; }
.dia {
  border: 1.5px solid var(--borde); background: #fff; border-radius: 10px; padding: 6px 0;
  display: flex; flex-direction: column; align-items: center; color: #33403a; min-width: 0;
}
.dia:hover:not(:disabled) { border-color: var(--verde); }
.dia.activo { background: var(--pizarra); border-color: var(--pizarra); color: #fff; }
.dia:disabled { opacity: .45; cursor: not-allowed; }
.corto { font-size: 12px; opacity: .85; }
.numero { font-weight: 700; font-size: 17px; }
@media (max-width: 399px) { .dias { gap: 5px; } .numero { font-size: 15px; } }
</style>
