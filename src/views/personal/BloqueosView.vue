<script setup>
// S13 · Bloqueos de horario (RF17, CU02, RN10)
import { ref, reactive, computed, watch, onMounted } from 'vue'
import { useRoute } from 'vue-router'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseModal from '@/components/base/BaseModal.vue'
import BaseCheckbox from '@/components/base/BaseCheckbox.vue'
import DataTable from '@/components/panel/DataTable.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { useCarga } from '@/composables/useCarga'
import { useCambiosEnVivo } from '@/composables/useCambiosEnVivo'
import { listarBloqueos, crearBloqueo, eliminarBloqueo } from '@/services/bloqueosService'
import { listarCanchas, listarComplejos } from '@/services/canchasService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { useConfirmacion } from '@/composables/useConfirmacion'
import { MOTIVOS_BLOQUEO } from '@/data/constantes'
import { claveDia, hoy, combinar, deMinutos, formatoFechaCorta, formatoHora } from '@/utils/fechas'
import { requerido, validar } from '@/utils/validaciones'

const route = useRoute()
const { usuario, esAdmin } = useSesion()
const toast = useToast()
const { confirmar } = useConfirmacion()

const complejos = ref([])
const complejoId = ref(esAdmin.value ? '' : usuario.value.complejo_id)
const bloqueos = ref([])
const canchas = ref([])
const { cargando, error: errorCarga, ejecutar } = useCarga()
const quitando = ref('')
const motivoFiltro = ref('')
const incluirPasados = ref(false)

const columnas = [
  { clave: 'cancha', titulo: 'Cancha', ordenable: true, valor: (b) => b.cancha?.nombre },
  { clave: 'fecha', titulo: 'Fecha', ordenable: true, valor: (b) => new Date(b.inicio) },
  { clave: 'horario', titulo: 'Horario' },
  { clave: 'motivo', titulo: 'Motivo', ordenable: true, valor: (b) => MOTIVOS_BLOQUEO[b.motivo] },
  { clave: 'creado', titulo: 'Cargado por', ordenable: true, valor: (b) => b.creado_por_nombre },
  { clave: 'acciones', titulo: '', alinear: 'derecha' }
]

const filas = computed(() => bloqueos.value
  .filter((b) => !complejoId.value || b.cancha?.complejo_id === complejoId.value)
  .filter((b) => !motivoFiltro.value || b.motivo === motivoFiltro.value))

async function cargar ({ silenciosa = false } = {}) {
  await ejecutar(async (vigente) => {
    const lista = await listarBloqueos({ complejoId: esAdmin.value ? '' : complejoId.value, incluirPasados: incluirPasados.value })
    if (vigente()) bloqueos.value = lista
  }, { silenciosa })
}
watch(incluirPasados, () => cargar())
// Si otro encargado bloquea o quita una franja, la lista se actualiza sola
useCambiosEnVivo({ tablas: ['bloqueos'], alCambiar: () => cargar({ silenciosa: true }) })

onMounted(async () => {
  await ejecutar(async () => {
    const [c, k] = await Promise.all([listarComplejos(), listarCanchas()])
    complejos.value = c
    canchas.value = k
  })
  await cargar()
  if (route.query.nuevo) abrirFormulario()
})

// ---------- Formulario ----------
const abierto = ref(false)
const guardando = ref(false)
const errorServidor = ref('')
const afectadas = ref([])
const errores = ref({})
const form = reactive({ cancha_id: '', fecha: '', desde: '', hasta: '', motivo: 'mantenimiento', detalle: '' })

const canchasDisponibles = computed(() => canchas.value
  .filter((c) => !complejoId.value || c.complejo_id === complejoId.value)
  .map((c) => ({ valor: c.id, texto: esAdmin.value ? `${c.nombre} · ${c.complejo.nombre}` : c.nombre })))
const horas = Array.from({ length: 37 }, (_, i) => deMinutos(6 * 60 + i * 30)).map((h) => (h === '24:00' ? '23:59' : h))
const opcionesMotivo = Object.entries(MOTIVOS_BLOQUEO).map(([valor, texto]) => ({ valor, texto }))

