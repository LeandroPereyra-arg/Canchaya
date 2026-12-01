// Pruebas de lo agregado en la Etapa 7: ordenamiento, rangos de valores y reporte por franja
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { reiniciar, respuestas, llamadas } from './supabaseFalso.js'
import { ordenarFilas, comparar } from '@/utils/orden'
import { numeroEntre } from '@/utils/validaciones'
import { obtenerOcupacionPorFranja } from '@/services/reportesService'

vi.mock('@/lib/supabase', () => import('./supabaseFalso.js'))
beforeEach(() => reiniciar())

describe('Ordenamiento de listados', () => {
  const canchas = [
    { nombre: 'Pádel 10', precio: 16000 },
    { nombre: 'pádel 2', precio: null },
    { nombre: 'Cancha 1', precio: 20000 }
  ]
  it('ordena textos sin distinguir mayúsculas y con números naturales', () => {
    expect(ordenarFilas(canchas, 'nombre').map((c) => c.nombre)).toEqual(['Cancha 1', 'pádel 2', 'Pádel 10'])
  })
  it('ordena números en los dos sentidos y deja los vacíos al final', () => {
    expect(ordenarFilas(canchas, 'precio', 'desc').map((c) => c.precio)).toEqual([20000, 16000, null])
    expect(ordenarFilas(canchas, 'precio', 'asc').map((c) => c.precio)).toEqual([16000, 20000, null])
  })
  it('acepta una función para elegir el valor y no modifica la lista original', () => {
    const copia = [...canchas]
    ordenarFilas(canchas, (c) => c.nombre.length)
    expect(canchas).toEqual(copia)
    expect(comparar(true, false)).toBe(-1)
  })
})

describe('Validación de rangos', () => {
  it('rechaza precios fuera de los límites y acepta los válidos', () => {
    const regla = numeroEntre(1, 1000000, 'fuera de rango')
    expect(regla('1500000')).toBe('fuera de rango')
    expect(regla('0')).toBe('fuera de rango')
    expect(regla('20000')).toBe('')
    expect(regla('')).toBe('')
  })
})

describe('Reporte por día y franja (RF20)', () => {
  it('arma una fila por día con el porcentaje de cada franja y marca las franjas cerradas', async () => {
    respuestas.rpc.reporte_franjas = [
      { dia_semana: 1, franja: 'manana', orden: 1, horas_disponibles: '10.00', horas_reservadas: '2.50' },
      { dia_semana: 1, franja: 'noche', orden: 3, horas_disponibles: '8.00', horas_reservadas: '8.00' },
      { dia_semana: 7, franja: 'tarde', orden: 2, horas_disponibles: '0.00', horas_reservadas: '0.00' }
    ]
    const dias = await obtenerOcupacionPorFranja({ desde: '2026-11-01', hasta: '2026-11-30', complejoId: '' })
    expect(dias.map((d) => d.dia_semana)).toEqual([1, 7])
    expect(dias[0].franjas.manana.ocupacion).toBe(25)
    expect(dias[0].franjas.noche.ocupacion).toBe(100)
    expect(dias[1].franjas.tarde).toBeNull()
    expect(llamadas.find((l) => l.rpc)?.args.p_complejo).toBeNull()
  })
})
