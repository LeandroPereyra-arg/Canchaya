// Pruebas de formularios con datos inválidos (Etapa 8, punto 8).
//
// Recorre los formularios de la app con datos incorrectos o incompletos y
// comprueba, para cada caso, que no se envía nada, que el campo queda marcado
// (aria-invalid) y que el mensaje que ve el usuario es el esperado. Los casos
// con datos válidos están en recorrido.mjs (CP04, CP07, CP09, CP11…).
//
// Ejecución (con la app corriendo y las cuentas de prueba creadas):
//   CLAVE_CUENTAS_PRUEBA=<contraseña> node tests/e2e/formularios.mjs
// Resultado: tests/e2e/formularios.json
import { chromium } from 'playwright'
import fs from 'node:fs'
import path from 'node:path'

const RAIZ = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..')
const BASE = process.env.BASE_URL || 'http://localhost:5173'
const CLAVE = process.env.CLAVE_CUENTAS_PRUEBA
if (!CLAVE) { console.error('Falta CLAVE_CUENTAS_PRUEBA.'); process.exit(1) }

const proxy = process.env.HTTPS_PROXY ? { server: process.env.HTTPS_PROXY, bypass: 'localhost,127.0.0.1' } : undefined
const navegador = await chromium.launch({ proxy })
const resultados = []

async function pagina (correo) {
  const ctx = await navegador.newContext({ viewport: { width: 1366, height: 900 }, locale: 'es-AR', timezoneId: 'America/Argentina/Buenos_Aires' })
  const p = await ctx.newPage()
  if (correo) {
    await p.goto(`${BASE}/ingresar`)
    await p.locator('input[type=email]').fill(correo)
    await p.locator('input[type=password]').fill(CLAVE)
    await p.locator('form button[type=submit]').first().click()
    await p.waitForURL((u) => !u.pathname.startsWith('/ingresar'), { timeout: 15000 })
  }
  return p
}

/** Mensajes de error visibles, por etiqueta del campo */
async function errores (raiz) {
  await new Promise((r) => setTimeout(r, 400)) // deja que Vue muestre los mensajes nuevos
  await raiz.locator('.con-error').first().waitFor({ timeout: 5000 }).catch(() => {})
  return raiz.locator('.campo.con-error, .casilla.con-error').evaluateAll((campos) => campos.map((c) => ({
    campo: (c.querySelector('label')?.innerText || '').replace('*', '').trim(),
    mensaje: (c.querySelector('.error, [role=alert], .mensaje-error')?.innerText || c.innerText.split('\n').pop()).trim(),
    invalido: !!c.querySelector('[aria-invalid=true]') && !!c.querySelector('[aria-describedby]')
  })))
}

/**
 * Registra un caso. `esperados` es { 'Etiqueta': 'parte del mensaje' }.
 * Aprueba si cada campo esperado tiene el mensaje y si la URL no cambió (no se envió).
 */
async function caso (formulario, descripcion, datos, esperados, obtener) {
  let obtenido
  let estado = 'Aprobada'
  try {
    const { lista, seEnvio } = await obtener()
    const faltan = Object.entries(esperados).filter(([campo, parte]) =>
      !lista.some((e) => e.campo.startsWith(campo) && e.mensaje.includes(parte) && e.invalido))
    obtenido = lista.map((e) => `${e.campo}: «${e.mensaje}»`).join(' · ') || 'Sin mensajes'
    if (faltan.length) { estado = 'Fallida'; obtenido += ` (faltó: ${faltan.map(([c]) => c).join(', ')})` }
    if (seEnvio) { estado = 'Fallida'; obtenido += ' (el formulario se envió)' }
  } catch (e) {
    estado = 'Fallida'
    obtenido = `FALLA: ${e.message.split('\n')[0]}`
  }
  const esperado = Object.entries(esperados).map(([c, m]) => `${c}: «${m}…»`).join(' · ')
  resultados.push({ formulario, descripcion, datos, esperado, obtenido, estado })
  console.log(`${estado === 'Aprobada' ? '✓' : '✗'} ${formulario} · ${descripcion} → ${obtenido}`)
}

