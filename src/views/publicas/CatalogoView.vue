<script setup>
// S02 · Catálogo de canchas con filtros por texto, deporte y complejo (RF04)
import { ref, computed, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import FiltroCanchas from '@/components/canchas/FiltroCanchas.vue'
import CanchaCard from '@/components/canchas/CanchaCard.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { ordenarFilas } from '@/utils/orden'
import { listarCanchas, listarComplejos, listarDeportes } from '@/services/canchasService'
import { formatoFechaLarga, desdeClaveDia } from '@/utils/fechas'
import { plural } from '@/utils/formato'

const route = useRoute()
const router = useRouter()

// Los filtros arrancan con lo que vino del buscador del inicio
const texto = ref(route.query.texto || '')
const deporte = ref(route.query.deporte || '')
const complejo = ref(route.query.complejo || '')
const fecha = ref(route.query.fecha || '')
const orden = ref(route.query.orden || '')
const errorCarga = ref('')

// Ordenamiento elegido por el usuario (por defecto, por complejo y nombre, como llega del servicio)
const ORDENES = {
  'precio-asc': { texto: 'Precio: de menor a mayor', criterio: 'precio_hora', dir: 'asc' },
  'precio-desc': { texto: 'Precio: de mayor a menor', criterio: 'precio_hora', dir: 'desc' },
  nombre: { texto: 'Nombre de la cancha', criterio: 'nombre', dir: 'asc' }
}
const opcionesOrden = Object.entries(ORDENES).map(([valor, o]) => ({ valor, texto: o.texto }))
const canchasOrdenadas = computed(() => {
  const o = ORDENES[orden.value]
  return o ? ordenarFilas(canchas.value, o.criterio, o.dir) : canchas.value
})

const canchas = ref([])
const deportes = ref([])
const complejos = ref([])
const cargando = ref(true)
let pedido = 0

async function cargar () {
  const actual = ++pedido // descarta respuestas viejas si el usuario sigue escribiendo
  cargando.value = true
  errorCarga.value = ''
  try {
    const lista = await listarCanchas({ deporte: deporte.value, complejoId: complejo.value, texto: texto.value })
    if (actual === pedido) canchas.value = lista
  } catch (e) {
    if (actual === pedido) errorCarga.value = e.message
  } finally {
    if (actual === pedido) cargando.value = false
  }
}

let espera = null
function actualizarDireccion () {
  // Mantiene filtros y orden en la dirección para poder compartir la búsqueda
  const query = { ...(texto.value && { texto: texto.value }), ...(deporte.value && { deporte: deporte.value }), ...(complejo.value && { complejo: complejo.value }), ...(fecha.value && { fecha: fecha.value }), ...(orden.value && { orden: orden.value }) }
  router.replace({ query })
}
watch([texto, deporte, complejo], () => {
  actualizarDireccion()
  clearTimeout(espera)
  espera = setTimeout(cargar, 250)
})
watch(orden, actualizarDireccion)

onMounted(async () => {
  try {
    const [d, c] = await Promise.all([listarDeportes(), listarComplejos()])
    deportes.value = d
    complejos.value = c
  } catch (e) {
    errorCarga.value = e.message
  }
  await cargar()
})

const titulo = computed(() => (cargando.value ? 'Buscando canchas…' : plural(canchas.value.length, 'cancha disponible', 'canchas disponibles')))

function limpiar () {
  texto.value = ''
  deporte.value = ''
  complejo.value = ''
}
</script>

<template>
  <div class="contenedor pagina">
    <div class="encabezado-pagina">
      <div>
        <h1>Canchas</h1>
        <p>Elegí una cancha para ver sus horarios libres<template v-if="fecha"> el {{ formatoFechaLarga(desdeClaveDia(fecha)).toLowerCase() }}</template>.</p>
      </div>
    </div>

    <FiltroCanchas
      v-model:texto="texto"
      v-model:deporte="deporte"
      v-model:complejo="complejo"
      :deportes="deportes"
      :complejos="complejos"
    />

    <div class="barra-resultados">
      <p class="conteo" aria-live="polite">{{ titulo }}</p>
      <BaseSelect v-model="orden" etiqueta="Ordenar por" ocultar-etiqueta :opciones="opcionesOrden" placeholder="Ordenar: por complejo" class="orden" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <SkeletonLoader v-if="cargando && !canchas.length" variante="tarjetas" :cantidad="6" />
    <div v-else-if="canchas.length" class="grilla" :class="{ atenuada: cargando }">
      <CanchaCard v-for="c in canchasOrdenadas" :key="c.id" :cancha="c" :fecha="fecha" />
    </div>
    <EmptyState
      v-else-if="!errorCarga"
      icono="search"
      titulo="No encontramos canchas con esos filtros"
      mensaje="Probá con otro deporte, otro complejo o borrá el texto de búsqueda."
    >
      <BaseButton variante="secundario" @click="limpiar">Limpiar filtros</BaseButton>
    </EmptyState>
  </div>
</template>

<style scoped>
.barra-resultados { display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap; margin: 18px 0 12px; }
.conteo { margin: 0; font-weight: 600; color: var(--texto-2); }
.orden { width: 240px; }
@media (max-width: 639px) { .orden { width: 100%; } }
.grilla { display: grid; gap: 22px; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); transition: opacity .15s; }
.atenuada { opacity: .55; }
</style>
