<script setup>
// Estado sin registros: ícono, explicación y una acción para seguir
import BaseIcon from '@/components/base/BaseIcon.vue'

defineProps({
  icono: { type: String, default: 'inbox' },
  titulo: { type: String, required: true },
  mensaje: { type: String, default: '' },
  compacto: { type: Boolean, default: false }
})
</script>

<template>
  <div class="vacio" :class="{ compacto }">
    <div class="circulo"><BaseIcon :nombre="icono" :tamano="compacto ? 24 : 32" /></div>
    <p class="titulo">{{ titulo }}</p>
    <p v-if="mensaje" class="mensaje">{{ mensaje }}</p>
    <div v-if="$slots.default" class="acciones"><slot /></div>
  </div>
</template>

<style scoped>
.vacio { text-align: center; padding: 36px 20px; }
.vacio.compacto { padding: 20px 12px; }
.circulo {
  width: 72px; height: 72px; border-radius: 50%; background: var(--verde-claro); color: var(--verde);
  display: flex; align-items: center; justify-content: center; margin: 0 auto 12px;
}
.compacto .circulo { width: 52px; height: 52px; }
.titulo { font-weight: 700; font-size: 16px; margin: 0; color: var(--pizarra); }
.mensaje { color: var(--texto-2); margin: 4px auto 0; max-width: 420px; font-size: 14px; }
.acciones { margin-top: 14px; display: flex; justify-content: center; gap: 10px; flex-wrap: wrap; }
</style>