// ---------- Acceso (visitante) ----------
{
  const p = await pagina()
  await p.goto(`${BASE}/ingresar`)
  await caso('Iniciar sesión', 'Campos vacíos', 'Correo y contraseña vacíos',
    { 'Correo electrónico': 'Ingresá', Contraseña: 'Ingresá' },
    async () => { await p.locator('form button[type=submit]').first().click(); return { lista: await errores(p), seEnvio: !p.url().includes('/ingresar') } })
  await p.goto(`${BASE}/ingresar`)
  await caso('Iniciar sesión', 'Correo con formato inválido', 'Correo «martina.correo.com»',
    { 'Correo electrónico': 'formato' },
    async () => {
      await p.locator('input[type=email]').fill('martina.correo.com')
      await p.locator('input[type=password]').fill('cualquiera')
      await p.locator('form button[type=submit]').first().click()
      return { lista: await errores(p), seEnvio: !p.url().includes('/ingresar') }
    })

  await p.goto(`${BASE}/registro`)
  await caso('Crear cuenta', 'Contraseña corta y distinta', 'Contraseña «abc» y repetición «abd»',
    { Contraseña: 'al menos 8', 'Repetir contraseña': 'no coinciden' },
    async () => {
      await p.getByLabel('Nombre y apellido').fill('Prueba Formulario')
      await p.getByLabel('Teléfono').fill('11 5555-0199')
      await p.getByLabel('Correo electrónico').fill('prueba.formulario@correo.com')
      await p.locator('input[type=password]').nth(0).fill('abc')
      await p.locator('input[type=password]').nth(1).fill('abd')
      await p.locator('form button[type=submit]').click()
      return { lista: await errores(p), seEnvio: !p.url().includes('/registro') }
    })
  await caso('Crear cuenta', 'Sin aceptar el uso de datos (Ley 25.326)', 'Datos válidos, casilla sin marcar',
    { Acepto: 'aceptar' },
    async () => {
      await p.locator('input[type=password]').nth(0).fill('ClaveSegura1')
      await p.locator('input[type=password]').nth(1).fill('ClaveSegura1')
      await p.locator('form button[type=submit]').click()
      return { lista: await errores(p), seEnvio: !p.url().includes('/registro') }
    })
  await caso('Crear cuenta', 'Nombre de una sola letra y teléfono con letras', 'Nombre «A», teléfono «11-CANCHA»',
    { 'Nombre y apellido': 'nombre completo', Teléfono: 'teléfono válido' },
    async () => {
      await p.getByLabel('Nombre y apellido').fill('A')
      await p.getByLabel('Teléfono').fill('11-CANCHA')
      await p.locator('form button[type=submit]').click()
      return { lista: await errores(p), seEnvio: !p.url().includes('/registro') }
    })

  await p.goto(`${BASE}/recuperar`)
  await caso('Recuperar contraseña', 'Correo vacío y luego inválido', 'Correo vacío; después «diego@»',
    { 'Correo electrónico': 'formato' },
    async () => {
      await p.locator('form button[type=submit]').click()
      const vacio = await errores(p)
      if (!vacio.some((e) => e.campo.startsWith('Correo'))) throw new Error('el correo vacío no se marcó')
      await p.getByLabel('Correo electrónico').fill('diego@')
      await p.locator('form button[type=submit]').click()
      await p.waitForTimeout(300)
      return { lista: await errores(p), seEnvio: false }
    })
  await p.context().close()
}

// ---------- Cliente ----------
{
  const p = await pagina('martina@correo.com')
  await p.goto(`${BASE}/perfil`)
  await caso('Mi perfil', 'Nombre vacío y teléfono corto', 'Nombre vacío, teléfono «1234»',
    { 'Nombre y apellido': 'Ingresá', Teléfono: 'teléfono válido' },
    async () => {
      await p.getByLabel('Nombre y apellido').fill('')
      await p.getByLabel('Teléfono').fill('1234')
      await p.getByRole('button', { name: 'Guardar cambios' }).click()
      return { lista: await errores(p), seEnvio: await p.locator('.aviso', { hasText: 'Datos guardados' }).count() > 0 }
    })
  await p.context().close()
}

// ---------- Encargado ----------
{
  const p = await pagina('diego@elpotrero.com')
  await p.goto(`${BASE}/panel/bloqueos`)
  await p.getByRole('button', { name: 'Nuevo bloqueo' }).click()
  const modal = p.getByRole('dialog')
  // La cancha viene elegida (la primera del complejo): se espera a que carguen
  await modal.getByLabel('Cancha').locator('option').first().waitFor({ state: 'attached', timeout: 10000 })
  await caso('Bloquear horario', 'Sin horario', 'Desde y hasta vacíos (la cancha viene elegida)',
    { Desde: 'hora de inicio', Hasta: 'hora de fin' },
    async () => { await modal.getByRole('button', { name: 'Bloquear' }).click(); return { lista: await errores(modal), seEnvio: !(await modal.isVisible()) } })
  await caso('Bloquear horario', 'Fin antes del inicio y motivo «Otro» sin detalle', 'Desde 20:00, hasta 18:00, motivo Otro',
    { Hasta: 'posterior al inicio', Detalle: 'motivo' },
    async () => {
      await modal.getByLabel('Desde').selectOption('20:00')
      await modal.getByLabel('Hasta').selectOption('18:00')
      await modal.getByLabel('Motivo').selectOption('otro')
      await modal.getByRole('button', { name: 'Bloquear' }).click()
      return { lista: await errores(modal), seEnvio: !(await modal.isVisible()) }
    })
  await p.keyboard.press('Escape')

  await p.goto(`${BASE}/panel/reservas/nueva`)
  await p.getByRole('button', { name: /Libre/ }).first().click()
  await caso('Nueva reserva manual', 'Sin nombre y con teléfono inválido', 'Nombre vacío, teléfono «123»',
    { Nombre: 'Ingresá el nombre', Teléfono: 'teléfono válido' },
    async () => {
      await p.getByLabel('Teléfono').fill('123')
      await p.getByRole('button', { name: /Guardar reserva/ }).click()
      return { lista: await errores(p), seEnvio: !p.url().includes('/nueva') }
    })
  await p.context().close()
}

