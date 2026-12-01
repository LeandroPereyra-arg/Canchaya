<script setup>
// Componente raíz: elige el diseño (público o del personal) según la ruta
// y deja montados los avisos flotantes y la ventana de confirmación.
import { computed } from 'vue'
import { useRoute } from 'vue-router'
import PublicLayout from '@/layouts/PublicLayout.vue'
import StaffLayout from '@/layouts/StaffLayout.vue'
import ToastContainer from '@/components/feedback/ToastContainer.vue'
import ModalConfirmacion from '@/components/feedback/ModalConfirmacion.vue'
import { supabaseConfigurado } from '@/lib/supabase'
import { useSesion } from '@/composables/useSesion'

const route = useRoute()
const { esPersonal } = useSesion()

const layout = computed(() => {
  const tipo = route.meta.layout || 'publico'
  if (tipo === 'personal' || (tipo === 'auto' && esPersonal.value)) return StaffLayout
  return PublicLayout
})
const reducido = computed(() => route.meta.layout === 'reducido')
</script>

<template>
  <div v-if="!supabaseConfigurado" class="sin-configurar" role="alert">
    <strong>Falta conectar la base de datos.</strong>
    Copiá <code>.env.example</code> como <code>.env.local</code>, completá la URL y la clave pública de tu proyecto de Supabase y volvé a ejecutar <code>npm run dev</code>.
  </div>
  <component :is="layout" :reducido="reducido">
    <RouterView v-slot="{ Component }">
      <component :is="Component" :key="route.path" />
    </RouterView>
  </component>
  <ToastContainer />
  <ModalConfirmacion />
</template>

<style scoped>
.sin-configurar { background: var(--pend-bg); color: var(--pend-tx); padding: 10px 16px; font-size: 14px; text-align: center; border-bottom: 1px solid #f3d27a; }
.sin-configurar code { background: rgba(255, 255, 255, .6); padding: 0 4px; border-radius: 4px; }
</style>
