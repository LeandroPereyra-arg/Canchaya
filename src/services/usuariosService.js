// Servicio de acceso y usuarios (RF01, RF02, RF18) con Supabase Auth.
//
// Supabase Auth guarda el correo y la contraseña (cifrada). Al registrarse,
// un disparador de la base crea el perfil con rol Cliente; el rol nunca se
// toma de lo que manda el navegador. La tabla perfiles completa nombre,
// teléfono, rol, complejo y estado de cada cuenta.
import { sb, ejecutar, ErrorNegocio, traducirErrorAuth, textoParaFiltro } from './base'

// Dirección de la app (para los enlaces que envía Supabase Auth por correo)
// Dirección base de la app (incluye la subcarpeta si se publica en GitHub Pages)
const origen = () => (typeof window !== 'undefined' ? window.location.origin + import.meta.env.BASE_URL.replace(/\/$/, '') : '')

/** Inicia sesión con correo y contraseña y devuelve el perfil (RF02) */
export async function iniciarSesion (correo, clave) {
  const { data, error } = await sb().auth.signInWithPassword({ email: correo.trim().toLowerCase(), password: clave })
  if (error) throw traducirErrorAuth(error)
  const perfil = await obtenerPerfil(data.user.id)
  if (!perfil || !perfil.activo) {
    // RN12: una cuenta desactivada no puede usar el sistema
    await sb().auth.signOut()
    throw new ErrorNegocio('Tu cuenta está desactivada. Comunicate con el complejo.')
  }
  return perfil
}

/**
 * Crea una cuenta con rol Cliente (RF01). Si el proyecto pide confirmar el
 * correo, todavía no hay sesión: se devuelve requiereConfirmacion = true.
 */
export async function registrarse ({ nombre, telefono, correo, clave }) {
  const { data, error } = await sb().auth.signUp({
    email: correo.trim().toLowerCase(),
    password: clave,
    options: {
      data: { nombre: nombre.trim(), telefono: telefono.trim() }, // los usa el disparador que crea el perfil
      emailRedirectTo: `${origen()}/ingresar`
    }
  })
  if (error) throw traducirErrorAuth(error)
  // Con confirmación por correo activa, Supabase no avisa si el correo ya existía:
  // devuelve un usuario sin identidades.
  if (data.user && Array.isArray(data.user.identities) && data.user.identities.length === 0) {
    throw new ErrorNegocio('Ya existe una cuenta con ese correo. Probá ingresar o recuperar la contraseña.', 'correo')
  }
  if (!data.session) return { perfil: null, requiereConfirmacion: true }
  return { perfil: await obtenerPerfil(data.user.id), requiereConfirmacion: false }
}

/** Envía el enlace para elegir una contraseña nueva (RF02) */
export async function recuperarClave (correo) {
  const { error } = await sb().auth.resetPasswordForEmail(correo.trim().toLowerCase(), {
    redirectTo: `${origen()}/restablecer-clave`
  })
  // Por seguridad, la respuesta es la misma exista o no la cuenta; solo se informa el exceso de intentos
  if (error && (error.status === 429 || String(error.code || '').startsWith('over_'))) throw traducirErrorAuth(error)
  return { enviado: true, correo }
}

/** Guarda la contraseña nueva (después de abrir el enlace de recuperación) */
export async function cambiarClave (clave) {
  const { error } = await sb().auth.updateUser({ password: clave })
  if (error) throw traducirErrorAuth(error)
}

/**
 * El administrador le pone una contraseña temporal a otra cuenta, cuando el
 * correo de recuperación no llega (script 09). La persona después la cambia
 * desde Mi perfil.
 */
export async function restablecerClaveDeUsuario (usuarioId, clave) {
  await ejecutar(sb().rpc('admin_restablecer_clave', { p_usuario: usuarioId, p_clave: clave }))
}

/** Contraseña temporal fácil de dictar: palabra, número y símbolo (por ejemplo, Cancha-4821!) */
export function claveTemporal () {
  const palabras = ['Cancha', 'Pelota', 'Arco', 'Gol', 'Tenis', 'Padel', 'Turno', 'Red']
  const azar = (n) => (typeof crypto !== 'undefined' && crypto.getRandomValues ? crypto.getRandomValues(new Uint32Array(1))[0] : Math.floor(Math.random() * 2 ** 32)) % n
  return `${palabras[azar(palabras.length)]}-${1000 + azar(9000)}!`
}

export async function cerrarSesion () {
  const { error } = await sb().auth.signOut()
  if (error) throw traducirErrorAuth(error)
}

export async function obtenerPerfil (id) {
  return ejecutar(sb().from('perfiles').select('*').eq('id', id).maybeSingle())
}

/** Cada usuario edita su nombre y teléfono (modificación 10 de la Etapa 3) */
export async function actualizarMisDatos (id, { nombre, telefono }) {
  return ejecutar(
    sb().from('perfiles').update({ nombre: nombre.trim(), telefono: telefono.trim() }).eq('id', id).select().single()
  )
}

// ---------- Administración de usuarios (RF18) ----------

/** Cuentas con su complejo. Búsqueda por nombre, correo o teléfono en la base (ilike). */
export async function listarUsuarios ({ texto = '', rol = '' } = {}) {
  let consulta = sb().from('perfiles').select('*, complejo:complejos(id, nombre)')
  if (rol) consulta = consulta.eq('rol', rol)
  const t = textoParaFiltro(texto)
  if (t) consulta = consulta.or(`nombre.ilike.%${t}%,correo.ilike.%${t}%,telefono.ilike.%${t}%`)
  return ejecutar(consulta.order('nombre'))
}

/** Clientes activos para asignarles una reserva manual (función buscar_clientes, solo personal) */
export async function listarClientes (texto = '') {
  return ejecutar(sb().rpc('buscar_clientes', { p_texto: textoParaFiltro(texto) }))
}

/** Cambia rol, complejo o estado de una cuenta (solo administrador; RN12: un encargado debe tener complejo) */
export async function actualizarUsuario (id, { rol, complejo_id: complejoId, activo }) {
  if (rol === 'encargado' && !complejoId) throw new ErrorNegocio('Elegí el complejo del encargado.', 'complejo_id')
  return ejecutar(
    sb().from('perfiles')
      .update({ rol, complejo_id: rol === 'encargado' ? complejoId : null, activo })
      .eq('id', id)
      .select('*, complejo:complejos(id, nombre)')
      .single()
  )
}

/** Correos de las cuentas de prueba (sin contraseñas), para completar el formulario en desarrollo */
export const CUENTAS_PRUEBA = [
  { correo: 'martina@correo.com', rol: 'cliente', nombre: 'Martina García' },
  { correo: 'diego@elpotrero.com', rol: 'encargado', nombre: 'Diego Ramírez' },
  { correo: 'admin@canchaya.com', rol: 'administrador', nombre: 'Laura Méndez' }
]
