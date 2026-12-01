<script setup>
// Botón de la identidad visual: primario, secundario, texto o peligro.
// Si recibe "to", se comporta como enlace de Vue Router.
import { computed } from 'vue'
import BaseIcon from './BaseIcon.vue'

const props = defineProps({
  variante: { type: String, default: 'primario', validator: (v) => ['primario', 'secundario', 'texto', 'peligro', 'lima'].includes(v) },
  tamano: { type: String, default: 'md', validator: (v) => ['md', 'sm'].includes(v) },
  tipo: { type: String, default: 'button' },
  to: { type: [String, Object], default: null },
  href: { type: String, default: '' }, // enlace externo: se abre en otra pestaña
  icono: { type: String, default: '' },
  iconoDerecha: { type: String, default: '' },
  cargando: { type: Boolean, default: false },
  textoCargando: { type: String, default: '' },
  deshabilitado: { type: Boolean, default: false },
  bloque: { type: Boolean, default: false }
})

const clases = computed(() => [
  'btn', `btn-${props.variante}`, `btn-${props.tamano}`,
  { 'btn-bloque': props.bloque, 'btn-cargando': props.cargando }
])
</script>

<template>
  <a v-if="href && !deshabilitado" :href="href" target="_blank" rel="noopener noreferrer" :class="clases">
    <BaseIcon v-if="icono" :nombre="icono" :tamano="tamano === 'sm' ? 16 : 18" />
    <span><slot /></span>
    <BaseIcon v-if="iconoDerecha" :nombre="iconoDerecha" :tamano="tamano === 'sm' ? 16 : 18" />
  </a>
  <RouterLink v-else-if="to && !deshabilitado" :to="to" :class="clases">
    <BaseIcon v-if="icono" :nombre="icono" :tamano="tamano === 'sm' ? 16 : 18" />
    <span><slot /></span>
    <BaseIcon v-if="iconoDerecha" :nombre="iconoDerecha" :tamano="tamano === 'sm' ? 16 : 18" />
  </RouterLink>
  <button
    v-else
    :type="tipo"
    :class="clases"
    :disabled="deshabilitado || cargando"
    :aria-busy="cargando ? 'true' : null"
  >
    <BaseIcon v-if="cargando" nombre="loader" class="giro" :tamano="tamano === 'sm' ? 16 : 18" />
    <BaseIcon v-else-if="icono" :nombre="icono" :tamano="tamano === 'sm' ? 16 : 18" />
    <span>
      <template v-if="cargando && textoCargando">{{ textoCargando }}</template>
      <slot v-else />
    </span>
    <BaseIcon v-if="iconoDerecha && !cargando" :nombre="iconoDerecha" :tamano="tamano === 'sm' ? 16 : 18" />
  </button>
</template>

<style scoped>
.btn {
  display: inline-flex; align-items: center; justify-content: center; gap: 8px;
  height: var(--alto-control); padding: 0 18px;
  border-radius: var(--radio); border: 1.5px solid transparent;
  font-weight: 600; font-size: 15px; line-height: 1; white-space: nowrap;
  text-decoration: none; transition: background-color .15s, border-color .15s, color .15s;
}
.btn:hover { text-decoration: none; }
.btn-sm { height: 36px; padding: 0 13px; font-size: 14px; }
.btn-bloque { display: flex; width: 100%; }

.btn-primario { background: var(--verde); color: #fff; }
.btn-primario:hover { background: var(--verde-oscuro); color: #fff; }

.btn-secundario { background: #fff; color: var(--pizarra); border-color: #b9c4bd; }
.btn-secundario:hover { border-color: var(--pizarra); color: var(--pizarra); }

.btn-texto { background: transparent; color: var(--verde); padding: 0 8px; }
.btn-texto:hover { background: var(--verde-fondo); color: var(--verde-oscuro); }

.btn-peligro { background: var(--error); color: #fff; }
.btn-peligro:hover { background: #991b1b; color: #fff; }

.btn-lima { background: var(--lima); color: var(--pizarra); }
.btn-lima:hover { background: #a6d33a; color: var(--pizarra); }

.btn:disabled { background: var(--deshabilitado); color: #7d8781; border-color: transparent; cursor: not-allowed; }
.btn-cargando:disabled { background: var(--verde); color: #fff; opacity: .85; cursor: progress; }
.btn-secundario.btn-cargando:disabled { background: #fff; color: var(--pizarra); border-color: #b9c4bd; }
.giro { animation: girar .8s linear infinite; }
</style>
