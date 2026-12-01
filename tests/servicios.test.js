// Pruebas automáticas de la capa de servicios (npm test).
//
// Usan un cliente de Supabase falso (tests/supabaseFalso.js): no hace falta
// conexión ni proyecto. Comprueban que cada servicio arme bien la consulta,
// adapte los datos para las vistas y traduzca los errores de la base a
// mensajes para el usuario. Las reglas de negocio en sí se prueban en la
// base con supabase/06_pruebas_seguridad.sql (72 pruebas).
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { reiniciar, respuestas, llamadas, enviado, pasos } from './supabaseFalso.js'
import { traducirError, traducirErrorAuth } from '@/services/base'
import { obtenerTurnos, crearReserva, cancelarReserva, puedeCancelarCliente, obtenerAgenda } from '@/services/reservasService'
import { registrarPago } from '@/services/pagosService'
import { crearBloqueo } from '@/services/bloqueosService'
import { listarCanchas, guardarCancha } from '@/services/canchasService'
import { iniciarSesion, registrarse, listarUsuarios } from '@/services/usuariosService'
import { obtenerReporte } from '@/services/reportesService'
import { claveDia, hoy, sumarDias, combinar, diaSemanaISO, desdeClaveDia } from '@/utils/fechas'

vi.mock('@/lib/supabase', () => import('./supabaseFalso.js'))

const manana = claveDia(sumarDias(hoy(), 1))
const iso = (hora) => combinar(manana, hora).toISOString()

beforeEach(() => reiniciar())

describe('Traducción de errores de la base', () => {
  it('la restricción de exclusión se informa como horario ocupado (RN01)', () => {
    const e = traducirError({ code: '23P01', message: 'conflicting key value violates exclusion constraint "reservas_sin_superposicion"' })
    expect(e.message).toBe('El horario elegido ya está ocupado. Elegí otro.')
    expect(e.codigo).toBe('HORARIO_OCUPADO')
  })
  it('los mensajes de las reglas de la base llegan tal cual, con su campo', () => {
    const e = traducirError({ code: 'P0001', message: 'El monto supera el saldo pendiente ($ 15.000).', hint: 'monto' })
    expect(e.message).toBe('El monto supera el saldo pendiente ($ 15.000).')
    expect(e.campo).toBe('monto')
  })
  it('un rechazo de Row Level Security no muestra detalles técnicos', () => {
    const e = traducirError({ code: '42501', message: 'new row violates row-level security policy for table "reservas"' })
    expect(e.message).toBe('No tenés permiso para hacer esta operación.')
  })
  it('un nombre repetido se marca en el campo nombre', () => {
    const e = traducirError({ code: '23505', message: 'duplicate key value violates unique constraint "canchas_nombre_unico"' })
    expect(e.campo).toBe('nombre')
  })
  it('sin conexión, pide revisar la red', () => {
    expect(traducirError({ message: 'TypeError: Failed to fetch' }).codigo).toBe('SIN_CONEXION')
  })
  it('credenciales incorrectas en Supabase Auth', () => {
    expect(traducirErrorAuth({ code: 'invalid_credentials', message: 'Invalid login credentials' }).message).toBe('Correo o contraseña incorrectos.')
  })
})

describe('Disponibilidad (RF05)', () => {
  it('arma franjas de 30 min y marca reservadas y bloqueadas con la función ocupacion_cancha', async () => {
    respuestas.tablas.horarios_disponibles = [{ cancha_id: 'c1', dia_semana: diaSemanaISO(desdeClaveDia(manana)), hora_apertura: '18:00:00', hora_cierre: '20:00:00' }]
    respuestas.rpc.ocupacion_cancha = [
      { inicio: iso('18:00'), fin: iso('19:00'), tipo: 'reserva', motivo: null },
      { inicio: iso('19:30'), fin: iso('20:00'), tipo: 'bloqueo', motivo: null }
    ]
    const r = await obtenerTurnos('c1', manana)
    expect(r.abierto).toBe(true)
    expect(r.horario.hora_apertura).toBe('18:00')
    expect(r.turnos.map((t) => t.estado)).toEqual(['reservado', 'reservado', 'libre', 'bloqueado'])
    expect(r.turnos[3].detalle).toBe('') // el visitante no ve el motivo
    expect(llamadas.find((l) => l.rpc)?.args.p_cancha).toBe('c1')
  })
  it('un día sin horario figura como cerrado', async () => {
    respuestas.tablas.horarios_disponibles = []
    expect((await obtenerTurnos('c1', manana)).abierto).toBe(false)
  })
})

