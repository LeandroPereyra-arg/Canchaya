// Ventana de confirmación antes de acciones que no se pueden deshacer.
// Uso:  const ok = await confirmar({ titulo, mensaje, textoConfirmar: 'Sí, cancelar' })
import { reactive } from 'vue'

const estado = reactive({
  abierto: false,
  titulo: '',
  mensaje: '',
  textoConfirmar: 'Confirmar',
  textoCancelar: 'Volver',
  peligro: true,
  resolver: null
})

function confirmar ({ titulo, mensaje = '', textoConfirmar = 'Confirmar', textoCancelar = 'Volver', peligro = true }) {
  // Si había otra abierta, se resuelve como "no"
  if (estado.resolver) estado.resolver(false)
  Object.assign(estado, { abierto: true, titulo, mensaje, textoConfirmar, textoCancelar, peligro })
  return new Promise((resolve) => { estado.resolver = resolve })
}

function responder (valor) {
  if (estado.resolver) estado.resolver(valor)
  Object.assign(estado, { abierto: false, resolver: null })
}

export function useConfirmacion () {
  return { estado, confirmar, responder }
}
