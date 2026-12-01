<script setup>
// S04 · Iniciar sesión con Supabase Auth (RF02)
import { reactive, ref, computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import TarjetaAcceso from '@/components/layout/TarjetaAcceso.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import { iniciarSesion, CUENTAS_PRUEBA } from '@/services/usuariosService'
import { useSesion, inicioSegunRol } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { requerido, email, validar } from '@/utils/validaciones'
import { useValidacionEnVivo } from '@/composables/useValidacionEnVivo'
import { ROLES } from '@/data/constantes'

const route = useRoute()
const router = useRouter()
const sesion = useSesion()
const toast = useToast()

const datos = reactive({ correo: '', clave: '' })
const errores = ref({})
const errorServidor = ref('')
const enviando = ref(false)
// Ayuda para probar: solo en modo desarrollo (npm run dev) y sin contraseñas
const demos = import.meta.env.DEV ? CUENTAS_PRUEBA : []

const reglas = {
  correo: [requerido('Ingresá tu correo.'), email()],
  clave: [requerido('Ingresá tu contraseña.')]
}
const validarCampo = useValidacionEnVivo(datos, reglas, errores)

// Si venía de una pantalla protegida, vuelve ahí (si su rol puede entrar)
const redirect = computed(() => (typeof route.query.redirect === 'string' && route.query.redirect.startsWith('/') ? route.query.redirect : ''))

async function enviar () {
  errorServidor.value = ''
  const r = validar(datos, reglas)
  errores.value = r.errores
  if (!r.valido) return
  enviando.value = true
  try {
    const perfil = await iniciarSesion(datos.correo, datos.clave)
    sesion.iniciar(perfil)
    toast.exito(`¡Hola, ${perfil.nombre.split(' ')[0]}!`, `Ingresaste como ${ROLES[perfil.rol].toLowerCase()}.`)
    const destino = redirect.value ? router.resolve(redirect.value) : null
    const puede = destino && (!destino.meta.roles || destino.meta.roles.includes(perfil.rol))
    router.replace(puede ? redirect.value : inicioSegunRol(perfil.rol))
  } catch (e) {
    errorServidor.value = e.message
  } finally {
    enviando.value = false
  }
}

function usarCuenta (c) {
  datos.correo = c.correo
  datos.clave = ''
  errores.value = {}
  errorServidor.value = ''
  requestAnimationFrame(() => document.querySelector('input[type="password"]')?.focus())
}
</script>

<template>
  <TarjetaAcceso titulo="Iniciar sesión" :bajada="redirect ? 'Ingresá para continuar con tu reserva.' : 'Ingresá con tu correo y contraseña.'">
    <form class="pila" novalidate @submit.prevent="enviar">
      <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" />
      <BaseInput
        v-model="datos.correo"
        etiqueta="Correo electrónico"
        tipo="email"
        placeholder="nombre@correo.com"
        icono="mail"
        autocomplete="email"
        requerido
        :error="errores.correo"
        @blur="validarCampo('correo')"
      />
      <BaseInput
        v-model="datos.clave"
        etiqueta="Contraseña"
        tipo="password"
        autocomplete="current-password"
        requerido
        :error="errores.clave"
        @blur="validarCampo('clave')"
      />
      <div class="olvide"><RouterLink :to="{ name: 'recuperar' }">Olvidé mi contraseña</RouterLink></div>
      <BaseButton tipo="submit" bloque :cargando="enviando" texto-cargando="Ingresando…">Ingresar</BaseButton>
    </form>
    <template #pie>
      ¿No tenés cuenta? <RouterLink :to="{ name: 'registro', query: route.query }">Crear cuenta</RouterLink>
    </template>
    <template #extra>
      <aside v-if="demos.length" class="tarjeta demo" aria-label="Cuentas de prueba">
        <p class="titulo-demo">Cuentas de prueba</p>
        <p class="muted pequeno">Visible solo en modo desarrollo. Completa el correo; la contraseña es la que definió el equipo al crear las cuentas (no está en el código).</p>
        <ul>
          <li v-for="c in demos" :key="c.correo">
            <div><strong>{{ ROLES[c.rol] }}</strong><span class="muted pequeno">{{ c.nombre }} · {{ c.correo }}</span></div>
            <BaseButton variante="secundario" tamano="sm" @click="usarCuenta(c)">Usar</BaseButton>
          </li>
        </ul>
      </aside>
    </template>
  </TarjetaAcceso>
</template>

<style scoped>
.olvide { text-align: right; font-size: 14px; margin-top: 6px; }
.demo { width: 100%; max-width: 440px; padding: 16px 18px; border-style: dashed; background: #fbfcfb; }
.titulo-demo { font-weight: 700; margin: 0 0 2px; color: var(--pizarra); }
.demo ul { list-style: none; padding: 0; margin: 8px 0 0; }
.demo li { display: flex; justify-content: space-between; align-items: center; gap: 10px; padding: 8px 0; border-top: 1px solid #edf1ee; }
.demo li > div { display: flex; flex-direction: column; min-width: 0; }
</style>
