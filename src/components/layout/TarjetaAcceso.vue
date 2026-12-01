<script setup>
// Tarjeta centrada para las pantallas de acceso (ingresar, crear cuenta, recuperar)
defineProps({
  titulo: { type: String, required: true },
  bajada: { type: String, default: '' }
})
</script>

<template>
  <div class="fondo-acceso">
    <section class="tarjeta acceso" :aria-label="titulo">
      <h1>{{ titulo }}</h1>
      <p v-if="bajada" class="bajada">{{ bajada }}</p>
      <slot />
      <div v-if="$slots.pie" class="pie"><slot name="pie" /></div>
    </section>
    <slot name="extra" />
  </div>
</template>

<style scoped>
.fondo-acceso { padding: 40px 16px 56px; display: flex; flex-direction: column; align-items: center; gap: 18px; }
.acceso { width: 100%; max-width: 440px; padding: 28px; }
h1 { font-size: 26px; }
.bajada { color: var(--texto-2); margin: 6px 0 18px; }
.pie { text-align: center; margin-top: 16px; font-size: 14px; color: var(--texto-2); }
@media (max-width: 639px) {
  .fondo-acceso { padding: 20px 12px 40px; }
  .acceso { padding: 22px 18px; }
}
</style>
