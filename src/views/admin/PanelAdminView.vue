<script setup>
// S14 · Panel de administración: indicadores del día y accesos a la configuración
import { ref, computed, onMounted } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import StatCard from '@/components/panel/StatCard.vue'
import DataTable from '@/components/panel/DataTable.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { listarComplejos, listarCanchas } from '@/services/canchasService'
import { resumenDelDia } from '@/services/reservasService'
import { obtenerReporte } from '@/services/reportesService'
import { listarUsuarios } from '@/services/usuariosService'
import { useSesion } from '@/composables/useSesion'
import { claveDia, hoy, formatoFechaLarga } from '@/utils/fechas'
import { moneda } from '@/utils/formato'

const { usuario } = useSesion()
const cargando = ref(true)
const porComplejo = ref([])
const canchas = ref([])
const usuarios = ref([])
const ingresosMes = ref(0)

const totales = computed(() => porComplejo.value.reduce((t, c) => ({
  reservas: t.reservas + c.reservas,
  pendientes: t.pendientes + c.pendientes,
  saldo: t.saldo + c.saldo
}), { reservas: 0, pendientes: 0, saldo: 0 }))

const accesos = computed(() => [
  { to: { name: 'agenda' }, icono: 'calendar', titulo: 'Agenda del día', texto: 'Reservas y bloqueos por complejo.' },
  { to: { name: 'admin-canchas' }, icono: 'field', titulo: 'Canchas y horarios', texto: `${canchas.value.length} canchas activas.` },
  { to: { name: 'admin-complejos' }, icono: 'building', titulo: 'Complejos', texto: `${porComplejo.value.length} complejos activos.` },
  { to: { name: 'admin-usuarios' }, icono: 'users', titulo: 'Usuarios', texto: `${usuarios.value.filter((u) => u.rol === 'encargado').length} encargados, ${usuarios.value.filter((u) => u.rol === 'cliente').length} clientes.` },
  { to: { name: 'admin-reportes' }, icono: 'chart', titulo: 'Reportes', texto: 'Ocupación e ingresos por período.' }
])

const columnas = [
  { clave: 'nombre', titulo: 'Complejo' },
  { clave: 'reservas', titulo: 'Reservas hoy', alinear: 'derecha' },
  { clave: 'pendientes', titulo: 'Pendientes', alinear: 'derecha' },
  { clave: 'ocupacion', titulo: 'Ocupación', alinear: 'derecha' },
  { clave: 'saldo', titulo: 'Saldo a cobrar', alinear: 'derecha' }
]

const errorCarga = ref('')
onMounted(cargar)

async function cargar () {
  cargando.value = true
  errorCarga.value = ''
  try {
    await leerIndicadores()
  } catch (e) {
    errorCarga.value = e.message
  } finally {
    cargando.value = false
  }
}

async function leerIndicadores () {
  const hoyClave = claveDia(hoy())
  const inicioMes = hoyClave.slice(0, 8) + '01'
  const [complejos, k, u, reporte, resumen] = await Promise.all([
    listarComplejos(), listarCanchas(), listarUsuarios(), obtenerReporte({ desde: inicioMes, hasta: hoyClave }), resumenDelDia(hoyClave)
  ])
  canchas.value = k
  usuarios.value = u
  ingresosMes.value = reporte.totales.ingresos
  const vacio = { reservas: 0, pendientes: 0, saldo: 0, ocupacion: 0, canceladas: 0 }
  porComplejo.value = complejos.map((c) => ({ id: c.id, nombre: c.nombre, ...(resumen[c.id] || vacio) }))
}
</script>

<template>
  <div>
    <div class="encabezado-pagina">
      <div>
        <h1>Hola, {{ usuario.nombre.split(' ')[0] }}</h1>
        <p>{{ formatoFechaLarga(hoy()) }} · resumen de todos los complejos.</p>
      </div>
    </div>

    <SkeletonLoader v-if="cargando" variante="lista" :cantidad="4" />

    <ErrorCarga v-else-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />
    <template v-else>
      <div class="indicadores">
        <StatCard icono="calendar" titulo="Reservas de hoy" :valor="totales.reservas" />
        <StatCard icono="hourglass" titulo="Pendientes de confirmar" :valor="totales.pendientes" color="var(--aviso)" />
        <StatCard icono="money" titulo="Cobrado este mes" :valor="moneda(ingresosMes)" color="var(--pizarra)" />
        <StatCard icono="field" titulo="Canchas activas" :valor="canchas.length" color="var(--info)" />
      </div>

      <h2 class="subtitulo">Accesos</h2>
      <div class="accesos">
        <RouterLink v-for="a in accesos" :key="a.titulo" :to="a.to" class="tarjeta acceso">
          <span class="icono"><BaseIcon :nombre="a.icono" :tamano="22" /></span>
          <span><strong>{{ a.titulo }}</strong><span class="muted pequeno">{{ a.texto }}</span></span>
          <BaseIcon nombre="chevron-right" :tamano="18" class="flecha" />
        </RouterLink>
      </div>

      <h2 class="subtitulo">Hoy por complejo</h2>
      <DataTable :columnas="columnas" :filas="porComplejo" descripcion="Indicadores de hoy por complejo">
        <template #celda-nombre="{ fila }">
          <RouterLink :to="{ name: 'agenda', query: { complejo: fila.id, fecha: claveDia(hoy()) } }">{{ fila.nombre }}</RouterLink>
        </template>
        <template #celda-ocupacion="{ valor }">{{ valor }} %</template>
        <template #celda-saldo="{ valor }">{{ moneda(valor) }}</template>
      </DataTable>
    </template>
  </div>
</template>

<style scoped>
.indicadores { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; }
.subtitulo { font-size: 19px; margin: 26px 0 12px; }
.accesos { display: grid; grid-template-columns: repeat(auto-fill, minmax(240px, 1fr)); gap: 12px; }
.acceso { display: flex; align-items: center; gap: 12px; padding: 14px 16px; color: var(--texto); }
.acceso:hover { text-decoration: none; border-color: var(--verde); }
.acceso > span:nth-child(2) { display: flex; flex-direction: column; flex: 1; }
.icono { width: 44px; height: 44px; border-radius: 10px; background: var(--verde-claro); color: var(--verde); display: flex; align-items: center; justify-content: center; flex: none; }
.flecha { color: var(--texto-2); }
@media (max-width: 900px) { .indicadores { grid-template-columns: repeat(2, 1fr); } }
</style>
