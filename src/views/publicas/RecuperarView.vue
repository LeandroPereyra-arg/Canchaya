<script setup>
// S06 · Recuperar contraseña (RF02): Supabase Auth envía un enlace a /restablecer-clave
import { ref } from 'vue'
import TarjetaAcceso from '@/components/layout/TarjetaAcceso.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import { recuperarClave } from '@/services/usuariosService'
import { requerido, email, validar } from '@/utils/validaciones'

const correo = ref('')
const error = ref('')
const enviando = ref(false)
const enviadoA = ref('')

async function enviar () {
  const r = validar({ correo: correo.value }, { correo: [requerido('Ingresá tu correo.'), email()] })
  error.value = r.errores.correo
  if (!r.valido) return
  enviando.value = true
  try {
    const res = await recuperarClave(correo.value)
    enviadoA.value = res.correo
  } catch (e) {
    error.value = e.message
  } finally {
    enviando.value = false
  }
}
</script>

<template>
  <TarjetaAcceso titulo="Recuperar contraseña" bajada="Te enviamos un enlace para que elijas una contraseña nueva.">
    <AlertBanner v-if="enviadoA" tipo="exito" titulo="Revisá tu correo">
      Si {{ enviadoA }} está registrado, vas a recibir un enlace en los próximos minutos. Revisá también la carpeta de correo no deseado.
      Si no te llega, pedile al complejo o al administrador de CanchaYa que te ponga una contraseña temporal.
    </AlertBanner>
    <form v-else class="pila" novalidate @submit.prevent="enviar">
      <BaseInput v-model="correo" etiqueta="Correo electrónico" tipo="email" placeholder="nombre@correo.com" icono="mail" autocomplete="email" requerido :error="error" />
      <BaseButton tipo="submit" bloque :cargando="enviando" texto-cargando="Enviando…">Enviar enlace</BaseButton>
    </form>
    <template #pie>
      <RouterLink :to="{ name: 'ingresar' }">Volver a Iniciar sesión</RouterLink>
    </template>
  </TarjetaAcceso>
</template>
