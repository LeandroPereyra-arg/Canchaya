// Servicio de disponibilidad y reservas (RF05–RF12; reglas RN01–RN05, RN11).
//
// Etapa 6: lee y escribe en Supabase. Las reglas se garantizan en la base
// (disparadores y restricción de exclusión, ver supabase/02_reglas_de_negocio.sql):
// la app no calcula el precio ni decide el estado inicial, y si dos personas
// eligen el mismo horario a la vez, la base rechaza la segunda reserva.
// Para leer se usa la vista reservas_detalle (reserva + cancha + complejo +
// cliente + lo pagado y el saldo), que respeta el RLS de cada usuario.
import { sb, ejecutar, ErrorNegocio } from './base'
import { adaptarHorario } from './canchasService'
import { ESTADOS_ACTIVOS, MOTIVOS_BLOQUEO, REGLAS } from '@/data/constantes'
import {
  desdeClaveDia, combinar, diaSemanaISO, aMinutos, deMinutos, seSuperponen,
  claveDia, sumarDias, horasEntre
} from '@/utils/fechas'

// ---------- Ayudas internas ----------

/** Inicio y fin (ISO) de un día de Argentina, para filtrar por fecha */
function limitesDelDia (clave) {
  return {
    desde: combinar(clave, '00:00').toISOString(),
    hasta: combinar(claveDia(sumarDias(desdeClaveDia(clave), 1)), '00:00').toISOString()
  }
}

/** numeric de PostgreSQL → número de JavaScript (lo usan también otros servicios) */
export function adaptarReserva (r) {
  return {
    ...r,
    precio_total: Number(r.precio_total),
    pagado: Number(r.pagado ?? 0),
    saldo: Number(r.saldo ?? 0),
    sena_requerida: r.sena_requerida == null ? null : Number(r.sena_requerida),
    cancha: r.cancha ? { ...r.cancha, precio_hora: Number(r.cancha.precio_hora) } : null,
    pagos: r.pagos || []
  }
}

/** Agrega a cada reserva la lista de sus pagos (una sola consulta para todas) */
async function conPagos (reservas) {
  if (!reservas.length) return []
  const pagos = await ejecutar(
    sb().from('pagos').select('*').in('reserva_id', reservas.map((r) => r.id)).order('fecha')
  )
  return reservas.map((r) => adaptarReserva({
    ...r,
    pagos: pagos.filter((p) => p.reserva_id === r.id).map((p) => ({ ...p, monto: Number(p.monto) }))
  }))
}

// ---------- Disponibilidad (RF05) ----------

/**
 * Turnos de 30 minutos de una cancha para un día ("AAAA-MM-DD").
 * Estado de cada turno: libre, reservado, bloqueado o pasado.
 * Las franjas ocupadas salen de la función ocupacion_cancha(), que no
 * expone quién reservó (los visitantes no pueden leer la tabla reservas).
 */
export async function obtenerTurnos (canchaId, clave) {
  const { desde, hasta } = limitesDelDia(clave)
  const [horario, ocupado] = await Promise.all([
    ejecutar(sb().from('horarios_disponibles').select('*')
      .eq('cancha_id', canchaId).eq('dia_semana', diaSemanaISO(desdeClaveDia(clave))).maybeSingle()),
    ejecutar(sb().rpc('ocupacion_cancha', { p_cancha: canchaId, p_desde: desde, p_hasta: hasta }))
  ])
  if (!horario) return { abierto: false, horario: null, turnos: [] }
  const h = adaptarHorario(horario)

  const ahora = new Date()
  const turnos = []
  for (let m = aMinutos(h.hora_apertura); m + REGLAS.minutosBloque <= aMinutos(h.hora_cierre); m += REGLAS.minutosBloque) {
    const inicio = combinar(clave, deMinutos(m)).toISOString()
    const fin = combinar(clave, deMinutos(m + REGLAS.minutosBloque)).toISOString()
    const bloqueo = ocupado.find((o) => o.tipo === 'bloqueo' && seSuperponen(inicio, fin, o.inicio, o.fin))
    const reserva = ocupado.find((o) => o.tipo === 'reserva' && seSuperponen(inicio, fin, o.inicio, o.fin))
    let estado = 'libre'
    let detalle = ''
    if (bloqueo) {
      estado = 'bloqueado'
      detalle = bloqueo.motivo ? MOTIVOS_BLOQUEO[bloqueo.motivo] : '' // el motivo solo llega al personal
    } else if (reserva) {
      estado = 'reservado'
    } else if (new Date(inicio) <= ahora) {
      estado = 'pasado'
    }
    turnos.push({ hora: deMinutos(m), inicio, fin, estado, detalle })
  }
  return { abierto: true, horario: h, turnos }
}

