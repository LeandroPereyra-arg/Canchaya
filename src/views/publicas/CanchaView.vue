<script setup>
// S03 · Cancha y disponibilidad: datos de la cancha, calendario de turnos
// y resumen de la selección (RF05, CU01 pasos 1 a 4)
import { ref, computed, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import SelectorFecha from '@/components/canchas/SelectorFecha.vue'
import CalendarioTurnos from '@/components/canchas/CalendarioTurnos.vue'
import ResumenReserva from '@/components/reservas/ResumenReserva.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { useCambiosEnVivo } from '@/composables/useCambiosEnVivo'
import { obtenerCancha } from '@/services/canchasService'
import { obtenerTurnos } from '@/services/reservasService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { imagenCancha } from '@/assets/canchas'
import { claveDia, hoy, desdeClaveDia, diaSemanaISO, nombreDiaISO, seSuperponen } from '@/utils/fechas'
import { moneda } from '@/utils/formato'

const props = defineProps({ id: { type: String, required: true } })
const route = useRoute()
const router = useRouter()
const { estaLogueado, esCliente, esPersonal } = useSesion()
const toast = useToast()

const fechaInicial = route.query.fecha && route.query.fecha >= claveDia(hoy()) ? route.query.fecha : claveDia(hoy())
const fecha = ref(fechaInicial)
const cancha = ref(null)
const cargandoCancha = ref(true)
const turnos = ref([])
const abierto = ref(true)
const cargandoTurnos = ref(true)
const seleccion = ref(null)
const avisoOcupado = ref(route.query.aviso === 'ocupado')
const errorCarga = ref('')

const horarioDelDia = computed(() => cancha.value?.horarios.find((h) => h.dia_semana === diaSemanaISO(desdeClaveDia(fecha.value))))

let pedido = 0
/**
 * Trae los turnos del día. Con silenciosa = true (actualización automática)
 * no muestra el esqueleto de carga y conserva el horario elegido, salvo que
 * otra persona lo haya ocupado mientras tanto.
 */
async function cargarTurnos ({ silenciosa = false } = {}) {
  if (!cancha.value?.activa) return
  const actual = ++pedido // si el usuario cambia de día rápido, solo vale el último pedido
  if (!silenciosa) {
    cargandoTurnos.value = true
    seleccion.value = null
  }
  try {
    const r = await obtenerTurnos(props.id, fecha.value)
    if (actual !== pedido) return
    turnos.value = r.turnos
    abierto.value = r.abierto
    errorCarga.value = ''
    const elegido = seleccion.value
    if (elegido && r.turnos.some((t) => t.estado !== 'libre' && seSuperponen(t.inicio, t.fin, elegido.inicio, elegido.fin))) {
      seleccion.value = null
      toast.info('El horario que elegiste se acaba de ocupar', 'Elegí otro horario libre.')
    }
  } catch (e) {
    if (actual === pedido && !silenciosa) errorCarga.value = e.message
  } finally {
    if (actual === pedido) cargandoTurnos.value = false
  }
}

async function cargarTodo () {
  cargandoCancha.value = true
  errorCarga.value = ''
  try {
    cancha.value = await obtenerCancha(props.id)
  } catch (e) {
    errorCarga.value = e.message
  } finally {
    cargandoCancha.value = false
  }
  await cargarTurnos()
}

onMounted(cargarTodo)
watch(fecha, () => cargarTurnos())

// RF19 / RNF06: el calendario se actualiza solo para todos, también para los
// visitantes, con el aviso público de la base por cancha (Realtime Broadcast).
// La consulta cada 60 s queda como respaldo si se corta el canal.
useCambiosEnVivo({
  difusion: `turnos:${props.id}`,
  alCambiar: () => cargarTurnos({ silenciosa: true }),
  intervalo: 60000
})

function continuar () {
  const query = { cancha: props.id, inicio: seleccion.value.inicio, fin: seleccion.value.fin }
  if (!estaLogueado.value) {
    // CU01, A4: se pide ingresar y se vuelve al resumen sin perder la selección
    toast.info('Ingresá para confirmar', 'Guardamos el horario que elegiste.')
    router.push({ name: 'ingresar', query: { redirect: router.resolve({ name: 'confirmar-reserva', query }).fullPath } })
  } else if (esCliente.value) {
    router.push({ name: 'confirmar-reserva', query })
  } else if (esPersonal.value) {
    router.push({ name: 'nueva-reserva', query: { complejo: cancha.value.complejo_id, cancha: props.id, fecha: fecha.value, inicio: seleccion.value.inicio, fin: seleccion.value.fin } })
  }
}
</script>

<template>
  <div class="contenedor pagina">
    <SkeletonLoader v-if="cargandoCancha" variante="texto" :cantidad="4" />

    <ErrorCarga v-else-if="errorCarga && !cancha" :mensaje="errorCarga" @reintentar="cargarTodo" />

    <EmptyState v-else-if="!cancha" icono="search" titulo="No encontramos esa cancha" mensaje="Puede que el enlace esté mal escrito o que la cancha ya no exista.">
      <BaseButton :to="{ name: 'catalogo' }">Ver todas las canchas</BaseButton>
    </EmptyState>

    <EmptyState v-else-if="!cancha.activa" icono="lock" :titulo="`${cancha.nombre} no está disponible`" mensaje="La cancha está desactivada por el complejo y no admite reservas por ahora.">
      <BaseButton :to="{ name: 'catalogo' }">Ver otras canchas</BaseButton>
    </EmptyState>

    <template v-else>
      <nav class="migas" aria-label="Ubicación">
        <RouterLink :to="{ name: 'inicio' }">Inicio</RouterLink> › <RouterLink :to="{ name: 'catalogo' }">Canchas</RouterLink> › {{ cancha.nombre }}
      </nav>
      <h1>{{ cancha.nombre }}</h1>
      <p class="muted complejo"><BaseIcon nombre="building" :tamano="16" />Complejo {{ cancha.complejo.nombre }} · {{ cancha.complejo.direccion }}</p>

      <AlertBanner v-if="avisoOcupado" tipo="error" titulo="El horario elegido ya está ocupado." cerrable class="aviso" @cerrar="avisoOcupado = false">
        Otro cliente lo reservó hace un momento. Elegí otro horario.
      </AlertBanner>

      <div class="disposicion">
        <aside class="tarjeta info">
          <img :src="imagenCancha(cancha.deporte)" alt="" class="imagen">
          <div class="tarjeta-cuerpo">
            <div class="chips">
              <span class="chip">{{ cancha.deporte }}</span>
              <span class="chip">{{ cancha.tipo_piso }}</span>
              <span class="chip">{{ cancha.techada ? 'Techada' : 'Al aire libre' }}</span>
            </div>
            <ul class="datos">
              <li><BaseIcon nombre="money" :tamano="17" /><span><b class="precio">{{ moneda(cancha.precio_hora) }}</b> por hora</span></li>
              <li>
                <BaseIcon nombre="clock" :tamano="17" />
                <span v-if="horarioDelDia">{{ nombreDiaISO(horarioDelDia.dia_semana) }}: de {{ horarioDelDia.hora_apertura }} a {{ horarioDelDia.hora_cierre }}</span>
                <span v-else>Cerrado el día elegido</span>
              </li>
              <li><BaseIcon nombre="phone" :tamano="17" /><a :href="`tel:${cancha.complejo.telefono}`">{{ cancha.complejo.telefono }}</a></li>
              <li><BaseIcon nombre="pin" :tamano="17" />{{ cancha.complejo.direccion }}</li>
            </ul>
            <p v-if="cancha.descripcion" class="muted pequeno">{{ cancha.descripcion }}</p>
          </div>
        </aside>

        <section class="tarjeta tarjeta-cuerpo calendario" aria-labelledby="titulo-calendario">
          <h2 id="titulo-calendario" class="tarjeta-titulo">Elegí día y horario</h2>
          <SelectorFecha v-model="fecha" />
          <div class="separador" />
          <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" titulo="No pudimos cargar los horarios" @reintentar="cargarTurnos()" />
          <CalendarioTurnos v-model:seleccion="seleccion" :turnos="turnos" :abierto="abierto" :cargando="cargandoTurnos" />
        </section>

        <div class="lateral-resumen">
          <ResumenReserva
            :cancha="cancha"
            :seleccion="seleccion"
            :texto-boton="esPersonal ? 'Cargar como reserva manual' : 'Continuar'"
            fijo-en-movil
            @continuar="continuar"
          />
        </div>
      </div>
    </template>
  </div>
</template>

<style scoped>
h1 { margin-top: 2px; }
.complejo { display: flex; align-items: center; gap: 6px; margin: 4px 0 0; }
.aviso { margin-top: 16px; }
.disposicion { display: grid; gap: 20px; margin-top: 20px; grid-template-columns: 290px minmax(0, 1fr) 270px; align-items: start; }
.info { overflow: hidden; }
.imagen { width: 100%; height: 160px; object-fit: cover; }
.chips { display: flex; flex-wrap: wrap; gap: 6px; }
.datos { list-style: none; margin: 14px 0 10px; padding: 0; display: flex; flex-direction: column; gap: 8px; font-size: 14px; }
.datos li { display: flex; gap: 9px; align-items: flex-start; }
.datos li :deep(svg) { color: var(--verde); margin-top: 1px; }
.precio { font-size: 18px; }
.separador { height: 1px; background: var(--borde); margin: 16px 0; }
.lateral-resumen { position: sticky; top: 88px; }
@media (max-width: 1100px) {
  .disposicion { grid-template-columns: 260px minmax(0, 1fr); }
  .lateral-resumen { grid-column: 2; position: static; }
}
@media (max-width: 767px) {
  .disposicion { grid-template-columns: 1fr; gap: 14px; }
  .lateral-resumen { grid-column: auto; }
  .imagen { height: 150px; }
  .pagina { padding-bottom: 130px; }
}
</style>
