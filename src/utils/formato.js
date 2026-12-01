// Formato de importes y duraciones para mostrar en pantalla

/** 30000 → "$30.000" */
export function moneda (valor) {
  const n = Math.round(Number(valor) || 0)
  return '$' + n.toLocaleString('es-AR')
}

/** 90 → "1 h 30 min" */
export function duracion (minutos) {
  const h = Math.floor(minutos / 60)
  const m = minutos % 60
  if (h && m) return `${h} h ${m} min`
  if (h) return `${h} h`
  return `${m} min`
}

/** "Martina García" → "MG" */
export function iniciales (nombre = '') {
  return nombre.split(' ').filter(Boolean).slice(0, 2).map((p) => p[0].toUpperCase()).join('')
}

/** Singular o plural: plural(1, 'cancha') → "1 cancha", plural(3, 'cancha') → "3 canchas" */
export function plural (n, palabra, pluralPalabra = palabra + 's') {
  return `${n} ${n === 1 ? palabra : pluralPalabra}`
}

/** Quita tildes y pasa a minúsculas para comparar textos en búsquedas */
export function normalizar (texto = '') {
  return texto.toString().normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim()
}
