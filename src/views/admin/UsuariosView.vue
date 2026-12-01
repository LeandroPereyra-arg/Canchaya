<script setup>
// S17 · Usuarios (RF18, versión 1.1): asignar el rol Encargado, vincularlo a un
// complejo y desactivar cuentas (RN12)
import { ref, reactive, watch, onMounted } from 'vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseCheckbox from '@/components/base/BaseCheckbox.vue'
import BaseModal from '@/components/base/BaseModal.vue'
import DataTable from '@/components/panel/DataTable.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { listarUsuarios, actualizarUsuario, restablecerClaveDeUsuario, claveTemporal } from '@/services/usuariosService'
import { listarComplejos } from '@/services/canchasService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { useConfirmacion } from '@/composables/useConfirmacion'
import { useCarga } from '@/composables/useCarga'
import { ROLES } from '@/data/constantes'
import { iniciales } from '@/utils/formato'
import { formatoFecha } from '@/utils/fechas'

const { usuario } = useSesion()
const toast = useToast()
const { confirmar } = useConfirmacion()
const { cargando, error: errorCarga, ejecutar } = useCarga()

const usuarios = ref([])
const complejos = ref([])
const texto = ref('')
const rol = ref('')

const columnas = [
  { clave: 'nombre', titulo: 'Usuario', ordenable: true },
  { clave: 'telefono', titulo: 'Teléfono' },
  { clave: 'rol', titulo: 'Rol', ordenable: true, valor: (u) => `${ROLES[u.rol]} ${u.complejo?.nombre || ''}` },
  { clave: 'activo', titulo: 'Estado', ordenable: true },
  { clave: 'creado_en', titulo: 'Alta', ordenable: true, valor: (u) => new Date(u.creado_en) },
  { clave: 'acciones', titulo: '', alinear: 'derecha' }
]
const opcionesRol = Object.entries(ROLES).map(([valor, t]) => ({ valor, texto: t }))

let espera = null
async function cargar () {
  await ejecutar(async (vigente) => {
    const lista = await listarUsuarios({ texto: texto.value, rol: rol.value })
    if (vigente()) usuarios.value = lista
  })
}
watch([texto, rol], () => { clearTimeout(espera); espera = setTimeout(cargar, 250) })
onMounted(async () => {
  await ejecutar(async () => { complejos.value = await listarComplejos() }) // solo se asignan complejos activos
  await cargar()
})

// ---------- Edición ----------
const abierto = ref(false)
const guardando = ref(false)
const errores = ref({})
const errorServidor = ref('')
const form = reactive({ id: '', nombre: '', rol: 'cliente', complejo_id: '', activo: true })
let original = null // datos antes de editar, para saber qué cambió

function editar (u) {
  Object.assign(form, { id: u.id, nombre: u.nombre, rol: u.rol, complejo_id: u.complejo_id || '', activo: u.activo })
  original = { ...form }
  errores.value = {}
  errorServidor.value = ''
  claveNueva.value = ''
  abierto.value = true
}

// Restablecer la contraseña cuando el correo de recuperación no llega (script 09)
const restableciendo = ref(false)
const claveNueva = ref('') // se muestra una sola vez, para pasársela a la persona
async function restablecerClave () {
  const ok = await confirmar({
    titulo: '¿Restablecer la contraseña?',
    mensaje: `Se le va a poner a ${form.nombre} una contraseña temporal que vas a ver a continuación. Su contraseña actual deja de funcionar. Pasásela por un medio privado y pedile que la cambie en Mi perfil.`,
    textoConfirmar: 'Sí, restablecer',
    textoCancelar: 'Volver'
  })
  if (!ok) return
  restableciendo.value = true
  errorServidor.value = ''
  try {
    const clave = claveTemporal()
    await restablecerClaveDeUsuario(form.id, clave)
    claveNueva.value = clave
  } catch (e) {
    errorServidor.value = e.message
  } finally {
    restableciendo.value = false
  }
}
async function copiarClave () {
  try {
    await navigator.clipboard.writeText(claveNueva.value)
    toast.exito('Contraseña copiada')
  } catch {
    toast.info('Copiala a mano', claveNueva.value)
  }
}