// ---------- Reservas ----------

/**
 * Crea una reserva (RF06 en línea, RF12 manual).
 * datos: { cancha_id, inicio, fin, cliente_id?, nombre_contacto?, telefono_contacto?, observaciones? }
 * La base completa precio_total (RN03), estado (Pendiente o Confirmada, RN11),
 * creada_por y, si reserva un cliente, cliente_id = el usuario de la sesión.
 */
export async function crearReserva (datos) {
  const conCliente = Boolean(datos.cliente_id)
  const fila = {
    cancha_id: datos.cancha_id,
    inicio: new Date(datos.inicio).toISOString(),
    fin: new Date(datos.fin).toISOString(),
    cliente_id: datos.cliente_id || null,
    nombre_contacto: conCliente ? null : datos.nombre_contacto?.trim() || null,
    telefono_contacto: conCliente ? null : datos.telefono_contacto?.trim() || null,
    observaciones: datos.observaciones?.trim() || null
  }
  const nueva = await ejecutar(sb().from('reservas').insert(fila).select('id').single())
  return obtenerReserva(nueva.id)
}

/** Reserva con cancha, complejo, cliente, pagos y saldo (o null si no existe o no se puede ver) */
export async function obtenerReserva (id) {
  const r = await ejecutar(sb().from('reservas_detalle').select('*').eq('id', id).maybeSingle())
  return r ? (await conPagos([r]))[0] : null
}

/** Reservas de un cliente, separadas en próximas e historial (RF09) */
export async function listarReservasCliente (clienteId) {
  const filas = await ejecutar(
    sb().from('reservas_detalle').select('*').eq('cliente_id', clienteId).order('inicio', { ascending: false })
  )
  const todas = await conPagos(filas)
  const ahora = new Date()
  const proximas = todas
    .filter((r) => ESTADOS_ACTIVOS.includes(r.estado) && new Date(r.fin) > ahora)
    .sort((a, b) => new Date(a.inicio) - new Date(b.inicio))
  const historial = todas.filter((r) => !proximas.includes(r))
  return { proximas, historial }
}

/** ¿Puede el cliente cancelar esta reserva? (RN04: hasta 12 h antes). Solo para mostrar u ocultar el botón; la base lo vuelve a controlar. */
/** El cliente avisa que pagó la seña, con el número de operación (script 09) */
export async function informarSena (reservaId, comprobante) {
  await ejecutar(sb().rpc('informar_sena', { p_reserva: reservaId, p_comprobante: comprobante }))
  return obtenerReserva(reservaId)
}

/** Monto de la seña que pide un complejo para un total (igual que la base: redondeado hacia arriba a $ 100) */
export function calcularSena (total, porcentaje) {
  if (!porcentaje) return 0
  return Math.ceil((total * porcentaje) / 100 / 100) * 100
}

export function puedeCancelarCliente (reserva, ahora = new Date()) {
  if (!ESTADOS_ACTIVOS.includes(reserva.estado)) return false
  return horasEntre(ahora, reserva.inicio) >= REGLAS.horasMinimasCancelacion
}

/** Actualiza una reserva y devuelve su detalle. Si RLS no deja modificarla, avisa. */
async function actualizar (id, cambios, mensajeSinPermiso) {
  const filas = await ejecutar(sb().from('reservas').update(cambios).eq('id', id).select('id'))
  if (!filas.length) throw new ErrorNegocio(mensajeSinPermiso, null, 'SIN_PERMISO')
  return obtenerReserva(id)
}

/**
 * Cancela una reserva (RF08 cliente, RF11 personal). La base controla que el
 * cliente solo cancele las propias y con 12 h de anticipación (RN04) y
 * guarda la fecha de cancelación.
 */
export async function cancelarReserva (id, _quien, motivo = '') {
  return actualizar(id, { estado: 'cancelada', motivo_cancelacion: motivo.trim() || null }, 'No podés cancelar esta reserva.')
}

/** Cambia el estado según las transiciones permitidas (RN05, controladas por la base) */
export async function cambiarEstadoReserva (id, nuevo) {
  return actualizar(id, { estado: nuevo }, 'No podés cambiar el estado de esta reserva.')
}

export async function actualizarObservaciones (id, texto) {
  return actualizar(id, { observaciones: texto.trim() || null }, 'No podés modificar esta reserva.')
}

// ---------- Agenda del día (RF10) ----------

