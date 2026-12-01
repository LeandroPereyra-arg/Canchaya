<script setup>
// Grilla de la agenda del día: una columna por cancha y una fila por hora,
// con los bloques de reservas y bloqueos ubicados según su horario (RF10).
import { computed, ref, onMounted, onBeforeUnmount } from 'vue'
import EstadoBadge from '@/components/reservas/EstadoBadge.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { formatoHora, deMinutos } from '@/utils/fechas'
import { moneda } from '@/utils/formato'
import { MOTIVOS_BLOQUEO } from '@/data/constantes'

const props = defineProps({
  canchas: { type: Array, required: true },
  reservas: { type: Array, default: () => [] },
  bloqueos: { type: Array, default: () => [] },
  rango: { type: Object, required: true }, // { desde, hasta } en minutos desde las 00:00
  seleccionadaId: { type: String, default: '' },
  esHoy: { type: Boolean, default: false },
  alturaHora: { type: Number, default: 58 }
})
const emit = defineEmits(['seleccionar'])

const horas = computed(() => {
  const lista = []
  for (let m = props.rango.desde; m < props.rango.hasta; m += 60) lista.push(m)
  return lista
})
const altura = computed(() => ((props.rango.hasta - props.rango.desde) / 60) * props.alturaHora)

const minutosDe = (iso) => { const d = new Date(iso); return d.getHours() * 60 + d.getMinutes() }
function posicion (inicio, fin) {
  const top = ((minutosDe(inicio) - props.rango.desde) / 60) * props.alturaHora
  const alto = ((minutosDe(fin) - minutosDe(inicio)) / 60) * props.alturaHora
  return { top: `${top + 2}px`, height: `${Math.max(alto - 4, 20)}px` }
}
const deCancha = (lista, id) => lista.filter((x) => x.cancha_id === id)
// Bloques de 1 hora o menos: hora y estado en una sola línea y sin el saldo,
// para que el nombre no quede cortado (error encontrado en las capturas de la Etapa 7)
const esCorto = (x) => minutosDe(x.fin) - minutosDe(x.inicio) <= 60

// Línea de "ahora", se actualiza cada minuto
const ahora = ref(new Date())
let reloj = null
onMounted(() => { reloj = setInterval(() => { ahora.value = new Date() }, 60000) })
onBeforeUnmount(() => clearInterval(reloj))
const lineaAhora = computed(() => {
  const m = ahora.value.getHours() * 60 + ahora.value.getMinutes()
  if (!props.esHoy || m < props.rango.desde || m > props.rango.hasta) return null
  return { top: `${((m - props.rango.desde) / 60) * props.alturaHora}px`, texto: formatoHora(ahora.value) }
})
</script>

<template>
  <div class="tarjeta contenedor-grilla">
    <div class="grilla" :style="{ '--columnas': canchas.length }">
      <div class="cabecera">
        <div class="esquina" />
        <div v-for="c in canchas" :key="c.id" class="nombre-cancha">{{ c.nombre }}</div>
      </div>
      <div class="cuerpo" :style="{ height: `${altura}px` }">
        <div class="horas">
          <span v-for="h in horas" :key="h" :style="{ top: `${((h - rango.desde) / 60) * alturaHora}px` }">{{ deMinutos(h) }}</span>
        </div>
        <div v-for="c in canchas" :key="c.id" class="columna">
          <div v-for="h in horas" :key="h" class="linea" :style="{ top: `${((h - rango.desde) / 60) * alturaHora}px` }" />
          <div
            v-for="b in deCancha(bloqueos, c.id)"
            :key="b.id"
            class="bloque bloqueo"
            :style="posicion(b.inicio, b.fin)"
            :title="`Bloqueado: ${MOTIVOS_BLOQUEO[b.motivo]}`"
          >
            <strong>{{ MOTIVOS_BLOQUEO[b.motivo] }}</strong>
            <span>{{ formatoHora(b.inicio) }}–{{ formatoHora(b.fin) }}</span>
            <EstadoBadge estado="bloqueado" chico />
            <span v-if="b.detalle" class="extra">{{ b.detalle }}</span>
          </div>
          <button
            v-for="r in deCancha(reservas, c.id)"
            :key="r.id"
            type="button"
            class="bloque reserva"
            :class="[r.estado, { activa: r.id === seleccionadaId, corto: esCorto(r) }]"
            :style="posicion(r.inicio, r.fin)"
            @click="emit('seleccionar', r)"
          >
            <strong>{{ r.titular }}</strong>
            <span class="horario">{{ formatoHora(r.inicio) }}–{{ formatoHora(r.fin) }}<EstadoBadge v-if="esCorto(r)" :estado="r.estado" chico solo-icono /><span v-if="esCorto(r) && r.estado === 'pendiente' && r.sena_estado === 'informada'" class="marca-sena" title="Seña informada"><BaseIcon nombre="money" :tamano="12" /><span class="oculto-visual">Seña informada</span></span></span>
            <EstadoBadge v-if="!esCorto(r)" :estado="r.estado" chico />
            <span v-if="!esCorto(r) && r.estado === 'pendiente' && r.sena_estado === 'informada'" class="extra sena-informada">Seña informada</span>
            <span v-else-if="!esCorto(r) && r.estado === 'pendiente' && r.sena_estado === 'pendiente'" class="extra">Seña sin pagar</span>
            <span v-else-if="!esCorto(r) && r.saldo > 0 && r.estado !== 'ausente'" class="extra">Saldo {{ moneda(r.saldo) }}</span>
          </button>
        </div>
        <div v-if="lineaAhora" class="ahora" :style="{ top: lineaAhora.top }">
          <span>{{ lineaAhora.texto }}</span>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.contenedor-grilla { overflow-x: auto; }
