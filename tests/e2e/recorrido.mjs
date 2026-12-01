// Pruebas de punta a punta en el navegador (Etapa 8).
//
// Abren la app real (npm run dev) conectada al proyecto de Supabase y la usan
// como lo haría cada tipo de usuario: buscan canchas, reservan, confirman,
// cobran, bloquean, administran. Cada caso compara el resultado esperado con
// el obtenido y guarda una captura de pantalla.
//
// Requisitos:
//   1. La app corriendo:          npm run dev
//   2. Las cuentas de prueba creadas y los datos de 04_datos_prueba.sql cargados
//   3. Playwright:                npm install -D playwright && npx playwright install chromium
// Ejecución:
//   CLAVE_CUENTAS_PRUEBA=<contraseña de las cuentas> npm run e2e
// Resultado: tests/e2e/resultados.json y capturas en tests/e2e/capturas/
// Los casos CP04 a CP10 siguen una misma reserva: si se usa SOLO, hay que incluirlos juntos y en orden.
import { chromium } from 'playwright'
import fs from 'node:fs'
import path from 'node:path'

const RAIZ = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..')
const BASE = process.env.BASE_URL || 'http://localhost:5173'
const CLAVE = process.env.CLAVE_CUENTAS_PRUEBA
const CAPTURAS = process.env.CAPTURAS || path.join(RAIZ, 'tests/e2e/capturas')
const SOLO = process.env.SOLO ? process.env.SOLO.split(',') : null // por ejemplo SOLO=CP01,CP04
if (!CLAVE) { console.error('Falta CLAVE_CUENTAS_PRUEBA (la contraseña de las cuentas de prueba).'); process.exit(1) }
fs.mkdirSync(CAPTURAS, { recursive: true })

// URL y clave pública del proyecto, desde .env.local (las mismas que usa la app)
const env = Object.fromEntries(fs.readFileSync(path.join(RAIZ, '.env.local'), 'utf8').split('\n')
  .filter((l) => l.includes('=') && !l.startsWith('#')).map((l) => [l.slice(0, l.indexOf('=')).trim(), l.slice(l.indexOf('=') + 1).trim()]))
const SUPABASE_URL = env.VITE_SUPABASE_URL
const CLAVE_PUBLICA = env.VITE_SUPABASE_PUBLISHABLE_KEY || env.VITE_SUPABASE_ANON_KEY

// ---------- Datos fijos de la prueba ----------
const CANCHA_1 = 'ca000000-0000-4000-8000-000000000011' // Fútbol 5 – Cancha 1, El Potrero
const POTRERO = 'c0000000-0000-4000-8000-000000000001'
const fechaEn = (dias) => {
  const f = new Date(new Date().toLocaleString('en-US', { timeZone: 'America/Argentina/Buenos_Aires' }))
  f.setDate(f.getDate() + dias)
  return `${f.getFullYear()}-${String(f.getMonth() + 1).padStart(2, '0')}-${String(f.getDate()).padStart(2, '0')}`
}
const DIA = fechaEn(6) // día de las reservas de prueba: dentro de 6 días
const iso = (clave, hora) => new Date(`${clave}T${hora}:00-03:00`).toISOString()

// ---------- Infraestructura ----------
const proxy = process.env.HTTPS_PROXY ? { server: process.env.HTTPS_PROXY, bypass: 'localhost,127.0.0.1' } : undefined
const navegador = await chromium.launch({ proxy })
const resultados = []
const espera = (ms) => new Promise((r) => setTimeout(r, ms))

async function contexto ({ movil = false } = {}) {
  const ctx = await navegador.newContext({
    viewport: movil ? { width: 390, height: 844 } : { width: 1366, height: 900 },
    deviceScaleFactor: movil ? 2 : 1,
    locale: 'es-AR',
    timezoneId: 'America/Argentina/Buenos_Aires'
  })
  const pagina = await ctx.newPage()
  pagina.erroresConsola = []
  pagina.on('pageerror', (e) => pagina.erroresConsola.push(String(e)))
  pagina.on('console', (m) => { if (m.type() === 'error') pagina.erroresConsola.push(m.text()) })
  return pagina
}

async function ingresar (pagina, correo, clave = CLAVE) {
  await pagina.goto(`${BASE}/ingresar`)
  await pagina.locator('input[type=email]').fill(correo)
  await pagina.locator('input[type=password]').fill(clave)
  await pagina.locator('form button[type=submit]').first().click()
}

const textoAviso = (p) => p.locator('.aviso').last().innerText({ timeout: 8000 }).catch(() => '')
const captura = (p, nombre) => p.screenshot({ path: path.join(CAPTURAS, `${nombre}.png`) })

