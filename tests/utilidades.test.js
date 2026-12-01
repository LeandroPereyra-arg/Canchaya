// Pruebas de las funciones de fechas, formato y validaciones (npm test)
import { describe, it, expect } from 'vitest'
import { claveDia, desdeClaveDia, combinar, horasEntre, seSuperponen, diaSemanaISO } from '@/utils/fechas'
import { moneda, normalizar } from '@/utils/formato'
import { validar, requerido, email, telefono, minLongitud } from '@/utils/validaciones'

describe('Fechas', () => {
  it('interpreta "AAAA-MM-DD" como fecha local y no como UTC', () => {
    expect(claveDia('2026-11-03')).toBe('2026-11-03')
    expect(desdeClaveDia('2026-11-03').getDate()).toBe(3)
  })
  it('combina día y hora y calcula duraciones', () => {
    const a = combinar('2026-11-03', '19:00')
    const b = combinar('2026-11-03', '20:30')
    expect(horasEntre(a, b)).toBe(1.5)
    expect(diaSemanaISO(desdeClaveDia('2026-11-08'))).toBe(7) // domingo
  })
  it('dos turnos que solo comparten el límite no se superponen (RN01)', () => {
    const t = (h) => combinar('2026-11-03', h).toISOString()
    expect(seSuperponen(t('18:00'), t('19:00'), t('19:00'), t('20:00'))).toBe(false)
    expect(seSuperponen(t('18:00'), t('19:30'), t('19:00'), t('20:00'))).toBe(true)
  })
})

describe('Formato y validaciones', () => {
  it('formatea importes y normaliza textos para buscar', () => {
    expect(moneda(20000).replace(/\s/g, ' ')).toContain('20.000')
    expect(normalizar('Pádel ÑANDÚ')).toBe('padel nandu')
  })
  it('valida campos obligatorios, correo y teléfono', () => {
    const reglas = { nombre: [requerido('Falta'), minLongitud(3)], correo: [email()], telefono: [telefono()] }
    const mal = validar({ nombre: '', correo: 'x@', telefono: '123' }, reglas)
    expect(mal.valido).toBe(false)
    expect(Object.keys(mal.errores).filter((k) => mal.errores[k]).length).toBe(3)
    expect(validar({ nombre: 'Ana Ruiz', correo: 'ana@correo.com', telefono: '11 2233-7788' }, reglas).valido).toBe(true)
  })
})
