<script setup>
// S18 · Reportes de ocupación (por cancha y por día y franja horaria) e ingresos (RF20, RF21)
import { ref, reactive, computed, watch, onMounted } from 'vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import StatCard from '@/components/panel/StatCard.vue'
import DataTable from '@/components/panel/DataTable.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { obtenerReporte, obtenerOcupacionPorFranja, FRANJAS } from '@/services/reportesService'
import { useCarga } from '@/composables/useCarga'
import { listarComplejos } from '@/services/canchasService'
import { claveDia, hoy, sumarDias, nombreDiaISO } from '@/utils/fechas'
import { moneda } from '@/utils/formato'

const presets = [
  { clave: '7', texto: 'Últimos 7 días', rango: () => [claveDia(sumarDias(hoy(), -6)), claveDia(hoy())] },
  { clave: 'mes', texto: 'Este mes', rango: () => { const h = claveDia(hoy()); return [h.slice(0, 8) + '01', h] } },
  { clave: 'semana', texto: 'Próximos 7 días', rango: () => [claveDia(hoy()), claveDia(sumarDias(hoy(), 6))] }
]
const preset = ref('7')
const filtros = reactive({ desde: presets[0].rango()[0], hasta: presets[0].rango()[1], complejoId: '' })
const complejos = ref([])
const reporte = ref(null)
const franjas = ref([])
const { cargando, error: errorCarga, ejecutar } = useCarga()

const rangoInvalido = computed(() => filtros.desde > filtros.hasta)

const columnas = [
  { clave: 'cancha', titulo: 'Cancha', ordenable: true, valor: (f) => f.cancha.nombre },
  { clave: 'reservas', titulo: 'Reservas', alinear: 'derecha', ordenable: true },
  { clave: 'horas', titulo: 'Horas reservadas', alinear: 'derecha', ordenable: true, valor: (f) => f.horasReservadas },
  { clave: 'ocupacion', titulo: 'Ocupación', ordenable: true },
  { clave: 'efectivo', titulo: 'Efectivo', alinear: 'derecha', ordenable: true },
  { clave: 'otros', titulo: 'Transferencia, MP y tarjeta', alinear: 'derecha', ordenable: true },
  { clave: 'ingresos', titulo: 'Total cobrado', alinear: 'derecha', ordenable: true }
]
const filas = computed(() => (reporte.value?.porCancha || []).map((f) => ({ ...f, id: f.cancha.id })))

async function cargar () {
  if (rangoInvalido.value) return
  await ejecutar(async (vigente) => {
    const consulta = { desde: filtros.desde, hasta: filtros.hasta, complejoId: filtros.complejoId }
    const [r, f] = await Promise.all([obtenerReporte(consulta), obtenerOcupacionPorFranja(consulta)])
    if (!vigente()) return
    reporte.value = r
    franjas.value = f
  })
}

// Color de cada celda del mapa de ocupación: más intenso cuanto más ocupada.
// Se limita al 60 % de verde para que el texto oscuro mantenga contraste AA (RNF08).
const fondo = (celda) => (celda ? `color-mix(in srgb, var(--verde) ${Math.min(100, celda.ocupacion) * 0.6}%, #fff)` : 'transparent')

function elegirPreset (p) {
  preset.value = p.clave
  const [d, h] = p.rango()
  filtros.desde = d
  filtros.hasta = h
}

watch(() => ({ ...filtros }), cargar)
onMounted(async () => {
  await ejecutar(async () => { complejos.value = await listarComplejos() })
  await cargar()
})
const horasTexto = (n) => n.toLocaleString('es-AR', { maximumFractionDigits: 1 }) + ' h'
</script>

