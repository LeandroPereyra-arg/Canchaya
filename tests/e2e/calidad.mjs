// Pruebas de calidad en el navegador (Etapa 8): accesibilidad, diseño adaptable,
// rendimiento, manejo de errores y uso con teclado.
//
// Mismos requisitos que recorrido.mjs (app corriendo, datos cargados, Playwright),
// más axe-core (npm install -D axe-core). Ejecución:
//   CLAVE_CUENTAS_PRUEBA=<contraseña> node tests/e2e/calidad.mjs
// Resultado: tests/e2e/calidad.json y capturas en tests/e2e/capturas/
import { chromium } from 'playwright'
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'

const RAIZ = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..')
const BASE = process.env.BASE_URL || 'http://localhost:5173'
const CLAVE = process.env.CLAVE_CUENTAS_PRUEBA
const CAPTURAS = process.env.CAPTURAS || path.join(RAIZ, 'tests/e2e/capturas')
const AXE = createRequire(import.meta.url).resolve('axe-core/axe.min.js')
if (!CLAVE) { console.error('Falta CLAVE_CUENTAS_PRUEBA.'); process.exit(1) }
fs.mkdirSync(CAPTURAS, { recursive: true })

const CANCHA = 'ca000000-0000-4000-8000-000000000011'
const proxy = process.env.HTTPS_PROXY ? { server: process.env.HTTPS_PROXY, bypass: 'localhost,127.0.0.1' } : undefined
const navegador = await chromium.launch({ proxy })
const espera = (ms) => new Promise((r) => setTimeout(r, ms))
const informe = { fecha: new Date().toISOString(), accesibilidad: [], adaptable: [], rendimiento: [], errores: [], teclado: [] }

async function pagina ({ ancho = 1366, alto = 900, movil = false } = {}) {
  const ctx = await navegador.newContext({ viewport: { width: ancho, height: alto }, isMobile: movil, hasTouch: movil, locale: 'es-AR', timezoneId: 'America/Argentina/Buenos_Aires' })
  return ctx.newPage()
}
async function ingresar (p, correo) {
  await p.goto(`${BASE}/ingresar`)
  await p.locator('input[type=email]').fill(correo)
  await p.locator('input[type=password]').fill(CLAVE)
  await p.locator('form button[type=submit]').first().click()
  await p.waitForURL((u) => !u.pathname.includes('ingresar'), { timeout: 15000 })
  await espera(1500)
}

const PANTALLAS = [
  { nombre: 'Inicio', url: '/', rol: null },
  { nombre: 'Catálogo', url: '/canchas', rol: null },
  { nombre: 'Cancha y calendario', url: `/canchas/${CANCHA}`, rol: null },
  { nombre: 'Iniciar sesión', url: '/ingresar', rol: null },
  { nombre: 'Crear cuenta', url: '/registro', rol: null },
  { nombre: 'Privacidad', url: '/privacidad', rol: null },
  { nombre: 'Mis reservas', url: '/mis-reservas', rol: 'martina@correo.com' },
  { nombre: 'Mi perfil', url: '/perfil', rol: 'martina@correo.com' },
  { nombre: 'Agenda del día', url: '/panel', rol: 'diego@elpotrero.com' },
  { nombre: 'Nueva reserva manual', url: '/panel/reservas/nueva', rol: 'diego@elpotrero.com' },
  { nombre: 'Bloqueos', url: '/panel/bloqueos', rol: 'diego@elpotrero.com' },
  { nombre: 'Panel de administración', url: '/admin', rol: 'admin@canchaya.com' },
  { nombre: 'Canchas (administración)', url: '/admin/canchas', rol: 'admin@canchaya.com' },
  { nombre: 'Usuarios', url: '/admin/usuarios', rol: 'admin@canchaya.com' },
  { nombre: 'Reportes', url: '/admin/reportes', rol: 'admin@canchaya.com' }
]

