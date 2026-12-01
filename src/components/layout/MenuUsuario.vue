<script setup>
// Botón con las iniciales del usuario que abre el menú de cuenta
import { ref, onMounted, onBeforeUnmount } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { useSesion, useCerrarSesion } from '@/composables/useSesion'
import { iniciales } from '@/utils/formato'
import { ROLES } from '@/data/constantes'

const { usuario } = useSesion()
const cerrarSesion = useCerrarSesion()
const abierto = ref(false)
const raiz = ref(null)

async function salir () {
  abierto.value = false
  await cerrarSesion()
}

function clicAfuera (e) {
  if (raiz.value && !raiz.value.contains(e.target)) abierto.value = false
}
onMounted(() => document.addEventListener('click', clicAfuera))
onBeforeUnmount(() => document.removeEventListener('click', clicAfuera))
</script>

<template>
  <div ref="raiz" class="menu-usuario">
    <button
      type="button"
      class="disparador"
      :aria-expanded="abierto ? 'true' : 'false'"
      aria-haspopup="menu"
      @click="abierto = !abierto"
    >
      <span class="avatar">{{ iniciales(usuario.nombre) }}</span>
      <span class="nombre">{{ usuario.nombre.split(' ')[0] }}</span>
      <BaseIcon nombre="chevron-down" :tamano="16" />
    </button>
    <div v-if="abierto" class="desplegable" role="menu">
      <div class="quien">
        <strong>{{ usuario.nombre }}</strong>
        <span>{{ usuario.correo }} · {{ ROLES[usuario.rol] }}</span>
      </div>
      <RouterLink :to="{ name: 'perfil' }" role="menuitem" class="opcion" @click="abierto = false">
        <BaseIcon nombre="user" :tamano="17" />Mi perfil
      </RouterLink>
      <button type="button" role="menuitem" class="opcion" @click="salir">
        <BaseIcon nombre="logout" :tamano="17" />Cerrar sesión
      </button>
    </div>
  </div>
</template>

<style scoped>
.menu-usuario { position: relative; }
.disparador { display: flex; align-items: center; gap: 8px; border: 0; background: none; padding: 4px 6px; border-radius: 999px; color: var(--texto); font-weight: 500; }
.disparador:hover { background: #eef2ef; }
.avatar {
  width: 34px; height: 34px; border-radius: 50%; background: var(--pizarra); color: #fff;
  font-size: 13px; font-weight: 700; display: flex; align-items: center; justify-content: center;
}
.desplegable {
  position: absolute; right: 0; top: calc(100% + 6px); z-index: 60; min-width: 240px;
  background: #fff; border: 1px solid var(--borde); border-radius: 10px; box-shadow: var(--sombra-flotante); padding: 6px;
}
.quien { padding: 8px 10px 10px; border-bottom: 1px solid var(--borde); margin-bottom: 4px; display: flex; flex-direction: column; }
.quien span { font-size: 12.5px; color: var(--texto-2); }
.opcion {
  display: flex; width: 100%; align-items: center; gap: 10px; padding: 9px 10px; border: 0; background: none;
  border-radius: 7px; color: var(--texto); font-weight: 500; font-size: 14.5px; text-align: left;
}
.opcion:hover { background: var(--verde-fondo); color: var(--verde-oscuro); text-decoration: none; }
</style>
