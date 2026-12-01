<script setup>
// Barra de navegación inferior del personal en el celular (Etapa 4, sección 9)
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { useSesion } from '@/composables/useSesion'
import { menuInferior } from '@/router/menus'

const route = useRoute()
const { rol } = useSesion()
const items = computed(() => menuInferior[rol.value] || [])
</script>

<template>
  <nav class="inferior" aria-label="Accesos rápidos">
    <RouterLink
      v-for="i in items"
      :key="i.texto"
      :to="i.to"
      class="item"
      :class="{ activo: i.rutas.includes(route.name) }"
      :aria-current="i.rutas.includes(route.name) ? 'page' : null"
    >
      <BaseIcon :nombre="i.icono" :tamano="22" />
      <span>{{ i.corto || i.texto }}</span>
    </RouterLink>
  </nav>
</template>

<style scoped>
.inferior {
  position: fixed; left: 0; right: 0; bottom: 0; z-index: 40;
  display: flex; background: #fff; border-top: 1px solid var(--borde);
  padding: 6px 6px calc(8px + env(safe-area-inset-bottom));
}
.item {
  flex: 1; display: flex; flex-direction: column; align-items: center; gap: 2px;
  font-size: 11.5px; color: var(--texto-2); font-weight: 500; padding: 4px 0;
}
.item:hover { text-decoration: none; color: var(--verde); }
.item.activo { color: var(--verde); font-weight: 700; }
</style>
