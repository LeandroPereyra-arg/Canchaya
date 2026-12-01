<script setup>
// Diseño del panel del personal: menú lateral en la computadora;
// en el celular, barra superior con menú desplegable y barra inferior de accesos.
import { ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import SideNav from '@/components/layout/SideNav.vue'
import BottomNav from '@/components/layout/BottomNav.vue'
import BrandLogo from '@/components/layout/BrandLogo.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'

defineProps({ reducido: { type: Boolean, default: false } })

const route = useRoute()
const menuAbierto = ref(false)
watch(() => route.fullPath, () => { menuAbierto.value = false })
</script>

<template>
  <div class="personal">
    <a href="#contenido" class="saltar">Saltar al contenido</a>
    <aside class="columna" :class="{ abierto: menuAbierto }">
      <SideNav @navegar="menuAbierto = false" />
    </aside>
    <div v-if="menuAbierto" class="velo" @click="menuAbierto = false" />

    <div class="principal">
      <header class="barra-movil">
        <button type="button" class="boton-menu" aria-label="Abrir menú" :aria-expanded="menuAbierto ? 'true' : 'false'" @click="menuAbierto = true">
          <BaseIcon nombre="menu" :tamano="24" />
        </button>
        <RouterLink :to="{ name: 'inicio' }" aria-label="CanchaYa"><BrandLogo :tamano="26" /></RouterLink>
        <span class="espacio" />
      </header>
      <main id="contenido" class="contenido" tabindex="-1"><slot /></main>
    </div>

    <div class="barra-inferior"><BottomNav /></div>
  </div>
</template>

<style scoped>
.personal { min-height: 100vh; display: flex; background: var(--fondo); }
.columna { width: 236px; flex: none; position: sticky; top: 0; height: 100vh; }
.principal { flex: 1; min-width: 0; display: flex; flex-direction: column; }
.contenido { flex: 1; padding: 22px 28px 40px; outline: none; min-width: 0; }
.barra-movil, .barra-inferior, .velo { display: none; }
.saltar { position: absolute; left: -9999px; top: 8px; z-index: 200; background: var(--pizarra); color: #fff; padding: 8px 14px; border-radius: 8px; }
.saltar:focus { left: 8px; }

@media (max-width: 1023px) {
  .contenido { padding: 18px 20px 32px; }
}
@media (max-width: 767px) {
  .columna {
    position: fixed; z-index: 90; left: 0; top: 0; bottom: 0; height: auto;
    transform: translateX(-100%); transition: transform .2s ease; box-shadow: var(--sombra-flotante);
  }
  .columna.abierto { transform: none; }
  .velo { display: block; position: fixed; inset: 0; z-index: 80; background: rgba(15, 42, 61, .45); }
  .barra-movil {
    display: flex; align-items: center; gap: 8px; height: 56px; padding: 0 10px;
    background: #fff; border-bottom: 1px solid var(--borde); position: sticky; top: 0; z-index: 30;
  }
  .espacio { flex: 1; }
  .boton-menu { border: 0; background: none; width: 44px; height: 44px; color: var(--pizarra); display: flex; align-items: center; justify-content: center; border-radius: 8px; }
  .barra-inferior { display: block; }
  .contenido { padding: 14px 16px 92px; }
}
</style>
