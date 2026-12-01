<script setup>
// S19 · Acceso denegado: la sesión no tiene permiso para esa pantalla (RF03)
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import EmptyState from '@/components/feedback/EmptyState.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { useSesion, inicioSegunRol } from '@/composables/useSesion'
import { ROLES } from '@/data/constantes'

const route = useRoute()
const { usuario, rol } = useSesion()
const desde = computed(() => (typeof route.query.desde === 'string' ? route.query.desde : ''))
</script>

<template>
  <div class="contenedor pagina">
    <EmptyState
      icono="lock"
      titulo="No tenés permiso para ver esta pantalla"
      :mensaje="usuario
        ? `Ingresaste como ${ROLES[rol].toLowerCase()} y ${desde || 'esa sección'} es para otro tipo de usuario.`
        : 'Iniciá sesión con una cuenta que tenga acceso.'"
    >
      <BaseButton :to="inicioSegunRol(rol)">Ir a mi pantalla inicial</BaseButton>
      <BaseButton v-if="!usuario" variante="secundario" :to="{ name: 'ingresar' }">Iniciar sesión</BaseButton>
    </EmptyState>
  </div>
</template>
