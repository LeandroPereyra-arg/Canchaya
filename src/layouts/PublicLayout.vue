<script setup>
// Diseño de las pantallas públicas y del cliente: encabezado, contenido y pie
import AppHeader from '@/components/layout/AppHeader.vue'
import AppFooter from '@/components/layout/AppFooter.vue'

defineProps({ reducido: { type: Boolean, default: false } })
</script>

<template>
  <div class="publico">
    <a href="#contenido" class="saltar">Saltar al contenido</a>
    <AppHeader :reducido="reducido" />
    <main id="contenido" class="contenido" tabindex="-1"><slot /></main>
    <AppFooter />
  </div>
</template>

<style scoped>
.publico { min-height: 100vh; display: flex; flex-direction: column; }
.contenido { flex: 1; outline: none; }
.saltar { position: absolute; left: -9999px; top: 8px; z-index: 200; background: var(--pizarra); color: #fff; padding: 8px 14px; border-radius: 8px; }
.saltar:focus { left: 8px; }
</style>
