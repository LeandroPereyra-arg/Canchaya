<script setup>
// Seña anticipada de una reserva en línea, vista por el cliente (script 09).
// Muestra cuánto pagar, hasta cuándo y cómo (alias o CBU, link de pago), y
// permite avisar al complejo que ya se pagó, con el número de operación.
import { ref, computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { useToast } from '@/composables/useToast'
import { formatoHora, formatoFechaCorta, claveDia } from '@/utils/fechas'
import { moneda } from '@/utils/formato'

const props = defineProps({
  reserva: { type: Object, required: true },
  enviando: { type: Boolean, default: false },
  error: { type: String, default: '' }
})
const emit = defineEmits(['informar'])
const toast = useToast()

const abierto = ref(false)
const comprobante = ref('')
const errorLocal = ref('')

const complejo = computed(() => props.reserva.complejo || {})
const vence = computed(() => new Date(props.reserva.sena_vence))
const textoVence = computed(() => {
  const hoy = claveDia(new Date()) === claveDia(vence.value)
  return hoy ? `las ${formatoHora(vence.value)}` : `el ${formatoFechaCorta(vence.value)} a las ${formatoHora(vence.value)}`
})
const informada = computed(() => props.reserva.sena_estado === 'informada')

async function copiar (texto) {
  try {
    await navigator.clipboard.writeText(texto)
    toast.exito('Copiado', texto)
  } catch {
    toast.info('Copialo a mano', texto)
  }
}

function enviar () {
  const valor = comprobante.value.trim()
  errorLocal.value = valor.length < 3 ? 'Ingresá el número de operación o del comprobante.' : ''
  if (errorLocal.value) return
  emit('informar', valor)
}
</script>

<template>
  <section class="sena" :class="{ informada }" :aria-label="informada ? 'Seña informada' : 'Seña pendiente'">
    <template v-if="informada">
      <p class="titulo"><BaseIcon nombre="check-circle" :tamano="18" />Avisaste que pagaste la seña de {{ moneda(reserva.sena_requerida) }}</p>
      <p class="texto">Operación {{ reserva.sena_comprobante }}. El complejo la va a verificar y confirmar tu reserva.</p>
    </template>
    <template v-else>
      <p class="titulo"><BaseIcon nombre="hourglass" :tamano="18" />Pagá la seña de {{ moneda(reserva.sena_requerida) }} antes de {{ textoVence }}</p>
      <p class="texto">Si no se paga a tiempo, la reserva se cancela sola y el turno queda libre. El resto ({{ moneda(reserva.precio_total - reserva.sena_requerida) }}) se paga en el complejo.</p>
      <dl class="datos-pago">
        <div v-if="complejo.pago_alias">
          <dt>Alias o CBU</dt>
          <dd><b>{{ complejo.pago_alias }}</b> <button type="button" class="copiar" @click="copiar(complejo.pago_alias)">Copiar</button></dd>
        </div>
        <div v-if="complejo.pago_titular"><dt>Titular</dt><dd>{{ complejo.pago_titular }}</dd></div>
      </dl>
      <div class="acciones">
        <BaseButton v-if="complejo.pago_link" :href="complejo.pago_link" variante="secundario" tamano="sm" icono="money">Pagar con Mercado Pago</BaseButton>
        <BaseButton v-if="!abierto" tamano="sm" icono="check" @click="abierto = true">Ya pagué</BaseButton>
      </div>
      <form v-if="abierto" class="informar" novalidate @submit.prevent="enviar">
        <BaseInput
          v-model="comprobante"
          etiqueta="Número de operación o del comprobante"
          placeholder="Por ejemplo, 98765432"
          ayuda="Lo encontrás en el comprobante de la transferencia o de Mercado Pago."
          requerido
          :error="errorLocal || error"
        />
        <div class="acciones">
          <BaseButton variante="texto" tamano="sm" @click="abierto = false">Cancelar</BaseButton>
          <BaseButton tipo="submit" tamano="sm" :cargando="enviando" texto-cargando="Avisando…">Avisar al complejo</BaseButton>
        </div>
      </form>
    </template>
  </section>
</template>

<style scoped>
.sena { border: 1.5px solid #f5c451; background: #fffaeb; border-radius: 10px; padding: 12px 14px; display: flex; flex-direction: column; gap: 8px; }
.sena.informada { border-color: #86efac; background: #f0fdf4; }
.titulo { margin: 0; font-weight: 700; display: flex; align-items: center; gap: 7px; color: var(--pizarra); }
.titulo :deep(svg) { color: #b45309; flex: none; }
.informada .titulo :deep(svg) { color: var(--verde); }
.texto { margin: 0; font-size: 14px; color: var(--texto-2); }
.datos-pago { display: flex; flex-wrap: wrap; gap: 6px 22px; margin: 0; font-size: 14px; }
.datos-pago dt { font-size: 12px; color: var(--texto-2); }
.datos-pago dd { margin: 0; display: flex; align-items: center; gap: 8px; }
.copiar { border: 1px solid var(--borde-fuerte); background: #fff; border-radius: 6px; font-size: 12.5px; font-weight: 600; padding: 3px 9px; color: var(--verde); }
.acciones { display: flex; flex-wrap: wrap; gap: 8px; }
.informar { display: flex; flex-direction: column; gap: 8px; border-top: 1px dashed #f5c451; padding-top: 10px; }
</style>