// ---------- 1. Accesibilidad (axe-core, reglas WCAG 2.1 A y AA) ----------
{
  const sesiones = {}
  for (const pant of PANTALLAS) {
    const clave = pant.rol || 'visitante'
    if (!sesiones[clave]) {
      sesiones[clave] = await pagina()
      if (pant.rol) await ingresar(sesiones[clave], pant.rol)
    }
    const p = sesiones[clave]
    await p.goto(`${BASE}${pant.url}`)
    await espera(2500)
    await p.addScriptTag({ path: AXE })
    const r = await p.evaluate(async () => {
      // eslint-disable-next-line no-undef
      const res = await axe.run(document, { runOnly: { type: 'tag', values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'] } })
      return res.violations.map((v) => ({ id: v.id, impacto: v.impact, ayuda: v.help, nodos: v.nodes.length, ejemplo: v.nodes[0]?.target?.join(' ') }))
    })
    informe.accesibilidad.push({ pantalla: pant.nombre, violaciones: r })
    console.log(`axe · ${pant.nombre}: ${r.length ? r.map((v) => `${v.id} (${v.impacto}, ${v.nodos})`).join(', ') : 'sin violaciones'}`)
  }
  for (const p of Object.values(sesiones)) await p.context().close()
}

// ---------- 2. Diseño adaptable: 5 anchos, sin desplazamiento horizontal ----------
{
  const anchos = [360, 768, 1024, 1366, 1920]
  const revisar = [
    { nombre: 'Inicio', url: '/', rol: null },
    { nombre: 'Catálogo', url: '/canchas', rol: null },
    { nombre: 'Cancha y calendario', url: `/canchas/${CANCHA}`, rol: null },
    { nombre: 'Mis reservas', url: '/mis-reservas', rol: 'martina@correo.com' },
    { nombre: 'Agenda del día', url: '/panel', rol: 'diego@elpotrero.com' },
    { nombre: 'Usuarios', url: '/admin/usuarios', rol: 'admin@canchaya.com' },
    { nombre: 'Reportes', url: '/admin/reportes', rol: 'admin@canchaya.com' }
  ]
  for (const ancho of anchos) {
    const sesiones = {}
    for (const pant of revisar) {
      const clave = pant.rol || 'visitante'
      if (!sesiones[clave]) {
        sesiones[clave] = await pagina({ ancho, alto: ancho < 768 ? 800 : 900, movil: ancho < 768 })
        if (pant.rol) await ingresar(sesiones[clave], pant.rol)
      }
      const p = sesiones[clave]
      await p.goto(`${BASE}${pant.url}`)
      await espera(2200)
      const m = await p.evaluate(() => {
        const sobra = document.documentElement.scrollWidth - window.innerWidth
        // controles táctiles de menos de 44 px de alto (solo los visibles)
        const chicos = [...document.querySelectorAll('button, a, input, select')].filter((e) => {
          const r = e.getBoundingClientRect(); const s = getComputedStyle(e)
          return r.width > 0 && r.height > 0 && s.visibility !== 'hidden' && r.height < 32 && !e.closest('.tabla-datos, .tabla-mapa, nav.migas, footer, .bloque')
        }).length
        return { sobra, chicos }
      })
      if (ancho === 360) await p.screenshot({ path: path.join(CAPTURAS, `adaptable-360-${pant.url.replace(/\W+/g, '-').replace(/^-|-$/g, '') || 'inicio'}.png`) })
      informe.adaptable.push({ ancho, pantalla: pant.nombre, desplazamientoHorizontal: m.sobra, controlesChicos: m.chicos })
    }
    for (const p of Object.values(sesiones)) await p.context().close()
    const mal = informe.adaptable.filter((x) => x.ancho === ancho && x.desplazamientoHorizontal > 1)
    console.log(`adaptable · ${ancho}px: ${mal.length ? mal.map((x) => `${x.pantalla} (+${x.desplazamientoHorizontal}px)`).join(', ') : 'sin desplazamiento horizontal'}`)
  }
}

// ---------- 3. Rendimiento: tiempo hasta ver el contenido y consultas a Supabase ----------
{
  const casos = [
    { nombre: 'Inicio', url: '/', listo: '.grilla-canchas > *, .grilla > *', rol: null },
    { nombre: 'Catálogo', url: '/canchas', listo: '.grilla > *', rol: null },
    { nombre: 'Calendario de una cancha (RNF06: < 2 s)', url: `/canchas/${CANCHA}`, listo: 'button.turno', rol: null },
    { nombre: 'Mis reservas', url: '/mis-reservas', listo: '.lista > *', rol: 'martina@correo.com' },
    { nombre: 'Agenda del día', url: '/panel', listo: 'button.bloque.reserva', rol: 'diego@elpotrero.com' },
    { nombre: 'Panel de administración', url: '/admin', listo: '.tabla-datos tbody tr', rol: 'admin@canchaya.com' },
    { nombre: 'Reportes', url: '/admin/reportes', listo: '.tabla-mapa', rol: 'admin@canchaya.com' }
  ]
  const sesiones = {}
  for (const c of casos) {
    const clave = c.rol || 'visitante'
    if (!sesiones[clave]) {
      sesiones[clave] = await pagina()
      if (c.rol) await ingresar(sesiones[clave], c.rol)
    }
    const p = sesiones[clave]
    const medidas = []
    for (let i = 0; i < 3; i++) {
      let consultas = 0
      const contar = (req) => { if (req.url().includes('.supabase.co/rest/') || req.url().includes('.supabase.co/auth/')) consultas++ }
      p.on('request', contar)
      const t0 = Date.now()
      await p.goto(`${BASE}${c.url}`)
      await p.locator(c.listo).first().waitFor({ timeout: 20000 })
      const ms = Date.now() - t0
      await espera(1500)
      p.off('request', contar)
      medidas.push({ ms, consultas })
    }
    const prom = Math.round(medidas.reduce((s, m) => s + m.ms, 0) / medidas.length)
    informe.rendimiento.push({ pantalla: c.nombre, promedioMs: prom, maximoMs: Math.max(...medidas.map((m) => m.ms)), consultas: medidas[medidas.length - 1].consultas })
    console.log(`rendimiento · ${c.nombre}: ${prom} ms promedio, ${medidas[medidas.length - 1].consultas} consultas`)
  }
  for (const p of Object.values(sesiones)) await p.context().close()
}

// ---------- 4. Manejo de errores: sin conexión con Supabase ----------
{
  const casos = [
    { nombre: 'Catálogo sin conexión', url: '/canchas', rol: null },
    { nombre: 'Calendario sin conexión', url: `/canchas/${CANCHA}`, rol: null },
    { nombre: 'Mis reservas sin conexión', url: '/mis-reservas', rol: 'martina@correo.com' },
    { nombre: 'Agenda sin conexión', url: '/panel', rol: 'diego@elpotrero.com' },
    { nombre: 'Usuarios sin conexión', url: '/admin/usuarios', rol: 'admin@canchaya.com' }
  ]
  for (const c of casos) {
    const p = await pagina()
    if (c.rol) await ingresar(p, c.rol)
    // Se corta solo la API de datos: la sesión ya está iniciada
    await p.route('**/rest/v1/**', (r) => r.abort('internetdisconnected'))
    await p.goto(`${BASE}${c.url}`)
    let mensaje = ''
    try {
      await p.getByText('No pudimos').first().waitFor({ timeout: 15000 })
      mensaje = await p.getByRole('alert').first().innerText()
    } catch { mensaje = '' }
    const reintentar = await p.getByRole('button', { name: 'Reintentar' }).count()
    await p.screenshot({ path: path.join(CAPTURAS, `error-${c.url.replace(/\W+/g, '-').replace(/^-|-$/g, '')}.png`) })
    // Al volver la conexión, Reintentar recupera los datos
    await p.unroute('**/rest/v1/**')
    let recupera = false
    if (reintentar) {
      await p.getByRole('button', { name: 'Reintentar' }).first().click()
      await espera(3000)
      recupera = (await p.getByText('No pudimos').count()) === 0
    }
    informe.errores.push({ caso: c.nombre, mensaje: mensaje.replace(/\s+/g, ' ').trim(), reintentar: reintentar > 0, recupera })
    console.log(`errores · ${c.nombre}: ${mensaje ? 'aviso mostrado' : 'SIN AVISO'}${reintentar ? ', con Reintentar' : ''}${recupera ? ', se recupera' : ''}`)
    await p.context().close()
  }
}

// ---------- 5. Uso con teclado: reservar sin mouse ----------
{
  const p = await pagina()
  await p.goto(`${BASE}/canchas/${CANCHA}`)
  await p.locator('button.turno:not([disabled])').first().waitFor({ timeout: 15000 })
  const pasos = []
  let llego = false
  for (let i = 0; i < 80 && !llego; i++) {
    await p.keyboard.press('Tab')
    const foco = await p.evaluate(() => ({ clase: document.activeElement?.className || '', texto: (document.activeElement?.innerText || '').slice(0, 30), visible: (() => { const s = getComputedStyle(document.activeElement); return s.outlineStyle !== 'none' || s.boxShadow !== 'none' })() }))
    if (String(foco.clase).includes('turno') && !String(foco.clase).includes('ocupado')) {
      const habilitado = await p.evaluate(() => !document.activeElement.disabled)
      if (habilitado) { llego = true; pasos.push({ tabs: i + 1, foco }) }
    }
  }
  await p.keyboard.press('Enter')
  await espera(300)
  const seleccionado = await p.locator('button.turno[aria-pressed="true"]').count()
  let continuo = false
  for (let i = 0; i < 40 && !continuo; i++) {
    await p.keyboard.press('Tab')
    const texto = await p.evaluate(() => document.activeElement?.innerText || '')
    if (/Continuar/.test(texto)) {
      await p.keyboard.press('Enter')
      await espera(1500)
      continuo = /ingresar/.test(p.url())
    }
  }
  await p.screenshot({ path: path.join(CAPTURAS, 'teclado-turno.png') })
  informe.teclado.push({ prueba: 'Elegir un turno y continuar solo con el teclado', tabsHastaElTurno: pasos[0]?.tabs ?? null, focoVisible: pasos[0]?.foco.visible ?? false, turnoSeleccionado: seleccionado > 0, llegoAIngresar: continuo })
  console.log(`teclado · turno en ${pasos[0]?.tabs ?? '—'} Tab, foco visible: ${pasos[0]?.foco.visible}, seleccionado: ${seleccionado > 0}, continúa: ${continuo}`)
  await p.context().close()
}

// ---------- 6. Teclado en un cuadro de diálogo: el foco no se escapa ----------
{
  const p = await pagina()
  await ingresar(p, 'diego@elpotrero.com')
  await p.goto(`${BASE}/panel/bloqueos`)
  await p.getByRole('button', { name: 'Nuevo bloqueo' }).click()
  await p.getByRole('dialog').waitFor()
  let fuera = 0
  for (let i = 0; i < 25; i++) {
    await p.keyboard.press(i < 15 ? 'Tab' : 'Shift+Tab')
    if (!(await p.evaluate(() => !!document.activeElement?.closest('[role=dialog]')))) fuera++
  }
  await p.keyboard.press('Escape')
  await espera(400)
  const cerrado = (await p.getByRole('dialog').count()) === 0
  const volvio = await p.evaluate(() => (document.activeElement?.innerText || '').includes('Nuevo bloqueo'))
  informe.teclado.push({ prueba: 'Recorrer un cuadro de diálogo con Tab y Mayús+Tab y cerrarlo con Escape', vecesFueraDelDialogo: fuera, cierraConEscape: cerrado, focoVuelveAlBoton: volvio })
  console.log(`teclado · diálogo: foco fuera ${fuera} de 25 veces, Escape cierra: ${cerrado}, el foco vuelve al botón: ${volvio}`)
  await p.context().close()
}

await navegador.close()
fs.writeFileSync(path.join(RAIZ, 'tests/e2e/calidad.json'), JSON.stringify(informe, null, 2))
console.log('\nListo: tests/e2e/calidad.json')
