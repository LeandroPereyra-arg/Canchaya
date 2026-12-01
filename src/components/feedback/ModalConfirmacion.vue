<script setup>
// Confirmación antes de cancelar, eliminar o desactivar (Etapa 4, sección 11).
// Se abre desde cualquier vista con useConfirmacion().confirmar({...}).
import BaseModal from '@/components/base/BaseModal.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { useConfirmacion } from '@/composables/useConfirmacion'

const { estado, responder } = useConfirmacion()
</script>

<template>
  <BaseModal encima :abierto="estado.abierto" :titulo="estado.titulo" @cerrar="responder(false)">
    <p class="mensaje">{{ estado.mensaje }}</p>
    <template #acciones>
      <BaseButton variante="secundario" @click="responder(false)">{{ estado.textoCancelar }}</BaseButton>
      <BaseButton :variante="estado.peligro ? 'peligro' : 'primario'" @click="responder(true)">{{ estado.textoConfirmar }}</BaseButton>
    </template>
  </BaseModal>
</template>

<style scoped>
.mensaje { color: var(--texto-2); margin: 0; }
</style>