/** Llama a la API REST de Supabase desde la página, con la sesión de quien está logueado en ella */
async function api (pagina, ruta, opciones = {}) {
  return pagina.evaluate(async ({ url, clave, ruta, opciones }) => {
    const k = Object.keys(localStorage).find((x) => x.startsWith('sb-') && x.endsWith('-auth-token'))
    const token = k ? JSON.parse(localStorage.getItem(k)).access_token : clave
    const r = await fetch(`${url}${ruta}`, { ...opciones, headers: { apikey: clave, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', Prefer: 'return=representation', ...(opciones.headers || {}) } })
    const texto = await r.text()
    return { status: r.status, datos: texto ? JSON.parse(texto) : null }
  }, { url: SUPABASE_URL, clave: CLAVE_PUBLICA, ruta, opciones })
}

async function caso (def, fn) {
  if (SOLO && !SOLO.includes(def.codigo)) return
  const inicio = Date.now()
  let obtenido
  let estado
  try {
    obtenido = await fn()
    estado = 'Aprobada'
  } catch (e) {
    obtenido = `FALLA: ${e.message.split('\n')[0]}`
    estado = 'Fallida'
  }
  resultados.push({ ...def, obtenido, estado, segundos: Math.round((Date.now() - inicio) / 100) / 10 })
  console.log(`${estado === 'Aprobada' ? '✓' : '✗'} ${def.codigo} ${def.funcionalidad} → ${obtenido}`)
}
function comprobar (condicion, mensaje) { if (!condicion) throw new Error(mensaje) }

// ---------- Preparación: libera el horario de prueba si quedó ocupado de una corrida anterior ----------
{
  const p = await contexto()
  await ingresar(p, 'diego@elpotrero.com')
  await p.waitForURL(/\/panel/, { timeout: 15000 })
  await api(p, `/rest/v1/reservas?cancha_id=eq.${CANCHA_1}&estado=in.(pendiente,confirmada)&inicio=gte.${iso(DIA, '00:00')}&inicio=lt.${iso(DIA, '23:59')}`, {
    method: 'PATCH', body: JSON.stringify({ estado: 'cancelada', motivo_cancelacion: 'Limpieza de la prueba automática' })
  })
  await api(p, `/rest/v1/bloqueos?cancha_id=eq.${CANCHA_1}&inicio=gte.${iso(DIA, '00:00')}&inicio=lt.${iso(DIA, '23:59')}`, { method: 'DELETE' })
  await p.context().close()
}

// =====================================================================
// Casos de prueba
// =====================================================================

await caso({
  codigo: 'CP01', funcionalidad: 'Catálogo con filtros y orden (RF04)', modulo: 'Catálogo',
  previas: 'Visitante sin sesión; datos de prueba cargados.',
  pasos: 'Abrir Canchas; filtrar por deporte «Pádel»; ordenar por precio de mayor a menor.',
  esperado: '9 canchas sin filtro; 3 de pádel; la primera es la más cara ($ 18.000).'
}, async () => {
  const p = await contexto()
  const t0 = Date.now()
  await p.goto(`${BASE}/canchas`)
  await p.locator('.grilla > *').first().waitFor()
  const cargaMs = Date.now() - t0
  const total = await p.locator('.grilla > *').count()
  await p.getByLabel('Deporte').selectOption('Pádel')
  await espera(1500)
  const padel = await p.locator('.grilla > *').count()
  await p.getByLabel('Ordenar por').selectOption('precio-desc')
  await espera(300)
  const primero = await p.locator('.grilla > *').first().innerText()
  await captura(p, 'cp01-catalogo-padel')
  await p.context().close()
  comprobar(total === 9, `se ven ${total} canchas`)
  comprobar(padel === 3, `con el filtro se ven ${padel}`)
  comprobar(primero.includes('18.000'), 'la primera no es la de $ 18.000')
  return `9 canchas (carga en ${(cargaMs / 1000).toFixed(1)} s); 3 de pádel; primera: $ 18.000.`
})

await caso({
  codigo: 'CP02', funcionalidad: 'Validaciones del registro (RF01)', modulo: 'Acceso',
  previas: 'Visitante sin sesión.',
  pasos: 'Abrir Crear cuenta; enviar vacío; completar con correo inválido y teléfono corto; después con un correo ya registrado.',
  esperado: 'Mensajes debajo de cada campo obligatorio; formato inválido marcado; correo repetido: «Ya existe una cuenta con ese correo».'
}, async () => {
  const p = await contexto()
  await p.goto(`${BASE}/registro`)
  await p.locator('form button[type=submit]').click()
  const erroresVacio = await p.locator('[aria-invalid="true"]').count()
  await p.getByLabel('Nombre y apellido').fill('Prueba Automática')
  await p.getByLabel('Teléfono').fill('123')
  await p.getByLabel('Correo electrónico').fill('correo-mal')
  await p.locator('input[type=password]').nth(0).fill('Clave12345')
  await p.locator('input[type=password]').nth(1).fill('Clave12345')
  await p.locator('form button[type=submit]').click()
  const textoErrores = await p.locator('.campo.con-error').allInnerTexts()
  await captura(p, 'cp02-registro-validaciones')
  await p.getByLabel('Teléfono').fill('11 5555-0199')
  await p.getByLabel('Correo electrónico').fill('martina@correo.com')
  const acepto = p.locator('input[type=checkbox]')
  if (await acepto.count()) await acepto.first().check()
  await p.locator('form button[type=submit]').click()
  await espera(3000)
  const repetido = await p.locator('body').innerText()
  await p.context().close()
  comprobar(erroresVacio >= 4, `solo ${erroresVacio} campos marcados al enviar vacío`)
  comprobar(textoErrores.join(' ').includes('teléfono'), 'no avisa el teléfono inválido')
  comprobar(/Ya existe una cuenta/.test(repetido), 'no avisa el correo repetido')
  return `${erroresVacio} campos marcados al enviar vacío; teléfono y correo inválidos avisados; correo repetido rechazado.`
})

await caso({
  codigo: 'CP03', funcionalidad: 'Inicio de sesión: credenciales y cuenta desactivada (RF02, RN12)', modulo: 'Acceso',
  previas: 'Cuentas de prueba creadas; carlos.medina@correo.com desactivada.',
  pasos: 'Ingresar con contraseña incorrecta; ingresar como Carlos; ingresar como Diego.',
  esperado: '«Correo o contraseña incorrectos»; «Tu cuenta está desactivada»; Diego entra a la Agenda del día.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'martina@correo.com', 'contraseña-incorrecta')
  await p.getByText('Correo o contraseña incorrectos').waitFor({ timeout: 10000 })
  await ingresar(p, 'carlos.medina@correo.com')
  await p.getByText('desactivada').first().waitFor({ timeout: 10000 })
  await captura(p, 'cp03-cuenta-desactivada')
  await ingresar(p, 'diego@elpotrero.com')
  await p.waitForURL(/\/panel/, { timeout: 15000 })
  await p.getByRole('heading', { name: 'Agenda del día' }).waitFor()
  await p.context().close()
  return 'Mensajes correctos en los dos casos; Diego ve la Agenda del día.'
})

await caso({
  codigo: 'CP04', funcionalidad: 'Reserva en línea completa (RF05, RF06, RN03)', modulo: 'Reservas',
  previas: `Martina con sesión; la Cancha 1 de El Potrero libre el ${DIA} de 15 a 16.`,
  pasos: 'Abrir la cancha; elegir el día; tocar el turno de las 15:00 (marca 1 h); Continuar; Confirmar reserva; ir a Mis reservas.',
  esperado: 'Aviso «Reserva creada»; en Mis reservas aparece Pendiente, de 15:00 a 16:00, total $ 20.000, con la seña de $ 6.000 (30 %) por pagar.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'martina@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  const t0 = Date.now()
  await p.goto(`${BASE}/canchas/${CANCHA_1}?fecha=${DIA}`)
  await p.getByRole('button', { name: /^15:00 Libre/ }).waitFor({ timeout: 15000 })
  const msTurnos = Date.now() - t0
  await p.getByRole('button', { name: /^15:00 Libre/ }).click()
  await captura(p, 'cp04-cancha-turno-elegido')
  await p.getByRole('button', { name: 'Continuar' }).first().click()
  await p.waitForURL(/\/reservar/)
  await captura(p, 'cp04-confirmar')
  await p.getByRole('button', { name: 'Confirmar reserva' }).click()
  await p.waitForURL(/\/mis-reservas/, { timeout: 15000 })
  const aviso = await textoAviso(p)
  await espera(1500)
  const lista = await p.locator('.lista').innerText()
  await captura(p, 'cp04-mis-reservas')
  await p.context().close()
  comprobar(aviso.includes('Reserva creada'), `aviso: «${aviso}»`)
  comprobar(/15:00\s*[–-]\s*16:00/.test(lista) && lista.includes('20.000'), 'la reserva no aparece con horario y total')
  comprobar(lista.includes('Pagá la seña de $6.000'), 'no muestra la seña a pagar')
  return `Reserva creada y listada como Pendiente, $ 20.000, con la seña de $ 6.000 por pagar. Turnos cargados en ${(msTurnos / 1000).toFixed(1)} s.`
})

await caso({
  codigo: 'CP05', funcionalidad: 'Doble reserva del mismo turno (RF07, RNF04)', modulo: 'Reservas',
  previas: 'La reserva de CP04 existe.',
  pasos: 'Juan abre directamente la confirmación del mismo horario (como si lo hubiera elegido antes) y confirma.',
  esperado: '«El horario elegido ya está ocupado» con el botón Elegir otro horario; no se crea la reserva.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'juan.perez@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await p.goto(`${BASE}/reservar?cancha=${CANCHA_1}&inicio=${encodeURIComponent(iso(DIA, '15:00'))}&fin=${encodeURIComponent(iso(DIA, '16:00'))}`)
  await p.getByRole('button', { name: 'Confirmar reserva' }).click()
  await p.getByText('ya está ocupado').first().waitFor({ timeout: 10000 })
  await captura(p, 'cp05-horario-ocupado')
  const boton = await p.getByRole('button', { name: 'Elegir otro horario' }).count()
  await p.context().close()
  comprobar(boton === 1, 'falta el botón para elegir otro horario')
  return 'La base rechazó la segunda reserva y la pantalla ofrece elegir otro horario.'
})

await caso({
  codigo: 'CP06', funcionalidad: 'Agenda en tiempo real (RF10, RF19, RNF06)', modulo: 'Agenda',
  previas: 'Diego con la agenda del día de prueba abierta en una pestaña.',
  pasos: 'En otra sesión, Ana reserva de 17 a 18 la misma cancha; sin recargar, mirar la agenda de Diego.',
  esperado: 'La reserva de Ana aparece en la agenda en menos de 5 segundos.'
}, async () => {
  const diego = await contexto()
  await ingresar(diego, 'diego@elpotrero.com')
  await diego.waitForURL(/\/panel/, { timeout: 15000 })
  await diego.goto(`${BASE}/panel?fecha=${DIA}`)
  await diego.getByRole('button', { name: /Martina García 15:00/ }).waitFor({ timeout: 15000 })
  await espera(2500) // que se establezca la suscripción de Realtime
  const ana = await contexto()
  await ingresar(ana, 'ana.ruiz@correo.com')
  await ana.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  const r = await api(ana, '/rest/v1/reservas', { method: 'POST', body: JSON.stringify({ cancha_id: CANCHA_1, inicio: iso(DIA, '17:00'), fin: iso(DIA, '18:00') }) })
  comprobar(r.status === 201, `Ana no pudo reservar (${r.status})`)
  const t0 = Date.now()
  await diego.getByRole('button', { name: /Ana Ruiz 17:00/ }).waitFor({ timeout: 15000 })
  const segundos = (Date.now() - t0) / 1000
  await captura(diego, 'cp06-agenda-tiempo-real')
  await ana.context().close(); await diego.context().close()
  comprobar(segundos < 5, `tardó ${segundos.toFixed(1)} s`)
  return `La reserva apareció sola en ${segundos.toFixed(1)} s, sin recargar.`
})

await caso({
  codigo: 'CP07', funcionalidad: 'Confirmar reserva y registrar seña; el cliente lo ve (RF11, RF13, RF09)', modulo: 'Agenda / Mis reservas',
  previas: 'Reserva Pendiente de Martina (CP04). Martina con Mis reservas abierto en otra sesión.',
  pasos: 'Diego elige la reserva en la agenda, la confirma (acepta la confirmación) y registra una seña de $ 5.000 en efectivo.',
  esperado: 'Estado Confirmada y saldo $ 15.000 en la agenda; en Mis reservas de Martina se actualiza solo a Confirmada, pagado $ 5.000.'
}, async () => {
  const martina = await contexto()
  await ingresar(martina, 'martina@correo.com')
  await martina.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await martina.goto(`${BASE}/mis-reservas`)
  await martina.locator('.lista').waitFor()
  const diego = await contexto()
  await ingresar(diego, 'diego@elpotrero.com')
  await diego.waitForURL(/\/panel/, { timeout: 15000 })
  await diego.goto(`${BASE}/panel?fecha=${DIA}`)
  await diego.getByRole('button', { name: /Martina García 15:00/ }).click()
  await diego.getByRole('button', { name: 'Confirmar reserva' }).click()
  const hayModal = await diego.getByRole('dialog').count()
  if (hayModal) await diego.getByRole('dialog').getByRole('button', { name: /Confirmar|Sí/ }).last().click()
  await diego.getByText('Confirmada').first().waitFor({ timeout: 10000 })
  await diego.getByRole('button', { name: /Registrar (pago|seña)/ }).click()
  const modal = diego.getByRole('dialog')
  await modal.getByLabel('Monto ($)').fill('5000')
  await modal.getByLabel('Método').selectOption('efectivo')
  await modal.getByRole('button', { name: 'Guardar pago' }).click()
  await diego.getByText('15.000').first().waitFor({ timeout: 10000 })
  await captura(diego, 'cp07-agenda-pago')
  const t0 = Date.now()
  const item = martina.locator('.lista > *', { hasText: '15:00' })
  await item.getByText('Confirmada').waitFor({ timeout: 15000 })
  await item.getByText('5.000').first().waitFor({ timeout: 15000 })
  const segundos = (Date.now() - t0) / 1000
  await captura(martina, 'cp07-mis-reservas-actualizada')
  await martina.context().close(); await diego.context().close()
  return `Confirmada y seña registrada (saldo $ 15.000). Mis reservas de Martina se actualizó sola en ${segundos.toFixed(1)} s.`
})

await caso({
  codigo: 'CP08', funcionalidad: 'Pago mayor al saldo (RN06)', modulo: 'Pagos',
  previas: 'Reserva de CP07 con saldo $ 15.000.',
  pasos: 'Diego abre Registrar pago e ingresa $ 20.000.',
  esperado: 'No se guarda; mensaje «El monto no puede superar el saldo ($15.000)» debajo del campo.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'diego@elpotrero.com')
  await p.waitForURL(/\/panel/, { timeout: 15000 })
  await p.goto(`${BASE}/panel?fecha=${DIA}`)
  await p.getByRole('button', { name: /Martina García 15:00/ }).click()
  await p.getByRole('button', { name: 'Registrar pago' }).click()
  const modal = p.getByRole('dialog')
  await modal.getByLabel('Monto ($)').fill('20000')
  await modal.getByRole('button', { name: 'Guardar pago' }).click()
  const error = await modal.locator('.campo.con-error').innerText({ timeout: 5000 })
  await captura(p, 'cp08-pago-mayor-saldo')
  await p.context().close()
  comprobar(/no puede superar el saldo/.test(error) && error.includes('15.000'), `mensaje: «${error}»`)
  return `Rechazado antes de enviar: «${error.split('\n').pop()}».`
})

await caso({
  codigo: 'CP09', funcionalidad: 'Bloqueo de horario sobre reservas y libre (RF17, RN10)', modulo: 'Bloqueos',
  previas: `Reservas de Martina (15–16) y Ana (17–18) el ${DIA}.`,
  pasos: 'Diego crea un bloqueo de 14 a 18 (encima de las reservas); después uno de 19 a 21; el visitante mira el calendario; Diego lo quita.',
  esperado: 'El primero se rechaza y lista las 2 reservas afectadas; el segundo se guarda y el visitante ve «Bloqueado» sin el motivo; al quitarlo, el turno vuelve a estar libre en el calendario del visitante en menos de 5 s (RNF06).'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'diego@elpotrero.com')
  await p.waitForURL(/\/panel/, { timeout: 15000 })
  await p.goto(`${BASE}/panel/bloqueos`)
  const formulario = async (desde, hasta) => {
    await p.getByRole('button', { name: 'Nuevo bloqueo' }).click()
    const m = p.getByRole('dialog')
    await m.getByLabel('Cancha').selectOption(CANCHA_1)
    await m.getByLabel('Fecha').fill(DIA)
    await m.getByLabel('Desde').selectOption(desde)
    await m.getByLabel('Hasta').selectOption(hasta)
    await m.getByLabel('Motivo').selectOption('mantenimiento')
    await m.getByRole('button', { name: 'Bloquear' }).click()
    return m
  }
  const m1 = await formulario('14:00', '18:00')
  await m1.getByText('Hay 2 reservas activas').waitFor({ timeout: 10000 })
  const afectadas = await m1.locator('.afectadas li').count()
  await captura(p, 'cp09-bloqueo-rechazado')
  await m1.getByRole('button', { name: 'Cancelar' }).click()
  await formulario('19:00', '21:00')
  await p.getByText('Horario bloqueado').first().waitFor({ timeout: 10000 })
  const visitante = await contexto()
  await visitante.goto(`${BASE}/canchas/${CANCHA_1}?fecha=${DIA}`)
  await visitante.getByRole('button', { name: /^19:00 Bloqueado/ }).waitFor({ timeout: 15000 })
  const textoTurno = await visitante.getByRole('button', { name: /^19:00 / }).innerText()
  await captura(visitante, 'cp09-calendario-bloqueado')
  const fila = p.locator('tr', { hasText: '19:00' })
  await fila.getByRole('button', { name: 'Quitar' }).click()
  await p.getByRole('dialog').getByRole('button', { name: 'Sí, quitar' }).click()
  await p.getByText('Bloqueo quitado').first().waitFor({ timeout: 10000 })
  const t0 = Date.now()
  await visitante.getByRole('button', { name: /^19:00 Libre/ }).waitFor({ timeout: 30000 }) // se actualiza sola, sin recargar
  const segundos = (Date.now() - t0) / 1000
  await visitante.context().close(); await p.context().close()
  comprobar(afectadas === 2, `lista ${afectadas} reservas afectadas`)
  comprobar(!/mantenimiento/i.test(textoTurno), 'el visitante ve el motivo')
  comprobar(segundos < 5, `el calendario del visitante tardó ${segundos.toFixed(1)} s en actualizarse`)
  return `Rechazado con 2 reservas listadas; el bloqueo libre se guardó, el visitante lo vio sin motivo y al quitarlo el turno volvió a Libre sin recargar en ${segundos.toFixed(1)} s.`
})

await caso({
  codigo: 'CP10', funcionalidad: 'Cancelación por el cliente con confirmación (RF08, RN04)', modulo: 'Mis reservas',
  previas: 'Reserva de Martina (CP04), faltan más de 12 h.',
  pasos: 'Martina toca Cancelar; en el cuadro de confirmación elige «Sí, cancelar»; el visitante mira el calendario.',
  esperado: 'Aviso «Reserva cancelada»; la reserva pasa al historial como Cancelada; el turno de las 15:00 vuelve a estar libre.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'martina@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await p.goto(`${BASE}/mis-reservas`)
  const item = p.locator('.lista > *', { hasText: '15:00' })
  await item.getByRole('button', { name: 'Cancelar' }).click()
  await captura(p, 'cp10-confirmar-cancelacion')
  await p.getByRole('dialog').getByRole('button', { name: 'Sí, cancelar' }).click()
  const aviso = await textoAviso(p)
  await p.getByRole('tab', { name: /Historial/ }).click()
  await espera(500)
  const historial = await p.locator('.lista').innerText()
  const v = await contexto()
  await v.goto(`${BASE}/canchas/${CANCHA_1}?fecha=${DIA}`)
  await v.getByRole('button', { name: /^15:00 Libre/ }).waitFor({ timeout: 15000 })
  await v.context().close(); await p.context().close()
  comprobar(aviso.includes('Reserva cancelada'), `aviso: «${aviso}»`)
  comprobar(historial.includes('Cancelada'), 'no aparece en el historial')
  return 'Cancelada con confirmación previa; figura en el historial y el turno quedó libre.'
})

await caso({
  codigo: 'CP11', funcionalidad: 'ABM de canchas: alta, edición y baja lógica (RF15, RF16, RN09)', modulo: 'Administración',
  previas: 'Laura (administradora) con sesión.',
  pasos: 'Crear una cancha en Polideportivo Sur con precio $ 21.000; verla en el catálogo; editar el precio a $ 22.000; desactivarla aceptando la confirmación.',
  esperado: 'Aviso «Cancha creada»; aparece en el catálogo; el precio cambia; al desactivarla pide confirmación y deja de verse en el catálogo.'
}, async () => {
  const nombre = `Cancha E2E ${Date.now().toString().slice(-6)}`
  const p = await contexto()
  await ingresar(p, 'admin@canchaya.com')
  await p.waitForURL(/\/admin/, { timeout: 15000 })
  await p.goto(`${BASE}/admin/canchas/nueva`)
  await p.getByLabel('Complejo').selectOption({ label: 'Polideportivo Sur' })
  await p.getByLabel('Nombre').fill(nombre)
  await p.getByLabel('Deporte').selectOption('Fútbol 5')
  await p.getByLabel('Tipo de piso').selectOption('Sintético')
  await p.getByLabel('Precio por hora').fill('21000')
  await captura(p, 'cp11-alta-cancha')
  await p.getByRole('button', { name: /Guardar|Crear/ }).last().click()
  await p.waitForURL(/\/admin\/canchas$/, { timeout: 15000 })
  const aviso = await textoAviso(p)
  const v = await contexto()
  await v.goto(`${BASE}/canchas?texto=${encodeURIComponent(nombre)}`)
  await v.getByText(nombre).first().waitFor({ timeout: 15000 })
  await p.getByRole('link', { name: nombre }).first().click()
  await p.getByLabel('Precio por hora').fill('22000')
  await p.getByRole('button', { name: /Guardar/ }).last().click()
  await p.waitForURL(/\/admin\/canchas$/, { timeout: 15000 })
  await p.locator('tr', { hasText: nombre }).getByText('22.000').waitFor()
  await p.getByRole('link', { name: nombre }).first().click()
  await p.getByLabel(/^Activa/).uncheck()
  await p.getByRole('button', { name: /Guardar/ }).last().click()
  await p.getByRole('dialog').getByText('¿Desactivar la cancha?').waitFor()
  await p.getByRole('dialog').getByRole('button', { name: 'Sí, desactivar' }).click()
  await p.waitForURL(/\/admin\/canchas$/, { timeout: 15000 })
  await v.reload()
  await espera(2500)
  const sigue = await v.getByText(nombre).count()
  await v.context().close(); await p.context().close()
  comprobar(aviso.includes('Cancha creada'), `aviso: «${aviso}»`)
  comprobar(sigue === 0, 'sigue apareciendo en el catálogo')
  return 'Creada, visible en el catálogo, precio actualizado y desactivada con confirmación (ya no se ve).'
})

await caso({
  codigo: 'CP12', funcionalidad: 'Usuarios: búsqueda, orden y confirmación de cambios (RF18)', modulo: 'Administración',
  previas: 'Laura con sesión.',
  pasos: 'Buscar «ruiz»; ordenar por rol; editar a Ana, ponerla como Encargado de Club Norte y en la confirmación elegir Volver.',
  esperado: 'Aparece solo Ana Ruiz; la confirmación describe el cambio; al volver no se guarda nada.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'admin@canchaya.com')
  await p.waitForURL(/\/admin/, { timeout: 15000 })
  await p.goto(`${BASE}/admin/usuarios`)
  await p.locator('tbody tr').first().waitFor()
  await p.getByRole('button', { name: /^Rol/ }).click()
  await p.getByLabel('Buscar').fill('ruiz')
  await espera(1500)
  const filas = await p.locator('tbody tr').count()
  await p.locator('tbody tr', { hasText: 'Ana Ruiz' }).getByRole('button', { name: 'Editar' }).click()
  const m = p.getByRole('dialog')
  await m.getByLabel('Rol').selectOption('encargado')
  await m.getByLabel('Complejo asignado').selectOption({ label: 'Club Norte' })
  await m.getByRole('button', { name: 'Guardar' }).click()
  const texto = await p.getByRole('dialog').filter({ hasText: '¿Guardar los cambios?' }).innerText({ timeout: 5000 })
  await espera(500) // que termine la animación del cuadro de confirmación
  await captura(p, 'cp12-confirmar-cambio-rol')
  await p.getByRole('dialog').filter({ hasText: '¿Guardar los cambios?' }).getByRole('button', { name: 'Volver' }).click()
  const r = await api(p, '/rest/v1/perfiles?correo=eq.ana.ruiz@correo.com&select=rol')
  await p.context().close()
  comprobar(filas === 1, `la búsqueda devolvió ${filas} filas`)
  comprobar(texto.includes('Cliente a Encargado'), `confirmación: «${texto}»`)
  comprobar(r.datos?.[0]?.rol === 'cliente', 'el rol cambió igual')
  return 'Búsqueda con 1 resultado; la confirmación describe el cambio de rol; al volver, Ana sigue como Cliente.'
})

await caso({
  codigo: 'CP13', funcionalidad: 'Rutas protegidas por rol (RF03)', modulo: 'Navegación',
  previas: 'Sin sesión y con sesión de cliente.',
  pasos: 'Como visitante abrir /panel; como Martina abrir /admin y /panel.',
  esperado: 'El visitante va a Iniciar sesión; Martina ve «Acceso denegado» en las dos.'
}, async () => {
  const p = await contexto()
  await p.goto(`${BASE}/panel`)
  await p.waitForURL(/\/ingresar/, { timeout: 10000 })
  await ingresar(p, 'martina@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await p.goto(`${BASE}/admin`)
  await p.waitForURL(/\/403/, { timeout: 10000 })
  await captura(p, 'cp13-acceso-denegado')
  await p.goto(`${BASE}/panel`)
  await p.waitForURL(/\/403/, { timeout: 10000 })
  await p.context().close()
  return 'Visitante redirigido a Iniciar sesión; cliente redirigido a Acceso denegado.'
})

await caso({
  codigo: 'CP14', funcionalidad: 'RLS desde el navegador: el cliente no lee datos ajenos (RNF02)', modulo: 'Seguridad',
  previas: 'Martina con sesión.',
  pasos: 'Con el token de Martina, pedir a la API todas las reservas, todos los perfiles y todos los pagos, e intentar confirmar una reserva ajena.',
  esperado: 'Solo vuelven sus reservas, su perfil y sus pagos; la modificación ajena no afecta filas.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'martina@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  const yo = await api(p, '/rest/v1/perfiles?select=id,correo')
  const reservas = await api(p, '/rest/v1/reservas?select=id,cliente_id')
  const pagos = await api(p, '/rest/v1/pagos?select=id')
  const ajena = await api(p, '/rest/v1/reservas?id=eq.e0000000-0000-4000-8000-000000000013', { method: 'PATCH', body: JSON.stringify({ estado: 'cancelada' }) })
  await p.context().close()
  const propias = reservas.datos.every((r) => r.cliente_id === yo.datos[0].id)
  comprobar(yo.datos.length === 1, `ve ${yo.datos.length} perfiles`)
  comprobar(propias, 've reservas ajenas')
  comprobar(Array.isArray(ajena.datos) && ajena.datos.length === 0, `la reserva ajena respondió ${ajena.status} ${JSON.stringify(ajena.datos)}`)
  return `1 perfil (el suyo), ${reservas.datos.length} reservas propias, ${pagos.datos.length} pagos propios; la reserva de Juan no se modificó (0 filas).`
})

await caso({
  codigo: 'CP15', funcionalidad: 'Diseño adaptable en el celular (RNF07)', modulo: 'Interfaz',
  previas: 'Pantalla de 390 × 844 px.',
  pasos: 'Recorrer Inicio, Catálogo, Cancha, Mis reservas (Martina) y Agenda (Diego) en el celular.',
  esperado: 'Sin desplazamiento horizontal; menú inferior visible para el personal; botón de continuar fijo abajo en la cancha.'
}, async () => {
  const p = await contexto({ movil: true })
  const revisar = async (url, nombre) => {
    await p.goto(`${BASE}${url}`)
    await espera(2500)
    const sobra = await p.evaluate(() => document.documentElement.scrollWidth - window.innerWidth)
    await captura(p, `cp15-movil-${nombre}`)
    if (sobra > 1) throw new Error(`${nombre} tiene ${sobra}px de desplazamiento horizontal`)
  }
  await revisar('/', 'inicio')
  await revisar('/canchas', 'catalogo')
  await revisar(`/canchas/${CANCHA_1}?fecha=${DIA}`, 'cancha')
  await ingresar(p, 'martina@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await revisar('/mis-reservas', 'mis-reservas')
  await p.context().clearCookies()
  await p.evaluate(() => localStorage.clear())
  await ingresar(p, 'diego@elpotrero.com')
  await p.waitForURL(/\/panel/, { timeout: 15000 })
  await revisar('/panel', 'agenda')
  const barra = await p.getByRole('navigation', { name: 'Accesos rápidos' }).isVisible()
  await p.context().close()
  comprobar(barra, 'no se ve el menú inferior del personal')
  return '5 pantallas sin desplazamiento horizontal; menú inferior visible en la agenda.'
})

await caso({
  codigo: 'CP16', funcionalidad: 'Reportes de ocupación por cancha y por franja horaria (RF20, RF21)', modulo: 'Reportes',
  previas: 'Laura con sesión; datos de prueba de los últimos días.',
  pasos: 'Abrir Reportes con «Últimos 7 días»; ordenar por ingresos; revisar el mapa por día y franja.',
  esperado: 'Indicadores con totales; tabla por cancha ordenable; mapa de 7 días × 3 franjas con porcentajes.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'admin@canchaya.com')
  await p.waitForURL(/\/admin/, { timeout: 15000 })
  await p.goto(`${BASE}/admin/reportes`)
  await p.locator('.tabla-mapa').waitFor({ timeout: 15000 })
  await p.getByRole('button', { name: /Total cobrado/ }).click()
  await p.getByRole('button', { name: /Total cobrado/ }).click()
  const dias = await p.locator('.tabla-mapa tbody tr').count()
  const primera = await p.locator('.tabla-datos tbody tr').first().innerText()
  await p.locator('.tabla-mapa').scrollIntoViewIfNeeded()
  await captura(p, 'cp16-reportes')
  await p.context().close()
  comprobar(dias === 7, `el mapa tiene ${dias} días`)
  return `Mapa con 7 días × 3 franjas; ordenado por ingresos, primero: ${primera.split('\n')[0]}.`
})

await caso({
  codigo: 'CP17', funcionalidad: 'Cierre de sesión y sesión persistente (RF02)', modulo: 'Acceso',
  previas: 'Martina con sesión.',
  pasos: 'Recargar la página; después Cerrar sesión desde el menú de cuenta; intentar volver a Mis reservas.',
  esperado: 'Tras recargar sigue con sesión; al cerrar, aviso «Cerraste sesión» y Mis reservas pide ingresar.'
}, async () => {
  const p = await contexto()
  await ingresar(p, 'martina@correo.com')
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await p.goto(`${BASE}/mis-reservas`)
  await p.reload()
  await p.getByRole('heading', { name: 'Mis reservas' }).waitFor({ timeout: 10000 })
  await p.getByRole('button', { name: /Martina/ }).click()
  await p.getByRole('menuitem', { name: /Cerrar sesión/ }).click()
  const aviso = await textoAviso(p)
  await p.goto(`${BASE}/mis-reservas`)
  await p.waitForURL(/\/ingresar/, { timeout: 10000 })
  await p.context().close()
  comprobar(aviso.includes('Cerraste sesión'), `aviso: «${aviso}»`)
  return 'La sesión sobrevivió a la recarga; al cerrarla se avisó y la ruta privada volvió a pedir ingreso.'
})

await caso({
  codigo: 'CP18', funcionalidad: 'Seña anticipada: el cliente paga y avisa; el complejo la registra y confirma (versión 1.1)', modulo: 'Reservas / Agenda',
  previas: `El Potrero pide 30 % de seña en 2 h (alias de prueba). Lucas con sesión; la Cancha 1 libre el ${DIA} de 11 a 12.`,
  pasos: 'Lucas reserva las 11:00; en Mis reservas ve la seña, toca «Ya pagué» y carga el número de operación. Diego abre la reserva en la agenda, toca «Registrar seña» (viene completa), guarda y acepta confirmarla.',
  esperado: 'Antes de confirmar se avisa la seña de $ 6.000; Mis reservas muestra monto, plazo y alias; la agenda marca «Seña informada»; tras registrarla la reserva queda Confirmada y Lucas lo ve solo.'
}, async () => {
  const lucas = await contexto()
  await ingresar(lucas, 'lucas.f@correo.com')
  await lucas.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await lucas.goto(`${BASE}/canchas/${CANCHA_1}?fecha=${DIA}`)
  await lucas.getByRole('button', { name: /^11:00 Libre/ }).click()
  await lucas.getByText(/pide una seña del 30 %/).first().waitFor({ timeout: 10000 })
  await lucas.getByRole('button', { name: 'Continuar' }).first().click()
  await lucas.waitForURL(/\/reservar/)
  await lucas.getByText('Este complejo pide una seña de $6.000').waitFor({ timeout: 10000 })
  await captura(lucas, 'cp18-confirmar-con-sena')
  await lucas.getByRole('button', { name: 'Confirmar reserva' }).click()
  await lucas.waitForURL(/\/mis-reservas/, { timeout: 15000 })
  const bloque = lucas.locator('.sena').first()
  await bloque.waitFor({ timeout: 10000 })
  const textoSena = await bloque.innerText()
  comprobar(textoSena.includes('Pagá la seña de $6.000') && textoSena.includes('ALIAS.DE.PRUEBA'), `bloque de seña: «${textoSena.slice(0, 120)}»`)
  await captura(lucas, 'cp18-mis-reservas-sena')
  await bloque.getByRole('button', { name: 'Ya pagué' }).click()
  await bloque.getByLabel(/Número de operación/).fill('OP 12345678')
  await bloque.getByRole('button', { name: 'Avisar al complejo' }).click()
  await lucas.getByText('Avisaste que pagaste la seña').waitFor({ timeout: 10000 })

  const diego = await contexto()
  await ingresar(diego, 'diego@elpotrero.com')
  await diego.waitForURL(/\/panel/, { timeout: 15000 })
  await diego.goto(`${BASE}/panel?fecha=${DIA}`)
  const turno = diego.getByRole('button', { name: /Lucas Fernández 11:00/ })
  await turno.waitFor({ timeout: 15000 })
  comprobar((await turno.innerText()).includes('Seña informada'), 'la agenda no marca la seña informada')
  await turno.click()
  await diego.getByText(/El cliente avisó que pagó la seña de \$6\.000 \(operación OP 12345678\)/).waitFor({ timeout: 10000 })
  await captura(diego, 'cp18-panel-sena-informada')
  await diego.getByRole('button', { name: 'Registrar seña' }).click()
  const modal = diego.getByRole('dialog')
  const monto = await modal.getByLabel('Monto ($)').inputValue()
  const metodo = await modal.getByLabel('Método').inputValue()
  const comprobante = await modal.getByLabel(/operación o comprobante/).inputValue()
  comprobar(monto === '6000' && metodo === 'transferencia' && comprobante === 'OP 12345678', `formulario: ${monto} · ${metodo} · ${comprobante}`)
  await modal.getByRole('button', { name: 'Guardar pago' }).click()
  await diego.getByRole('dialog').getByRole('button', { name: 'Sí, confirmar' }).click()
  await diego.getByText('Reserva confirmada').first().waitFor({ timeout: 10000 })
  const item = lucas.locator('.lista > *', { hasText: '11:00' })
  await item.getByText('Confirmada').waitFor({ timeout: 15000 })
  const quedaBloque = await item.locator('.sena').count()
  await lucas.context().close(); await diego.context().close()
  comprobar(quedaBloque === 0, 'el aviso de seña sigue en Mis reservas')
  return 'Seña de $ 6.000 avisada antes de confirmar, informada por Lucas (OP 12345678), marcada en la agenda, registrada con el formulario ya completo y reserva Confirmada; Lucas lo vio sin recargar.'
})

await caso({
  codigo: 'CP19', funcionalidad: 'Contraseña: el administrador la restablece y la persona la cambia en Mi perfil (versión 1.1)', modulo: 'Acceso / Usuarios',
  previas: 'Laura (administradora) con sesión; la cuenta de Lucas existe.',
  pasos: 'Laura edita a Lucas y toca Restablecer contraseña; Lucas ingresa con la temporal, va a Mi perfil y elige su contraseña de siempre; cierra sesión y vuelve a ingresar con ella.',
  esperado: 'Se muestra una contraseña temporal; Lucas entra con ella; «Contraseña cambiada»; vuelve a entrar con la nueva.'
}, async () => {
  const laura = await contexto()
  await ingresar(laura, 'admin@canchaya.com')
  await laura.waitForURL(/\/admin/, { timeout: 15000 })
  await laura.goto(`${BASE}/admin/usuarios`)
  await laura.getByLabel('Buscar').fill('lucas')
  await laura.getByRole('button', { name: 'Editar' }).first().click()
  const modal = laura.getByRole('dialog').first()
  await modal.getByRole('button', { name: 'Restablecer contraseña' }).click()
  await laura.getByRole('dialog').getByRole('button', { name: 'Sí, restablecer' }).click()
  await laura.getByText('Contraseña temporal').waitFor({ timeout: 10000 })
  const temporal = (await laura.locator('.clave-nueva b').innerText()).trim()
  await captura(laura, 'cp19-clave-temporal')
  await laura.context().close()
  comprobar(/^[A-Za-z]+-\d{4}!$/.test(temporal), `contraseña temporal rara: ${temporal}`)

  const lucas = await contexto()
  await ingresar(lucas, 'lucas.f@correo.com', temporal)
  await lucas.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await lucas.goto(`${BASE}/perfil`)
  await lucas.getByLabel('Contraseña nueva').fill(CLAVE)
  await lucas.getByLabel('Repetir contraseña').fill(CLAVE)
  await lucas.getByRole('button', { name: 'Cambiar contraseña' }).click()
  const aviso = await textoAviso(lucas)
  await lucas.getByRole('button', { name: 'Cerrar sesión' }).click()
  await espera(1000)
  await ingresar(lucas, 'lucas.f@correo.com')
  await lucas.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await lucas.context().close()
  comprobar(aviso.includes('Contraseña cambiada'), `aviso: «${aviso}»`)
  return `Contraseña temporal ${temporal.replace(/\d/g, '•')} generada; Lucas entró con ella, la cambió en Mi perfil y volvió a entrar con la nueva.`
})

await navegador.close()
fs.writeFileSync(path.join(RAIZ, 'tests/e2e/resultados.json'), JSON.stringify({ fecha: new Date().toISOString(), dia_prueba: DIA, resultados }, null, 2))
const aprobadas = resultados.filter((r) => r.estado === 'Aprobada').length
console.log(`\n${aprobadas} de ${resultados.length} casos aprobados`)
process.exitCode = aprobadas === resultados.length ? 0 : 1
