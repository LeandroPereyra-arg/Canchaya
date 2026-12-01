<script setup>
// Resumen de la selección: fecha, horario, duración y precio total (RN03).
// En el celular puede mostrarse como barra fija en la parte inferior.
import { computed } from 'vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import BaseButton from '@/components/base/BaseButton.vue'
import { formatoFechaLarga, formatoFechaCorta, formatoHora, horasEntre } from '@/utils/fechas'
import { moneda, duracion } from '@/utils/formato'
import { REGLAS } from '@/data/constantes'
import { calcularSena } from '@/services/reservasService'

const props = defineProps({
  cancha: { type: Object, default: null },
  seleccion: { type: Object, default: null }, // { inicio, fin }
  textoBoton: { type: String, default: 'Continuar' },
  cargando: { type: Boolean, default: false },
  fijoEnMovil: { type: Boolean, default: false },
  mostrarPolitica: { type: Boolean, default: true }
})
const emit = defineEmits(['continuar'])

const minutos = computed(() => props.seleccion ? Math.round(horasEntre(props.seleccion.inicio, props.seleccion.fin) * 60) : 0)
const total = computed(() => props.cancha ? props.cancha.precio_hora * (minutos.value / 60) : 0)
// Seña anticipada del complejo (script 09); el personal no la cobra en las reservas manuales
const porcentajeSena = computed(() => props.cancha?.complejo?.sena_porcentaje || 0)
const valida = computed(() => minutos.value >= REGLAS.minutosMinimosReserva)
</script>

<template>
  <section class="tarjeta resumen" :class="{ 'fijo-movil': fijoEnMovil }" aria-label="Tu selección">
    <div class="cuerpo-escritorio">
      <h2 class="tarjeta-titulo">Tu selección</h2>
      <template v-if="seleccion">
        <p class="dato"><BaseIcon nombre="calendar" :tamano="17" />{{ formatoFechaLarga(seleccion.inicio) }}</p>
        <p class="dato"><BaseIcon nombre="clock" :tamano="17" />{{ formatoHora(seleccion.inicio) }} – {{ formatoHora(seleccion.fin) }} · {{ duracion(minutos) }}</p>
        <hr>
        <p class="fila-espaciada muted pequeno">
          <span>{{ moneda(cancha?.precio_hora) }} × {{ (minutos / 60).toLocaleString('es-AR') }} h</span>
          <span>{{ moneda(total) }}</span>
        </p>
        <p class="fila-espaciada total"><b>Total</b><b class="importe">{{ moneda(total) }}</b></p>
        <p v-if="mostrarPolitica && porcentajeSena" class="sena"><BaseIcon nombre="money" :tamano="15" />Este complejo pide una seña del {{ porcentajeSena }} % ({{ moneda(calcularSena(total, porcentajeSena)) }}) para confirmar el turno.</p>
        <p v-if="!valida" class="minimo"><BaseIcon nombre="alert-circle" :tamano="15" />La reserva mínima es de 1 hora.</p>
      </template>
      <p v-else class="muted vacio">Elegí un horario libre en el calendario.</p>
      <BaseButton bloque icono-derecha="chevron-right" :deshabilitado="!seleccion || !valida" :cargando="cargando" @click="emit('continuar')">
        {{ textoBoton }}
      </BaseButton>
      <p v-if="mostrarPolitica" class="politica">
        <BaseIcon nombre="info" :tamano="15" />Podés cancelar sin cargo hasta {{ REGLAS.horasMinimasCancelacion }} h antes del turno.
      </p>
    </div>

    <!-- Versión compacta para celular -->
    <div v-if="fijoEnMovil && seleccion" class="barra-movil">
      <div class="fila-espaciada">
        <span class="pequeno">{{ formatoFechaCorta(seleccion.inicio) }} · {{ formatoHora(seleccion.inicio) }}–{{ formatoHora(seleccion.fin) }}</span>
        <b class="importe">{{ moneda(total) }}</b>
      </div>
      <BaseButton bloque icono-derecha="chevron-right" :deshabilitado="!valida" :cargando="cargando" @click="emit('continuar')">
        {{ valida ? textoBoton : 'Mínimo 1 hora' }}
      </BaseButton>
    </div>
  </section>
</template>

<style scoped>
.resumen { padding: 18px 20px; }
.dato { display: flex; align-items: center; gap: 9px; margin: 0 0 8px; font-size: 14.5px; }
.dato :deep(svg) { color: var(--verde); }
hr { border: 0; border-top: 1px solid var(--borde); margin: 12px 0 10px; }
.total { margin: 4px 0 14px; }
.sena { display: flex; gap: 6px; align-items: flex-start; font-size: 13px; color: #92400e; background: #fffaeb; border-radius: 8px; padding: 7px 9px; margin: -6px 0 12px; }
.sena :deep(svg) { flex: none; margin-top: 2px; }
.importe { font-family: var(--fuente-titulos); font-size: 24px; }
.vacio { margin: 0 0 14px; font-size: 14px; }
.minimo { display: flex; gap: 6px; align-items: center; color: var(--aviso); font-size: 13px; margin: -6px 0 12px; }
.politica { display: flex; gap: 6px; align-items: flex-start; font-size: 12.5px; color: var(--texto-2); margin: 12px 0 0; }
.politica :deep(svg) { margin-top: 2px; }
.barra-movil { display: none; }
@media (max-width: 767px) {
  .fijo-movil { padding: 0; border: 0; box-shadow: none; background: transparent; }
  .fijo-movil .cuerpo-escritorio { display: none; }
  .fijo-movil .barra-movil {
    display: block; position: fixed; left: 0; right: 0; bottom: 0; z-index: 45;
    background: #fff; border-top: 1px solid var(--borde); padding: 10px 16px calc(14px + env(safe-area-inset-bottom));
    box-shadow: 0 -4px 12px rgba(0, 0, 0, .06);
  }
  .fijo-movil .barra-movil .importe { font-size: 19px; }
  .fijo-movil .barra-movil .btn { margin-top: 8px; height: 48px; }
}
</style>
