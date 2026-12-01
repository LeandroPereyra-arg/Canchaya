<script setup>
// Barra de filtros del catálogo: texto, deporte y complejo (RF04)
import { computed } from 'vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseButton from '@/components/base/BaseButton.vue'

const texto = defineModel('texto', { type: String, default: '' })
const deporte = defineModel('deporte', { type: String, default: '' })
const complejo = defineModel('complejo', { type: String, default: '' })

const props = defineProps({
  deportes: { type: Array, default: () => [] },
  complejos: { type: Array, default: () => [] }
})

const opcionesComplejo = computed(() => props.complejos.map((c) => ({ valor: c.id, texto: c.nombre })))
const hayFiltros = computed(() => texto.value || deporte.value || complejo.value)

function limpiar () {
  texto.value = ''
  deporte.value = ''
  complejo.value = ''
}
</script>

<template>
  <form class="filtros tarjeta" role="search" @submit.prevent>
    <BaseInput v-model="texto" etiqueta="Buscar" placeholder="Nombre, complejo o piso" icono="search" tipo="search" />
    <BaseSelect v-model="deporte" etiqueta="Deporte" :opciones="deportes" placeholder="Todos los deportes" icono="field" />
    <BaseSelect v-model="complejo" etiqueta="Complejo" :opciones="opcionesComplejo" placeholder="Todos los complejos" icono="building" />
    <BaseButton variante="texto" :deshabilitado="!hayFiltros" class="limpiar" @click="limpiar">Limpiar filtros</BaseButton>
  </form>
</template>

<style scoped>
.filtros { display: grid; gap: 14px; grid-template-columns: 1.4fr 1fr 1fr auto; align-items: end; padding: 16px; }
.limpiar:disabled { background: transparent; }
@media (max-width: 1023px) { .filtros { grid-template-columns: 1fr 1fr; } }
@media (max-width: 639px) { .filtros { grid-template-columns: 1fr; } }
</style>
