// Cliente de Supabase para toda la aplicación (Etapa 6).
//
// Los valores salen de variables de entorno (archivo .env.local, que no se
// sube al repositorio). Vite solo expone al navegador las variables que
// empiezan con VITE_. Se usa la clave PÚBLICA (publishable / anon): por sí
// sola no da acceso a nada; lo que cada usuario puede ver o modificar lo
// deciden las políticas de Row Level Security de la base.
import { createClient } from '@supabase/supabase-js'

const url = import.meta.env.VITE_SUPABASE_URL
const clavePublica = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || import.meta.env.VITE_SUPABASE_ANON_KEY

/** false si falta configurar .env.local: la app muestra un aviso en vez de fallar */
export const supabaseConfigurado = Boolean(url && clavePublica)

export const supabase = supabaseConfigurado
  ? createClient(url, clavePublica, {
    // supabase-js reintenta 3 veces cada consulta fallida (esperando 1, 2 y 4 s).
    // Sin conexión, eso hacía esperar hasta 25 s antes de ver el aviso de error
    // (Etapa 8). Se desactiva: el aviso aparece enseguida con el botón
    // «Reintentar», y las pantallas en vivo vuelven a consultar solas.
    db: { retry: false },
    auth: {
      persistSession: true, // la sesión sobrevive a una recarga (localStorage)
      autoRefreshToken: true, // renueva el token antes de que venza
      detectSessionInUrl: true // toma la sesión del enlace de recuperación de contraseña
    }
  })
  : null
