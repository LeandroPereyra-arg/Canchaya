<script setup>
// Logo de CanchaYa. Sobre fondos claros se muestra con su fondo negro
// redondeado; sobre fondos oscuros (claro = true), la versión sin fondo.
import { computed } from 'vue'
import logo from '@/assets/marca/logo.webp'
import logoSinFondo from '@/assets/marca/logo-transparente.webp'

const props = defineProps({
  claro: { type: Boolean, default: false }, // fondo oscuro detrás del logo
  tamano: { type: Number, default: 30 }, // tamaño de referencia (el logo mide 1,7 veces de alto)
  texto: { type: String, default: 'CanchaYa' } // texto alternativo
})
const alto = computed(() => Math.round(props.tamano * 1.7))
const ancho = computed(() => Math.round(alto.value * (props.claro ? 1.6 : 1.61)))
</script>

<template>
  <img
    class="marca"
    :src="claro ? logoSinFondo : logo"
    :alt="texto"
    :width="ancho"
    :height="alto"
    decoding="async"
  >
</template>

<style scoped>
.marca { display: block; height: auto; max-width: 100%; }
</style>
