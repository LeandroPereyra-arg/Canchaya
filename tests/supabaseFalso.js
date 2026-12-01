// Cliente de Supabase FALSO para las pruebas automáticas (npm test).
// Reemplaza a src/lib/supabase.js: no se conecta a ningún servidor; cada
// prueba define qué devuelve cada tabla o función y después revisa qué
// consultas armó el servicio (tabla, filtros y datos enviados).
export const supabaseConfigurado = true

export const respuestas = { tablas: {}, rpc: {}, auth: {} }
export const llamadas = []

export function reiniciar () {
  respuestas.tablas = {}
  respuestas.rpc = {}
  respuestas.auth = {}
  llamadas.length = 0
}

function resolver (registro, unaFila) {
  const r = respuestas.tablas[registro.tabla]
  const valor = typeof r === 'function' ? r(registro) : r
  if (valor && valor.error) return { data: null, error: valor.error }
  const datos = valor ?? []
  if (!unaFila) return { data: datos, error: null }
  return { data: Array.isArray(datos) ? (datos[0] ?? null) : datos, error: null }
}

// Cada método de la consulta (select, eq, insert, order…) se anota y devuelve la misma consulta
function consulta (tabla) {
  const registro = { tabla, pasos: [] }
  llamadas.push(registro)
  const q = new Proxy({}, {
    get (_, metodo) {
      if (metodo === 'then') return (ok, mal) => Promise.resolve(resolver(registro, false)).then(ok, mal)
      if (metodo === 'single' || metodo === 'maybeSingle') {
        return () => { registro.pasos.push([metodo]); return Promise.resolve(resolver(registro, true)) }
      }
      return (...args) => { registro.pasos.push([metodo, ...args]); return q }
    }
  })
  return q
}

const respuestaAuth = (nombre, args) => {
  llamadas.push({ auth: nombre, args })
  const r = respuestas.auth[nombre]
  return Promise.resolve(typeof r === 'function' ? r(args) : (r ?? { data: {}, error: null }))
}

export const supabase = {
  from: consulta,
  rpc (nombre, args) {
    llamadas.push({ rpc: nombre, args })
    const r = respuestas.rpc[nombre]
    const valor = typeof r === 'function' ? r(args) : r
    return Promise.resolve(valor && valor.error ? { data: null, error: valor.error } : { data: valor ?? [], error: null })
  },
  auth: {
    signInWithPassword: (a) => respuestaAuth('signInWithPassword', a),
    signUp: (a) => respuestaAuth('signUp', a),
    signOut: (a) => respuestaAuth('signOut', a),
    resetPasswordForEmail: (...a) => respuestaAuth('resetPasswordForEmail', a),
    updateUser: (a) => respuestaAuth('updateUser', a),
    getSession: () => Promise.resolve({ data: { session: null }, error: null }),
    onAuthStateChange: () => ({ data: { subscription: { unsubscribe () {} } } })
  }
}

/** Datos que el servicio envió con insert/update/upsert a una tabla */
export function enviado (tabla, metodo) {
  const r = llamadas.find((l) => l.tabla === tabla && l.pasos.some((p) => p[0] === metodo))
  return r?.pasos.find((p) => p[0] === metodo)?.[1]
}

/** Pasos (filtros) de la última consulta a una tabla */
export function pasos (tabla) {
  return [...llamadas].reverse().find((l) => l.tabla === tabla)?.pasos || []
}
