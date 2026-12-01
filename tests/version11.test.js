// Pruebas de la versión 1.1: seña anticipada y contraseñas temporales
import { describe, it, expect } from 'vitest'
import { calcularSena } from '@/services/reservasService'
import { claveTemporal } from '@/services/usuariosService'

describe('calcularSena (igual que la base)', () => {
  it('es el porcentaje del total, redondeado hacia arriba a $ 100', () => {
    expect(calcularSena(20000, 30)).toBe(6000)
    expect(calcularSena(30000, 30)).toBe(9000)
    expect(calcularSena(18500, 25)).toBe(4700) // 4625 → 4700
    expect(calcularSena(20000, 100)).toBe(20000)
  })
  it('sin porcentaje no hay seña', () => {
    expect(calcularSena(20000, 0)).toBe(0)
    expect(calcularSena(20000, null)).toBe(0)
  })
})

describe('claveTemporal', () => {
  it('tiene palabra, guion, 4 números y signo: al menos 8 caracteres', () => {
    for (let i = 0; i < 50; i++) {
      const c = claveTemporal()
      expect(c).toMatch(/^[A-Za-z]+-\d{4}!$/)
      expect(c.length).toBeGreaterThanOrEqual(8)
    }
  })
  it('no se repite siempre la misma', () => {
    const distintas = new Set(Array.from({ length: 30 }, claveTemporal))
    expect(distintas.size).toBeGreaterThan(5)
  })
})
