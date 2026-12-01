// Herramientas comunes de los servicios: acceso al cliente de Supabase y
// traducción de errores técnicos (PostgreSQL, PostgREST, Auth, red) a
// mensajes que entiende el usuario.
import { supabase, supabaseConfigurado } from '@/lib/supabase'

/** Error con un mensaje pensado para mostrarle al usuario */
export class ErrorNegocio extends Error {
  constructor (mensaje, campo = null, codigo = null) {
    super(mensaje)
    this.name = 'ErrorNegocio'
    this.campo = campo // campo del formulario al que corresponde (si aplica)
    this.codigo = codigo // por ejemplo HORARIO_OCUPADO
  }
}

/** Cliente de Supabase; avisa con claridad si falta la configuración */
export function sb () {
  if (!supabaseConfigurado) {
    throw new ErrorNegocio('Falta configurar la conexión con Supabase. Completá el archivo .env.local (ver README).', null, 'SIN_CONFIGURAR')
  }
  return supabase
}

// Restricciones de la base (scripts 01 y 02) → mensaje y campo del formulario
const RESTRICCIONES = {
  reservas_sin_superposicion: ['El horario elegido ya está ocupado. Elegí otro.', null, 'HORARIO_OCUPADO'],
  bloqueos_sin_superposicion: ['Ya hay un bloqueo en esa franja para esta cancha.', 'inicio'],
  complejos_nombre_unico: ['Ya existe un complejo con ese nombre.', 'nombre'],
  canchas_nombre_unico: ['Ya existe una cancha con ese nombre en el complejo.', 'nombre'],
  perfiles_correo_unico: ['Ya existe una cuenta con ese correo.', 'correo'],
  perfiles_encargado_con_complejo: ['Elegí el complejo del encargado.', 'complejo_id'],
  canchas_precio_positivo: ['Ingresá un precio mayor que cero.', 'precio_hora'],
  canchas_precio_maximo: ['El precio por hora puede ser de hasta $ 1.000.000.', 'precio_hora'],
  pagos_monto_positivo: ['Ingresá un monto mayor que cero.', 'monto'],
  horarios_cierre_posterior: ['La hora de cierre tiene que ser posterior a la de apertura.', 'horarios'],
  horarios_media_hora: ['Los horarios de apertura y cierre van en punto o y media.', 'horarios'],
  reservas_titular: ['Revisá el nombre y el teléfono de quien reserva.', 'nombre_contacto'],
  complejos_telefono_valido: ['Ingresá un teléfono válido (entre 8 y 15 números).', 'telefono'],
  perfiles_telefono_valido: ['Ingresá un teléfono válido (entre 8 y 15 números).', 'telefono'],
  complejos_correo_valido: ['Ingresá un correo válido.', 'correo'],
  bloqueos_detalle_si_otro: ['Contá brevemente el motivo del bloqueo.', 'detalle'],
  complejos_sena_con_datos: ['Para pedir seña, cargá el alias o CBU, o un link de pago.', 'pago_alias'],
  complejos_datos_pago: ['Revisá los datos de pago: el link tiene que empezar con https://.', 'pago_link'],
  complejos_sena_porcentaje: ['El porcentaje de la seña va de 0 a 100.', 'sena_porcentaje'],
  reservas_sena_comprobante: ['El número de operación puede tener hasta 80 caracteres.', 'comprobante']
}

const CODIGOS_PROPIOS = { CY001: 'HORARIO_OCUPADO', CY002: 'RESERVAS_EN_FRANJA' }

