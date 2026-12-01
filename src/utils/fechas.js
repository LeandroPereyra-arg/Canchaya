// Utilidades de fechas y horas. Todo se calcula en la hora local del navegador
// (Argentina, UTC−3). Las fechas con hora se guardan como texto ISO, igual que
// las columnas timestamptz de Supabase, para poder reemplazar los datos sin cambios.

const DIAS = ['Domingo', 'Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado']
const DIAS_CORTOS = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb']
const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
  'septiembre', 'octubre', 'noviembre', 'diciembre']

const dos = (n) => String(n).padStart(2, '0')
const ES_CLAVE = /^\d{4}-\d{2}-\d{2}$/

/** Convierte a Date aceptando una clave "AAAA-MM-DD" (como fecha local), un texto ISO o un Date */
export function aFecha (valor) {
  if (typeof valor === 'string' && ES_CLAVE.test(valor)) return desdeClaveDia(valor)
  return new Date(valor)
}

/** Fecha de hoy a las 00:00 */
export function hoy () {
  const d = new Date()
  d.setHours(0, 0, 0, 0)
  return d
}

/** Suma (o resta) días a una fecha y devuelve una fecha nueva */
export function sumarDias (fecha, dias) {
  const d = aFecha(fecha)
  d.setDate(d.getDate() + dias)
  return d
}

/** Convierte una fecha en la clave "AAAA-MM-DD" (hora local) */
export function claveDia (fecha) {
  // Si ya es una clave, se devuelve igual: new Date('2026-11-02') se interpreta
  // en UTC y en Argentina daría el día anterior
  if (typeof fecha === 'string' && ES_CLAVE.test(fecha)) return fecha
  const d = new Date(fecha)
  return `${d.getFullYear()}-${dos(d.getMonth() + 1)}-${dos(d.getDate())}`
}

/** Convierte "AAAA-MM-DD" en una fecha local a las 00:00 */
export function desdeClaveDia (clave) {
  const [a, m, d] = clave.split('-').map(Number)
  return new Date(a, m - 1, d)
}

/** Une un día "AAAA-MM-DD" y una hora "HH:MM" en un objeto Date */
export function combinar (clave, hora) {
  const d = desdeClaveDia(clave)
  const [h, min] = hora.split(':').map(Number)
  d.setHours(h, min, 0, 0)
  return d
}

/** Minutos desde la medianoche de una hora "HH:MM" */
export function aMinutos (hora) {
  const [h, m] = hora.split(':').map(Number)
  return h * 60 + m
}

/** "HH:MM" a partir de minutos desde la medianoche */
export function deMinutos (min) {
  return `${dos(Math.floor(min / 60))}:${dos(min % 60)}`
}

/** Día de la semana en formato ISO: 1 = lunes … 7 = domingo (como en la tabla horarios_disponibles) */
export function diaSemanaISO (fecha) {
  const d = aFecha(fecha).getDay()
  return d === 0 ? 7 : d
}

/** "18:30" */
export function formatoHora (fecha) {
  const d = aFecha(fecha)
  return `${dos(d.getHours())}:${dos(d.getMinutes())}`
}

/** "24/10/2026" */
export function formatoFecha (fecha) {
  const d = aFecha(fecha)
  return `${dos(d.getDate())}/${dos(d.getMonth() + 1)}/${d.getFullYear()}`
}

/** "Sáb 24/10" */
export function formatoFechaCorta (fecha) {
  const d = aFecha(fecha)
  return `${DIAS_CORTOS[d.getDay()]} ${dos(d.getDate())}/${dos(d.getMonth() + 1)}`
}

/** "Sábado 24/10/2026" */
export function formatoFechaLarga (fecha) {
  const d = aFecha(fecha)
  return `${DIAS[d.getDay()]} ${formatoFecha(d)}`
}

/** "octubre 2026" */
export function formatoMesAnio (fecha) {
  const d = aFecha(fecha)
  return `${MESES[d.getMonth()]} ${d.getFullYear()}`
}

export function nombreDia (fecha, corto = false) {
  const d = aFecha(fecha).getDay()
  return corto ? DIAS_CORTOS[d] : DIAS[d]
}

/** Nombre del día a partir del número ISO (1 = lunes) */
export function nombreDiaISO (n) {
  return DIAS[n % 7]
}

/** Horas (con decimales) entre dos fechas */
export function horasEntre (inicio, fin) {
  return (new Date(fin) - new Date(inicio)) / 3_600_000
}

/** ¿Se superponen los rangos [a1, a2) y [b1, b2)? Compartir solo el límite no cuenta (RN01) */
export function seSuperponen (a1, a2, b1, b2) {
  return new Date(a1) < new Date(b2) && new Date(b1) < new Date(a2)
}