describe('Reservas (RF06, RF12)', () => {
  it('envía solo los datos del turno: el precio y el estado los decide la base (RN03, RN11)', async () => {
    respuestas.tablas.reservas = [{ id: 'r1' }]
    respuestas.tablas.reservas_detalle = [{ id: 'r1', estado: 'pendiente', precio_total: '30000.00', pagado: 0, saldo: '30000.00', cancha: { nombre: 'Cancha 1', precio_hora: '20000.00' } }]
    const r = await crearReserva({ cancha_id: 'c1', inicio: iso('10:00'), fin: iso('11:30'), cliente_id: 'u1', nombre_contacto: 'No va' })
    const fila = enviado('reservas', 'insert')
    expect(fila.precio_total).toBe(undefined)
    expect(fila.estado).toBe(undefined)
    expect(fila.nombre_contacto).toBeNull()
    expect(r.precio_total).toBe(30000)
    expect(r.cancha.precio_hora).toBe(20000)
    expect(r.pagos).toEqual([])
  })
  it('si otra persona reservó antes, avisa con el código HORARIO_OCUPADO', async () => {
    respuestas.tablas.reservas = { error: { code: 'CY001', message: 'El horario elegido ya está ocupado. Elegí otro.' } }
    const e = await crearReserva({ cancha_id: 'c1', inicio: iso('10:00'), fin: iso('11:00'), cliente_id: 'u1' }).catch((x) => x)
    expect(e.message).toBe('El horario elegido ya está ocupado. Elegí otro.')
    expect(e.codigo).toBe('HORARIO_OCUPADO')
  })
  it('si RLS no deja cancelar (0 filas), lo informa', async () => {
    respuestas.tablas.reservas = []
    await expect(cancelarReserva('r9', null, '')).rejects.toThrow('No podés cancelar esta reserva.')
  })
  it('muestra el botón Cancelar solo con 12 h o más de anticipación (RN04)', () => {
    const ahora = new Date()
    const en = (h) => new Date(ahora.getTime() + h * 3600000).toISOString()
    expect(puedeCancelarCliente({ estado: 'pendiente', inicio: en(13) }, ahora)).toBe(true)
    expect(puedeCancelarCliente({ estado: 'confirmada', inicio: en(11) }, ahora)).toBe(false)
    expect(puedeCancelarCliente({ estado: 'cancelada', inicio: en(48) }, ahora)).toBe(false)
  })
  it('la agenda une reservas con sus pagos y calcula indicadores', async () => {
    const dia = diaSemanaISO(desdeClaveDia(manana))
    respuestas.tablas.canchas = [{ id: 'c1', nombre: 'Cancha 1', precio_hora: '20000', horarios: [{ dia_semana: dia, hora_apertura: '18:00:00', hora_cierre: '22:00:00' }] }]
    respuestas.tablas.reservas_detalle = [
      { id: 'r1', estado: 'confirmada', precio_total: '20000', pagado: '5000', saldo: '15000', duracion_min: 60 },
      { id: 'r2', estado: 'cancelada', precio_total: '20000', pagado: '0', saldo: '20000', duracion_min: 60 }
    ]
    respuestas.tablas.bloqueos = []
    respuestas.tablas.pagos = [{ id: 'p1', reserva_id: 'r1', monto: '5000.00' }]
    const a = await obtenerAgenda('k1', manana)
    expect(a.reservas.length).toBe(1)
    expect(a.reservas[0].pagos[0].monto).toBe(5000)
    expect(a.indicadores).toEqual({ reservas: 1, pendientes: 0, saldo: 15000, ocupacion: 25, canceladas: 1 })
    expect(pasos('reservas_detalle')).toContainEqual(['eq', 'fecha', manana])
  })
})

describe('Pagos y bloqueos (RF13, RF17)', () => {
  it('no envía un pago sin monto', async () => {
    await expect(registrarPago('r1', { tipo: 'sena', monto: 0, metodo: 'efectivo' })).rejects.toThrow('mayor que cero')
    expect(llamadas.length).toBe(0)
  })
  it('antes de bloquear muestra qué reservas activas hay en la franja (CU02 A1)', async () => {
    respuestas.tablas.reservas_detalle = [{ id: 'r1', estado: 'confirmada', titular: 'Juan Pérez', precio_total: '20000', saldo: '20000', pagado: '0' }]
    const e = await crearBloqueo({ cancha_id: 'c1', inicio: iso('10:00'), fin: iso('12:00'), motivo: 'torneo' }).catch((x) => x)
    expect(e.message).toBe('Hay una reserva activa en esa franja. Cancelala avisando al cliente antes de bloquear.')
    expect(e.reservas[0].titular).toBe('Juan Pérez')
    expect(enviado('bloqueos', 'insert')).toBe(undefined)
  })
})

