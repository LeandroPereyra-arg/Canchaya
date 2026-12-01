<script setup>
// Menú lateral del personal. Muestra las opciones según el rol
// (el administrador ve, además, la configuración y los reportes).
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import BrandLogo from './BrandLogo.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { useSesion, useCerrarSesion } from '@/composables/useSesion'
import { menuPersonal } from '@/router/menus'
import { ROLES } from '@/data/constantes'
import { iniciales } from '@/utils/formato'

const emit = defineEmits(['navegar'])
const route = useRoute()
const { usuario, rol } = useSesion()
const cerrarSesion = useCerrarSesion()

const items = computed(() => menuPersonal[rol.value] || [])

async function salir () {
  emit('navegar')
  await cerrarSesion()
}
</script>

<template>
  <nav class="lateral" aria-label="Menú del personal">
    <RouterLink :to="{ name: 'inicio' }" class="logo" aria-label="CanchaYa, ir al sitio público" @click="emit('navegar')">
      <BrandLogo claro :tamano="28" />
    </RouterLink>
    <ul class="lista">
      <li v-for="i in items" :key="i.texto">
        <RouterLink
          :to="i.to"
          class="item"
          :class="{ activo: i.rutas.includes(route.name) }"
          :aria-current="i.rutas.includes(route.name) ? 'page' : null"
          @click="emit('navegar')"
        >
          <BaseIcon :nombre="i.icono" :tamano="18" />{{ i.texto }}
        </RouterLink>
      </li>
    </ul>
    <RouterLink :to="{ name: 'catalogo' }" class="item secundario" @click="emit('navegar')">
      <BaseIcon nombre="search" :tamano="18" />Ver sitio público
    </RouterLink>
    <div v-if="usuario" class="usuario">
      <span class="avatar">{{ iniciales(usuario.nombre) }}</span>
      <div class="datos">
        <strong>{{ usuario.nombre }}</strong>
        <span>{{ ROLES[usuario.rol] }}</span>
      </div>
      <button type="button" class="salir" aria-label="Cerrar sesión" title="Cerrar sesión" @click="salir">
        <BaseIcon nombre="logout" :tamano="18" />
      </button>
    </div>
  </nav>
</template>

<style scoped>
.lateral {
  height: 100%; display: flex; flex-direction: column; gap: 2px;
  background: var(--pizarra); color: #c9d6df; padding: 20px 14px; font-size: 14.5px;
}
.logo { margin: 0 6px 24px; }
.logo:hover { text-decoration: none; }
.lista { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 2px; }
.item {
  display: flex; align-items: center; gap: 11px; padding: 10px 12px; border-radius: 8px;
  color: #c9d6df; font-weight: 500;
}
.item:hover { background: rgba(255, 255, 255, .06); color: #fff; text-decoration: none; }
.item.activo { background: rgba(255, 255, 255, .09); color: #fff; font-weight: 600; box-shadow: inset 3px 0 0 var(--lima); }
.secundario { margin-top: 12px; font-size: 13.5px; color: var(--pizarra-suave); }
.usuario {
  margin-top: auto; border-top: 1px solid rgba(255, 255, 255, .12); padding-top: 14px;
  display: flex; align-items: center; gap: 10px;
}
.avatar {
  width: 34px; height: 34px; border-radius: 50%; background: var(--lima); color: var(--pizarra);
  font-weight: 700; font-size: 13px; display: flex; align-items: center; justify-content: center; flex: none;
}
.datos { display: flex; flex-direction: column; line-height: 1.25; min-width: 0; }
.datos strong { color: #fff; font-size: 14px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.datos span { font-size: 12.5px; }
.salir { margin-left: auto; border: 0; background: none; color: #c9d6df; padding: 6px; border-radius: 6px; }
.salir:hover { background: rgba(255, 255, 255, .08); color: #fff; }
</style>
