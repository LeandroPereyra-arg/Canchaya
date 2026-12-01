// Reportes de ocupación e ingresos (RF20, RF21).
// El cálculo lo hace la función reporte_canchas() de la base (JOIN de canchas,
// horarios, reservas y pagos); acá se adapta el resultado para la vista.
import { sb, ejecutar } from './base'

/**
 * Para un período ("AAAA-MM-DD" a "AAAA-MM-DD", inclusive):
 *  - ocupación por cancha: horas reservadas / horas disponibles (RF20)
 *  - ingresos cobrados por cancha y por método de pago (RF21)
 */
export async function obtenerReporte ({ desde, hasta, complejoId = '' }) {
  const filas = await ejecutar(sb().rpc('reporte_canchas', { p_desde: desde, p_hasta: hasta, p_complejo: complejoId || null }))

  const porCancha = filas.map((f) => {
    const horasDisponibles = Number(f.horas_disponibles)
    const horasReservadas = Number(f.horas_reservadas)
    return {
      cancha: { id: f.cancha_id, nombre: f.cancha, deporte: f.deporte, complejo_id: f.complejo_id },
      complejo: { id: f.complejo_id, nombre: f.complejo },
      reservas: Number(f.reservas),
      horasDisponibles,
      horasReservadas,
      ocupacion: horasDisponibles ? Math.round((horasReservadas / horasDisponibles) * 100) : 0,
      ingresos: Number(f.ingresos),
      efectivo: Number(f.efectivo),
      transferencia: Number(f.transferencia),
      mercadoPago: Number(f.mercado_pago ?? 0),
      tarjeta: Number(f.tarjeta ?? 0),
      // Todo lo que no es efectivo: transferencia, Mercado Pago y tarjeta
      otros: Number(f.ingresos) - Number(f.efectivo)
    }
  }).sort((a, b) => b.ocupacion - a.ocupacion)

  const sum = (k) => porCancha.reduce((s, x) => s + x[k], 0)
  const horasDisp = sum('horasDisponibles')
  return {
    porCancha,
    totales: {
      reservas: sum('reservas'),
      horasReservadas: sum('horasReservadas'),
      horasDisponibles: horasDisp,
      ocupacion: horasDisp ? Math.round((sum('horasReservadas') / horasDisp) * 100) : 0,
      ingresos: sum('ingresos'),
      efectivo: sum('efectivo'),
      transferencia: sum('transferencia'),
      mercadoPago: sum('mercadoPago'),
      tarjeta: sum('tarjeta'),
      otros: sum('otros')
    }
  }
}

export const FRANJAS = [
  { clave: 'manana', texto: 'Mañana', detalle: 'hasta las 12' },
  { clave: 'tarde', texto: 'Tarde', detalle: '12 a 18' },
  { clave: 'noche', texto: 'Noche', detalle: 'desde las 18' }
]

/**
 * Ocupación por día de la semana y franja horaria (RF20).
 * Devuelve una fila por día (1 = lunes … 7 = domingo) con el porcentaje de
 * cada franja, o null si ese día y franja la cancha no abre.
 */
export async function obtenerOcupacionPorFranja ({ desde, hasta, complejoId = '' }) {
  const filas = await ejecutar(sb().rpc('reporte_franjas', { p_desde: desde, p_hasta: hasta, p_complejo: complejoId || null }))
  const dias = new Map()
  for (const f of filas) {
    if (!dias.has(f.dia_semana)) dias.set(f.dia_semana, { dia_semana: f.dia_semana, franjas: {} })
    const disp = Number(f.horas_disponibles)
    const res = Number(f.horas_reservadas)
    dias.get(f.dia_semana).franjas[f.franja] = disp > 0
      ? { disponibles: disp, reservadas: res, ocupacion: Math.round((res / disp) * 100) }
      : null
  }
  return [...dias.values()].sort((a, b) => a.dia_semana - b.dia_semana)
}
