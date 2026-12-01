<script setup>
// S15 · Complejos (RF14, versión 1.1): alta, modificación y baja lógica
import { ref, reactive, computed, onMounted } from 'vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseCheckbox from '@/components/base/BaseCheckbox.vue'
import BaseModal from '@/components/base/BaseModal.vue'
import DataTable from '@/components/panel/DataTable.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { listarComplejos, guardarComplejo, listarCanchas } from '@/services/canchasService'
import { useToast } from '@/composables/useToast'
import { useConfirmacion } from '@/composables/useConfirmacion'
import { useCarga } from '@/composables/useCarga'
import { normalizar } from '@/utils/formato'
import { requerido, telefono, email, minLongitud, maxLongitud, validar } from '@/utils/validaciones'
import { SENA_PORCENTAJES, SENA_PLAZOS } from '@/data/constantes'

const toast = useToast()
const { confirmar } = useConfirmacion()

const complejos = ref([])
const canchasPorComplejo = ref({})
const { cargando, error: errorCarga, ejecutar } = useCarga()
const texto = ref('')
const estado = ref('')

// Búsqueda por nombre, dirección o teléfono y filtro por estado
const filtrados = computed(() => complejos.value
  .filter((c) => !estado.value || (estado.value === 'activo') === c.activo)
  .filter((c) => !texto.value || normalizar(`${c.nombre} ${c.direccion} ${c.telefono}`).includes(normalizar(texto.value)))
  .map((c) => ({ ...c, canchas: canchasPorComplejo.value[c.id] || 0 })))

const columnas = [
  { clave: 'nombre', titulo: 'Complejo', ordenable: true },
  { clave: 'direccion', titulo: 'Dirección', ordenable: true },
  { clave: 'telefono', titulo: 'Teléfono' },
  { clave: 'canchas', titulo: 'Canchas', alinear: 'derecha', ordenable: true },
  { clave: 'sena_porcentaje', titulo: 'Seña', alinear: 'derecha', ordenable: true },
  { clave: 'activo', titulo: 'Estado', ordenable: true },
  { clave: 'acciones', titulo: '', alinear: 'derecha' }
]

async function cargar () {
  await ejecutar(async () => {
    const [c, k] = await Promise.all([listarComplejos({ incluirInactivos: true }), listarCanchas({ incluirInactivas: true })])
    complejos.value = c
    canchasPorComplejo.value = k.reduce((m, x) => ({ ...m, [x.complejo_id]: (m[x.complejo_id] || 0) + 1 }), {})
  })
}
onMounted(cargar)

// ---------- Formulario ----------
const abierto = ref(false)
const guardando = ref(false)
const errores = ref({})
const errorServidor = ref('')
const vacio = () => ({ id: null, nombre: '', direccion: '', telefono: '', correo: '', activo: true, sena_porcentaje: '0', sena_plazo_min: '120', pago_alias: '', pago_titular: '', pago_link: '' })
const form = reactive(vacio())
// Seña anticipada (script 09)
const opcionesPorcentaje = SENA_PORCENTAJES.map((n) => ({ valor: String(n), texto: n ? `${n} % del turno` : 'No pedir seña' }))
const opcionesPlazo = SENA_PLAZOS.map((p) => ({ valor: String(p.valor), texto: p.texto }))
const pideSena = computed(() => Number(form.sena_porcentaje) > 0)
const reglas = {
  nombre: [requerido('Ingresá el nombre.'), minLongitud(3), maxLongitud(80)],
  direccion: [requerido('Ingresá la dirección.'), minLongitud(5, 'Escribí calle, número y localidad.'), maxLongitud(120)],
  telefono: [requerido('Ingresá el teléfono.'), telefono()],
  correo: [email()],
  pago_alias: [maxLongitud(60), (v, d) => (Number(d.sena_porcentaje) > 0 && !String(v || '').trim() && !String(d.pago_link || '').trim() ? 'Para pedir seña, cargá el alias o CBU, o un link de pago.' : '')],
  pago_titular: [maxLongitud(80)],
  pago_link: [maxLongitud(300), (v) => (v && !/^https:\/\/\S+$/.test(v.trim()) ? 'El link tiene que empezar con https://' : '')]
}

function abrir (c = null) {
  Object.assign(form, c
    ? { ...c, correo: c.correo || '', sena_porcentaje: String(c.sena_porcentaje ?? 0), sena_plazo_min: String(c.sena_plazo_min ?? 120), pago_alias: c.pago_alias || '', pago_titular: c.pago_titular || '', pago_link: c.pago_link || '' }
    : vacio())
  errores.value = {}
  errorServidor.value = ''
  abierto.value = true
}