/**
 * Todo lo necesario para la agenda de un complejo en un día:
 * canchas activas con sus horarios, reservas (sin canceladas) con pagos,
 * bloqueos del día e indicadores.
 */
export async function obtenerAgenda (complejoId, clave) {
  const { desde, hasta } = limitesDelDia(clave)
  const [canchasBD, delDia, bloqueos] = await Promise.all([
    ejecutar(sb().from('canchas').select('*, horarios:horarios_disponibles(*)')
      .eq('complejo_id', complejoId).eq('activa', true)),
    ejecutar(sb().from('reservas_detalle').select('*')
      .eq('complejo_id', complejoId).eq('fecha', clave).order('inicio')),
    ejecutar(sb().from('bloqueos').select('*, cancha:canchas!inner(id, nombre, complejo_id)')
      .eq('cancha.complejo_id', complejoId).lt('inicio', hasta).gt('fin', desde).order('inicio'))
  ])
  const dia = diaSemanaISO(desdeClaveDia(clave))
  const canchas = canchasBD
    .map((c) => ({ ...c, precio_hora: Number(c.precio_hora), horarios: (c.horarios || []).map(adaptarHorario) }))
    .sort((a, b) => a.nombre.localeCompare(b.nombre, 'es', { numeric: true }))
  const reservas = await conPagos(delDia.filter((r) => r.estado !== 'cancelada'))

  // Rango horario de la grilla: desde la apertura más temprana hasta el cierre más tardío
  const horarios = canchas.map((c) => c.horarios.find((h) => h.dia_semana === dia)).filter(Boolean)
  const inicioGrilla = horarios.length ? Math.min(...horarios.map((h) => aMinutos(h.hora_apertura))) : 9 * 60
  const finGrilla = horarios.length ? Math.max(...horarios.map((h) => aMinutos(h.hora_cierre))) : 23 * 60
  const indicadores = calcularIndicadores(canchas, delDia.map(adaptarReserva), dia)
  return {
    canchas,
    reservas,
    bloqueos,
    rango: { desde: Math.floor(inicioGrilla / 60) * 60, hasta: Math.ceil(finGrilla / 60) * 60 },
    indicadores
  }
}

/**
 * Indicadores de un día: reservas, pendientes, saldo a cobrar y ocupación.
 * canchas: con sus horarios; reservasDelDia: todas, incluidas las canceladas.
 */
export function calcularIndicadores (canchas, reservasDelDia, dia) {
  const reservas = reservasDelDia.filter((r) => r.estado !== 'cancelada')
  const horarios = canchas.map((c) => (c.horarios || []).find((h) => h.dia_semana === dia)).filter(Boolean)
  const minutosAbiertos = horarios.reduce((s, h) => s + aMinutos(h.hora_cierre) - aMinutos(h.hora_apertura), 0)
  const minutosReservados = reservas.filter((r) => r.estado !== 'ausente').reduce((s, r) => s + r.duracion_min, 0)
  return {
    reservas: reservas.length,
    pendientes: reservas.filter((r) => r.estado === 'pendiente').length,
    saldo: reservas.filter((r) => ESTADOS_ACTIVOS.includes(r.estado) || r.estado === 'completada').reduce((s, r) => s + r.saldo, 0),
    ocupacion: minutosAbiertos ? Math.round((minutosReservados / minutosAbiertos) * 100) : 0,
    canceladas: reservasDelDia.length - reservas.length
  }
}

/**
 * Indicadores del día de todos los complejos que el usuario puede ver, con
 * dos consultas en total (antes se pedía la agenda completa de cada complejo:
 * 15 consultas para el panel del administrador; mejora de la Etapa 8).
 */
export async function resumenDelDia (clave) {
  const [canchasBD, delDia] = await Promise.all([
    ejecutar(sb().from('canchas').select('id, complejo_id, horarios:horarios_disponibles(*)').eq('activa', true)),
    ejecutar(sb().from('reservas_detalle').select('id, complejo_id, estado, saldo, pagado, precio_total, duracion_min').eq('fecha', clave))
  ])
  const dia = diaSemanaISO(desdeClaveDia(clave))
  const canchas = canchasBD.map((c) => ({ ...c, horarios: (c.horarios || []).map(adaptarHorario) }))
  const reservas = delDia.map(adaptarReserva)
  const porComplejo = {}
  for (const id of new Set(canchas.map((c) => c.complejo_id))) {
    porComplejo[id] = calcularIndicadores(canchas.filter((c) => c.complejo_id === id), reservas.filter((r) => r.complejo_id === id), dia)
  }
  return porComplejo
}
