<script setup>
// S01 · Inicio: presentación, buscador y canchas con turnos libres hoy
import { ref, reactive, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import CanchaCard from '@/components/canchas/CanchaCard.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import { listarCanchas, listarComplejos, listarDeportes } from '@/services/canchasService'
import { obtenerTurnos } from '@/services/reservasService'
import { claveDia, hoy } from '@/utils/fechas'
import { plural } from '@/utils/formato'

const router = useRouter()
const busqueda = reactive({ deporte: '', complejo: '', fecha: claveDia(hoy()) })
const deportes = ref([])
const complejos = ref([])
const canchas = ref([])
const destacadas = ref([])
const cargando = ref(true)

const pasos = [
  { icono: 'field', titulo: 'Elegí la cancha', texto: 'Filtrá por deporte y complejo.' },
  { icono: 'clock', titulo: 'Elegí el horario', texto: 'Ves al instante qué turnos están libres.' },
  { icono: 'check-circle', titulo: 'Confirmá', texto: 'Tu reserva queda registrada y la ves en Mis reservas.' }
]

const opcionesComplejo = computed(() => complejos.value.map((c) => ({ valor: c.id, texto: c.nombre })))
const resumen = computed(() => `${plural(complejos.value.length, 'complejo')} · ${plural(canchas.value.length, 'cancha')} · reservas las 24 horas`)

onMounted(async () => {
  try {
    const [d, c, k] = await Promise.all([listarDeportes(), listarComplejos(), listarCanchas()])
    deportes.value = d
    complejos.value = c
    canchas.value = k
    destacadas.value = await buscarDestacadas(k)
  } catch {
    // La portada se muestra igual: el buscador y los pasos no dependen de estos datos
  } finally {
    cargando.value = false
  }
})

/**
 * Próximo turno libre de hoy de hasta tres canchas. Se consulta de a tres
 * canchas y se corta apenas se encuentran tres con lugar, en vez de pedir los
 * turnos de todas las canchas (menos consultas a la base).
 */
async function buscarDestacadas (lista) {
  const hoyClave = claveDia(hoy())
  const elegidas = []
  for (let i = 0; i < lista.length && elegidas.length < 3; i += 3) {
    const tanda = await Promise.all(lista.slice(i, i + 3).map(async (cancha) => {
      const { turnos } = await obtenerTurnos(cancha.id, hoyClave)
      const libre = turnos.find((t) => t.estado === 'libre')
      return libre ? { cancha, libre: `Libre ${libre.hora}` } : null
    }))
    elegidas.push(...tanda.filter(Boolean))
  }
  return elegidas.slice(0, 3)
}

function buscar () {
  const query = {}
  if (busqueda.deporte) query.deporte = busqueda.deporte
  if (busqueda.complejo) query.complejo = busqueda.complejo
  if (busqueda.fecha) query.fecha = busqueda.fecha
  router.push({ name: 'catalogo', query })
}
</script>

<template>
  <div>
    <section class="hero">
      <svg class="lineas" viewBox="0 0 520 340" aria-hidden="true">
        <g fill="none" stroke="#B7E34A" stroke-width="3">
          <rect x="10" y="10" width="500" height="320" rx="6" /><path d="M260 10v320" /><circle cx="260" cy="170" r="54" />
          <rect x="10" y="100" width="70" height="140" /><rect x="440" y="100" width="70" height="140" />
        </g>
      </svg>
      <div class="contenedor interior">
        <span class="etiqueta-hero"><BaseIcon nombre="sun" :tamano="14" />{{ deportes.length ? deportes.join(' · ') : 'Fútbol · Pádel · Tenis' }}</span>
        <h1>Reservá tu cancha en minutos</h1>
        <p class="bajada">Mirá los horarios libres en tiempo real y asegurá tu turno sin llamar ni esperar respuesta por WhatsApp.</p>

        <form class="tarjeta buscador" @submit.prevent="buscar">
          <BaseSelect v-model="busqueda.deporte" etiqueta="Deporte" :opciones="deportes" placeholder="Todos" icono="field" />
          <BaseSelect v-model="busqueda.complejo" etiqueta="Complejo" :opciones="opcionesComplejo" placeholder="Todos los complejos" icono="building" />
          <BaseInput v-model="busqueda.fecha" etiqueta="Fecha" tipo="date" :min="claveDia(hoy())" />
          <BaseButton tipo="submit" icono="search">Buscar horarios</BaseButton>
        </form>
        <p class="resumen">{{ resumen }}</p>
      </div>
    </section>

    <section class="contenedor seccion">
      <div class="fila-espaciada">
        <h2>Canchas con turnos libres hoy</h2>
        <RouterLink :to="{ name: 'catalogo' }" class="ver-todas">Ver todas <BaseIcon nombre="chevron-right" :tamano="16" /></RouterLink>
      </div>
      <SkeletonLoader v-if="cargando" variante="tarjetas" :cantidad="3" class="grilla-canchas" />
      <div v-else-if="destacadas.length" class="grilla-canchas">
        <CanchaCard v-for="d in destacadas" :key="d.cancha.id" :cancha="d.cancha" :proximo-libre="d.libre" />
      </div>
      <EmptyState v-else icono="calendar" titulo="Hoy ya no quedan turnos libres" mensaje="Probá buscar para mañana o los próximos días.">
        <BaseButton :to="{ name: 'catalogo' }" variante="secundario">Ver todas las canchas</BaseButton>
      </EmptyState>
    </section>

    <section id="como-funciona" class="contenedor seccion">
      <h2>Cómo funciona</h2>
      <ol class="pasos">
        <li v-for="(p, i) in pasos" :key="p.titulo">
          <span class="circulo"><BaseIcon :nombre="p.icono" :tamano="22" /></span>
          <div><strong>{{ i + 1 }}. {{ p.titulo }}</strong><p class="muted">{{ p.texto }}</p></div>
        </li>
      </ol>
    </section>
  </div>
</template>

<style scoped>
.hero {
  position: relative; overflow: hidden; color: #fff; padding: 52px 0 40px;
  background-color: var(--pizarra);
  background-image: linear-gradient(90deg, #0f2a3d 45%, rgba(15, 42, 61, .8)), repeating-linear-gradient(90deg, #14532d 0 60px, #166534 60px 120px);
}
.lineas { position: absolute; right: 30px; top: 24px; width: 520px; opacity: .3; pointer-events: none; }
.interior { position: relative; }
.etiqueta-hero { display: inline-flex; align-items: center; gap: 6px; background: var(--lima); color: var(--pizarra); font-size: 12.5px; font-weight: 600; padding: 3px 10px; border-radius: 999px; }
h1 { color: #fff; font-size: clamp(32px, 5vw, 46px); margin-top: 14px; max-width: 640px; line-height: 1.1; }
.bajada { color: #c9d6df; font-size: 17px; max-width: 560px; margin-top: 12px; }
.buscador {
  margin-top: 26px; padding: 18px; max-width: 940px; color: var(--texto);
  display: grid; gap: 14px; grid-template-columns: 1fr 1.2fr 1fr auto; align-items: end;
  border: 0; box-shadow: 0 10px 30px rgba(0, 0, 0, .25);
}
.resumen { color: var(--pizarra-suave); font-size: 13.5px; margin: 14px 0 0; }
.seccion { padding-top: 34px; }
.seccion h2 { margin-bottom: 16px; }
.ver-todas { display: inline-flex; align-items: center; gap: 2px; margin-bottom: 16px; }
.grilla-canchas { display: grid; gap: 22px; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); }
.pasos { list-style: none; padding: 0; margin: 0 0 40px; display: grid; gap: 22px; grid-template-columns: repeat(3, 1fr); }
.pasos li { display: flex; gap: 14px; align-items: flex-start; }
.pasos p { margin: 2px 0 0; font-size: 14px; }
.circulo { width: 46px; height: 46px; border-radius: 50%; background: var(--verde-claro); color: var(--verde); display: flex; align-items: center; justify-content: center; flex: none; }
@media (max-width: 1023px) {
  .buscador { grid-template-columns: 1fr 1fr; }
  .lineas { display: none; }
}
@media (max-width: 639px) {
  .hero { padding: 32px 0 28px; }
  .buscador { grid-template-columns: 1fr; }
  .pasos { grid-template-columns: 1fr; }
}
</style>
