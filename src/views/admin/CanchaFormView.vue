<script setup>
// S16 · Formulario de cancha y horarios de apertura (RF15, RF16, CU03)
import { ref, reactive, computed, onMounted } from 'vue'
import { useRouter, onBeforeRouteLeave } from 'vue-router'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseCheckbox from '@/components/base/BaseCheckbox.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import { obtenerCancha, guardarCancha, listarComplejos } from '@/services/canchasService'
import { useToast } from '@/composables/useToast'
import { useConfirmacion } from '@/composables/useConfirmacion'
import { DEPORTES, TIPOS_PISO } from '@/data/constantes'
import { nombreDiaISO, deMinutos } from '@/utils/fechas'
import { requerido, numeroPositivo, numeroEntre, minLongitud, maxLongitud, validar } from '@/utils/validaciones'

const props = defineProps({ id: { type: String, default: '' } })
const router = useRouter()
const toast = useToast()
const { confirmar } = useConfirmacion()

const esNueva = computed(() => !props.id)
const cargando = ref(true)
const noExiste = ref(false)
const guardando = ref(false)
const guardado = ref(false)
const complejos = ref([])
const errores = ref({})
const erroresHorario = ref({})
const errorServidor = ref('')
const errorCarga = ref('')
let estabaActiva = true // para pedir confirmación al desactivar

const form = reactive({ id: null, complejo_id: '', nombre: '', deporte: '', tipo_piso: '', precio_hora: '', techada: false, descripcion: '', activa: true })
const horarios = ref([1, 2, 3, 4, 5, 6, 7].map((d) => ({ dia_semana: d, abierto: d <= 6, hora_apertura: '09:00', hora_cierre: '23:00' })))
let original = ''

// Apertura y cierre en punto o y media (restricción horarios_media_hora de la base)
const horas = Array.from({ length: 48 }, (_, i) => deMinutos(i * 30))
const instantanea = () => JSON.stringify({ form, horarios: horarios.value })
const hayCambios = computed(() => !guardado.value && instantanea() !== original)

onMounted(cargarDatos)

async function cargarDatos () {
  cargando.value = true
  errorCarga.value = ''
  try {
    await leerCancha()
  } catch (e) {
    errorCarga.value = e.message
  } finally {
    cargando.value = false
  }
}

async function leerCancha () {
  complejos.value = await listarComplejos({ incluirInactivos: true })
  if (props.id) {
    const c = await obtenerCancha(props.id)
    if (!c) { noExiste.value = true; return }
    estabaActiva = c.activa
    Object.assign(form, { ...c, precio_hora: String(c.precio_hora), descripcion: c.descripcion || '' })
    delete form.complejo
    delete form.horarios
    horarios.value = horarios.value.map((h) => {
      const x = c.horarios.find((y) => y.dia_semana === h.dia_semana)
      return x ? { ...h, abierto: true, hora_apertura: x.hora_apertura, hora_cierre: x.hora_cierre } : { ...h, abierto: false }
    })
  } else {
    form.complejo_id = complejos.value.find((c) => c.activo)?.id || ''
  }
  original = instantanea()
}

// Pide confirmación si se sale con cambios sin guardar
onBeforeRouteLeave(async () => {
  if (!hayCambios.value) return true
  return await confirmar({ titulo: '¿Salir sin guardar?', mensaje: 'Los cambios que hiciste en esta cancha se van a perder.', textoConfirmar: 'Salir sin guardar', textoCancelar: 'Seguir editando' })
})

const reglas = {
  complejo_id: [requerido('Elegí el complejo.')],
  nombre: [requerido('Ingresá el nombre.'), minLongitud(3), maxLongitud(60)],
  deporte: [requerido('Elegí el deporte.')],
  tipo_piso: [requerido('Elegí el tipo de piso.')],
  precio_hora: [requerido('Ingresá el precio por hora.'), numeroPositivo('Ingresá un precio mayor que cero.'), numeroEntre(1, 1000000, 'El precio por hora puede ser de hasta $ 1.000.000.')],
  descripcion: [maxLongitud(240)]
}

function validarHorarios () {
  const e = {}
  horarios.value.forEach((h) => {
    if (h.abierto && h.hora_cierre <= h.hora_apertura) e[h.dia_semana] = 'El cierre tiene que ser posterior a la apertura.'
  })
  erroresHorario.value = e
  return !Object.keys(e).length
}