async function guardar () {
  errorServidor.value = ''
  const r = validar(form, reglas)
  errores.value = r.errores
  if (!r.valido) return
  // Nombre repetido: se avisa antes de enviar (la base también lo impide)
  const repetido = complejos.value.find((c) => c.id !== form.id && normalizar(c.nombre) === normalizar(form.nombre))
  if (repetido) { errores.value = { nombre: 'Ya existe un complejo con ese nombre.' }; return }
  if (form.id && !form.activo && complejos.value.find((c) => c.id === form.id)?.activo) {
    const ok = await confirmar({ titulo: '¿Dar de baja el complejo?', mensaje: 'Sus canchas dejarán de aparecer en el catálogo. Podés volver a activarlo después.', textoConfirmar: 'Sí, dar de baja' })
    if (!ok) return
  }
  guardando.value = true
  try {
    await guardarComplejo({ ...form })
    abierto.value = false
    toast.exito(form.id ? 'Cambios guardados' : 'Complejo creado')
    await cargar()
  } catch (e) {
    if (e.campo) errores.value = { ...errores.value, [e.campo]: e.message }
    else errorServidor.value = e.message
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <div>
    <div class="encabezado-pagina">
      <div>
        <h1>Complejos</h1>
        <p>Lugares físicos que agrupan canchas y encargados.</p>
      </div>
      <BaseButton icono="plus" @click="abrir()">Nuevo complejo</BaseButton>
    </div>

    <div class="filtros">
      <BaseInput v-model="texto" etiqueta="Buscar" tipo="search" icono="search" placeholder="Nombre, dirección o teléfono" />
      <BaseSelect v-model="estado" etiqueta="Estado" :opciones="[{ valor: 'activo', texto: 'Activos' }, { valor: 'inactivo', texto: 'Dados de baja' }]" placeholder="Todos" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <DataTable :columnas="columnas" :filas="filtrados" :cargando="cargando" descripcion="Complejos" :orden-inicial="{ clave: 'nombre', direccion: 'asc' }">
      <template #celda-nombre="{ fila }"><strong>{{ fila.nombre }}</strong><span v-if="fila.correo" class="muted pequeno bloque">{{ fila.correo }}</span></template>
      <template #celda-sena_porcentaje="{ valor }">{{ valor ? `${valor} %` : 'No' }}</template>
      <template #celda-activo="{ valor }">
        <span class="estado" :class="valor ? 'activo' : 'inactivo'">{{ valor ? 'Activo' : 'Dado de baja' }}</span>
      </template>
      <template #celda-acciones="{ fila }">
        <BaseButton variante="texto" tamano="sm" icono="edit" @click="abrir(fila)">Editar</BaseButton>
      </template>
      <template #vacio>
        <EmptyState v-if="complejos.length" icono="search" titulo="Ningún complejo coincide con la búsqueda" compacto />
        <EmptyState v-else icono="building" titulo="Todavía no hay complejos" mensaje="Creá el primero para poder cargar sus canchas." />
      </template>
    </DataTable>

    <BaseModal :abierto="abierto" :titulo="form.id ? 'Editar complejo' : 'Nuevo complejo'" @cerrar="abierto = false">
      <form class="pila" novalidate @submit.prevent="guardar">
        <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" />
        <BaseInput v-model="form.nombre" etiqueta="Nombre" requerido :error="errores.nombre" />
        <BaseInput v-model="form.direccion" etiqueta="Dirección" placeholder="Calle, número y localidad" requerido :error="errores.direccion" />
        <div class="grilla-2">
          <BaseInput v-model="form.telefono" etiqueta="Teléfono" tipo="tel" requerido :error="errores.telefono" />
          <BaseInput v-model="form.correo" etiqueta="Correo (opcional)" tipo="email" :error="errores.correo" />
        </div>
        <fieldset class="grupo-sena">
          <legend>Seña para reservas en línea</legend>
          <p class="muted pequeno">Para evitar turnos reservados a los que nadie va: el cliente paga una parte antes y, si no lo hace a tiempo, la reserva se cancela sola.</p>
          <div class="grilla-2">
            <BaseSelect v-model="form.sena_porcentaje" etiqueta="Seña" :opciones="opcionesPorcentaje" :error="errores.sena_porcentaje" />
            <BaseSelect v-if="pideSena" v-model="form.sena_plazo_min" etiqueta="Plazo para pagarla" :opciones="opcionesPlazo" />
          </div>
          <template v-if="pideSena">
            <div class="grilla-2">
              <BaseInput v-model="form.pago_alias" etiqueta="Alias o CBU/CVU" placeholder="Por ejemplo, mi.complejo.mp" :error="errores.pago_alias" />
              <BaseInput v-model="form.pago_titular" etiqueta="Titular de la cuenta" :error="errores.pago_titular" />
            </div>
            <BaseInput v-model="form.pago_link" etiqueta="Link de pago de Mercado Pago (opcional)" tipo="url" placeholder="https://link.mercadopago.com.ar/…" :error="errores.pago_link" />
          </template>
        </fieldset>
        <BaseCheckbox v-if="form.id" v-model="form.activo" etiqueta="Complejo activo (visible en el catálogo)" />
        <div class="acciones">
          <BaseButton variante="secundario" @click="abierto = false">Cancelar</BaseButton>
          <BaseButton tipo="submit" :cargando="guardando" texto-cargando="Guardando…">Guardar</BaseButton>
        </div>
      </form>
    </BaseModal>
  </div>
</template>

<style scoped>
.filtros { display: grid; grid-template-columns: 2fr 1fr; gap: 12px; margin-bottom: 14px; max-width: 720px; }
.bloque { display: block; }
@media (max-width: 639px) { .filtros { grid-template-columns: 1fr; } }
.estado { font-size: 12.5px; font-weight: 600; padding: 2px 10px; border-radius: 999px; }
.activo { background: var(--conf-bg); color: var(--conf-tx); }
.inactivo { background: var(--bloq-bg); color: var(--bloq-tx); }
.acciones { display: flex; justify-content: flex-end; gap: 10px; }
.grupo-sena { border: 1px solid var(--borde); border-radius: 10px; padding: 10px 14px 14px; margin: 0; display: flex; flex-direction: column; gap: 12px; }
.grupo-sena legend { font-weight: 700; padding: 0 6px; color: var(--pizarra); }
.grupo-sena p { margin: 0; }
</style>
