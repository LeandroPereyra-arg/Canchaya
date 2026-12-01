<script setup>
// S12 · Nueva reserva manual (RF12, P06). Usa el mismo calendario que el cliente
// para aplicar las mismas validaciones (RN01, RN02). Nace Confirmada (RN11).
import { ref, reactive, computed, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import SelectorFecha from '@/components/canchas/SelectorFecha.vue'
import CalendarioTurnos from '@/components/canchas/CalendarioTurnos.vue'
import ResumenReserva from '@/components/reservas/ResumenReserva.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import { useCambiosEnVivo } from '@/composables/useCambiosEnVivo'
import { listarCanchas, listarComplejos } from '@/services/canchasService'
import { obtenerTurnos, crearReserva } from '@/services/reservasService'
import { listarClientes } from '@/services/usuariosService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { claveDia, hoy, formatoFechaCorta, formatoHora, seSuperponen } from '@/utils/fechas'
import { requerido, telefono, minLongitud, validar } from '@/utils/validaciones'

const route = useRoute()
const router = useRouter()
const { usuario, esAdmin } = useSesion()
const toast = useToast()

const q = route.query
const complejos = ref([])
const complejoId = ref(esAdmin.value ? (q.complejo || '') : usuario.value.complejo_id)
const canchas = ref([])
const canchaId = ref(q.cancha || '')
const fecha = ref(typeof q.fecha === 'string' && q.fecha >= claveDia(hoy()) ? q.fecha : claveDia(hoy()))
const turnos = ref([])
const abierto = ref(true)
const cargandoTurnos = ref(false)
const seleccion = ref(null)
let preseleccion = q.inicio && q.fin ? { inicio: q.inicio, fin: q.fin } : null

const modo = ref('contacto') // 'contacto' (sin cuenta) o 'cliente' (con cuenta)
const clientes = ref([])
const datos = reactive({ cliente_id: '', nombre_contacto: '', telefono_contacto: '', observaciones: '' })
const errores = ref({})
const errorServidor = ref('')
const guardando = ref(false)

const cancha = computed(() => canchas.value.find((c) => c.id === canchaId.value) || null)
const opcionesCanchas = computed(() => canchas.value.map((c) => ({ valor: c.id, texto: c.nombre })))
const opcionesClientes = computed(() => clientes.value.map((c) => ({ valor: c.id, texto: `${c.nombre} · ${c.telefono}` })))

async function cargarCanchas () {
  canchas.value = await listarCanchas({ complejoId: complejoId.value })
  if (!canchas.value.some((c) => c.id === canchaId.value)) canchaId.value = canchas.value[0]?.id || ''
}

let pedido = 0
async function cargarTurnos ({ silenciosa = false } = {}) {
  if (!canchaId.value) return
  const actual = ++pedido // si hay pedidos superpuestos, solo vale el último
  if (!silenciosa) {
    cargandoTurnos.value = true
    seleccion.value = null
  }
  let r
  try {
    r = await obtenerTurnos(canchaId.value, fecha.value)
  } catch (e) {
    if (actual === pedido) { cargandoTurnos.value = false; if (!silenciosa) errorServidor.value = e.message }
    return
  }
  if (actual !== pedido) return
  turnos.value = r.turnos
  abierto.value = r.abierto
  cargandoTurnos.value = false
  if (silenciosa) {
    // Actualización automática: si alguien ocupó el horario elegido, se avisa
    const elegido = seleccion.value
    if (elegido && r.turnos.some((t) => t.estado !== 'libre' && seSuperponen(t.inicio, t.fin, elegido.inicio, elegido.fin))) {
      seleccion.value = null
      errorServidor.value = 'El horario elegido se acaba de ocupar. Elegí otro.'
    }
    return
  }
  // Horario que venía elegido desde la pantalla de la cancha
  // (solo si es la misma cancha: un encargado no puede cargar reservas de otro complejo)
  if (preseleccion && canchaId.value === q.cancha && claveDia(preseleccion.inicio) === fecha.value) seleccion.value = preseleccion
  preseleccion = null
}

onMounted(async () => {
  const [c, u] = await Promise.all([listarComplejos(), listarClientes()])
  complejos.value = c
  clientes.value = u // solo clientes activos (función buscar_clientes de la base)
  if (!complejoId.value) {
    complejoId.value = c[0]?.id || '' // el watch de complejoId carga canchas y turnos
    return
  }
  await cargarCanchas()
  await cargarTurnos()
})

watch(complejoId, async () => { await cargarCanchas(); await cargarTurnos() })
watch([canchaId, fecha], () => cargarTurnos())
// RF19: si un cliente reserva en línea mientras se carga la reserva manual, el calendario se actualiza
useCambiosEnVivo({ tablas: ['reservas', 'bloqueos'], alCambiar: () => cargarTurnos({ silenciosa: true }), intervalo: 30000 })

const reglas = computed(() => modo.value === 'cliente'
  ? { cliente_id: [requerido('Elegí el cliente.')] }
  : {
      nombre_contacto: [requerido('Ingresá el nombre de quien reserva.'), minLongitud(3, 'Escribí el nombre completo.')],
      telefono_contacto: [requerido('Ingresá un teléfono de contacto.'), telefono()]
    })

async function guardar () {
  errorServidor.value = ''
  const r = validar(datos, reglas.value)
  errores.value = r.errores
  if (!seleccion.value) { errorServidor.value = 'Elegí un horario libre en el calendario.'; return }
  if (!r.valido) return
  guardando.value = true
  try {
    const reserva = await crearReserva({
      cancha_id: canchaId.value,
      inicio: seleccion.value.inicio,
      fin: seleccion.value.fin,
      cliente_id: modo.value === 'cliente' ? datos.cliente_id : null,
      nombre_contacto: datos.nombre_contacto,
      telefono_contacto: datos.telefono_contacto,
      observaciones: datos.observaciones
    }) // la base la crea Confirmada y registra quién la cargó (RN11)
    toast.exito('Reserva cargada', `${reserva.titular} · ${formatoFechaCorta(reserva.inicio)} ${formatoHora(reserva.inicio)}–${formatoHora(reserva.fin)}`)
    router.push({ name: 'agenda', query: { fecha: claveDia(reserva.inicio), ...(esAdmin.value && { complejo: complejoId.value }) } })
  } catch (e) {
    errorServidor.value = e.message
    if (e.codigo === 'HORARIO_OCUPADO') await cargarTurnos({ silenciosa: true })
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <div>
    <nav class="migas" aria-label="Ubicación"><RouterLink :to="{ name: 'agenda', query: { fecha } }">‹ Agenda</RouterLink></nav>
    <div class="encabezado-pagina">
      <div>
        <h1>Nueva reserva manual</h1>
        <p>Para quien llama o se acerca al complejo. Queda confirmada al guardarla.</p>
      </div>
    </div>

    <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" class="alerta" />

    <div class="disposicion">
      <section class="tarjeta tarjeta-cuerpo">
        <h2 class="tarjeta-titulo">1. Cancha, día y horario</h2>
        <div class="grilla-2">
          <BaseSelect
            v-if="esAdmin"
            v-model="complejoId"
            etiqueta="Complejo"
            :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre }))"
            icono="building"
          />
          <BaseSelect v-model="canchaId" etiqueta="Cancha" :opciones="opcionesCanchas" icono="field" requerido />
        </div>
        <SelectorFecha v-model="fecha" class="selector" />
        <CalendarioTurnos v-model:seleccion="seleccion" :turnos="turnos" :abierto="abierto" :cargando="cargandoTurnos" />
      </section>

      <div class="columna-derecha">
        <form class="tarjeta tarjeta-cuerpo pila" novalidate @submit.prevent="guardar">
          <h2 class="tarjeta-titulo">2. ¿A nombre de quién?</h2>
          <div class="segmentado" role="radiogroup" aria-label="Tipo de titular">
            <button type="button" role="radio" :aria-checked="modo === 'contacto' ? 'true' : 'false'" :class="{ activo: modo === 'contacto' }" @click="modo = 'contacto'; errores = {}">Sin cuenta</button>
            <button type="button" role="radio" :aria-checked="modo === 'cliente' ? 'true' : 'false'" :class="{ activo: modo === 'cliente' }" @click="modo = 'cliente'; errores = {}">Cliente registrado</button>
          </div>
          <template v-if="modo === 'contacto'">
            <BaseInput v-model="datos.nombre_contacto" etiqueta="Nombre" placeholder="Nombre y apellido o equipo" requerido :error="errores.nombre_contacto" />
            <BaseInput v-model="datos.telefono_contacto" etiqueta="Teléfono" tipo="tel" inputmode="tel" placeholder="11 5555-0142" requerido :error="errores.telefono_contacto" />
          </template>
          <BaseSelect v-else v-model="datos.cliente_id" etiqueta="Cliente" :opciones="opcionesClientes" placeholder="Elegí un cliente" requerido :error="errores.cliente_id" />
          <BaseInput v-model="datos.observaciones" etiqueta="Observaciones (opcional)" multilinea maxlength="300" />
          <button type="submit" class="oculto-visual" tabindex="-1">Guardar</button>
        </form>
        <ResumenReserva :cancha="cancha" :seleccion="seleccion" texto-boton="Guardar reserva" :cargando="guardando" :mostrar-politica="false" fijo-en-movil @continuar="guardar" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.alerta { margin-bottom: 14px; }
.disposicion { display: grid; grid-template-columns: minmax(0, 1fr) 330px; gap: 18px; align-items: start; }
.selector { margin: 16px 0; }
.columna-derecha { display: flex; flex-direction: column; gap: 14px; }
.segmentado { display: grid; grid-template-columns: 1fr 1fr; border: 1.5px solid var(--borde-fuerte); border-radius: var(--radio); overflow: hidden; }
.segmentado button { border: 0; background: #fff; padding: 10px; font-weight: 600; color: var(--texto-2); }
.segmentado button + button { border-left: 1.5px solid var(--borde-fuerte); }
.segmentado .activo { background: var(--pizarra); color: #fff; }
@media (max-width: 1023px) { .disposicion { grid-template-columns: 1fr; } }
@media (max-width: 767px) { .disposicion { padding-bottom: 110px; } }
</style>