const sinDiasAbiertos = computed(() => !horarios.value.some((h) => h.abierto))

async function guardar () {
  errorServidor.value = ''
  const r = validar(form, reglas)
  errores.value = r.errores
  const okHorarios = validarHorarios()
  if (!r.valido || !okHorarios) {
    requestAnimationFrame(() => document.querySelector('[aria-invalid="true"], .error-dia')?.scrollIntoView({ behavior: 'smooth', block: 'center' }))
    return
  }
  if (!esNueva.value && estabaActiva && !form.activa) {
    const ok = await confirmar({
      titulo: '¿Desactivar la cancha?',
      mensaje: 'Dejará de aparecer en el catálogo y no admitirá reservas nuevas. Su historial se conserva y podés volver a activarla.',
      textoConfirmar: 'Sí, desactivar'
    })
    if (!ok) return
  }
  guardando.value = true
  try {
    await guardarCancha({ ...form }, horarios.value)
    guardado.value = true
    toast.exito(esNueva.value ? 'Cancha creada' : 'Cambios guardados', sinDiasAbiertos.value ? 'Sin horarios cargados no se puede reservar.' : 'Ya aparece en el catálogo con sus horarios.')
    router.push({ name: 'admin-canchas' })
  } catch (e) {
    if (e.campo) errores.value = { ...errores.value, [e.campo]: e.message }
    else errorServidor.value = e.message
    if (e.campo === 'activa') errorServidor.value = e.message
  } finally {
    guardando.value = false
  }
}

function copiarLunes () {
  const lunes = horarios.value[0]
  horarios.value = horarios.value.map((h) => (h.dia_semana === 1 ? h : { ...h, abierto: lunes.abierto, hora_apertura: lunes.hora_apertura, hora_cierre: lunes.hora_cierre }))
}
</script>

