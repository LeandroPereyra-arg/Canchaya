<script setup>
// Lista desplegable con etiqueta, ayuda y error.
// opciones: ['Fútbol 5', ...] o [{ valor: 'cmp-1', texto: 'El Potrero' }, ...]
import { computed, useId, useAttrs } from 'vue'
import BaseIcon from './BaseIcon.vue'

defineOptions({ inheritAttrs: false })

// class y style van al contenedor; el resto de los atributos (min, maxlength…) al control
const attrs = useAttrs()
const atributosControl = computed(() => {
  const { class: _c, style: _s, ...resto } = attrs
  return resto
})

const modelo = defineModel({ type: [String, Number, Boolean], default: '' })

const props = defineProps({
  etiqueta: { type: String, required: true },
  opciones: { type: Array, default: () => [] },
  placeholder: { type: String, default: '' },
  ayuda: { type: String, default: '' },
  error: { type: String, default: '' },
  requerido: { type: Boolean, default: false },
  icono: { type: String, default: '' },
  deshabilitado: { type: Boolean, default: false },
  ocultarEtiqueta: { type: Boolean, default: false }
})

const emit = defineEmits(['blur'])
const id = useId()
// El mensaje de error o de ayuda queda asociado a la lista para los lectores de pantalla (WCAG 3.3.1)
const idDescripcion = computed(() => (props.error || props.ayuda ? `${id}-desc` : null))
const lista = computed(() => props.opciones.map((o) => (typeof o === 'object' ? o : { valor: o, texto: o })))
</script>

<template>
  <div class="campo" :class="[{ 'con-error': error }, attrs.class]" :style="attrs.style">
    <label :for="id" class="etiqueta" :class="{ 'oculto-visual': ocultarEtiqueta }">
      {{ etiqueta }}<span v-if="requerido" class="obligatorio" aria-hidden="true"> *</span>
    </label>
    <div class="control" :class="{ 'con-icono': icono }">
      <BaseIcon v-if="icono" :nombre="icono" class="icono-izq" :tamano="17" />
      <select
        :id="id"
        v-model="modelo"
        v-bind="atributosControl"
        :required="requerido"
        :disabled="deshabilitado"
        :aria-invalid="error ? 'true' : 'false'"
        :aria-describedby="idDescripcion"
        @blur="emit('blur')"
      >
        <option v-if="placeholder" value="">{{ placeholder }}</option>
        <option v-for="o in lista" :key="o.valor" :value="o.valor">{{ o.texto }}</option>
      </select>
      <BaseIcon nombre="chevron-down" class="flecha" :tamano="17" />
    </div>
    <p v-if="error" :id="idDescripcion" class="mensaje error" role="alert"><BaseIcon nombre="alert-circle" :tamano="14" />{{ error }}</p>
    <p v-else-if="ayuda" :id="idDescripcion" class="mensaje">{{ ayuda }}</p>
  </div>
</template>

<style scoped>
.campo { display: flex; flex-direction: column; min-width: 0; }
.etiqueta { font-size: 13.5px; font-weight: 600; margin-bottom: 6px; }
.obligatorio { color: var(--error); }
.control {
  position: relative; display: flex; align-items: center;
  background: #fff; border: 1.5px solid var(--borde-fuerte); border-radius: var(--radio);
}
.control:focus-within { border-color: var(--verde); box-shadow: var(--anillo-foco); }
.con-error .control { border-color: var(--error); }
select {
  appearance: none; -webkit-appearance: none; flex: 1; min-width: 0;
  height: calc(var(--alto-control) - 3px); border: 0; outline: 0; background: transparent;
  padding: 0 38px 0 12px; cursor: pointer;
}
select:disabled { color: #8a948e; cursor: not-allowed; background: #eef1ef; }
.con-icono select { padding-left: 38px; }
.icono-izq { position: absolute; left: 12px; color: var(--verde); pointer-events: none; }
.flecha { position: absolute; right: 12px; color: var(--texto-2); pointer-events: none; }
.mensaje { font-size: 12.5px; color: var(--texto-2); margin: 5px 0 0; display: flex; gap: 5px; }
.mensaje.error { color: var(--error); font-weight: 500; }
</style>
