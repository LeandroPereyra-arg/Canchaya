// Actualización automática de pantallas (RF19, RNF06: cambios visibles en menos de 5 s).
//
// Tres mecanismos que se complementan:
//  1. Supabase Realtime: la base avisa cuando cambia una fila de las tablas
//     indicadas. Respeta RLS: cada usuario solo recibe avisos de filas que
//     puede ver (el encargado, las de su complejo; el cliente, las suyas).
//     Con `difusion` se escucha además un canal público (Realtime Broadcast)
//     al que la base avisa los cambios de turnos de una cancha, sin datos
//     personales: así también se enteran los visitantes (Etapa 8).
//  2. Consulta periódica: para lo que Realtime no le avisa a un usuario
//     (por ejemplo, el calendario público no puede ver reservas ajenas),
//     se vuelve a pedir la información cada `intervalo` milisegundos.
//  3. Al volver a la pestaña: si la ventana estuvo oculta, se actualiza.
//
// Uso:  useCambiosEnVivo({ tablas: ['reservas', 'pagos'], alCambiar: cargar })
//       useCambiosEnVivo({ difusion: `turnos:${canchaId}`, alCambiar: cargarTurnos })
import { onMounted, onBeforeUnmount } from 'vue'
import { supabase, supabaseConfigurado } from '@/lib/supabase'

let contador = 0

export function useCambiosEnVivo ({ tablas = [], filtro = null, difusion = '', alCambiar, intervalo = 30000, demora = 400 }) {
  let canal = null
  let canalDifusion = null
  let reloj = null
  let espera = null

  // Varios avisos seguidos (por ejemplo, una reserva y su pago) se agrupan en una sola recarga
  const avisar = () => {
    clearTimeout(espera)
    espera = setTimeout(() => {
      if (document.visibilityState !== 'hidden') alCambiar()
    }, demora)
  }

  const alCambiarVisibilidad = () => {
    if (document.visibilityState === 'visible') avisar()
  }

  onMounted(() => {
    if (supabaseConfigurado && tablas.length) {
      canal = supabase.channel(`cambios-${++contador}`)
      for (const tabla of tablas) {
        const opciones = { event: '*', schema: 'public', table: tabla }
        const f = typeof filtro === 'function' ? filtro(tabla) : filtro
        if (f) opciones.filter = f // por ejemplo 'cancha_id=eq.<id>'
        canal.on('postgres_changes', opciones, avisar)
      }
      canal.subscribe()
    }
    if (supabaseConfigurado && difusion) {
      canalDifusion = supabase.channel(difusion).on('broadcast', { event: 'turnos' }, avisar).subscribe()
    }
    if (intervalo) reloj = setInterval(avisar, intervalo)
    document.addEventListener('visibilitychange', alCambiarVisibilidad)
  })

  onBeforeUnmount(() => {
    clearTimeout(espera)
    clearInterval(reloj)
    document.removeEventListener('visibilitychange', alCambiarVisibilidad)
    if (canal) supabase.removeChannel(canal)
    if (canalDifusion) supabase.removeChannel(canalDifusion)
  })
}
