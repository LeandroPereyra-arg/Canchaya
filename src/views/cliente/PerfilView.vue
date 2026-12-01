<script setup>
// S09 · Mi perfil: editar nombre y teléfono (modificación 10 de la Etapa 3) y cerrar sesión
import { reactive, ref, computed, onMounted } from 'vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { actualizarMisDatos, cambiarClave } from '@/services/usuariosService'
import { useValidacionEnVivo } from '@/composables/useValidacionEnVivo'
import { listarComplejos } from '@/services/canchasService'
import { useSesion, useCerrarSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { requerido, telefono, minLongitud, maxLongitud, validar } from '@/utils/validaciones'
import { ROLES } from '@/data/constantes'
import { iniciales } from '@/utils/formato'

const sesion = useSesion()
const toast = useToast()
const u = sesion.usuario

const datos = reactive({ nombre: u.value.nombre, telefono: u.value.telefono })
const errores = ref({})
const guardando = ref(false)
const cambio = computed(() => datos.nombre !== u.value.nombre || datos.telefono !== u.value.telefono)
const complejo = ref('')
onMounted(async () => {
  if (!u.value.complejo_id) return
  try {
    complejo.value = (await listarComplejos()).find((c) => c.id === u.value.complejo_id)?.nombre || ''
  } catch {
    complejo.value = '' // el nombre del complejo es solo informativo: si falla, la pantalla sigue funcionando
  }
})

const reglas = {
  nombre: [requerido('Ingresá tu nombre y apellido.'), minLongitud(3, 'Escribí tu nombre completo.'), maxLongitud(80)],
  telefono: [requerido('Ingresá tu teléfono.'), telefono()]
}

async function guardar () {
  const r = validar(datos, reglas)
  errores.value = r.errores
  if (!r.valido) return
  guardando.value = true
  try {
    const perfil = await actualizarMisDatos(u.value.id, datos)
    sesion.actualizar(perfil)
    toast.exito('Datos guardados')
  } catch (e) {
    toast.error('No se pudieron guardar los cambios', e.message)
  } finally {
    guardando.value = false
  }
}

const salir = useCerrarSesion()

// Cambiar la contraseña con la sesión iniciada
const clave = reactive({ nueva: '', repetir: '' })
const erroresClave = ref({})
const guardandoClave = ref(false)
const reglasClave = {
  nueva: [requerido('Elegí una contraseña nueva.'), minLongitud(8, 'La contraseña tiene que tener al menos 8 caracteres.'), maxLongitud(72)],
  repetir: [requerido('Repetí la contraseña.'), (v, d) => (v !== d.nueva ? 'Las contraseñas no coinciden.' : '')]
}
const validarClave = useValidacionEnVivo(clave, reglasClave, erroresClave)
async function guardarClave () {
  const r = validar(clave, reglasClave)
  erroresClave.value = r.errores
  if (!r.valido) return
  guardandoClave.value = true
  try {
    await cambiarClave(clave.nueva)
    Object.assign(clave, { nueva: '', repetir: '' })
    erroresClave.value = {}
    toast.exito('Contraseña cambiada', 'La próxima vez ingresá con la contraseña nueva.')
  } catch (e) {
    erroresClave.value = { nueva: e.message }
  } finally {
    guardandoClave.value = false
  }
}
</script>

<template>
  <div class="contenedor pagina estrecha">
    <div class="encabezado-pagina">
      <div class="fila">
        <span class="avatar">{{ iniciales(u.nombre) }}</span>
        <div>
          <h1>Mi perfil</h1>
          <p>{{ ROLES[u.rol] }}<template v-if="complejo"> · {{ complejo }}</template></p>
        </div>
      </div>
    </div>

    <form class="tarjeta tarjeta-cuerpo pila" novalidate @submit.prevent="guardar">
      <h2 class="tarjeta-titulo">Datos de contacto</h2>
      <div class="grilla-2">
        <BaseInput v-model="datos.nombre" etiqueta="Nombre y apellido" requerido :error="errores.nombre" />
        <BaseInput v-model="datos.telefono" etiqueta="Teléfono" tipo="tel" inputmode="tel" requerido :error="errores.telefono" />
      </div>
      <BaseInput :model-value="u.correo" etiqueta="Correo electrónico" deshabilitado ayuda="El correo se usa para iniciar sesión y no se puede cambiar desde acá." />
      <div class="acciones">
        <BaseButton tipo="submit" :deshabilitado="!cambio" :cargando="guardando" texto-cargando="Guardando…">Guardar cambios</BaseButton>
      </div>
    </form>

    <form class="tarjeta tarjeta-cuerpo pila bloque-clave" novalidate @submit.prevent="guardarClave">
      <h2 class="tarjeta-titulo">Cambiar contraseña</h2>
      <div class="grilla-2">
        <BaseInput v-model="clave.nueva" etiqueta="Contraseña nueva" tipo="password" autocomplete="new-password" requerido ayuda="Al menos 8 caracteres." :error="erroresClave.nueva" @blur="validarClave('nueva')" />
        <BaseInput v-model="clave.repetir" etiqueta="Repetir contraseña" tipo="password" autocomplete="new-password" requerido :error="erroresClave.repetir" @blur="validarClave('repetir')" />
      </div>
      <div class="acciones">
        <BaseButton tipo="submit" variante="secundario" icono="lock" :cargando="guardandoClave" texto-cargando="Guardando…">Cambiar contraseña</BaseButton>
      </div>
    </form>

    <section class="tarjeta tarjeta-cuerpo sesion">
      <div>
        <h2 class="tarjeta-titulo">Sesión</h2>
        <p class="muted pequeno">Ingresaste como {{ u.correo }}.</p>
      </div>
      <BaseButton variante="secundario" icono="logout" @click="salir">Cerrar sesión</BaseButton>
    </section>
  </div>
</template>

<style scoped>
.estrecha { max-width: 760px; }
.avatar { width: 56px; height: 56px; border-radius: 50%; background: var(--pizarra); color: #fff; font-weight: 700; font-size: 19px; display: flex; align-items: center; justify-content: center; flex: none; }
.acciones { display: flex; justify-content: flex-end; }
.bloque-clave { margin-top: 16px; }
.sesion { margin-top: 16px; display: flex; justify-content: space-between; align-items: center; gap: 12px; flex-wrap: wrap; }
.sesion .tarjeta-titulo { margin-bottom: 2px; }
.sesion p { margin: 0; }
</style>
