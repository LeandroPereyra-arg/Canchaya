// Ordenamiento de listados (tablas, catálogo, reservas).

const comparador = new Intl.Collator('es', { numeric: true, sensitivity: 'base' })

/** Compara dos valores de cualquier tipo; los vacíos van siempre al final */
export function comparar (a, b) {
  const vacioA = a === null || a === undefined || a === ''
  const vacioB = b === null || b === undefined || b === ''
  if (vacioA || vacioB) return vacioA === vacioB ? 0 : vacioA ? 1 : -1
  if (typeof a === 'number' && typeof b === 'number') return a - b
  if (typeof a === 'boolean' && typeof b === 'boolean') return a === b ? 0 : a ? -1 : 1
  if (a instanceof Date || b instanceof Date) return new Date(a) - new Date(b)
  return comparador.compare(String(a), String(b))
}

/**
 * Devuelve una copia de las filas ordenada.
 *   ordenarFilas(canchas, 'precio_hora', 'desc')
 *   ordenarFilas(usuarios, (u) => u.complejo?.nombre, 'asc')
 */
export function ordenarFilas (filas, criterio, direccion = 'asc') {
  if (!criterio) return [...filas]
  const valor = typeof criterio === 'function' ? criterio : (f) => f[criterio]
  const signo = direccion === 'desc' ? -1 : 1
  return filas
    .map((f, i) => ({ f, i, v: valor(f) }))
    .sort((x, y) => {
      const vacioX = x.v === null || x.v === undefined || x.v === ''
      const vacioY = y.v === null || y.v === undefined || y.v === ''
      if (vacioX !== vacioY) return vacioX ? 1 : -1 // vacíos al final en ambos sentidos
      return signo * comparar(x.v, y.v) || x.i - y.i // estable
    })
    .map((x) => x.f)
}
