// Estado común de una consulta: cargando, error y datos.
// Evita repetir en cada vista el mismo try / catch / finally.
//   const { cargando, error, ejecutar } = useCarga()
//   await ejecutar(async () => { canchas.value = await listarCanchas() })
import { ref } from 'vue'

export function useCarga ({ inicial = true } = {}) {
  const cargando = ref(inicial)
  const error = ref('')
  let pedido = 0

  /**
   * Ejecuta la función de carga. Si mientras tanto se pidió otra carga, el
   * resultado viejo se descarta (devuelve false), así una respuesta lenta no
   * pisa a una más nueva.
   */
  async function ejecutar (fn, { silenciosa = false } = {}) {
    const actual = ++pedido
    if (!silenciosa) cargando.value = true
    error.value = ''
    try {
      const vigente = () => actual === pedido
      await fn(vigente)
      return actual === pedido
    } catch (e) {
      if (actual === pedido) error.value = e.message || 'Ocurrió un error inesperado.'
      return false
    } finally {
      if (actual === pedido) cargando.value = false
    }
  }

  return { cargando, error, ejecutar }
}
