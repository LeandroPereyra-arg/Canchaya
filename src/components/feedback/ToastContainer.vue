<script setup>
// Avisos flotantes de la aplicación (operaciones realizadas, errores, información)
import { useToast } from '@/composables/useToast'
import BaseIcon from '@/components/base/BaseIcon.vue'

const { avisos, quitar } = useToast()
const iconos = { exito: 'check-circle', error: 'x-circle', info: 'info' }
</script>

<template>
  <div class="contenedor-avisos" aria-live="polite" aria-relevant="additions">
    <TransitionGroup name="aviso">
      <div v-for="a in avisos" :key="a.id" class="aviso" :class="a.tipo" :role="a.tipo === 'error' ? 'alert' : 'status'">
        <BaseIcon :nombre="iconos[a.tipo]" :tamano="20" class="icono" />
        <div class="texto">
          <strong>{{ a.titulo }}</strong>
          <span v-if="a.mensaje">{{ a.mensaje }}</span>
          <RouterLink v-if="a.enlace" :to="a.enlace.to" class="enlace" @click="quitar(a.id)">{{ a.enlace.texto }}</RouterLink>
        </div>
        <button type="button" class="cerrar" aria-label="Cerrar aviso" @click="quitar(a.id)">
          <BaseIcon nombre="x" :tamano="16" />
        </button>
      </div>
    </TransitionGroup>
  </div>
</template>

<style scoped>
.contenedor-avisos {
  position: fixed; z-index: 120; right: 20px; bottom: 20px;
  display: flex; flex-direction: column; gap: 10px; width: min(380px, calc(100vw - 32px));
}
@media (max-width: 767px) {
  .contenedor-avisos { top: 12px; bottom: auto; left: 16px; right: 16px; width: auto; }
}
.aviso {
  display: flex; gap: 10px; align-items: flex-start;
  background: var(--pizarra); color: #fff; border-radius: 10px; padding: 12px 14px;
  box-shadow: var(--sombra-flotante); font-size: 14px;
}
.aviso.exito .icono { color: var(--lima); }
.aviso.error { background: #7f1d1d; }
.aviso.error .icono { color: #fecaca; }
.aviso.info .icono { color: #bfdbfe; }
.texto { flex: 1; display: flex; flex-direction: column; gap: 2px; }
.texto span { color: #c9d6df; }
.enlace { color: var(--lima); font-weight: 600; }
.enlace:hover { color: #d4f28a; }
.cerrar { border: 0; background: none; color: #c9d6df; padding: 2px; border-radius: 4px; }
.cerrar:hover { color: #fff; }
.aviso-enter-active, .aviso-leave-active { transition: all .2s ease; }
.aviso-enter-from, .aviso-leave-to { opacity: 0; transform: translateY(8px); }
</style>
