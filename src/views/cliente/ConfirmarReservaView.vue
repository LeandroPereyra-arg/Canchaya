<script setup>
// S07 · Confirmar reserva (RF06, RF07, CU01 pasos 5 a 7)
import { ref, computed, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import AlertBanner from '@/components/feedback/AlertBanner.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import { obtenerCancha } from '@/services/canchasService'
import { crearReserva, calcularSena } from '@/services/reservasService'
import { SENA_PLAZOS } from '@/data/constantes'
import { useSesion } from '@/composables/useSesion'
import { useToast } from '@/composables/useToast'
import { imagenCancha } from '@/assets/canchas'
import { formatoFechaLarga, formatoHora, horasEntre, claveDia } from '@/utils/fechas'
import { moneda, duracion } from '@/utils/formato'
import { REGLAS } from '@/data/constantes'

const route = useRoute()
const router = useRouter()
const { usuario } = useSesion()
const toast = useToast()

const { cancha: canchaId, inicio, fin } = route.query
const cancha = ref(null)
const cargando = ref(true)
const enviando = ref(false)
const error = ref(null) // { titulo, mensaje, ocupado }

const datosValidos = computed(() => canchaId && inicio && fin && !Number.isNaN(Date.parse(inicio)) && !Number.isNaN(Date.parse(fin)))
const horas = computed(() => (datosValidos.value ? horasEntre(inicio, fin) : 0))
const total = computed(() => (cancha.value ? cancha.value.precio_hora * horas.value : 0))
// Seña anticipada que pide el complejo (script 09)
const porcentajeSena = computed(() => cancha.value?.complejo?.sena_porcentaje || 0)
const sena = computed(() => calcularSena(total.value, porcentajeSena.value))
const plazoSena = computed(() => {
  const min = cancha.value?.complejo?.sena_plazo_min || 120
  return SENA_PLAZOS.find((p) => p.valor === min)?.texto || `${min} minutos`
})

const recargar = () => window.location.reload()

onMounted(async () => {
  try {
    if (datosValidos.value) cancha.value = await obtenerCancha(canchaId)
  } catch (e) {
    error.value = { titulo: 'No pudimos cargar los datos de la cancha', mensaje: e.message }
  } finally {
    cargando.value = false
  }
})

async function confirmar () {
  error.value = null
  enviando.value = true
  try {
    await crearReserva({ cancha_id: canchaId, inicio, fin, cliente_id: usuario.value.id })
    const cuando = `${formatoFechaLarga(inicio)} · ${formatoHora(inicio)} a ${formatoHora(fin)}`
    if (sena.value) toast.info('Reserva creada: falta pagar la seña', `${cuando}. Los datos para pagar ${moneda(sena.value)} están en Mis reservas.`)
    else toast.exito('Reserva creada', cuando, { enlace: { texto: 'Ver en Mis reservas', to: { name: 'mis-reservas' } } })
    router.push({ name: 'mis-reservas' })
  } catch (e) {
    error.value = { titulo: e.message, ocupado: e.codigo === 'HORARIO_OCUPADO' }
  } finally {
    enviando.value = false
  }
}

function elegirOtro () {
  router.push({ name: 'cancha', params: { id: canchaId }, query: { fecha: claveDia(inicio), ...(error.value?.ocupado && { aviso: 'ocupado' }) } })
}
</script>

<template>
  <div class="contenedor pagina estrecha">
    <SkeletonLoader v-if="cargando" variante="lista" :cantidad="2" />

    <ErrorCarga v-else-if="error && !cancha" :mensaje="error.mensaje" :titulo="error.titulo" @reintentar="recargar" />

    <EmptyState v-else-if="!datosValidos || !cancha" icono="calendar" titulo="No hay un horario para confirmar" mensaje="Elegí una cancha y un horario libre para continuar.">
      <BaseButton :to="{ name: 'catalogo' }">Buscar canchas</BaseButton>
    </EmptyState>

    <template v-else>
      <nav class="migas" aria-label="Ubicación">
        <RouterLink :to="{ name: 'cancha', params: { id: cancha.id }, query: { fecha: claveDia(inicio) } }">‹ Volver a {{ cancha.nombre }}</RouterLink>
      </nav>
      <h1>Confirmá tu reserva</h1>
      <p class="muted">Revisá los datos antes de confirmar. Paso 3 de 3.</p>

      <AlertBanner v-if="error" tipo="error" :titulo="error.titulo" :texto-accion="error.ocupado ? 'Elegir otro horario' : ''" class="alerta" @accion="elegirOtro">
        <template v-if="error.ocupado">Otro cliente confirmó ese turno antes. Tu reserva no se guardó.</template>
      </AlertBanner>

      <div class="tarjeta resumen">
        <img :src="imagenCancha(cancha.deporte)" alt="" class="imagen">
        <div class="tarjeta-cuerpo">
          <h2 class="nombre">{{ cancha.nombre }}</h2>
          <p class="muted lugar"><BaseIcon nombre="pin" :tamano="15" />{{ cancha.complejo.nombre }} · {{ cancha.complejo.direccion }}</p>
          <ul class="datos">
            <li><BaseIcon nombre="calendar" :tamano="18" />{{ formatoFechaLarga(inicio) }}</li>
            <li><BaseIcon nombre="clock" :tamano="18" />{{ formatoHora(inicio) }} a {{ formatoHora(fin) }} · {{ duracion(Math.round(horas * 60)) }}</li>
            <li><BaseIcon nombre="user" :tamano="18" />A nombre de {{ usuario.nombre }} · {{ usuario.telefono }}</li>
          </ul>
          <div class="precio">
            <p class="fila-espaciada muted"><span>{{ moneda(cancha.precio_hora) }} × {{ horas.toLocaleString('es-AR') }} h</span><span>{{ moneda(total) }}</span></p>
            <p class="fila-espaciada total"><b>Total</b><b class="importe">{{ moneda(total) }}</b></p>
            <template v-if="sena">
              <p class="fila-espaciada sena"><span>Seña para confirmar ({{ porcentajeSena }} %)</span><b>{{ moneda(sena) }}</b></p>
              <p class="fila-espaciada muted"><span>Resto, en el complejo</span><span>{{ moneda(total - sena) }}</span></p>
            </template>
          </div>
        </div>
      </div>

      <AlertBanner v-if="sena" tipo="aviso" :titulo="`Este complejo pide una seña de ${moneda(sena)}`" class="alerta">
        Tenés {{ plazoSena }} para pagarla por transferencia{{ cancha.complejo.pago_link ? ' o Mercado Pago' : '' }}; los datos aparecen en Mis reservas al confirmar.
        Si no se paga a tiempo, la reserva se cancela sola y el turno queda libre.
      </AlertBanner>
      <AlertBanner tipo="info" titulo="Política de cancelación" class="alerta">
        Podés cancelar desde Mis reservas hasta {{ REGLAS.horasMinimasCancelacion }} h antes del turno. Después, comunicate con el complejo al {{ cancha.complejo.telefono }}.
        <template v-if="!sena">La seña y el pago se abonan en el complejo.</template>
      </AlertBanner>

      <div class="acciones">
        <BaseButton variante="secundario" :to="{ name: 'cancha', params: { id: cancha.id }, query: { fecha: claveDia(inicio) } }">Cambiar horario</BaseButton>
        <BaseButton icono="check-circle" :cargando="enviando" texto-cargando="Reservando…" @click="confirmar">Confirmar reserva</BaseButton>
      </div>
    </template>
  </div>
</template>

<style scoped>
.estrecha { max-width: 720px; }
.alerta { margin: 16px 0; }
.resumen { overflow: hidden; display: grid; grid-template-columns: 220px 1fr; margin-top: 18px; }
.imagen { width: 100%; height: 100%; min-height: 180px; object-fit: cover; }
.nombre { font-size: 20px; }
.lugar { display: flex; gap: 5px; align-items: center; margin: 2px 0 0; font-size: 14px; }
.datos { list-style: none; padding: 0; margin: 14px 0; display: flex; flex-direction: column; gap: 8px; }
.datos li { display: flex; gap: 9px; align-items: center; }
.datos li :deep(svg) { color: var(--verde); }
.precio { border-top: 1px solid var(--borde); padding-top: 10px; }
.precio p { margin: 0 0 4px; }
.importe { font-family: var(--fuente-titulos); font-size: 26px; }
.sena { border-top: 1px dashed var(--borde); padding-top: 6px; margin-top: 6px !important; color: #92400e; }
.acciones { display: flex; justify-content: flex-end; gap: 10px; margin-top: 18px; }
@media (max-width: 639px) {
  .resumen { grid-template-columns: 1fr; }
  .imagen { height: 140px; min-height: 0; }
  .acciones { flex-direction: column-reverse; }
  .acciones :deep(.btn) { width: 100%; }
}
</style>
