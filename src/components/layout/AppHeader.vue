<script setup>
// Encabezado público y del cliente: logo, enlaces según el rol y menú de cuenta.
// En el celular, los enlaces se agrupan en un menú desplegable (hamburguesa).
import { ref, computed, watch } from 'vue'
import { useRoute } from 'vue-router'
import BrandLogo from './BrandLogo.vue'
import MenuUsuario from './MenuUsuario.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { useSesion } from '@/composables/useSesion'
import { menuPublico } from '@/router/menus'

defineProps({ reducido: { type: Boolean, default: false } })

const route = useRoute()
const { estaLogueado, rol } = useSesion()
const abierto = ref(false)
const enlaces = computed(() => menuPublico[rol.value] || menuPublico.visitante)
const activo = (e) => e.rutas.includes(route.name)

watch(() => route.fullPath, () => { abierto.value = false })
</script>

<template>
  <header class="encabezado">
    <div class="contenedor barra">
      <RouterLink :to="{ name: 'inicio' }" class="logo" aria-label="CanchaYa, ir al inicio">
        <BrandLogo />
      </RouterLink>

      <nav v-if="reducido" class="nav" aria-label="Principal">
        <RouterLink :to="{ name: 'catalogo' }">Canchas</RouterLink>
      </nav>

      <template v-else>
        <nav class="nav solo-escritorio" aria-label="Principal">
          <RouterLink v-for="e in enlaces" :key="e.texto" :to="e.to" :class="{ activo: activo(e) }">{{ e.texto }}</RouterLink>
          <template v-if="!estaLogueado">
            <RouterLink :to="{ name: 'ingresar' }" class="ingresar">Ingresar</RouterLink>
            <BaseButton :to="{ name: 'registro' }" tamano="sm">Crear cuenta</BaseButton>
          </template>
          <MenuUsuario v-else />
        </nav>

        <div class="solo-movil acciones-movil">
          <MenuUsuario v-if="estaLogueado" />
          <button
            type="button"
            class="hamburguesa"
            :aria-expanded="abierto ? 'true' : 'false'"
            aria-controls="menu-movil"
            :aria-label="abierto ? 'Cerrar menú' : 'Abrir menú'"
            @click="abierto = !abierto"
          >
            <BaseIcon :nombre="abierto ? 'x' : 'menu'" :tamano="24" />
          </button>
        </div>
      </template>
    </div>

    <nav v-if="abierto && !reducido" id="menu-movil" class="menu-movil solo-movil" aria-label="Menú">
      <RouterLink v-for="e in enlaces" :key="e.texto" :to="e.to" :class="{ activo: activo(e) }">{{ e.texto }}</RouterLink>
      <template v-if="!estaLogueado">
        <RouterLink :to="{ name: 'ingresar' }">Ingresar</RouterLink>
        <BaseButton :to="{ name: 'registro' }" bloque>Crear cuenta</BaseButton>
      </template>
    </nav>
  </header>
</template>

<style scoped>
.encabezado { background: #fff; border-bottom: 1px solid var(--borde); position: sticky; top: 0; z-index: 50; }
.barra { height: 68px; display: flex; align-items: center; justify-content: space-between; gap: 16px; }
.logo:hover { text-decoration: none; }
.nav { display: flex; align-items: center; gap: 26px; }
.nav a:not(.btn) { color: #33403a; font-weight: 500; font-size: 15px; padding: 6px 0; }
.nav a:not(.btn):hover { color: var(--verde); text-decoration: none; }
.nav a.activo { color: var(--verde); font-weight: 700; box-shadow: inset 0 -2px 0 var(--verde); }
.nav a.ingresar { color: var(--verde); font-weight: 600; }
.acciones-movil { display: none; align-items: center; gap: 4px; }
.hamburguesa { border: 0; background: none; color: var(--pizarra); width: 44px; height: 44px; border-radius: 8px; display: flex; align-items: center; justify-content: center; }
.hamburguesa:hover { background: #eef2ef; }
.menu-movil { display: flex; flex-direction: column; gap: 4px; padding: 8px 20px 18px; border-top: 1px solid var(--borde); background: #fff; }
.menu-movil a:not(.btn) { padding: 12px 4px; font-size: 16px; color: var(--texto); border-bottom: 1px solid #eef1ef; }
.menu-movil a.activo { color: var(--verde); font-weight: 700; }
.menu-movil .btn { margin-top: 10px; }
@media (min-width: 768px) { .menu-movil { display: none; } }
@media (max-width: 767px) {
  .barra { height: 58px; }
  .acciones-movil { display: flex; }
  .acciones-movil :deep(.nombre) { display: none; }
}
</style>
