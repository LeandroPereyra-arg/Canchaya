<script setup>
// Detalle de una reserva con las acciones del personal (S10 panel lateral y S11):
// confirmar, registrar o anular pagos, marcar asistencia y cancelar (RF11, RF13).
import { ref, computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import EstadoBadge from './EstadoBadge.vue'
import PagosList from './PagosList.vue'
import PagoForm from './PagoForm.vue'
import { cambiarEstadoReserva, cancelarReserva } from '@/services/reservasService'
import { registrarPago, anularPago } from '@/services/pagosService'
import { useToast } from '@/composables/useToast'
import { useConfirmacion } from '@/composables/useConfirmacion'
import { useSesion } from '@/composables/useSesion'
import { formatoFechaLarga, formatoFechaCorta, formatoHora } from '@/utils/fechas'
import { duracion, moneda } from '@/utils/formato'

const props = defineProps({
  reserva: { type: Object, required: true },
  cerrable: { type: Boolean, default: false },
  enlaceDetalle: { type: Boolean, default: false }
})
const emit = defineEmits(['actualizada', 'cerrar'])

const toast = useToast()
const { confirmar } = useConfirmacion()
const { usuario } = useSesion()

const ocupado = ref('')
const pagoAbierto = ref(false)
const errorPago = ref('')

const r = computed(() => props.reserva)
const empezo = computed(() => new Date(r.value.inicio) <= new Date())
const activa = computed(() => ['pendiente', 'confirmada'].includes(r.value.estado))
// Seña anticipada de las reservas en línea (script 09)
const sena = computed(() => {
  const x = r.value
  if (!x.sena_requerida) return null
  const monto = moneda(x.sena_requerida)
  return {
    pendiente: { clase: 'aviso', icono: 'hourglass', texto: `Seña de ${monto} sin pagar · vence ${formatoFechaCorta(x.sena_vence)} ${formatoHora(x.sena_vence)}` },
    informada: { clase: 'info', icono: 'info', texto: `El cliente avisó que pagó la seña de ${monto} (operación ${x.sena_comprobante}). Verificala y registrala.` },
    pagada: { clase: 'ok', icono: 'check-circle', texto: `Seña de ${monto} pagada` },
    vencida: { clase: 'gris', icono: 'x-circle', texto: `Se canceló sola: la seña de ${monto} no se pagó a tiempo` }
  }[x.sena_estado] || null
})
const etiquetaTurno = computed(() => `${formatoFechaCorta(r.value.inicio)} de ${formatoHora(r.value.inicio)} a ${formatoHora(r.value.fin)}`)

async function ejecutar (clave, accion, mensajeOk) {
  ocupado.value = clave
  try {
    const nueva = await accion()
    emit('actualizada', nueva)
    if (mensajeOk) toast.exito(mensajeOk)
    return nueva
  } catch (e) {
    toast.error('No se pudo completar la acción', e.message)
  } finally {
    ocupado.value = ''
  }
}

const confirmarReserva = () => ejecutar('confirmar', () => cambiarEstadoReserva(r.value.id, 'confirmada'), 'Reserva confirmada')

async function marcar (estado) {
  const texto = estado === 'completada' ? 'asistió' : 'no se presentó'
  const ok = await confirmar({
    titulo: estado === 'completada' ? '¿Marcar asistencia?' : '¿Marcar como ausente?',
    mensaje: `Vas a registrar que ${r.value.titular} ${texto} al turno del ${etiquetaTurno.value}. Este estado es final.`,
    textoConfirmar: estado === 'completada' ? 'Sí, asistió' : 'Sí, ausente',
    peligro: estado === 'ausente'
  })
  if (ok) ejecutar(estado, () => cambiarEstadoReserva(r.value.id, estado), estado === 'completada' ? 'Asistencia registrada' : 'Reserva marcada como ausente')
}

async function cancelar () {
  const ok = await confirmar({
    titulo: '¿Cancelar la reserva?',
    mensaje: `${r.value.titular} · ${etiquetaTurno.value}. El horario quedará libre para otros clientes. Avisale por teléfono (${r.value.telefono_titular}).`,
    textoConfirmar: 'Sí, cancelar'
  })
  if (ok) ejecutar('cancelar', () => cancelarReserva(r.value.id, usuario.value, 'Cancelada por el complejo'), 'Reserva cancelada')
}

async function guardarPago (datos) {
  errorPago.value = ''
  ocupado.value = 'pago'
  try {
    const nueva = await registrarPago(r.value.id, datos) // la base registra quién lo cargó
    pagoAbierto.value = false
    emit('actualizada', nueva)
    toast.exito('Pago registrado', `Saldo pendiente: ${moneda(nueva.saldo)}`)
    // Si estaba pendiente, ofrece confirmarla (P07, paso 6)
    if (nueva.estado === 'pendiente') {
      const ok = await confirmar({ titulo: '¿Confirmar la reserva?', mensaje: 'La reserva tiene un pago registrado. ¿Querés pasarla a Confirmada?', textoConfirmar: 'Sí, confirmar', textoCancelar: 'Ahora no', peligro: false })
      if (ok) await confirmarReserva()
    }
  } catch (e) {
    errorPago.value = e.message
  } finally {
    ocupado.value = ''
  }
}

async function anular (pago) {
  const ok = await confirmar({
    titulo: '¿Anular el pago?',
    mensaje: `Se anula el pago de ${moneda(pago.monto)}. Queda en el historial como anulado y el saldo se recalcula.`,
    textoConfirmar: 'Sí, anular'
  })
  if (ok) ejecutar('anular', () => anularPago(pago.id), 'Pago anulado')
}
</script>

<template>
  <section class="panel-reserva" aria-label="Detalle de la reserva">
    <div class="fila-espaciada cabecera">
      <span class="muted pequeno">Reserva seleccionada</span>
      <button v-if="cerrable" type="button" class="cerrar" aria-label="Cerrar detalle" @click="emit('cerrar')">
        <BaseIcon nombre="x" :tamano="18" />
      </button>
    </div>
    <h2 class="titular">{{ r.titular }}</h2>
    <EstadoBadge :estado="r.estado" />
    <ul class="datos">
      <li><BaseIcon nombre="field" :tamano="16" />{{ r.cancha?.nombre }}</li>
      <li><BaseIcon nombre="calendar" :tamano="16" />{{ formatoFechaLarga(r.inicio) }}</li>
      <li><BaseIcon nombre="clock" :tamano="16" />{{ formatoHora(r.inicio) }} – {{ formatoHora(r.fin) }} ({{ duracion(r.duracion_min) }})</li>
      <li><BaseIcon nombre="phone" :tamano="16" /><a :href="`tel:${r.telefono_titular}`">{{ r.telefono_titular }}</a></li>
      <li v-if="!r.cliente" class="muted"><BaseIcon nombre="info" :tamano="16" />Reserva manual, sin cuenta</li>
      <li v-if="r.observaciones"><BaseIcon nombre="edit" :tamano="16" />{{ r.observaciones }}</li>
    </ul>
    <p v-if="sena" class="sena" :class="sena.clase" role="status"><BaseIcon :nombre="sena.icono" :tamano="16" />{{ sena.texto }}</p>

    <h3 class="subtitulo">Pagos</h3>
    <PagosList :reserva="r" :permitir-anular="r.estado !== 'cancelada'" @anular="anular" />

    <div class="acciones">
      <BaseButton v-if="r.estado === 'pendiente'" bloque icono="check-circle" :cargando="ocupado === 'confirmar'" @click="confirmarReserva">Confirmar reserva</BaseButton>
      <BaseButton
        v-if="r.estado !== 'cancelada' && r.saldo > 0"
        bloque
        :variante="r.estado === 'pendiente' ? 'secundario' : 'primario'"
        icono="money"
        @click="errorPago = ''; pagoAbierto = true"
      >
        {{ ['pendiente', 'informada'].includes(r.sena_estado) && r.pagado === 0 ? 'Registrar seña' : 'Registrar pago' }}
      </BaseButton>
      <div v-if="r.estado === 'confirmada'" class="asistencia">
        <BaseButton variante="secundario" tamano="sm" icono="check" :deshabilitado="!empezo" :cargando="ocupado === 'completada'" @click="marcar('completada')">Asistió</BaseButton>
        <BaseButton variante="secundario" tamano="sm" icono="alert-circle" :deshabilitado="!empezo" :cargando="ocupado === 'ausente'" @click="marcar('ausente')">Ausente</BaseButton>
      </div>
      <p v-if="r.estado === 'confirmada' && !empezo" class="muted pequeno nota">La asistencia se marca desde las {{ formatoHora(r.inicio) }}.</p>
      <BaseButton v-if="activa" variante="texto" bloque class="peligro" :cargando="ocupado === 'cancelar'" @click="cancelar">Cancelar reserva</BaseButton>
      <BaseButton v-if="enlaceDetalle" variante="texto" bloque :to="{ name: 'detalle-reserva', params: { id: r.id } }" icono-derecha="chevron-right">Ver detalle completo</BaseButton>
    </div>

    <PagoForm
      :abierto="pagoAbierto"
      :reserva="r"
      :guardando="ocupado === 'pago'"
      :error-servidor="errorPago"
      @cerrar="pagoAbierto = false"
      @enviar="guardarPago"
    />
  </section>
</template>

<style scoped>
.sena { display: flex; gap: 8px; align-items: flex-start; font-size: 13.5px; border-radius: 8px; padding: 8px 10px; margin: 0 0 12px; }
.sena :deep(svg) { flex: none; margin-top: 2px; }
.sena.aviso { background: #fffaeb; color: #78350f; border: 1px solid #f5c451; }
.sena.info { background: #eff6ff; color: #1e3a8a; border: 1px solid #93c5fd; }
.sena.ok { background: #f0fdf4; color: #14532d; border: 1px solid #86efac; }
.sena.gris { background: #f4f4f5; color: #3f3f46; border: 1px solid #d4d4d8; }
.cabecera { margin-bottom: 2px; }
.cerrar { border: 0; background: none; color: var(--texto-2); padding: 4px; border-radius: 6px; }
.cerrar:hover { background: #eef2ef; }
.titular { font-family: var(--fuente); font-size: 19px; font-weight: 700; margin: 0 0 6px; color: var(--texto); }
.datos { list-style: none; margin: 14px 0; padding: 0; display: flex; flex-direction: column; gap: 7px; font-size: 14px; }
.datos li { display: flex; gap: 8px; align-items: flex-start; }
.datos li :deep(svg) { color: var(--verde); margin-top: 2px; }
.subtitulo { font-family: var(--fuente); font-size: 14px; font-weight: 700; margin: 14px 0 4px; padding-top: 12px; border-top: 1px solid var(--borde); }
.acciones { display: flex; flex-direction: column; gap: 8px; margin-top: 16px; }
.asistencia { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
.nota { margin: -2px 0 0; }
.peligro { color: var(--error); }
.peligro:hover { background: var(--error-fondo); color: #991b1b; }
</style>
