<script setup>
// S06 (continuación) · Elegir una contraseña nueva. Se llega desde el enlace
// que envía Supabase Auth; ese enlace inicia una sesión temporal.
import { reactive, ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import TarjetaAcceso from '@/components/layout/TarjetaAcceso.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import { cambiarClave } from '@/services/usuariosService'
import { useSesion, inicioSegunRol } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { requerido, minLongitud, validar } from '@/utils/validaciones'

const router = useRouter()
const { usuario, estaLogueado } = useSesion()
const toast = useToast()

const datos = reactive({ clave: '', repetir: '' })
const errores = ref({})
const errorServidor = ref('')
const guardando = ref(false)
const enlaceValido = computed(() => estaLogueado.value)

const reglas = {
  clave: [requerido('Elegí una contraseña.'), minLongitud(8, 'La contraseña debe tener al menos 8 caracteres.')],
  repetir: [requerido('Repetí la contraseña.'), (v, d) => (v !== d.clave ? 'Las contraseñas no coinciden.' : '')]
}

async function guardar () {
  errorServidor.value = ''
  const r = validar(datos, reglas)
  errores.value = r.errores
  if (!r.valido) return
  guardando.value = true
  try {
    await cambiarClave(datos.clave)
    toast.exito('Contraseña actualizada', 'Ya podés usarla para ingresar.')
    router.replace(inicioSegunRol(usuario.value.rol))
  } catch (e) {
    if (e.campo === 'clave') errores.value = { clave: e.message }
    else errorServidor.value = e.message
  } finally {
    guardando.value = false
  }
}
</script>

<template>
  <TarjetaAcceso titulo="Nueva contraseña" bajada="Elegí la contraseña que vas a usar para ingresar.">
    <AlertBanner v-if="!enlaceValido" tipo="error" titulo="El enlace venció o ya se usó">
      Pedí uno nuevo desde «Olvidé mi contraseña». Los enlaces sirven una sola vez.
    </AlertBanner>
    <form v-else class="pila" novalidate @submit.prevent="guardar">
      <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" />
      <BaseInput v-model="datos.clave" etiqueta="Contraseña nueva" tipo="password" autocomplete="new-password" requerido ayuda="Mínimo 8 caracteres." :error="errores.clave" />
      <BaseInput v-model="datos.repetir" etiqueta="Repetir contraseña" tipo="password" autocomplete="new-password" requerido :error="errores.repetir" />
      <BaseButton tipo="submit" bloque :cargando="guardando" texto-cargando="Guardando…">Guardar contraseña</BaseButton>
    </form>
    <template #pie>
      <RouterLink :to="{ name: enlaceValido ? 'inicio' : 'recuperar' }">{{ enlaceValido ? 'Volver al inicio' : 'Pedir un enlace nuevo' }}</RouterLink>
    </template>
  </TarjetaAcceso>
</template>