describe('Canchas, usuarios y reportes', () => {
  it('busca canchas sin distinguir tildes e incluye el nombre del complejo', async () => {
    respuestas.tablas.canchas = [
      { id: 'a', nombre: 'Pádel 1', deporte: 'Pádel', tipo_piso: 'Sintético', precio_hora: '16000', complejo: { nombre: 'El Potrero' } },
      { id: 'b', nombre: 'Tenis 2', deporte: 'Tenis', tipo_piso: 'Polvo de ladrillo', precio_hora: '14000', complejo: { nombre: 'Club Norte' } }
    ]
    expect((await listarCanchas({ texto: 'padel' })).map((c) => c.id)).toEqual(['a'])
    expect((await listarCanchas({ texto: 'norte' })).map((c) => c.id)).toEqual(['b'])
    expect(pasos('canchas')).toContainEqual(['eq', 'complejo.activo', true])
  })
  it('al guardar una cancha, actualiza los días abiertos y elimina los cerrados', async () => {
    respuestas.tablas.canchas = [{ id: 'c1', precio_hora: '20000' }]
    await guardarCancha({ complejo_id: 'k1', nombre: ' Cancha 5 ', deporte: 'Fútbol 5', tipo_piso: 'Sintético', precio_hora: '20000' }, [
      { dia_semana: 1, abierto: true, hora_apertura: '09:00', hora_cierre: '23:00' },
      { dia_semana: 7, abierto: false, hora_apertura: '09:00', hora_cierre: '23:00' }
    ])
    expect(enviado('canchas', 'insert').nombre).toBe('Cancha 5')
    expect(enviado('horarios_disponibles', 'upsert')).toEqual([{ cancha_id: 'c1', dia_semana: 1, hora_apertura: '09:00', hora_cierre: '23:00' }])
    expect(pasos('horarios_disponibles')).toContainEqual(['in', 'dia_semana', [7]])
  })
  it('la búsqueda de usuarios no deja inyectar filtros', async () => {
    respuestas.tablas.perfiles = []
    await listarUsuarios({ texto: 'ana,rol.eq.administrador' })
    const or = pasos('perfiles').find((p) => p[0] === 'or')[1]
    expect(or.includes(',rol.eq')).toBe(false)
  })
  it('una cuenta desactivada no queda con la sesión abierta (RN12)', async () => {
    respuestas.auth.signInWithPassword = { data: { user: { id: 'u9' } }, error: null }
    respuestas.tablas.perfiles = [{ id: 'u9', activo: false, rol: 'cliente' }]
    await expect(iniciarSesion('carlos@correo.com', 'x')).rejects.toThrow('desactivada')
    expect(llamadas.some((l) => l.auth === 'signOut')).toBe(true)
  })
  it('el registro detecta un correo ya usado aunque Supabase no devuelva error', async () => {
    respuestas.auth.signUp = { data: { user: { id: 'u1', identities: [] }, session: null }, error: null }
    const e = await registrarse({ nombre: 'Ana', telefono: '11 5555-0000', correo: 'ana@correo.com', clave: '12345678' }).catch((x) => x)
    expect(e.message).toContain('Ya existe una cuenta')
    expect(e.campo).toBe('correo')
  })
  it('el reporte calcula ocupación y totales a partir de la función de la base', async () => {
    respuestas.rpc.reporte_canchas = [
      { cancha_id: 'a', cancha: 'Cancha 1', complejo: 'El Potrero', reservas: 3, horas_disponibles: '10.00', horas_reservadas: '5.00', ingresos: '40000', efectivo: '40000', transferencia: '0' },
      { cancha_id: 'b', cancha: 'Cancha 2', complejo: 'El Potrero', reservas: 1, horas_disponibles: '10.00', horas_reservadas: '1.00', ingresos: '0', efectivo: '0', transferencia: '0' }
    ]
    const r = await obtenerReporte({ desde: manana, hasta: manana })
    expect(r.porCancha[0].ocupacion).toBe(50)
    expect(r.totales).toMatchObject({ reservas: 4, ocupacion: 30, ingresos: 40000 })
  })
})
