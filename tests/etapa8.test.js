// Pruebas de las correcciones de la Etapa 8
import { describe, it, expect } from 'vitest'
import { reactive, ref, nextTick } from 'vue'
import { useValidacionEnVivo } from '@/composables/useValidacionEnVivo'
import { requerido, minLongitud } from '@/utils/validaciones'

describe('useValidacionEnVivo (error B7)', () => {
  const reglas = {
    clave: [requerido('Elegí una contraseña.'), minLongitud(8, 'Mínimo 8.')],
    repetir: [(v, d) => (v !== d.clave ? 'No coinciden.' : '')]
  }

  it('al salir de un campo muestra el error, pero no lo quita', () => {
    const datos = reactive({ clave: 'abc', repetir: '' })
    const errores = ref({})
    const alSalir = useValidacionEnVivo(datos, reglas, errores)
    alSalir('clave')
    expect(errores.value.clave).toBe('Mínimo 8.')
    // Si el dato pasa a ser válido sin que se dispare el watch, salir del campo no borra el mensaje
    errores.value = { clave: 'Mínimo 8.' }
    datos.clave = 'abcdefgh'
    alSalir('clave')
    expect(errores.value.clave).toBe('Mínimo 8.')
  })

  it('mientras se escribe, el error se quita en cuanto el dato es válido', async () => {
    const datos = reactive({ clave: 'abcdefgh', repetir: 'abc' })
    const errores = ref({})
    const alSalir = useValidacionEnVivo(datos, reglas, errores)
    alSalir('repetir')
    expect(errores.value.repetir).toBe('No coinciden.')
    datos.repetir = 'abcdefgh'
    await nextTick()
    expect(errores.value.repetir).toBe('')
  })

  it('un error que sigue sin corregirse no se quita al escribir', async () => {
    const datos = reactive({ clave: 'a', repetir: '' })
    const errores = ref({ clave: 'Mínimo 8.' })
    useValidacionEnVivo(datos, reglas, errores)
    datos.clave = 'ab'
    await nextTick()
    expect(errores.value.clave).toBe('Mínimo 8.')
  })
})
