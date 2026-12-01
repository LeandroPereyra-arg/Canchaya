// Servicio de bloqueos de horario (RF17, RN10, CU02).
// Las tablas de bloqueos solo las lee y modifica el personal del complejo (RLS).
import { sb, ejecutar, ErrorNegocio } from './base'
import { ESTADOS_ACTIVOS } from '@/data/constantes'
import { adaptarReserva } from './reservasService'

/** Bloqueos de un complejo (o de todos los que puede ver). Por defecto, solo los que no terminaron. */
export async function listarBloqueos ({ complejoId = '', incluirPasados = false } = {}) {
  let consulta = sb().from('bloqueos').select('*, cancha:canchas!inner(*), creador:perfiles(nombre)')
  if (complejoId) consulta = consulta.eq('cancha.complejo_id', complejoId)
  if (!incluirPasados) consulta = consulta.gt('fin', new Date().toISOString())
  const filas = await ejecutar(consulta.order('inicio'))
  return filas.map(({ creador, ...b }) => ({ ...b, creado_por_nombre: creador?.nombre || '—' }))
}

/**
 * Crea un bloqueo. Si hay reservas activas en la franja, lo rechaza y devuelve
 * cuáles son en error.reservas (CU02, A1). La base vuelve a controlarlo (RN10).
 */
export async function crearBloqueo (datos) {
  const { cancha_id: canchaId, inicio, fin, motivo, detalle } = datos
  if (new Date(fin) <= new Date(inicio)) throw new ErrorNegocio('La hora de fin tiene que ser posterior a la de inicio.', 'fin')
  if (new Date(inicio) <= new Date()) throw new ErrorNegocio('El inicio del bloqueo ya pasó.', 'inicio')
  if (motivo === 'otro' && !detalle?.trim()) throw new ErrorNegocio('Contá brevemente el motivo del bloqueo.', 'detalle')

  const desde = new Date(inicio).toISOString()
  const hasta = new Date(fin).toISOString()
  const afectadas = await ejecutar(
    sb().from('reservas_detalle').select('*')
      .eq('cancha_id', canchaId).in('estado', ESTADOS_ACTIVOS).lt('inicio', hasta).gt('fin', desde)
      .order('inicio')
  )
  if (afectadas.length) {
    const err = new ErrorNegocio(afectadas.length === 1
      ? 'Hay una reserva activa en esa franja. Cancelala avisando al cliente antes de bloquear.'
      : `Hay ${afectadas.length} reservas activas en esa franja. Cancelalas avisando a los clientes antes de bloquear.`)
    err.reservas = afectadas.map(adaptarReserva)
    throw err
  }
  return ejecutar(sb().from('bloqueos').insert({
    cancha_id: canchaId,
    inicio: desde,
    fin: hasta,
    motivo,
    detalle: detalle?.trim() || null
  }).select().single())
}

/** Quita un bloqueo; la base solo lo permite antes de que empiece (CU02, A5) */
export async function eliminarBloqueo (id) {
  const filas = await ejecutar(sb().from('bloqueos').delete().eq('id', id).select('id'))
  if (!filas.length) throw new ErrorNegocio('El bloqueo no existe o no tenés permiso para quitarlo.', null, 'SIN_PERMISO')
}