// ---------- Administrador ----------
{
  const p = await pagina('admin@canchaya.com')
  await p.goto(`${BASE}/admin/canchas/nueva`)
  await caso('Cancha (alta)', 'Formulario vacío', 'Sin datos',
    { Nombre: 'Ingresá el nombre', Deporte: 'deporte', 'Tipo de piso': 'piso', 'Precio por hora': 'Ingresá el precio' },
    async () => { await p.getByRole('button', { name: /Guardar|Crear/ }).last().click(); return { lista: await errores(p), seEnvio: !p.url().includes('/nueva') } })
  await caso('Cancha (alta)', 'Precio en cero', 'Precio $ 0',
    { 'Precio por hora': 'mayor que cero' },
    async () => { await p.getByLabel('Precio por hora').fill('0'); await p.getByRole('button', { name: /Guardar|Crear/ }).last().click(); return { lista: await errores(p), seEnvio: !p.url().includes('/nueva') } })
  await caso('Cancha (alta)', 'Precio fuera de rango', 'Precio $ 2.000.000',
    { 'Precio por hora': 'hasta $ 1.000.000' },
    async () => { await p.getByLabel('Precio por hora').fill('2000000'); await p.getByRole('button', { name: /Guardar|Crear/ }).last().click(); return { lista: await errores(p), seEnvio: !p.url().includes('/nueva') } })

  await p.goto(`${BASE}/admin/complejos`)
  await p.getByRole('button', { name: 'Nuevo complejo' }).click()
  const modal = p.getByRole('dialog')
  await caso('Complejo (alta)', 'Correo y teléfono inválidos', 'Teléfono «abc», correo «club@»',
    { Nombre: 'Ingresá el nombre', Dirección: 'Ingresá la dirección', Teléfono: 'teléfono válido', Correo: 'formato' },
    async () => {
      await modal.getByLabel('Teléfono').fill('abc')
      await modal.getByLabel('Correo (opcional)').fill('club@')
      await modal.getByRole('button', { name: 'Guardar' }).click()
      return { lista: await errores(modal), seEnvio: !(await modal.isVisible()) }
    })
  await caso('Complejo (alta)', 'Pide seña sin datos para pagarla', 'Seña 30 %, sin alias ni link de pago',
    { 'Alias o CBU/CVU': 'cargá el alias' },
    async () => {
      await modal.getByLabel('Seña', { exact: true }).selectOption('30')
      await modal.getByRole('button', { name: 'Guardar' }).click()
      return { lista: await errores(modal), seEnvio: !(await modal.isVisible()) }
    })
  await caso('Complejo (alta)', 'Link de pago que no es una dirección https', 'Link «mercadopago.com»',
    { 'Link de pago': 'https://' },
    async () => {
      await modal.getByLabel('Link de pago de Mercado Pago (opcional)').fill('mercadopago.com')
      await modal.getByRole('button', { name: 'Guardar' }).click()
      const lista = await errores(modal)
      await modal.getByLabel('Link de pago de Mercado Pago (opcional)').fill('')
      await modal.getByLabel('Seña', { exact: true }).selectOption('0')
      return { lista, seEnvio: !(await modal.isVisible()) }
    })
  await caso('Complejo (alta)', 'Nombre repetido', 'Nombre «el potrero» (ya existe)',
    { Nombre: 'Ya existe un complejo' },
    async () => {
      await modal.getByLabel('Nombre').fill('el potrero')
      await modal.getByLabel('Dirección').fill('Calle Falsa 123, CABA')
      await modal.getByLabel('Teléfono').fill('11 4444-5555')
      await modal.getByLabel('Correo (opcional)').fill('')
      await modal.getByRole('button', { name: 'Guardar' }).click()
      return { lista: await errores(modal), seEnvio: !(await modal.isVisible()) }
    })
  await p.context().close()
}

await navegador.close()
fs.writeFileSync(path.join(RAIZ, 'tests/e2e/formularios.json'), JSON.stringify({ fecha: new Date().toISOString(), resultados }, null, 1))
const ok = resultados.filter((r) => r.estado === 'Aprobada').length
console.log(`${ok} de ${resultados.length} casos de formularios aprobados`)
process.exit(ok === resultados.length ? 0 : 1)
