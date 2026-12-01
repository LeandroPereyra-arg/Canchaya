<script setup>
// S05 · Crear cuenta (RF01). La cuenta nace con rol Cliente.
import { reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import TarjetaAcceso from '@/components/layout/TarjetaAcceso.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseCheckbox from '@/components/base/BaseCheckbox.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import { registrarse } from '@/services/usuariosService'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { requerido, email, telefono, minLongitud, maxLongitud, aceptado, validar } from '@/utils/validaciones'
import { useValidacionEnVivo } from '@/composables/useValidacionEnVivo'

const route = useRoute()
const router = useRouter()
const sesion = useSesion()
const toast = useToast()

const datos = reactive({ nombre: '', telefono: '', correo: '', clave: '', repetir: '', acepto: false })
const errores = ref({})
const errorServidor = ref('')
const enviando = ref(false)
const confirmarEn = ref('') // correo al que Supabase envió el enlace de confirmación

const reglas = {
  nombre: [requerido('Ingresá tu nombre y apellido.'), minLongitud(3, 'Escribí tu nombre completo.'), maxLongitud(80)],
  telefono: [requerido('Ingresá tu teléfono.'), telefono()],
  correo: [requerido('Ingresá tu correo.'), email()],
  clave: [requerido('Elegí una contraseña.'), minLongitud(8, 'La contraseña debe tener al menos 8 caracteres.')],
  repetir: [requerido('Repetí la contraseña.'), (v, d) => (v !== d.clave ? 'Las contraseñas no coinciden.' : '')],
  acepto: [aceptado('Tenés que aceptar el uso de tus datos para crear la cuenta.')]
}
const validarCampo = useValidacionEnVivo(datos, reglas, errores)

async function enviar () {
  errorServidor.value = ''
  const r = validar(datos, reglas)
  errores.value = r.errores
  if (!r.valido) {
    // Lleva el foco al primer campo con error
    requestAnimationFrame(() => document.querySelector('[aria-invalid="true"]')?.focus())
    return
  }
  enviando.value = true
  try {
    const { perfil, requiereConfirmacion } = await registrarse(datos)
    if (requiereConfirmacion) {
      // El proyecto pide confirmar el correo antes de iniciar sesión
      confirmarEn.value = datos.correo.trim().toLowerCase()
      return
    }
    sesion.iniciar(perfil)
    toast.exito('¡Cuenta creada!', 'Ya podés reservar tu primer turno.')
    const redirect = typeof route.query.redirect === 'string' && route.query.redirect.startsWith('/') ? route.query.redirect : { name: 'catalogo' }
    router.replace(redirect)
  } catch (e) {
    if (e.campo) errores.value = { ...errores.value, [e.campo]: e.message }
    else errorServidor.value = e.message
  } finally {
    enviando.value = false
  }
}
</script>

<template>
  <TarjetaAcceso titulo="Crear cuenta" bajada="Registrate para reservar canchas y ver tu historial.">
    <AlertBanner v-if="confirmarEn" tipo="exito" titulo="¡Cuenta creada! Confirmá tu correo">
      Te enviamos un enlace a {{ confirmarEn }}. Abrilo para activar la cuenta y después ingresá con tu correo y contraseña.
    </AlertBanner>
    <form v-else class="pila" novalidate @submit.prevent="enviar">
      <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" />
      <BaseInput v-model="datos.nombre" etiqueta="Nombre y apellido" autocomplete="name" requerido :error="errores.nombre" @blur="validarCampo('nombre')" />
      <BaseInput v-model="datos.telefono" etiqueta="Teléfono" tipo="tel" placeholder="11 5555-0142" autocomplete="tel" inputmode="tel" requerido :error="errores.telefono" ayuda="El complejo te va a contactar a este número si hay algún cambio." @blur="validarCampo('telefono')" />
      <BaseInput v-model="datos.correo" etiqueta="Correo electrónico" tipo="email" placeholder="nombre@correo.com" autocomplete="email" requerido :error="errores.correo" @blur="validarCampo('correo')" />
      <BaseInput v-model="datos.clave" etiqueta="Contraseña" tipo="password" autocomplete="new-password" requerido ayuda="Mínimo 8 caracteres." :error="errores.clave" @blur="validarCampo('clave')" />
      <BaseInput v-model="datos.repetir" etiqueta="Repetir contraseña" tipo="password" autocomplete="new-password" requerido :error="errores.repetir" @blur="validarCampo('repetir')" />
      <BaseCheckbox v-model="datos.acepto" etiqueta="Acepto que CanchaYa use mis datos solo para gestionar mis reservas (Ley 25.326)." :error="errores.acepto" />
      <RouterLink :to="{ name: 'privacidad' }" target="_blank" class="enlace-privacidad">Ver cómo usamos tus datos</RouterLink>
      <BaseButton tipo="submit" bloque :cargando="enviando" texto-cargando="Creando cuenta…">Crear cuenta</BaseButton>
    </form>
    <template #pie>
      ¿Ya tenés cuenta? <RouterLink :to="{ name: 'ingresar', query: route.query }">Ingresar</RouterLink>
    </template>
  </TarjetaAcceso>
</template>

<style scoped>
.enlace-privacidad { font-size: 13.5px; margin: -6px 0 0 30px; align-self: flex-start; }
</style>
