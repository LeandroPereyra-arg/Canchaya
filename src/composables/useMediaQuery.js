// Devuelve true mientras se cumpla una media query, por ejemplo '(max-width: 767px)'
import { ref, onMounted, onBeforeUnmount } from 'vue'

export function useMediaQuery (consulta) {
  const lista = typeof window !== 'undefined' ? window.matchMedia(consulta) : null
  const coincide = ref(lista ? lista.matches : false)
  const actualizar = (e) => { coincide.value = e.matches }
  onMounted(() => lista?.addEventListener('change', actualizar))
  onBeforeUnmount(() => lista?.removeEventListener('change', actualizar))
  return coincide
}

/** true en celulares (menos de 768 px de ancho) */
export const useEsMovil = () => useMediaQuery('(max-width: 767px)')
