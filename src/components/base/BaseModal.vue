<script>
// Modales abiertos, del más viejo al más nuevo (compartido entre todas las instancias)
const pilaModales = []
</script>

<script setup>
// Ventana modal accesible: se cierra con Escape o tocando afuera, lleva el
// foco al primer control al abrirse, lo mantiene adentro mientras está abierta
// y lo devuelve al control que la abrió al cerrarse.
import { ref, watch, nextTick, onBeforeUnmount, useId } from 'vue'
import BaseIcon from './BaseIcon.vue'

const props = defineProps({
  abierto: { type: Boolean, default: false },
  // Una confirmación que se abre encima de otro modal tiene que quedar adelante (error encontrado en la Etapa 7)
  encima: { type: Boolean, default: false },
  titulo: { type: String, required: true },
  ancho: { type: String, default: '460px' },
  cerrable: { type: Boolean, default: true }
})
const emit = defineEmits(['cerrar'])

const panel = ref(null)
const idTitulo = useId()
let focoAnterior = null

// Con dos modales abiertos (por ejemplo, una confirmación sobre un formulario),
// Escape cierra solo el de arriba y la página no vuelve a desplazarse hasta
// que se cierra el último.
function alTeclear (e) {
  if (pilaModales[pilaModales.length - 1] !== idTitulo) return
  if (e.key === 'Escape' && props.cerrable) emit('cerrar')
  if (e.key === 'Tab') atraparFoco(e)
}

// Tab y Mayús+Tab recorren solo los controles del modal: el foco no se va a
// la página de atrás, que queda tapada (WCAG 2.4.3; error B9 de la Etapa 8).
const ENFOCABLES = 'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])'
function atraparFoco (e) {
  const controles = [...(panel.value?.querySelectorAll(ENFOCABLES) || [])].filter((el) => el.offsetParent !== null)
  if (!controles.length) { e.preventDefault(); return }
  const primero = controles[0]
  const ultimo = controles[controles.length - 1]
  const dentro = panel.value.contains(document.activeElement)
  if (e.shiftKey && (document.activeElement === primero || !dentro)) { e.preventDefault(); ultimo.focus() }
  else if (!e.shiftKey && (document.activeElement === ultimo || !dentro)) { e.preventDefault(); primero.focus() }
}
function quitarDeLaPila () {
  const i = pilaModales.indexOf(idTitulo)
  if (i !== -1) pilaModales.splice(i, 1)
  document.removeEventListener('keydown', alTeclear)
  if (!pilaModales.length) document.body.style.overflow = ''
}

watch(() => props.abierto, async (abierto) => {
  if (abierto) {
    focoAnterior = document.activeElement
    pilaModales.push(idTitulo)
    document.addEventListener('keydown', alTeclear)
    document.body.style.overflow = 'hidden'
    await nextTick()
    const primero = panel.value?.querySelector('input, select, textarea, button:not(.cerrar)')
    ;(primero || panel.value)?.focus()
  } else {
    quitarDeLaPila()
    focoAnterior?.focus?.()
  }
}, { immediate: true })

onBeforeUnmount(quitarDeLaPila)
</script>

<template>
  <Teleport to="body">
    <Transition name="modal">
      <div v-if="abierto" class="fondo" :class="{ encima }" @mousedown.self="cerrable && emit('cerrar')">
        <div
          ref="panel"
          class="panel"
          role="dialog"
          aria-modal="true"
          :aria-labelledby="idTitulo"
          tabindex="-1"
          :style="{ maxWidth: ancho }"
        >
          <header class="cabecera">
            <h2 :id="idTitulo" class="titulo">{{ titulo }}</h2>
            <button v-if="cerrable" type="button" class="cerrar" aria-label="Cerrar" @click="emit('cerrar')">
              <BaseIcon nombre="x" :tamano="20" />
            </button>
          </header>
          <div class="cuerpo"><slot /></div>
          <footer v-if="$slots.acciones" class="acciones"><slot name="acciones" /></footer>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.fondo {
  position: fixed; inset: 0; z-index: 100; background: rgba(15, 42, 61, .45);
  display: flex; align-items: center; justify-content: center; padding: 16px;
}
.panel {
  width: 100%; max-height: calc(100vh - 32px); overflow: auto;
  background: #fff; border-radius: var(--radio-tarjeta); box-shadow: var(--sombra-flotante); outline: none;
}
.cabecera { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; padding: 18px 20px 0; }
.titulo { font-size: 18px; font-weight: 700; font-family: var(--fuente); }
.cerrar { border: 0; background: none; color: var(--texto-2); padding: 4px; border-radius: 6px; margin: -4px -6px 0 0; }
.cerrar:hover { background: #eef2ef; color: var(--pizarra); }
.cuerpo { padding: 10px 20px 18px; }
.acciones { display: flex; justify-content: flex-end; flex-wrap: wrap; gap: 10px; padding: 0 20px 20px; }
@media (max-width: 639px) {
  .fondo { align-items: flex-end; padding: 0; }
  .panel { border-radius: 16px 16px 0 0; max-height: 90vh; }
  .acciones { flex-direction: column-reverse; }
  .acciones :deep(.btn) { width: 100%; }
}
.modal-enter-active, .modal-leave-active { transition: opacity .18s; }
.modal-enter-from, .modal-leave-to { opacity: 0; }
.fondo.encima { z-index: 120; }
</style>
