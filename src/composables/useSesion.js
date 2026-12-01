// Sesión del usuario con Supabase Auth (Etapa 6).
//
// Supabase guarda la sesión (token) en el navegador y la renueva sola.
// Este módulo mantiene el PERFIL de la persona (nombre, rol, complejo) para
// que las pantallas y el router sepan qué mostrar. Los permisos reales los
// aplica la base con Row Level Security; ocultar botones es solo comodidad.
import { reactive, computed } from 'vue'
import { useRouter } from 'vue-router'
import { supabase, supabaseConfigurado } from '@/lib/supabase'
import { obtenerPerfil } from '@/services/usuariosService'
import { useToast } from '@/composables/useToast'

const estado = reactive({ usuario: null, listo: false })

// Último perfil conocido de la cuenta. Si al recargar la página no hay conexión
// con la base, se usa para no mostrar a la persona como si hubiera cerrado sesión
// (error encontrado en la Etapa 8). Solo afecta lo que muestra la interfaz:
// los permisos reales los sigue aplicando RLS en la base.
const CLAVE_PERFIL = 'canchaya.perfil'
function recordarPerfil (perfil) {
  try {
    if (perfil) localStorage.setItem(CLAVE_PERFIL, JSON.stringify(perfil))
    else localStorage.removeItem(CLAVE_PERFIL)
  } catch { /* navegación privada: no se recuerda */ }
}
function perfilRecordado (id) {
  try {
    const p = JSON.parse(localStorage.getItem(CLAVE_PERFIL) || 'null')
    return p && p.id === id && p.activo ? p : null
  } catch {
    return null
  }
}

async function cargarPerfil (sesionAuth) {
  if (!sesionAuth?.user) {
    estado.usuario = null
    return
  }
  try {
    const perfil = await obtenerPerfil(sesionAuth.user.id)
    if (perfil?.activo) {
      estado.usuario = perfil
      recordarPerfil(perfil)
    } else {
      estado.usuario = null
      recordarPerfil(null)
      await supabase.auth.signOut() // RN12: cuenta desactivada
    }
  } catch (e) {
    // Sin conexión: se sigue con el último perfil conocido de esta misma cuenta
    estado.usuario = e?.codigo === 'SIN_CONEXION' ? perfilRecordado(sesionAuth.user.id) : null
  }
}

let inicializacion = null
/**
 * Resuelve cuando ya se sabe si hay una sesión guardada. El router lo
 * espera antes de cada navegación, así una recarga no manda a "Ingresar".
 */
export function sesionLista () {
  if (!inicializacion) {
    inicializacion = (async () => {
      if (!supabaseConfigurado) {
        estado.listo = true
        return
      }
      const { data } = await supabase.auth.getSession()
      await cargarPerfil(data.session)
      estado.listo = true
      supabase.auth.onAuthStateChange((evento, sesionAuth) => {
        // supabase-js recomienda no llamar a la API dentro de este callback: se difiere
        setTimeout(() => {
          if (evento === 'SIGNED_OUT' || !sesionAuth) estado.usuario = null
          else if (sesionAuth.user.id !== estado.usuario?.id) cargarPerfil(sesionAuth)
        }, 0)
      })
    })()
  }
  return inicializacion
}

/** Usuario actual, para usar fuera de componentes (por ejemplo, en el router) */
export function usuarioActual () {
  return estado.usuario
}

export function useSesion () {
  const usuario = computed(() => estado.usuario)
  const rol = computed(() => estado.usuario?.rol || 'visitante')

  return {
    usuario,
    rol,
    listo: computed(() => estado.listo),
    estaLogueado: computed(() => !!estado.usuario),
    esCliente: computed(() => rol.value === 'cliente'),
    esEncargado: computed(() => rol.value === 'encargado'),
    esAdmin: computed(() => rol.value === 'administrador'),
    esPersonal: computed(() => ['encargado', 'administrador'].includes(rol.value)),

    /** Guarda el perfil después de iniciar sesión o registrarse */
    iniciar (perfil) {
      estado.usuario = { ...perfil }
      recordarPerfil(estado.usuario)
    },
    /** Refleja cambios del perfil (por ejemplo, después de editar Mi perfil) */
    actualizar (perfil) {
      estado.usuario = { ...estado.usuario, ...perfil }
      recordarPerfil(estado.usuario)
    },
    /** Cierra la sesión en Supabase Auth (RF02) */
    async cerrar () {
      estado.usuario = null
      recordarPerfil(null)
      try {
        await supabase?.auth.signOut()
      } catch { /* sin conexión: la sesión local igual se descarta */ }
    }
  }
}

/** Pantalla inicial según el rol (Etapa 4, sección 3) */
export function inicioSegunRol (rol) {
  if (rol === 'administrador') return { name: 'admin-panel' }
  if (rol === 'encargado') return { name: 'agenda' }
  return { name: 'inicio' }
}

/**
 * Cerrar sesión desde cualquier menú o pantalla. Primero sale de la pantalla
 * protegida (para que ninguna vista intente leer un usuario que ya no existe)
 * y después cierra la sesión en Supabase Auth.
 */
export function useCerrarSesion () {
  const router = useRouter()
  const { cerrar } = useSesion()
  const toast = useToast()
  return async function salir () {
    await router.push({ name: 'inicio' })
    await cerrar()
    toast.info('Cerraste sesión', '¡Hasta la próxima!')
  }
}
