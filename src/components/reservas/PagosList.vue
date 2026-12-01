<script setup>
// Lista de señas y pagos de una reserva con total, pagado y saldo (RF09, RF13)
import BaseIcon from '@/components/base/BaseIcon.vue'
import { TIPOS_PAGO, METODOS_PAGO } from '@/data/constantes'
import { formatoFecha } from '@/utils/fechas'
import { moneda } from '@/utils/formato'

defineProps({
  reserva: { type: Object, required: true },
  permitirAnular: { type: Boolean, default: false }
})
defineEmits(['anular'])
</script>

<template>
  <div class="pagos">
    <ul v-if="reserva.pagos.length" class="lista">
      <li v-for="p in reserva.pagos" :key="p.id" :class="{ anulado: p.estado === 'anulado' }">
        <div>
          <strong>{{ TIPOS_PAGO[p.tipo] }} · {{ METODOS_PAGO[p.metodo] }}</strong>
          <span class="muted pequeno">
            {{ formatoFecha(p.fecha) }}<template v-if="p.comprobante"> · Comprobante {{ p.comprobante }}</template>
            <template v-if="p.estado === 'anulado'"> · Anulado</template>
          </span>
        </div>
        <div class="derecha">
          <span class="monto">{{ moneda(p.monto) }}</span>
          <button
            v-if="permitirAnular && p.estado === 'registrado'"
            type="button"
            class="anular"
            :aria-label="`Anular ${TIPOS_PAGO[p.tipo].toLowerCase()} de ${moneda(p.monto)}`"
            @click="$emit('anular', p)"
          >
            <BaseIcon nombre="x-circle" :tamano="16" />Anular
          </button>
        </div>
      </li>
    </ul>
    <p v-else class="muted pequeno sin-pagos">Todavía no hay pagos registrados.</p>
    <div class="totales">
      <span>Total {{ moneda(reserva.precio_total) }} · Pagado {{ moneda(reserva.pagado) }}</span>
      <strong>Saldo {{ moneda(reserva.saldo) }}</strong>
    </div>
  </div>
</template>

<style scoped>
.lista { list-style: none; margin: 0; padding: 0; }
.lista li { display: flex; justify-content: space-between; gap: 12px; padding: 10px 0; border-bottom: 1px solid #edf1ee; }
.lista li > div:first-child { display: flex; flex-direction: column; }
.anulado strong, .anulado .monto { text-decoration: line-through; color: var(--texto-2); }
.derecha { display: flex; flex-direction: column; align-items: flex-end; gap: 2px; }
.monto { font-weight: 700; }
.anular { border: 0; background: none; color: var(--error); font-size: 12.5px; font-weight: 600; display: flex; gap: 4px; align-items: center; padding: 2px 0; }
.sin-pagos { margin: 4px 0 8px; }
.totales { display: flex; justify-content: space-between; flex-wrap: wrap; gap: 6px; margin-top: 10px; font-size: 14px; }
.totales strong { font-family: var(--fuente-titulos); font-size: 18px; }
</style>
