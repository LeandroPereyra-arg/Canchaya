// Avisos flotantes (toasts). Se muestran 5 segundos abajo a la derecha
// (arriba en el celular) y se pueden cerrar antes.
import { reactive } from 'vue'

const avisos = reactive([])
let siguiente = 1

function mostrar ({ tipo = 'exito', titulo, mensaje = '', enlace = null, duracion = 5000 }) {
  const id = siguiente++
  avisos.push({ id, tipo, titulo, mensaje, enlace })
  if (duracion) setTimeout(() => quitar(id), duracion)
  return id
}

function quitar (id) {
  const i = avisos.findIndex((a) => a.id === id)
  if (i !== -1) avisos.splice(i, 1)
}

export function useToast () {
  return {
    avisos,
    quitar,
    exito: (titulo, mensaje, extra = {}) => mostrar({ tipo: 'exito', titulo, mensaje, ...extra }),
    error: (titulo, mensaje, extra = {}) => mostrar({ tipo: 'error', titulo, mensaje, duracion: 7000, ...extra }),
    info: (titulo, mensaje, extra = {}) => mostrar({ tipo: 'info', titulo, mensaje, ...extra })
  }
}
