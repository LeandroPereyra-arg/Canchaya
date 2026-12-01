<script setup>
// Fila (en la computadora) o tarjeta (en el celular) con los datos de una reserva.
// Las acciones se reciben por el slot "acciones".
import { computed } from 'vue'
import EstadoBadge from './EstadoBadge.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { formatoHora, nombreDia } from '@/utils/fechas'
import { moneda, duracion } from '@/utils/formato'

const props = defineProps({
  reserva: { type: Object, required: true },
  mostrarTitular: { type: Boolean, default: false } // para el personal
})

const fecha = computed(() => new Date(props.reserva.inicio))
const mes = computed(() => fecha.value.toLocaleDateString('es-AR', { month: 'short' }).replace('.', '').toUpperCase())
</script>

<template>
  <article class="tarjeta item">
    <div class="calendario" :aria-label="fecha.toLocaleDateString('es-AR')">
      <span class="dia-semana">{{ nombreDia(fecha, true) }}</span>
      <b>{{ fecha.getDate() }}</b>
      <span>{{ mes }}</span>
    </div>
    <div class="datos">
      <p class="titulo">{{ reserva.cancha?.nombre }}</p>
      <p class="muted pequeno lugar"><BaseIcon nombre="pin" :tamano="13" />{{ reserva.complejo?.nombre }}</p>
      <p class="pequeno horario"><BaseIcon nombre="clock" :tamano="14" />{{ formatoHora(reserva.inicio) }} – {{ formatoHora(reserva.fin) }} · {{ duracion(reserva.duracion_min) }}</p>
      <p v-if="mostrarTitular" class="pequeno"><BaseIcon nombre="user" :tamano="14" />{{ reserva.titular }}</p>
    </div>
    <div class="estado"><EstadoBadge :estado="reserva.estado" /></div>
    <dl class="montos">
      <div><dt>Total</dt><dd>{{ moneda(reserva.precio_total) }}</dd></div>
      <div><dt>Pagado</dt><dd>{{ moneda(reserva.pagado) }}</dd></div>
      <div><dt>Saldo</dt><dd class="negrita">{{ moneda(reserva.saldo) }}</dd></div>
    </dl>
    <div v-if="$slots.acciones" class="acciones"><slot name="acciones" /></div>
    <div v-if="$slots.pie" class="pie"><slot name="pie" /></div>
  </article>
</template>

<style scoped>
.item {
  display: grid; align-items: center; gap: 16px; padding: 14px 16px;
  grid-template-columns: 64px minmax(0, 1.5fr) auto minmax(0, 1fr) auto;
}
.calendario {
  width: 64px; height: 68px; border-radius: 10px; background: #f1f5f2; border: 1px solid var(--borde);
  display: flex; flex-direction: column; align-items: center; justify-content: center; line-height: 1.1;
}
.calendario b { font-size: 21px; color: var(--pizarra); }
.calendario span { font-size: 11px; color: var(--texto-2); font-weight: 600; }
.dia-semana { text-transform: capitalize; }
.datos p { margin: 0; display: flex; align-items: center; gap: 5px; }
.titulo { font-weight: 700; font-size: 15.5px; }
.lugar { margin-bottom: 2px !important; }
.montos { display: flex; gap: 16px; margin: 0; font-size: 13px; }
.montos dt { color: var(--texto-2); font-size: 12px; }
.montos dd { margin: 0; }
.acciones { display: flex; gap: 8px; flex-wrap: wrap; justify-content: flex-end; }
.pie { grid-column: 1 / -1; }
@media (max-width: 1023px) {
  .item { grid-template-columns: 64px 1fr auto; }
  .montos { grid-column: 2 / -1; }
  .acciones { grid-column: 1 / -1; justify-content: flex-start; }
}
@media (max-width: 639px) {
  .item { grid-template-columns: 56px 1fr; gap: 12px; }
  .calendario { width: 56px; height: 60px; }
  .estado { grid-column: 2; }
  .montos { grid-column: 1 / -1; justify-content: space-between; background: #f8faf8; padding: 8px 10px; border-radius: 8px; }
  .acciones :deep(.btn) { flex: 1; }
}
</style>
