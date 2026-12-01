// Servicio de complejos, canchas y horarios de apertura (RF04, RF14, RF15, RF16).
// Etapa 6: consultas reales a Supabase. Las reglas (nombre único, precio
// positivo, baja lógica con reservas futuras – RN09) las controla la base;
// acá se arman las consultas y se adaptan los datos para las vistas.
import { sb, ejecutar } from './base'
import { normalizar } from '@/utils/formato'

// PostgreSQL devuelve las horas como '09:00:00'; la interfaz usa '09:00'
const hhmm = (t) => (typeof t === 'string' ? t.slice(0, 5) : t)
export const adaptarHorario = (h) => ({ ...h, hora_apertura: hhmm(h.hora_apertura), hora_cierre: hhmm(h.hora_cierre) })
const adaptarCancha = (c) => ({ ...c, precio_hora: Number(c.precio_hora) })
const porNombre = (a, b) => a.nombre.localeCompare(b.nombre, 'es', { numeric: true })

// ---------- Complejos ----------

/** Complejos ordenados por nombre. RLS: inactivos solo para el personal que los administra. */
export async function listarComplejos ({ incluirInactivos = false } = {}) {
  let consulta = sb().from('complejos').select('*').order('nombre')
  if (!incluirInactivos) consulta = consulta.eq('activo', true)
  return ejecutar(consulta)
}

/** Alta o modificación de un complejo (solo administrador, por RLS). Baja lógica con activo = false. */
export async function guardarComplejo (datos) {
  const fila = {
    nombre: datos.nombre.trim(),
    direccion: datos.direccion.trim(),
    telefono: datos.telefono.trim(),
    correo: datos.correo?.trim() || null,
    activo: datos.activo ?? true,
    // Seña anticipada (script 09)
    sena_porcentaje: Number(datos.sena_porcentaje || 0),
    sena_plazo_min: Number(datos.sena_plazo_min || 120),
    pago_alias: datos.pago_alias?.trim() || null,
    pago_titular: datos.pago_titular?.trim() || null,
    pago_link: datos.pago_link?.trim() || null
  }
  const consulta = datos.id
    ? sb().from('complejos').update(fila).eq('id', datos.id)
    : sb().from('complejos').insert(fila)
  return ejecutar(consulta.select().single())
}

// ---------- Canchas ----------

/**
 * Canchas con su complejo (JOIN complejos). Filtros en la base: deporte,
 * complejo y estado. La búsqueda por texto se hace después, sin distinguir
 * tildes ni mayúsculas, e incluye el nombre del complejo.
 */
export async function listarCanchas ({ deporte = '', complejoId = '', texto = '', incluirInactivas = false } = {}) {
  let consulta = sb().from('canchas').select('*, complejo:complejos!inner(*)')
  if (!incluirInactivas) consulta = consulta.eq('activa', true).eq('complejo.activo', true)
  if (deporte) consulta = consulta.eq('deporte', deporte)
  if (complejoId) consulta = consulta.eq('complejo_id', complejoId)
  const canchas = (await ejecutar(consulta.order('nombre'))).map(adaptarCancha)

  const t = normalizar(texto)
  return canchas
    .filter((c) => !t || normalizar(`${c.nombre} ${c.deporte} ${c.tipo_piso} ${c.complejo?.nombre}`).includes(t))
    .sort((a, b) => a.complejo.nombre.localeCompare(b.complejo.nombre) || porNombre(a, b))
}

/** Cancha con su complejo y sus horarios de apertura, o null si no existe o no se puede ver */
export async function obtenerCancha (id) {
  const cancha = await ejecutar(
    sb().from('canchas')
      .select('*, complejo:complejos(*), horarios:horarios_disponibles(*)')
      .eq('id', id)
      .maybeSingle()
  )
  if (!cancha) return null
  return {
    ...adaptarCancha(cancha),
    horarios: (cancha.horarios || []).map(adaptarHorario).sort((a, b) => a.dia_semana - b.dia_semana)
  }
}

/** Deportes de las canchas activas, sin repetir (para el filtro del catálogo) */
export async function listarDeportes () {
  const filas = await ejecutar(sb().from('canchas').select('deporte').eq('activa', true))
  return [...new Set(filas.map((f) => f.deporte))].sort((a, b) => a.localeCompare(b, 'es'))
}

/**
 * Alta o modificación de una cancha y de sus horarios (solo administrador).
 * horarios: [{ dia_semana, abierto, hora_apertura, hora_cierre }]
 * Los días abiertos se insertan o actualizan (upsert); los cerrados se eliminan.
 */
export async function guardarCancha (datos, horarios = []) {
  const fila = {
    complejo_id: datos.complejo_id,
    nombre: datos.nombre.trim(),
    deporte: datos.deporte,
    tipo_piso: datos.tipo_piso,
    precio_hora: Number(datos.precio_hora),
    techada: Boolean(datos.techada),
    descripcion: datos.descripcion?.trim() || null,
    activa: datos.activa ?? true
  }
  const consulta = datos.id
    ? sb().from('canchas').update(fila).eq('id', datos.id)
    : sb().from('canchas').insert(fila)
  const cancha = await ejecutar(consulta.select().single())

  const abiertos = horarios.filter((h) => h.abierto).map((h) => ({
    cancha_id: cancha.id,
    dia_semana: h.dia_semana,
    hora_apertura: h.hora_apertura,
    hora_cierre: h.hora_cierre
  }))
  const cerrados = horarios.filter((h) => !h.abierto).map((h) => h.dia_semana)
  if (abiertos.length) {
    await ejecutar(sb().from('horarios_disponibles').upsert(abiertos, { onConflict: 'cancha_id,dia_semana' }))
  }
  if (cerrados.length) {
    await ejecutar(sb().from('horarios_disponibles').delete().eq('cancha_id', cancha.id).in('dia_semana', cerrados))
  }
  return adaptarCancha(cancha)
}