/** Convierte el error que devuelve supabase-js en un ErrorNegocio */
export function traducirError (error) {
  if (!error) return null
  if (error instanceof ErrorNegocio) return error
  const mensaje = String(error.message || '')
  const codigo = error.code || ''
  const texto = `${mensaje} ${error.details || ''}`

  for (const [nombre, [msj, campo, cod]] of Object.entries(RESTRICCIONES)) {
    if (texto.includes(nombre)) return new ErrorNegocio(msj, campo, cod || null)
  }
  if (/row-level security|permission denied/i.test(mensaje)) {
    return new ErrorNegocio('No tenés permiso para hacer esta operación.', null, 'SIN_PERMISO')
  }
  // Errores lanzados por las reglas de negocio de la base (RAISE EXCEPTION): ya vienen en castellano
  if (codigo === 'P0001' || codigo === '42501' || /^CY\d{3}$/.test(codigo)) {
    return new ErrorNegocio(mensaje, error.hint || null, CODIGOS_PROPIOS[codigo] || null)
  }
  if (codigo === 'PGRST116') return new ErrorNegocio('El registro no existe o no tenés permiso para verlo.', null, 'NO_ENCONTRADO')
  if (codigo === 'PGRST301' || codigo === 'PGRST303' || /JWT/i.test(mensaje)) {
    return new ErrorNegocio('Tu sesión venció. Volvé a ingresar.', null, 'SESION_VENCIDA')
  }
  if (/Failed to fetch|NetworkError|Load failed|fetch failed/i.test(mensaje)) {
    return new ErrorNegocio('No pudimos conectarnos con el servidor. Revisá tu conexión e intentá de nuevo.', null, 'SIN_CONEXION')
  }
  console.error('[CanchaYa] Error no previsto de Supabase:', error)
  return new ErrorNegocio('Ocurrió un error inesperado. Intentá de nuevo en unos minutos.', null, codigo || null)
}

/** Errores de Supabase Auth (inicio de sesión, registro, contraseñas) */
export function traducirErrorAuth (error) {
  const codigo = error?.code || ''
  const mensaje = String(error?.message || '')
  if (codigo === 'invalid_credentials' || /invalid login credentials/i.test(mensaje)) return new ErrorNegocio('Correo o contraseña incorrectos.')
  if (codigo === 'email_not_confirmed' || /email not confirmed/i.test(mensaje)) return new ErrorNegocio('Todavía no confirmaste tu correo. Revisá tu casilla y abrí el enlace que te enviamos.')
  if (codigo === 'user_already_exists' || /already registered/i.test(mensaje)) return new ErrorNegocio('Ya existe una cuenta con ese correo. Probá ingresar o recuperar la contraseña.', 'correo')
  if (codigo === 'weak_password' || /password should be/i.test(mensaje)) return new ErrorNegocio('La contraseña es muy débil. Usá al menos 8 caracteres, con letras y números.', 'clave')
  if (codigo === 'same_password') return new ErrorNegocio('La contraseña nueva tiene que ser distinta de la anterior.', 'clave')
  if (codigo === 'email_address_invalid' || /invalid.*email|email.*invalid/i.test(mensaje)) return new ErrorNegocio('Ingresá un correo válido.', 'correo')
  if (codigo === 'signup_disabled') return new ErrorNegocio('El registro de cuentas nuevas está deshabilitado.')
  if (codigo.startsWith('over_') || error?.status === 429) return new ErrorNegocio('Hiciste muchos intentos seguidos. Esperá unos minutos y probá de nuevo.')
  if (codigo === 'session_not_found' || codigo === 'session_expired') return new ErrorNegocio('El enlace venció o ya se usó. Pedí uno nuevo.', null, 'SESION_VENCIDA')
  return traducirError(error)
}

/**
 * Ejecuta una consulta de supabase-js y devuelve solo los datos.
 * Si la base responde con error, lanza un ErrorNegocio con un mensaje claro.
 *   const canchas = await ejecutar(sb().from('canchas').select('*'))
 */
export async function ejecutar (consulta) {
  let respuesta
  try {
    respuesta = await consulta
  } catch (e) {
    throw traducirError(e)
  }
  if (respuesta.error) throw traducirError(respuesta.error)
  return respuesta.data
}

/** Quita de un texto de búsqueda los caracteres que tienen significado en los filtros de PostgREST */
export function textoParaFiltro (texto) {
  return String(texto || '').replace(/[,()%*\\]/g, ' ').trim()
}