async function guardar () {
  errores.value = {}
  if (form.rol === 'encargado' && !form.complejo_id) { errores.value = { complejo_id: 'Elegí el complejo del encargado.' }; return }
  if (form.rol === original.rol && form.complejo_id === original.complejo_id && form.activo === original.activo) {
    abierto.value = false
    return
  }
  // Cambiar permisos o desactivar una cuenta afecta lo que esa persona puede hacer: se pide confirmación
  const cambios = []
  if (form.rol !== original.rol) cambios.push(`pasa de ${ROLES[original.rol]} a ${ROLES[form.rol]}`)
  if (form.rol === 'encargado' && form.complejo_id !== original.complejo_id && form.rol === original.rol) cambios.push(`pasa a ${complejos.value.find((c) => c.id === form.complejo_id)?.nombre}`)
  if (form.activo !== original.activo) cambios.push(form.activo ? 'vuelve a estar activa' : 'queda desactivada y no podrá iniciar sesión')
  const ok = await confirmar({
    titulo: '¿Guardar los cambios?',
    mensaje: `La cuenta de ${form.nombre} ${cambios.join(' y ')}.`,
    textoConfirmar: 'Sí, guardar',
    textoCancelar: 'Volver',
    peligro: !form.activo
  })
  if (!ok) return
  guardando.value = true
  try {
    await actualizarUsuario(form.id, { ...form })
    abierto.value = false
    toast.exito('Usuario actualizado', `${form.nombre} · ${ROLES[form.rol]}${form.activo ? '' : ' · desactivado'}`)
    await cargar()
  } catch (e) {
    errorServidor.value = e.message
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <div>
    <div class="encabezado-pagina">
      <div>
        <h1>Usuarios</h1>
        <p>Asigná encargados a cada complejo y desactivá cuentas sin borrar su historial.</p>
      </div>
    </div>

    <div class="filtros">
      <BaseInput v-model="texto" etiqueta="Buscar" tipo="search" icono="search" placeholder="Nombre, correo o teléfono" />
      <BaseSelect v-model="rol" etiqueta="Rol" :opciones="opcionesRol" placeholder="Todos los roles" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <DataTable :columnas="columnas" :filas="usuarios" :cargando="cargando" descripcion="Usuarios del sistema" :orden-inicial="{ clave: 'nombre', direccion: 'asc' }">
      <template #celda-nombre="{ fila }">
        <span class="persona">
          <span class="avatar">{{ iniciales(fila.nombre) }}</span>
          <span><strong>{{ fila.nombre }}</strong><span class="muted pequeno bloque">{{ fila.correo }}</span></span>
        </span>
      </template>
      <template #celda-rol="{ fila }">
        {{ ROLES[fila.rol] }}<span v-if="fila.complejo" class="muted pequeno bloque">{{ fila.complejo.nombre }}</span>
      </template>
      <template #celda-creado_en="{ valor }">{{ formatoFecha(valor) }}</template>
      <template #celda-activo="{ valor }">
        <span class="estado" :class="valor ? 'si' : 'no'">{{ valor ? 'Activa' : 'Desactivada' }}</span>
      </template>
      <template #celda-acciones="{ fila }">
        <BaseButton v-if="fila.id !== usuario.id" variante="texto" tamano="sm" icono="edit" @click="editar(fila)">Editar</BaseButton>
        <span v-else class="muted pequeno">Tu cuenta</span>
      </template>
      <template #vacio>
        <EmptyState icono="users" titulo="No hay usuarios con esos filtros" compacto />
      </template>
    </DataTable>

    <BaseModal :abierto="abierto" :titulo="`Editar a ${form.nombre}`" @cerrar="abierto = false">
      <form class="pila" novalidate @submit.prevent="guardar">
        <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" />
        <BaseSelect v-model="form.rol" etiqueta="Rol" :opciones="opcionesRol" requerido />
        <BaseSelect
          v-if="form.rol === 'encargado'"
          v-model="form.complejo_id"
          etiqueta="Complejo asignado"
          :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre }))"
          placeholder="Elegí un complejo"
          requerido
          :error="errores.complejo_id"
          ayuda="El encargado solo verá la agenda y las reservas de este complejo."
        />
        <BaseCheckbox v-model="form.activo" etiqueta="Cuenta activa" ayuda="Una cuenta desactivada no puede iniciar sesión, pero conserva su historial." />
        <div class="clave">
          <div>
            <p class="clave-titulo">Contraseña</p>
            <p class="muted pequeno">Si la persona no puede recuperarla por correo, ponele una temporal.</p>
          </div>
          <BaseButton variante="secundario" tamano="sm" icono="lock" :cargando="restableciendo" texto-cargando="Restableciendo…" @click="restablecerClave">Restablecer contraseña</BaseButton>
        </div>
        <AlertBanner v-if="claveNueva" tipo="exito" titulo="Contraseña temporal">
          <span class="clave-nueva"><b>{{ claveNueva }}</b> <button type="button" class="copiar" @click="copiarClave">Copiar</button></span>
          Pasásela a {{ form.nombre }} y pedile que la cambie en Mi perfil. No se vuelve a mostrar.
        </AlertBanner>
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
.persona { display: inline-flex; align-items: center; gap: 10px; text-align: left; }
.avatar { width: 32px; height: 32px; border-radius: 50%; background: var(--pizarra); color: #fff; font-size: 12px; font-weight: 700; display: flex; align-items: center; justify-content: center; flex: none; }
.bloque { display: block; }
.clave { display: flex; justify-content: space-between; align-items: center; gap: 12px; flex-wrap: wrap; border-top: 1px solid var(--borde); padding-top: 12px; }
.clave p { margin: 0; }
.clave-titulo { font-weight: 600; }
.clave-nueva { display: inline-flex; align-items: center; gap: 8px; font-size: 16px; margin-right: 6px; }
.copiar { border: 1px solid var(--borde-fuerte); background: #fff; border-radius: 6px; font-size: 12.5px; font-weight: 600; padding: 2px 9px; color: var(--verde); }
.estado { font-size: 12.5px; font-weight: 600; padding: 2px 10px; border-radius: 999px; }
.si { background: var(--conf-bg); color: var(--conf-tx); }
.no { background: var(--bloq-bg); color: var(--bloq-tx); }
.acciones { display: flex; justify-content: flex-end; gap: 10px; }
@media (max-width: 639px) { .filtros { grid-template-columns: 1fr; } }
</style>