<template>
  <div>
    <div class="encabezado-pagina">
      <div>
        <h1>Reportes</h1>
        <p>Ocupación (horas reservadas sobre horas disponibles) e ingresos cobrados.</p>
      </div>
    </div>

    <div class="tarjeta tarjeta-cuerpo filtros">
      <div class="presets" role="group" aria-label="Períodos frecuentes">
        <button v-for="p in presets" :key="p.clave" type="button" class="preset" :class="{ activo: preset === p.clave }" @click="elegirPreset(p)">{{ p.texto }}</button>
      </div>
      <div class="campos">
        <BaseInput v-model="filtros.desde" etiqueta="Desde" tipo="date" @update:model-value="preset = ''" />
        <BaseInput v-model="filtros.hasta" etiqueta="Hasta" tipo="date" :error="rangoInvalido ? 'Tiene que ser igual o posterior a «Desde».' : ''" @update:model-value="preset = ''" />
        <BaseSelect v-model="filtros.complejoId" etiqueta="Complejo" :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre }))" placeholder="Todos" />
      </div>
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <template v-if="reporte">
      <div class="indicadores" :class="{ atenuada: cargando }">
        <StatCard icono="chart" titulo="Ocupación" :valor="`${reporte.totales.ocupacion} %`" :detalle="`${horasTexto(reporte.totales.horasReservadas)} de ${horasTexto(reporte.totales.horasDisponibles)}`" color="var(--info)" />
        <StatCard icono="calendar" titulo="Reservas" :valor="reporte.totales.reservas" detalle="Sin contar canceladas" />
        <StatCard icono="money" titulo="Total cobrado" :valor="moneda(reporte.totales.ingresos)" color="var(--pizarra)" />
        <StatCard icono="money" titulo="En efectivo" :valor="moneda(reporte.totales.efectivo)" :detalle="`Transferencia ${moneda(reporte.totales.transferencia)} · Mercado Pago ${moneda(reporte.totales.mercadoPago)} · Tarjeta ${moneda(reporte.totales.tarjeta)}`" />
      </div>

      <DataTable :columnas="columnas" :filas="filas" :cargando="cargando" descripcion="Ocupación e ingresos por cancha">
        <template #celda-cancha="{ fila }"><strong>{{ fila.cancha.nombre }}</strong><span class="muted pequeno bloque">{{ fila.complejo.nombre }}</span></template>
        <template #celda-horas="{ fila }">{{ horasTexto(fila.horasReservadas) }}</template>
        <template #celda-ocupacion="{ valor }">
          <span class="barra" role="img" :aria-label="`${valor} por ciento`"><span :style="{ width: `${Math.min(valor, 100)}%` }" /></span>
          <span class="porcentaje">{{ valor }} %</span>
        </template>
        <template #celda-efectivo="{ valor }">{{ moneda(valor) }}</template>
        <template #celda-otros="{ valor }">{{ moneda(valor) }}</template>
        <template #celda-ingresos="{ valor }"><strong>{{ moneda(valor) }}</strong></template>
        <template #vacio><EmptyState icono="chart" titulo="No hay canchas para ese filtro" compacto /></template>
      </DataTable>

      <section v-if="franjas.length" class="tarjeta tarjeta-cuerpo mapa" :class="{ atenuada: cargando }">
        <h2 class="tarjeta-titulo">Ocupación por día y franja horaria</h2>
        <p class="muted pequeno">Porcentaje de horas reservadas sobre las disponibles en el período elegido. Sirve para ver qué horarios conviene promocionar.</p>
        <table class="tabla tabla-mapa">
          <caption class="oculto-visual">Ocupación por día de la semana y franja horaria</caption>
          <thead>
            <tr>
              <th scope="col">Día</th>
              <th v-for="fr in FRANJAS" :key="fr.clave" scope="col">{{ fr.texto }}<span class="muted pequeno bloque">{{ fr.detalle }}</span></th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="d in franjas" :key="d.dia_semana">
              <th scope="row">{{ nombreDiaISO(d.dia_semana) }}</th>
              <td
                v-for="fr in FRANJAS"
                :key="fr.clave"
                class="celda-mapa"
                :style="{ background: fondo(d.franjas[fr.clave]) }"
              >
                <template v-if="d.franjas[fr.clave]">
                  <strong>{{ d.franjas[fr.clave].ocupacion }} %</strong>
                  <span class="pequeno bloque">{{ horasTexto(d.franjas[fr.clave].reservadas) }} de {{ horasTexto(d.franjas[fr.clave].disponibles) }}</span>
                </template>
                <span v-else class="muted pequeno">Cerrado</span>
              </td>
            </tr>
          </tbody>
        </table>
      </section>
    </template>
  </div>
</template>

<style scoped>
.filtros { display: flex; flex-direction: column; gap: 14px; margin-bottom: 14px; }
.presets { display: flex; flex-wrap: wrap; gap: 8px; }
.preset { border: 1.5px solid #b9c4bd; background: #fff; border-radius: 999px; padding: 6px 14px; font-weight: 600; font-size: 14px; color: var(--pizarra); }
.preset.activo { background: var(--pizarra); border-color: var(--pizarra); color: #fff; }
.campos { display: grid; grid-template-columns: 1fr 1fr 1.4fr; gap: 12px; }
.indicadores { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin-bottom: 14px; }
.atenuada { opacity: .55; }
.bloque { display: block; }
.barra { display: inline-block; width: 90px; height: 8px; background: #e7ece8; border-radius: 999px; overflow: hidden; vertical-align: middle; margin-right: 8px; }
.barra span { display: block; height: 100%; background: var(--verde); border-radius: 999px; }
.porcentaje { font-weight: 600; }
.mapa { margin-top: 14px; overflow-x: auto; }
.tabla-mapa { min-width: 460px; margin-top: 10px; }
.tabla-mapa th, .tabla-mapa td { text-align: center; }
.tabla-mapa th[scope="row"] { text-align: left; }
.celda-mapa { border: 2px solid #fff; border-radius: 6px; }
@media (max-width: 900px) { .indicadores { grid-template-columns: repeat(2, 1fr); } }
@media (max-width: 639px) { .campos { grid-template-columns: 1fr; } }
</style>
