<script setup>
// S16 · Listado de canchas para el administrador (RF15)
import { ref, computed, onMounted } from 'vue'
import BaseButton from '@/components/base/BaseButton.vue'
import BaseInput from '@/components/base/BaseInput.vue'
import BaseSelect from '@/components/base/BaseSelect.vue'
import DataTable from '@/components/panel/DataTable.vue'
import EmptyState from '@/components/feedback/EmptyState.vue'
import ErrorCarga from '@/components/feedback/ErrorCarga.vue'
import { useCarga } from '@/composables/useCarga'
import { listarCanchas, listarComplejos } from '@/services/canchasService'
import { moneda, normalizar } from '@/utils/formato'

const canchas = ref([])
const complejos = ref([])
const { cargando, error: errorCarga, ejecutar } = useCarga()
const texto = ref('')
const complejoId = ref('')
const estado = ref('')

const columnas = [
  { clave: 'nombre', titulo: 'Cancha', ordenable: true },
  { clave: 'complejo', titulo: 'Complejo', ordenable: true, valor: (c) => c.complejo?.nombre },
  { clave: 'deporte', titulo: 'Deporte', ordenable: true },
  { clave: 'tipo_piso', titulo: 'Piso', ordenable: true },
  { clave: 'precio_hora', titulo: 'Precio por hora', alinear: 'derecha', ordenable: true },
  { clave: 'activa', titulo: 'Estado', ordenable: true },
  { clave: 'acciones', titulo: '', alinear: 'derecha' }
]

const filtradas = computed(() => canchas.value
  .filter((c) => !complejoId.value || c.complejo_id === complejoId.value)
  .filter((c) => !estado.value || (estado.value === 'activa') === c.activa)
  .filter((c) => !texto.value || normalizar(`${c.nombre} ${c.deporte} ${c.tipo_piso} ${c.complejo?.nombre || ""}`).includes(normalizar(texto.value))))

async function cargar () {
  await ejecutar(async () => {
    const [c, k] = await Promise.all([listarCanchas({ incluirInactivas: true }), listarComplejos({ incluirInactivos: true })])
    canchas.value = c
    complejos.value = k
  })
}
onMounted(cargar)
</script>

<template>
  <div>
    <div class="encabezado-pagina">
      <div>
        <h1>Canchas y horarios</h1>
        <p>{{ canchas.filter((c) => c.activa).length }} activas de {{ canchas.length }}. Los cambios de precio rigen para las reservas nuevas.</p>
      </div>
      <BaseButton icono="plus" :to="{ name: 'admin-cancha-nueva' }">Nueva cancha</BaseButton>
    </div>

    <div class="filtros">
      <BaseInput v-model="texto" etiqueta="Buscar" tipo="search" icono="search" placeholder="Nombre, deporte o piso" />
      <BaseSelect v-model="complejoId" etiqueta="Complejo" :opciones="complejos.map((c) => ({ valor: c.id, texto: c.nombre }))" placeholder="Todos" />
      <BaseSelect v-model="estado" etiqueta="Estado" :opciones="[{ valor: 'activa', texto: 'Activas' }, { valor: 'inactiva', texto: 'Inactivas' }]" placeholder="Todas" />
    </div>

    <ErrorCarga v-if="errorCarga" :mensaje="errorCarga" @reintentar="cargar" />

    <DataTable :columnas="columnas" :filas="filtradas" :cargando="cargando" descripcion="Canchas">
      <template #celda-nombre="{ fila }">
        <RouterLink :to="{ name: 'admin-cancha-editar', params: { id: fila.id } }" class="negrita">{{ fila.nombre }}</RouterLink>
      </template>
      <template #celda-complejo="{ fila }">{{ fila.complejo?.nombre }}</template>
      <template #celda-precio_hora="{ valor }">{{ moneda(valor) }}</template>
      <template #celda-activa="{ valor }">
        <span class="estado" :class="valor ? 'si' : 'no'">{{ valor ? 'Activa' : 'Inactiva' }}</span>
      </template>
      <template #celda-acciones="{ fila }">
        <BaseButton variante="texto" tamano="sm" icono="edit" :to="{ name: 'admin-cancha-editar', params: { id: fila.id } }">Editar</BaseButton>
      </template>
      <template #vacio>
        <EmptyState icono="field" titulo="No hay canchas con esos filtros" mensaje="Cambiá los filtros o creá una cancha nueva.">
          <BaseButton :to="{ name: 'admin-cancha-nueva' }" icono="plus">Nueva cancha</BaseButton>
        </EmptyState>
      </template>
    </DataTable>
  </div>
</template>

<style scoped>
.filtros { display: grid; grid-template-columns: 1.5fr 1fr 1fr; gap: 12px; margin-bottom: 14px; }
.estado { font-size: 12.5px; font-weight: 600; padding: 2px 10px; border-radius: 999px; }
.si { background: var(--conf-bg); color: var(--conf-tx); }
.no { background: var(--bloq-bg); color: var(--bloq-tx); }
@media (max-width: 767px) { .filtros { grid-template-columns: 1fr; } }
</style>