.grilla { min-width: calc(58px + var(--columnas) * 150px); }
.cabecera { display: grid; grid-template-columns: 58px repeat(var(--columnas), minmax(150px, 1fr)); background: #f8faf8; border-bottom: 1px solid var(--borde); }
.nombre-cancha { padding: 9px 10px; font-size: 13px; font-weight: 700; color: var(--pizarra); border-left: 1px solid #edf1ee; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.cuerpo { position: relative; display: grid; grid-template-columns: 58px repeat(var(--columnas), minmax(150px, 1fr)); }
.horas { position: relative; }
.horas span { position: absolute; left: 8px; transform: translateY(-1px); font-size: 12px; color: var(--texto-2); padding-top: 4px; }
.columna { position: relative; border-left: 1px solid #edf1ee; }
.linea { position: absolute; left: 0; right: 0; border-top: 1px solid #e3e8e4; }
.bloque {
  position: absolute; left: 5px; right: 5px; border-radius: 7px; padding: 5px 8px; overflow: hidden;
  display: flex; flex-direction: column; align-items: flex-start; justify-content: flex-start; gap: 2px; text-align: left;
  font-size: 12px; line-height: 1.25; border: 1px solid; border-left-width: 4px;
}
.bloque strong { font-size: 12.5px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 100%; }
.bloque span { color: var(--texto-2); }
.bloque .extra { font-size: 11.5px; }
.bloque .sena-informada { font-weight: 700; color: #1e3a8a; }
.marca-sena { display: inline-flex; align-items: center; justify-content: center; width: 18px; height: 18px; border-radius: 50%; background: #dbeafe; color: #1e3a8a; margin-left: 4px; flex-shrink: 0; }
/* Sin esto, el nombre (que tiene overflow: hidden) se achicaba a 0 px cuando el contenido no entraba */
.bloque > * { flex-shrink: 0; }
.horario { display: inline-flex; align-items: center; gap: 6px; white-space: nowrap; }
.corto { gap: 3px; }
.reserva { cursor: pointer; background: #fff; color: var(--texto); }
.reserva:hover { filter: brightness(.97); }
.reserva.confirmada { background: #ecf9f0; border-color: #86cf9e; }
.reserva.pendiente { background: #fff8e1; border-color: #e8c25a; }
.reserva.completada { background: #eff5ff; border-color: #93b4f0; }
.reserva.ausente { background: #fff4ea; border-color: #f2b98a; }
.reserva.activa { box-shadow: 0 0 0 2.5px var(--pizarra); z-index: 2; }
.bloqueo { background: repeating-linear-gradient(135deg, #eef2f6 0 7px, #e2e8f0 7px 14px); border-color: #cbd5e1; color: #334155; }
.ahora { position: absolute; left: 52px; right: 0; border-top: 2px solid var(--error); z-index: 3; pointer-events: none; }
.ahora span { position: absolute; left: -50px; top: -10px; background: var(--error); color: #fff; font-size: 10.5px; font-weight: 700; border-radius: 4px; padding: 1px 4px; }
</style>
