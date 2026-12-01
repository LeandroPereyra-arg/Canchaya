// Ilustraciones de cancha por deporte. Mientras no haya fotos reales cargadas
// en Supabase Storage, cada cancha muestra el dibujo de su deporte.
import futbol from './futbol.svg'
import padel from './padel.svg'
import tenis from './tenis.svg'

export function imagenCancha (deporte = '') {
  const d = deporte.toLowerCase()
  if (d.startsWith('pádel') || d.startsWith('padel')) return padel
  if (d.startsWith('tenis')) return tenis
  return futbol
}
