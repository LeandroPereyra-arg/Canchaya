<script setup>
// Tarjeta de cancha: imagen, nombre, complejo, características y precio por hora
import { computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { imagenCancha } from '@/assets/canchas'
import { moneda } from '@/utils/formato'

const props = defineProps({
  cancha: { type: Object, required: true },
  // Texto opcional del próximo turno libre, por ejemplo "Libre 18:00"
  proximoLibre: { type: String, default: '' },
  fecha: { type: String, default: '' } // día elegido en el buscador ("AAAA-MM-DD")
})

const destino = computed(() => ({
  name: 'cancha',
  params: { id: props.cancha.id },
  query: props.fecha ? { fecha: props.fecha } : {}
}))
</script>

<template>
  <article class="tarjeta cancha">
    <RouterLink :to="destino" class="imagen" tabindex="-1" aria-hidden="true">
      <img :src="imagenCancha(cancha.deporte)" :alt="''" loading="lazy">
    </RouterLink>
    <div class="cuerpo">
      <div class="fila-espaciada titulo-fila">
        <h3 class="nombre">
          <RouterLink :to="destino">{{ cancha.nombre }}</RouterLink>
        </h3>
        <span v-if="proximoLibre" class="libre"><BaseIcon nombre="clock" :tamano="13" />{{ proximoLibre }}</span>
      </div>
      <p class="lugar"><BaseIcon nombre="pin" :tamano="14" />{{ cancha.complejo?.nombre }} · {{ cancha.complejo?.direccion }}</p>
      <div class="chips">
        <span class="chip">{{ cancha.deporte }}</span>
        <span class="chip">{{ cancha.tipo_piso }}</span>
        <span class="chip">{{ cancha.techada ? 'Techada' : 'Al aire libre' }}</span>
      </div>
      <div class="fila-espaciada pie">
        <p class="precio">{{ moneda(cancha.precio_hora) }} <span>/ hora</span></p>
        <BaseButton :to="destino" tamano="sm">Ver horarios</BaseButton>
      </div>
    </div>
  </article>
</template>

<style scoped>
.cancha { overflow: hidden; display: flex; flex-direction: column; transition: box-shadow .15s, transform .15s; }
.cancha:hover { box-shadow: 0 6px 18px rgba(15, 42, 61, .1); }
.imagen { display: block; height: 150px; overflow: hidden; background: #1e8b4c; }
.imagen img { width: 100%; height: 100%; object-fit: cover; }
.cuerpo { padding: 14px 16px 16px; display: flex; flex-direction: column; flex: 1; }
.titulo-fila { align-items: flex-start; }
.nombre { font-family: var(--fuente); font-size: 16.5px; font-weight: 700; }
.nombre a { color: var(--texto); }
.nombre a:hover { color: var(--verde); }
.libre {
  display: inline-flex; align-items: center; gap: 4px; white-space: nowrap;
  background: var(--conf-bg); color: var(--conf-tx); font-size: 12px; font-weight: 600; padding: 2px 8px; border-radius: 999px;
}
.lugar { display: flex; gap: 5px; align-items: center; color: var(--texto-2); font-size: 13.5px; margin: 3px 0 0; }
.chips { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 10px; }
.pie { margin-top: auto; padding-top: 14px; }
.precio { margin: 0; font-weight: 700; font-size: 18px; }
.precio span { font-weight: 400; font-size: 13px; color: var(--texto-2); }
</style>