function abrirFormulario () {
  const fechaQuery = typeof route.query.fecha === 'string' && route.query.fecha >= claveDia(hoy()) ? route.query.fecha : claveDia(hoy())
  Object.assign(form, { cancha_id: canchasDisponibles.value[0]?.valor || '', fecha: fechaQuery, desde: '', hasta: '', motivo: 'mantenimiento', detalle: '' })
  errores.value = {}
  errorServidor.value = ''
  afectadas.value = []
  abierto.value = true
}

const reglas = {
  cancha_id: [requerido('Elegí la cancha.')],
  fecha: [requerido('Elegí la fecha.'), (v) => (v && v < claveDia(hoy()) ? 'La fecha ya pasó.' : '')],
  desde: [requerido('Elegí la hora de inicio.')],
  hasta: [requerido('Elegí la hora de fin.'), (v, d) => (v && d.desde && v <= d.desde ? 'Tiene que ser posterior al inicio.' : '')],
  motivo: [requerido('Elegí el motivo.')],
  detalle: [(v, d) => (d.motivo === 'otro' && !String(v).trim() ? 'Contá brevemente el motivo.' : '')]
}

async function guardar () {
  errorServidor.value = ''
  afectadas.value = []
  const r = validar(form, reglas)
  errores.value = r.errores
  if (!r.valido) return
  guardando.value = true
  try {
    await crearBloqueo({
      cancha_id: form.cancha_id,
      inicio: combinar(form.fecha, form.desde).toISOString(),
      fin: combinar(form.fecha, form.hasta).toISOString(),
      motivo: form.motivo,
      detalle: form.detalle
    })
    abierto.value = false
    toast.exito('Horario bloqueado', 'La franja ya no se puede reservar.')
    await cargar()
  } catch (e) {
    if (e.campo) errores.value = { ...errores.value, [e.campo === 'inicio' ? 'desde' : e.campo === 'fin' ? 'hasta' : e.campo]: e.message }
    else errorServidor.value = e.message
    afectadas.value = e.reservas || []
  } finally {
    guardando.value = false
  }
}

async function quitar (b) {
  const ok = await confirmar({
    titulo: '¿Quitar el bloqueo?',
    mensaje: `${b.cancha.nombre} · ${formatoFechaCorta(b.inicio)} de ${formatoHora(b.inicio)} a ${formatoHora(b.fin)}. La franja vuelve a estar libre para reservar.`,
    textoConfirmar: 'Sí, quitar'
  })
  if (!ok) return
  quitando.value = b.id
  try {
    await eliminarBloqueo(b.id)
    toast.exito('Bloqueo quitado')
    await cargar()
  } catch (e) {
    toast.error('No se pudo quitar', e.message)
  } finally {
    quitando.value = ''
  }
}
</script>

