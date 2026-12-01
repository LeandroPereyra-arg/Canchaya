<script setup>
// S19 · Página no encontrada (cualquier ruta inexistente)
import { useRoute } from 'vue-router'
import EmptyState from '@/components/feedback/EmptyState.vue'
import BaseButton from '@/components/base/BaseButton.vue'

const route = useRoute()
</script>

<template>
  <div class="contenedor pagina">
    <EmptyState icono="search" titulo="No encontramos esta página" :mensaje="`La dirección ${route.path} no existe o cambió.`">
      <BaseButton :to="{ name: 'inicio' }" icono="home">Volver al inicio</BaseButton>
      <BaseButton variante="secundario" :to="{ name: 'catalogo' }">Ver canchas</BaseButton>
    </EmptyState>
  </div>
</template>
