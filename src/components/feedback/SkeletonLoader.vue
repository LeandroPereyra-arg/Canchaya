<script setup>
// Bloques grises animados con la forma del contenido mientras se cargan los datos
defineProps({
  variante: { type: String, default: 'lista', validator: (v) => ['lista', 'tarjetas', 'texto', 'grilla'].includes(v) },
  cantidad: { type: Number, default: 3 }
})
</script>

<template>
  <div class="esqueleto" :class="variante" role="status" aria-label="Cargando información">
    <template v-if="variante === 'tarjetas'">
      <div v-for="n in cantidad" :key="n" class="tarjeta-esq">
        <div class="bloque imagen" />
        <div class="relleno">
          <div class="bloque linea" style="width: 70%" />
          <div class="bloque linea" style="width: 45%" />
          <div class="bloque linea" style="width: 30%; margin-top: 16px" />
        </div>
      </div>
    </template>
    <template v-else-if="variante === 'grilla'">
      <div v-for="n in cantidad" :key="n" class="bloque celda" />
    </template>
    <template v-else-if="variante === 'texto'">
      <div v-for="n in cantidad" :key="n" class="bloque linea" :style="{ width: `${90 - n * 12}%` }" />
    </template>
    <template v-else>
      <div v-for="n in cantidad" :key="n" class="fila-esq">
        <div class="bloque cuadro" />
        <div class="relleno">
          <div class="bloque linea" style="width: 60%" />
          <div class="bloque linea" style="width: 35%" />
        </div>
      </div>
    </template>
  </div>
</template>

<style scoped>
.bloque {
  background: #e7ece8;
  background-image: linear-gradient(90deg, #e7ece8 0, #f2f5f3 40px, #e7ece8 80px);
  background-size: 200px 100%; background-repeat: no-repeat;
  animation: brillo 1.2s ease-in-out infinite; border-radius: 6px;
}
.linea { height: 12px; margin-bottom: 8px; }
.fila-esq { display: flex; gap: 12px; align-items: center; padding: 12px 0; }
.cuadro { width: 52px; height: 52px; border-radius: 8px; flex: none; }
.relleno { flex: 1; padding-top: 4px; }
.tarjetas { display: grid; gap: 20px; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); }
.tarjeta-esq { border: 1px solid var(--borde); border-radius: var(--radio-tarjeta); overflow: hidden; background: #fff; }
.tarjeta-esq .imagen { height: 150px; border-radius: 0; }
.tarjeta-esq .relleno { padding: 16px; }
.grilla { display: grid; gap: 8px; grid-template-columns: 1fr 1fr; }
.celda { height: 46px; border-radius: 8px; }
@media (max-width: 639px) { .grilla { grid-template-columns: 1fr; } }
</style>
