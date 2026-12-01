// Reglas de validación reutilizables. Cada regla recibe el valor y devuelve
// un mensaje de error (texto) o una cadena vacía si el valor es válido.

export const requerido = (mensaje = 'Este campo es obligatorio.') => (v) =>
  v === null || v === undefined || String(v).trim() === '' ? mensaje : ''

export const email = (mensaje = 'El correo no tiene un formato válido.') => (v) =>
  !v || /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(String(v).trim()) ? '' : mensaje

// Acepta números argentinos con espacios, guiones o paréntesis: 11 5555-0142, (011) 4777-2030
export const telefono = (mensaje = 'Ingresá un teléfono válido, solo números (entre 8 y 15 dígitos).') => (v) => {
  if (!v) return ''
  const limpio = String(v).replace(/[\s\-()+]/g, '')
  return /^\d{8,15}$/.test(limpio) ? '' : mensaje
}

export const minLongitud = (n, mensaje) => (v) =>
  !v || String(v).length >= n ? '' : (mensaje || `Debe tener al menos ${n} caracteres.`)

export const maxLongitud = (n, mensaje) => (v) =>
  !v || String(v).length <= n ? '' : (mensaje || `Puede tener hasta ${n} caracteres.`)

export const numeroPositivo = (mensaje = 'Ingresá un número mayor que cero.') => (v) =>
  v === '' || v === null || v === undefined ? '' : (Number(v) > 0 ? '' : mensaje)

export const aceptado = (mensaje = 'Tenés que aceptar para continuar.') => (v) => (v ? '' : mensaje)

/**
 * Valida un objeto de valores con un objeto de reglas.
 * Devuelve { errores, valido }. "errores" tiene un mensaje por campo (o '' si está bien).
 *   validar({ correo: '' }, { correo: [requerido(), email()] })
 */
export function validar (valores, reglas) {
  const errores = {}
  for (const campo of Object.keys(reglas)) {
    errores[campo] = ''
    for (const regla of reglas[campo]) {
      const msj = regla(valores[campo], valores)
      if (msj) { errores[campo] = msj; break }
    }
  }
  return { errores, valido: Object.values(errores).every((e) => !e) }
}

/** Número dentro de un rango (inclusive). Por ejemplo, precios entre $ 1 y $ 1.000.000. */
export const numeroEntre = (min, max, mensaje) => (v) =>
  v === '' || v === null || v === undefined ? '' : (Number(v) >= min && Number(v) <= max ? '' : (mensaje || `Ingresá un valor entre ${min} y ${max}.`))
