<script setup>
// Tabla de registros. En el celular cada fila se muestra como tarjeta,
// con el título de la columna al lado de cada dato.
// columnas: [{ clave: 'nombre', titulo: 'Nombre', alinear: 'derecha', ordenable: true, valor: (fila) => … }]
//   ordenable: el encabezado ordena la tabla (clic: ascendente, otro clic: descendente)
//   valor: qué se compara al ordenar (por defecto, fila[clave])
// Para personalizar una celda: <template #celda-nombre="{ fila }">…</template>
import { ref, computed, useId } from 'vue'
import SkeletonLoader from '@/components/feedback/SkeletonLoader.vue'
import BaseIcon from '@/components/base/BaseIcon.vue'
import { ordenarFilas } from '@/utils/orden'

const props = defineProps({
  columnas: { type: Array, required: true },
  filas: { type: Array, default: () => [] },
  claveFila: { type: String, default: 'id' },
  cargando: { type: Boolean, default: false },
  descripcion: { type: String, default: '' }, // título accesible de la tabla
  ordenInicial: { type: Object, default: () => ({ clave: '', direccion: 'asc' }) }
})

const id = useId()
const orden = ref({ ...props.ordenInicial })
const ordenables = computed(() => props.columnas.filter((c) => c.ordenable))

const filasOrdenadas = computed(() => {
  const col = props.columnas.find((c) => c.clave === orden.value.clave)
  if (!col) return props.filas
  return ordenarFilas(props.filas, col.valor || col.clave, orden.value.direccion)
})

function ordenarPor (clave) {
  orden.value = orden.value.clave === clave
    ? { clave, direccion: orden.value.direccion === 'asc' ? 'desc' : 'asc' }
    : { clave, direccion: 'asc' }
}

const ariaSort = (c) => (orden.value.clave !== c.clave ? 'none' : orden.value.direccion === 'asc' ? 'ascending' : 'descending')

// Selector para el celular, donde no se ven los encabezados
const opcionMovil = computed({
  get: () => (orden.value.clave ? `${orden.value.clave}:${orden.value.direccion}` : ''),
  set: (v) => {
    const [clave, direccion] = v.split(':')
    orden.value = { clave: clave || '', direccion: direccion || 'asc' }
  }
})
</script>

<template>
  <div>
    <div v-if="ordenables.length && filas.length > 1" class="orden-movil">
      <label :for="id">Ordenar por</label>
      <select :id="id" v-model="opcionMovil">
        <option value="">Orden original</option>
        <template v-for="c in ordenables" :key="c.clave">
          <option :value="`${c.clave}:asc`">{{ c.titulo }} (ascendente)</option>
          <option :value="`${c.clave}:desc`">{{ c.titulo }} (descendente)</option>
        </template>
      </select>
    </div>
    <div class="tarjeta envoltura">
      <div v-if="cargando && !filas.length" class="cargando"><SkeletonLoader :cantidad="4" /></div>
      <slot v-else-if="!filas.length" name="vacio" />
      <table v-else class="tabla tabla-datos" :class="{ atenuada: cargando }">
        <caption v-if="descripcion" class="oculto-visual">{{ descripcion }}</caption>
        <thead>
          <tr>
            <th
              v-for="c in columnas"
              :key="c.clave"
              scope="col"
              :class="{ 'texto-derecha': c.alinear === 'derecha' }"
              :aria-sort="c.ordenable ? ariaSort(c) : undefined"
            >
              <button v-if="c.ordenable" type="button" class="ordenar" @click="ordenarPor(c.clave)">
                {{ c.titulo }}
                <BaseIcon
                  :nombre="orden.clave !== c.clave ? 'chevrons-up-down' : orden.direccion === 'asc' ? 'chevron-up' : 'chevron-down'"
                  :tamano="14"
                  class="flecha"
                  :class="{ activa: orden.clave === c.clave }"
                />
              </button>
              <template v-else>{{ c.titulo }}</template>
            </th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="f in filasOrdenadas" :key="f[claveFila]">
            <td v-for="c in columnas" :key="c.clave" :data-titulo="c.titulo" :class="{ 'texto-derecha': c.alinear === 'derecha' }">
              <slot :name="`celda-${c.clave}`" :fila="f" :valor="f[c.clave]">{{ f[c.clave] }}</slot>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </div>
</template>

<style scoped>
.envoltura { overflow: hidden; }
.cargando { padding: 6px 16px; }
.atenuada { opacity: .55; transition: opacity .2s; }
.ordenar {
  border: 0; background: none; padding: 0; font: inherit; color: inherit; font-weight: inherit;
  display: inline-flex; align-items: center; gap: 4px; cursor: pointer;
}
.ordenar:hover { color: var(--verde-oscuro); }
.flecha { color: #9aa59e; }
.flecha.activa { color: var(--verde); }
.orden-movil { display: none; align-items: center; gap: 8px; margin-bottom: 10px; font-size: 14px; }
.orden-movil select { flex: 1; min-height: 44px; border: 1.5px solid var(--borde-fuerte); border-radius: var(--radio); padding: 0 10px; background: #fff; font: inherit; }
@media (max-width: 767px) {
  .orden-movil { display: flex; }
  .envoltura { background: transparent; border: 0; box-shadow: none; overflow: visible; }
  .tabla-datos thead { display: none; }
  .tabla-datos, .tabla-datos tbody, .tabla-datos tr, .tabla-datos td { display: block; width: 100%; }
  .tabla-datos tr {
    background: #fff; border: 1px solid var(--borde); border-radius: var(--radio-tarjeta);
    box-shadow: var(--sombra); padding: 8px 14px; margin-bottom: 10px;
  }
  .tabla-datos td {
    border: 0; padding: 6px 0; display: flex; justify-content: space-between; gap: 12px; text-align: right;
  }
  .tabla-datos td::before { content: attr(data-titulo); font-size: 12.5px; color: var(--texto-2); font-weight: 600; text-align: left; flex: none; }
  .tabla-datos td.texto-derecha { text-align: right; }
}
</style>
