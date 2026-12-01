// Validación mientras se completa un formulario (al salir de cada campo).
//
// Al salir de un campo solo se agregan o cambian mensajes de error; no se quitan.
// Si se quitaran en ese momento, el formulario se acortaría justo cuando la
// persona hace clic en el botón de enviar (el clic primero saca el foco del
// campo) y el botón se movería antes de soltar el clic, que no llegaría a él.
// Los mensajes se quitan mientras se escribe, en cuanto el dato es válido.
// (Etapa 8, error B7.)
import { watch } from 'vue'
import { validar } from '@/utils/validaciones'

/**
 * @param datos   objeto reactivo con los valores del formulario
 * @param reglas  reglas por campo, como en validar()
 * @param errores ref con los mensajes por campo
 * @returns alSalir(campo): se usa en @blur de cada campo
 */
export function useValidacionEnVivo (datos, reglas, errores) {
  const mensaje = (campo) => validar(datos, { [campo]: reglas[campo] }).errores[campo]

  watch(datos, () => {
    for (const campo of Object.keys(errores.value)) {
      if (errores.value[campo] && reglas[campo] && !mensaje(campo)) errores.value = { ...errores.value, [campo]: '' }
    }
  })

  return (campo) => {
    const m = mensaje(campo)
    if (m) errores.value = { ...errores.value, [campo]: m }
  }
}
