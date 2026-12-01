<script setup>
// Campo de texto con etiqueta arriba y ayuda o error debajo (Etapa 4, formularios).
// Admite type="password" (con botón para ver la clave) y multilinea (textarea).
import { computed, ref, useId, useAttrs } from 'vue'
import BaseIcon from './BaseIcon.vue'

defineOptions({ inheritAttrs: false })

// class y style van al contenedor; el resto de los atributos (min, maxlength…) al control
const attrs = useAttrs()
const atributosControl = computed(() => {
  const { class: _c, style: _s, ...resto } = attrs
  return resto
})

const modelo = defineModel({ type: [String, Number], default: '' })

const props = defineProps({
  etiqueta: { type: String, required: true },
  tipo: { type: String, default: 'text' },
  placeholder: { type: String, default: '' },
  ayuda: { type: String, default: '' },
  error: { type: String, default: '' },
  requerido: { type: Boolean, default: false },
  icono: { type: String, default: '' },
  multilinea: { type: Boolean, default: false },
  deshabilitado: { type: Boolean, default: false }
})

const emit = defineEmits(['blur'])

const id = useId()
const verClave = ref(false)
const tipoReal = computed(() => (props.tipo === 'password' && verClave.value ? 'text' : props.tipo))
const idDescripcion = computed(() => (props.error || props.ayuda ? `${id}-desc` : null))
</script>

<template>
  <div class="campo" :class="[{ 'con-error': error }, attrs.class]" :style="attrs.style">
    <label :for="id" class="etiqueta">
      {{ etiqueta }}<span v-if="requerido" class="obligatorio" aria-hidden="true"> *</span>
    </label>
    <div class="control" :class="{ 'con-icono': icono, deshabilitado }">
      <BaseIcon v-if="icono" :nombre="icono" class="icono-izq" :tamano="17" />
      <textarea
        v-if="multilinea"
        :id="id"
        v-model="modelo"
        v-bind="atributosControl"
        :placeholder="placeholder"
        :required="requerido"
        :disabled="deshabilitado"
        :aria-invalid="error ? 'true' : 'false'"
        :aria-describedby="idDescripcion"
        rows="3"
        @blur="emit('blur')"
      />
      <input
        v-else
        :id="id"
        v-model="modelo"
        v-bind="atributosControl"
        :type="tipoReal"
        :placeholder="placeholder"
        :required="requerido"
        :disabled="deshabilitado"
        :aria-invalid="error ? 'true' : 'false'"
        :aria-describedby="idDescripcion"
        @blur="emit('blur')"
      >
      <button
        v-if="tipo === 'password'"
        type="button"
        class="ver-clave"
        :aria-label="verClave ? 'Ocultar contraseña' : 'Mostrar contraseña'"
        @click="verClave = !verClave"
      >
        <BaseIcon :nombre="verClave ? 'eye-off' : 'eye'" :tamano="18" />
      </button>
    </div>
    <p v-if="error" :id="idDescripcion" class="mensaje error" role="alert">
      <BaseIcon nombre="alert-circle" :tamano="14" />{{ error }}
    </p>
    <p v-else-if="ayuda" :id="idDescripcion" class="mensaje">{{ ayuda }}</p>
  </div>
</template>

<style scoped>
.campo { display: flex; flex-direction: column; min-width: 0; }
.etiqueta { font-size: 13.5px; font-weight: 600; margin-bottom: 6px; color: var(--texto); }
.obligatorio { color: var(--error); }
.control {
  position: relative; display: flex; align-items: center;
  background: #fff; border: 1.5px solid var(--borde-fuerte); border-radius: var(--radio);
  transition: border-color .15s, box-shadow .15s;
}
.control:focus-within { border-color: var(--verde); box-shadow: var(--anillo-foco); }
.con-error .control { border-color: var(--error); box-shadow: 0 0 0 3px rgba(185, 28, 28, .12); }
.control.deshabilitado { background: #eef1ef; }
input, textarea {
  flex: 1; min-width: 0; border: 0; outline: 0; background: transparent;
  height: calc(var(--alto-control) - 3px); padding: 0 12px;
}
textarea { height: auto; padding: 10px 12px; resize: vertical; min-height: 76px; }
input::placeholder, textarea::placeholder { color: #7d8781; }
input:disabled { color: #8a948e; cursor: not-allowed; }
.con-icono input { padding-left: 38px; }
.icono-izq { position: absolute; left: 12px; color: #7d8781; pointer-events: none; }
.ver-clave {
  border: 0; background: none; color: var(--texto-2); width: 42px; height: 40px;
  display: flex; align-items: center; justify-content: center; border-radius: var(--radio);
}
.ver-clave:hover { color: var(--pizarra); }
.mensaje { font-size: 12.5px; color: var(--texto-2); margin: 5px 0 0; display: flex; gap: 5px; align-items: flex-start; }
.mensaje.error { color: var(--error); font-weight: 500; }
.mensaje.error :deep(svg) { margin-top: 2px; }
/* Oculta las flechas de los campos numéricos */
input[type=number]::-webkit-inner-spin-button { opacity: .6; }
</style>