<template>
  <div class="formulario-cancha">
    <nav class="migas" aria-label="Ubicación">
      <RouterLink :to="{ name: 'admin-panel' }">Panel</RouterLink> › <RouterLink :to="{ name: 'admin-canchas' }">Canchas</RouterLink> › {{ esNueva ? 'Nueva cancha' : 'Editar' }}
    </nav>
    <h1>{{ esNueva ? 'Nueva cancha' : `Editar ${form.nombre || 'cancha'}` }}</h1>

    <SkeletonLoader v-if="cargando" variante="texto" :cantidad="6" class="esqueleto" />

    <ErrorCarga v-else-if="errorCarga" :mensaje="errorCarga" @reintentar="cargarDatos" />

    <EmptyState v-else-if="noExiste" icono="search" titulo="No encontramos esa cancha">
      <BaseButton :to="{ name: 'admin-canchas' }">Volver al listado</BaseButton>
    </EmptyState>

    <form v-else novalidate @submit.prevent="guardar">
      <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" class="alerta" />

      <section class="tarjeta tarjeta-cuerpo">
        <h2 class="tarjeta-titulo">Datos de la cancha</h2>
        <div class="grilla-2">
          <BaseSelect v-model="form.complejo_id" etiqueta="Complejo" :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre + (c.activo ? '' : ' (inactivo)') }))" placeholder="Seleccionar" requerido :error="errores.complejo_id" />
          <BaseInput v-model="form.nombre" etiqueta="Nombre" placeholder="Por ejemplo, Fútbol 5 – Cancha 4" requerido :error="errores.nombre" />
          <BaseSelect v-model="form.deporte" etiqueta="Deporte" :opciones="DEPORTES" placeholder="Seleccionar" requerido :error="errores.deporte" />
          <BaseSelect v-model="form.tipo_piso" etiqueta="Tipo de piso" :opciones="TIPOS_PISO" placeholder="Seleccionar" requerido :error="errores.tipo_piso" />
          <BaseInput v-model="form.precio_hora" etiqueta="Precio por hora ($)" tipo="number" min="1" step="500" inputmode="numeric" requerido :error="errores.precio_hora" :ayuda="esNueva ? '' : 'Un cambio de precio no modifica las reservas ya hechas.'" />
          <div class="opciones">
            <span class="etiqueta">Opciones</span>
            <BaseCheckbox v-model="form.techada" etiqueta="Techada" />
            <BaseCheckbox v-model="form.activa" etiqueta="Activa (visible en el catálogo)" :error="errores.activa" />
          </div>
        </div>
        <BaseInput v-model="form.descripcion" etiqueta="Descripción (opcional)" multilinea maxlength="240" class="descripcion" :error="errores.descripcion" />
      </section>

      <section class="tarjeta tarjeta-cuerpo horarios">
        <div class="fila-espaciada envolver">
          <h2 class="tarjeta-titulo">Horarios de apertura</h2>
          <BaseButton variante="texto" tamano="sm" @click="copiarLunes">Copiar el lunes a todos los días</BaseButton>
        </div>
        <AlertBanner v-if="sinDiasAbiertos" tipo="aviso" titulo="La cancha no tiene días abiertos." class="alerta">
          Se puede guardar, pero no aparecerán turnos para reservar.
        </AlertBanner>
        <table class="tabla tabla-horarios">
          <caption class="oculto-visual">Horario de apertura por día</caption>
          <thead><tr><th scope="col">Día</th><th scope="col">Abierto</th><th scope="col">Apertura</th><th scope="col">Cierre</th></tr></thead>
          <tbody>
            <tr v-for="h in horarios" :key="h.dia_semana" :class="{ cerrado: !h.abierto }">
              <th scope="row">{{ nombreDiaISO(h.dia_semana) }}</th>
              <td>
                <label class="interruptor">
                  <input v-model="h.abierto" type="checkbox" :aria-label="`${nombreDiaISO(h.dia_semana)} abierto`">
                  <span>{{ h.abierto ? 'Abierto' : 'Cerrado' }}</span>
                </label>
              </td>
              <td>
                <select v-model="h.hora_apertura" class="hora" :disabled="!h.abierto" :aria-label="`Apertura del ${nombreDiaISO(h.dia_semana)}`">
                  <option v-for="x in horas" :key="x" :value="x">{{ x }}</option>
                </select>
              </td>
              <td>
                <select v-model="h.hora_cierre" class="hora" :class="{ invalida: erroresHorario[h.dia_semana] }" :disabled="!h.abierto" :aria-label="`Cierre del ${nombreDiaISO(h.dia_semana)}`">
                  <option v-for="x in horas" :key="x" :value="x">{{ x }}</option>
                </select>
                <p v-if="erroresHorario[h.dia_semana]" class="error-dia" role="alert">{{ erroresHorario[h.dia_semana] }}</p>
              </td>
            </tr>
          </tbody>
        </table>
      </section>

      <div class="acciones">
        <BaseButton variante="secundario" :to="{ name: 'admin-canchas' }">Cancelar</BaseButton>
        <BaseButton tipo="submit" :cargando="guardando" texto-cargando="Guardando…">{{ esNueva ? 'Crear cancha' : 'Guardar cambios' }}</BaseButton>
      </div>
    </form>
  </div>
</template>

<style scoped>
.formulario-cancha { max-width: 920px; }
h1 { margin-bottom: 16px; }
.esqueleto { margin-top: 16px; }
.alerta { margin-bottom: 14px; }
.opciones { display: flex; flex-direction: column; gap: 10px; }
.etiqueta { font-size: 13.5px; font-weight: 600; }
.descripcion { margin-top: 16px; }
.horarios { margin-top: 16px; }
.tabla-horarios th[scope=row] { font-weight: 600; text-align: left; padding: 9px 12px; border-bottom: 1px solid #edf1ee; }
.cerrado th, .cerrado td { color: var(--texto-2); }
.interruptor { display: inline-flex; align-items: center; gap: 8px; cursor: pointer; }
.interruptor input { width: 18px; height: 18px; accent-color: var(--verde); }
.hora { height: 38px; border: 1.5px solid var(--borde-fuerte); border-radius: var(--radio); padding: 0 8px; background: #fff; min-width: 96px; }
.hora:disabled { background: #eef1ef; color: #8a948e; }
.hora.invalida { border-color: var(--error); }
.error-dia { color: var(--error); font-size: 12.5px; margin: 4px 0 0; }
.acciones { display: flex; justify-content: flex-end; gap: 10px; margin-top: 16px; }
@media (max-width: 639px) {
  .tabla-horarios th[scope=col]:nth-child(2), .tabla-horarios td:nth-child(2) span { display: none; }
  .tabla-horarios td, .tabla-horarios th { padding: 8px 6px; }
  .hora { min-width: 0; width: 84px; }
  .acciones { flex-direction: column-reverse; }
  .acciones :deep(.btn) { width: 100%; }
}
</style>
