<script setup>
// Formulario de seña o pago dentro de una ventana (P07, CU registrar pago).
// Valida en el navegador y avisa a la vista con el evento "enviar".
import { reactive, ref, computed, watch } from 'vue'
import BaseModal from '@/components/base/BaseModal.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import { TIPOS_PAGO, METODOS_PAGO } from '@/data/constantes'
import { requerido, numeroPositivo, maxLongitud, validar } from '@/utils/validaciones'
import { claveDia } from '@/utils/fechas'
import { moneda } from '@/utils/formato'

const props = defineProps({
  abierto: { type: Boolean, default: false },
  reserva: { type: Object, default: null },
  guardando: { type: Boolean, default: false },
  errorServidor: { type: String, default: '' }
})
const emit = defineEmits(['cerrar', 'enviar'])

// Si el cliente avisó que pagó la seña, el formulario ya viene con esos datos
const senaInformada = computed(() => ['pendiente', 'informada'].includes(props.reserva?.sena_estado) && props.reserva?.pagado === 0)
const inicial = () => senaInformada.value
  ? { tipo: 'sena', monto: String(Math.min(props.reserva.sena_requerida, props.reserva.saldo)), metodo: 'transferencia', fecha: claveDia(new Date()), comprobante: props.reserva.sena_comprobante || '' }
  : { tipo: props.reserva?.pagado ? 'pago' : 'sena', monto: '', metodo: 'efectivo', fecha: claveDia(new Date()), comprobante: '' }
const datos = reactive(inicial())
const errores = ref({})

watch(() => props.abierto, (v) => {
  if (v) { Object.assign(datos, inicial()); errores.value = {} }
})

const opcionesTipo = Object.entries(TIPOS_PAGO).map(([valor, texto]) => ({ valor, texto }))
const opcionesMetodo = Object.entries(METODOS_PAGO).map(([valor, texto]) => ({ valor, texto }))
const saldo = computed(() => props.reserva?.saldo ?? 0)

const reglas = {
  tipo: [requerido('Elegí el tipo.')],
  monto: [
    requerido('Ingresá el monto.'),
    numeroPositivo('El monto tiene que ser mayor que cero.'),
    (v) => (Number(v) > saldo.value ? `El monto no puede superar el saldo (${moneda(saldo.value)}).` : '')
  ],
  metodo: [requerido('Elegí el método de pago.')],
  fecha: [requerido('Ingresá la fecha.')],
  comprobante: [maxLongitud(80)]
}

function enviar () {
  const r = validar(datos, reglas)
  errores.value = r.errores
  if (!r.valido) return
  const [a, m, d] = datos.fecha.split('-').map(Number)
  const ahora = new Date()
  emit('enviar', { ...datos, monto: Number(datos.monto), fecha: new Date(a, m - 1, d, ahora.getHours(), ahora.getMinutes()).toISOString() })
}

function completarSaldo () {
  datos.monto = String(saldo.value)
  datos.tipo = 'pago'
}
</script>

<template>
  <BaseModal :abierto="abierto" titulo="Registrar seña o pago" @cerrar="emit('cerrar')">
    <form v-if="reserva" class="pila" novalidate @submit.prevent="enviar">
      <p class="muted pequeno resumen">
        {{ reserva.titular }} · {{ reserva.cancha?.nombre }} · Saldo pendiente <b>{{ moneda(saldo) }}</b>
      </p>
      <AlertBanner v-if="errorServidor" tipo="error" :titulo="errorServidor" />
      <AlertBanner v-if="reserva.sena_estado === 'informada'" tipo="info" titulo="El cliente avisó que pagó la seña">
        Operación {{ reserva.sena_comprobante }}. Verificá que el dinero haya llegado a la cuenta del complejo antes de registrarla.
      </AlertBanner>
      <div class="grilla-2">
        <BaseSelect v-model="datos.tipo" etiqueta="Tipo" :opciones="opcionesTipo" requerido :error="errores.tipo" />
        <div>
          <BaseInput v-model="datos.monto" etiqueta="Monto ($)" tipo="number" min="1" step="100" inputmode="numeric" requerido :error="errores.monto" />
          <button v-if="saldo > 0" type="button" class="saldo" @click="completarSaldo">Usar el saldo completo</button>
        </div>
        <BaseSelect v-model="datos.metodo" etiqueta="Método" :opciones="opcionesMetodo" requerido :error="errores.metodo" />
        <BaseInput v-model="datos.fecha" etiqueta="Fecha" tipo="date" requerido :error="errores.fecha" />
      </div>
      <BaseInput
        v-if="datos.metodo !== 'efectivo'"
        v-model="datos.comprobante"
        etiqueta="N.º de operación o comprobante (opcional)"
        placeholder="Por ejemplo, MP-58213"
        :error="errores.comprobante"
      />
      <div class="acciones">
        <BaseButton variante="secundario" @click="emit('cerrar')">Cancelar</BaseButton>
        <BaseButton tipo="submit" icono="money" :cargando="guardando" texto-cargando="Guardando…">Guardar pago</BaseButton>
      </div>
    </form>
  </BaseModal>
</template>

<style scoped>
.resumen { margin: 0; }
.saldo { border: 0; background: none; color: var(--verde); font-size: 12.5px; font-weight: 600; padding: 4px 0 0; }
.acciones { display: flex; justify-content: flex-end; gap: 10px; padding-top: 6px; }
@media (max-width: 639px) {
  .acciones { flex-direction: column-reverse; }
  .acciones :deep(.btn) { width: 100%; }
}
</style>
