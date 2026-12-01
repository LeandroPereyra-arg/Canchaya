<script setup>
import BrandLogo from './BrandLogo.vue'
const anio = new Date().getFullYear()
</script>

<template>
  <footer class="pie">
    <div class="contenedor fila-pie">
      <BrandLogo claro :tamano="26" />
      <nav class="enlaces" aria-label="Pie de página">
        <RouterLink :to="{ name: 'catalogo' }">Canchas</RouterLink>
        <RouterLink :to="{ name: 'inicio', hash: '#como-funciona' }">Cómo funciona</RouterLink>
        <RouterLink :to="{ name: 'ingresar' }">Acceso del personal</RouterLink>
        <RouterLink :to="{ name: 'privacidad' }">Privacidad</RouterLink>
      </nav>
      <p class="legal">© {{ anio }} CanchaYa · Tus datos se usan solo para gestionar reservas (Ley 25.326).</p>
    </div>
  </footer>
</template>

<style scoped>
.pie { background: var(--pizarra); color: var(--pizarra-suave); padding: 22px 0; font-size: 13.5px; margin-top: auto; }
.fila-pie { display: flex; flex-wrap: wrap; align-items: center; gap: 12px 28px; }
.enlaces { display: flex; flex-wrap: wrap; gap: 6px 20px; }
.enlaces a { color: #dbe4ea; font-weight: 500; }
.enlaces a:hover { color: var(--lima); }
.legal { margin: 0; margin-left: auto; }
@media (max-width: 767px) { .legal { margin-left: 0; width: 100%; } }
</style>