<template>
  <div>
    <div class="encabezado-pagina">
      <div>
        <h1>Bloqueos</h1>
        <p>Franjas que no se pueden reservar por mantenimiento, torneos u otros motivos.</p>
      </div>
      <BaseButton icono="ban" @click="abrirFormulario">Nuevo bloqueo</BaseButton>
    </div>

    <div class="filtros">
      <BaseSelect v-if="esAdmin" v-model="complejoId" etiqueta="Complejo" :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre }))" placeholder="Todos los complejos" icono="building" />
      <BaseSelect v-model="motivoFiltro" etiqueta="Motivo" :opciones="opcionesMotivo" placeholder="Todos los motivos" />
      <BaseCheckbox v-model="incluirPasados" etiqueta="Incluir los que ya terminaron" class="pasados" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <DataTable :columnas="columnas" :filas="filas" :cargando="cargando" descripcion="Bloqueos" :orden-inicial="{ clave: 'fecha', direccion: incluirPasados ? 'desc' : 'asc' }">
      <template #celda-cancha="{ fila }"><strong>{{ fila.cancha.nombre }}</strong></template>
      <template #celda-fecha="{ fila }">{{ formatoFechaCorta(fila.inicio) }}</template>
      <template #celda-horario="{ fila }">{{ formatoHora(fila.inicio) }} – {{ formatoHora(fila.fin) }}</template>
      <template #celda-motivo="{ fila }">
        <span class="chip">{{ MOTIVOS_BLOQUEO[fila.motivo] }}</span>
        <span v-if="fila.detalle" class="muted pequeno detalle">{{ fila.detalle }}</span>
      </template>
      <template #celda-creado="{ fila }"><span class="muted">{{ fila.creado_por_nombre }}</span></template>
      <template #celda-acciones="{ fila }">
        <BaseButton
          v-if="new Date(fila.inicio) > new Date()"
          variante="texto"
          tamano="sm"
          icono="trash"
          class="quitar"
          :cargando="quitando === fila.id"
          @click="quitar(fila)"
        >
          Quitar
        </BaseButton>
        <span v-else class="muted pequeno">{{ new Date(fila.fin) > new Date() ? 'En curso' : 'Terminado' }}</span>
      </template>
      <template #vacio>
        <EmptyState icono="ban" titulo="No hay bloqueos vigentes" mensaje="Todas las canchas están disponibles según su horario de apertura.">
          <BaseButton variante="secundario" icono="plus" @click="abrirFormulario">Bloquear un horario</BaseButton>
        </EmptyState>
      </template>
    </DataTable>

    <BaseModal :abierto="abierto" titulo="Bloquear horario" ancho="520px" @cerrar="abierto = false">
      <form class="pila" novalidate @submit.prevent="guardar">
        <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor">
          <ul v-if="afectadas.length" class="afectadas">
            <li v-for="r in afectadas" :key="r.id">
              <RouterLink :to="{ name: 'detalle-reserva', params: { id: r.id } }">{{ formatoHora(r.inicio) }}–{{ formatoHora(r.fin) }} · {{ r.titular }} ({{ r.telefono_titular }})</RouterLink>
            </li>
          </ul>
        </AlertBanner>
        <BaseSelect v-model="form.cancha_id" etiqueta="Cancha" :opciones="canchasDisponibles" requerido :error="errores.cancha_id" />
        <BaseInput v-model="form.fecha" etiqueta="Fecha" tipo="date" :min="claveDia(hoy())" requerido :error="errores.fecha" />
        <div class="grilla-2">
          <BaseSelect v-model="form.desde" etiqueta="Desde" :opciones="horas" placeholder="--:--" requerido :error="errores.desde" />
          <BaseSelect v-model="form.hasta" etiqueta="Hasta" :opciones="horas" placeholder="--:--" requerido :error="errores.hasta" />
        </div>
        <BaseSelect v-model="form.motivo" etiqueta="Motivo" :opciones="opcionesMotivo" requerido :error="errores.motivo" />
        <BaseInput
          v-model="form.detalle"
          :etiqueta="form.motivo === 'otro' ? 'Detalle' : 'Detalle (opcional)'"
          :requerido="form.motivo === 'otro'"
          placeholder="Por ejemplo: cambio de red"
          maxlength="120"
          :error="errores.detalle"
        />
        <div class="acciones">
          <BaseButton variante="secundario" @click="abierto = false">Cancelar</BaseButton>
          <BaseButton tipo="submit" icono="ban" :cargando="guardando" texto-cargando="Guardando…">Bloquear</BaseButton>
        </div>
      </form>
    </BaseModal>
  </div>
</template>

<style scoped>
.filtros { display: flex; flex-wrap: wrap; gap: 12px; align-items: end; margin-bottom: 14px; }
.filtros > :deep(.campo) { width: 260px; }
.pasados { padding-bottom: 10px; }
.detalle { display: block; margin-top: 3px; }
.quitar { color: var(--error); }
.afectadas { margin: 6px 0 0; padding-left: 18px; }
.afectadas a { color: inherit; text-decoration: underline; }
.acciones { display: flex; justify-content: flex-end; gap: 10px; }
@media (max-width: 639px) {
  .acciones { flex-direction: column-reverse; }
  .acciones :deep(.btn) { width: 100%; }
}
</style>
