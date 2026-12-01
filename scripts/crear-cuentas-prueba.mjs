// Crea las 9 cuentas de prueba de CanchaYa en Supabase Auth.
//
// Se ejecuta UNA vez, desde la computadora del equipo (nunca desde el
// navegador), antes de supabase/04_datos_prueba.sql:
//
//   node --env-file=.env.scripts scripts/crear-cuentas-prueba.mjs
//
// El archivo .env.scripts NO se sube al repositorio (.gitignore) y tiene:
//   SUPABASE_URL=https://<id-del-proyecto>.supabase.co
//   SUPABASE_SECRET_KEY=<clave secreta o service_role, de Project Settings › API Keys>
//   CLAVE_CUENTAS_PRUEBA=<contraseña que van a usar las cuentas de prueba>
//
// La clave secreta saltea Row Level Security: no va nunca en el código de
// Vue ni en variables que empiecen con VITE_.

const url = process.env.SUPABASE_URL?.replace(/\/$/, '')
const clave = process.env.SUPABASE_SECRET_KEY
const contrasena = process.env.CLAVE_CUENTAS_PRUEBA

if (!url || !clave || !contrasena) {
  console.error('Faltan variables. Completá SUPABASE_URL, SUPABASE_SECRET_KEY y CLAVE_CUENTAS_PRUEBA en .env.scripts')
  process.exit(1)
}
if (contrasena.length < 8) {
  console.error('La contraseña de las cuentas de prueba tiene que tener al menos 8 caracteres.')
  process.exit(1)
}

// Nombre y teléfono van como metadatos; el rol y el complejo los asigna 04_datos_prueba.sql
const cuentas = [
  ['admin@canchaya.com', 'Laura Méndez', '11 4000-1000'],
  ['diego@elpotrero.com', 'Diego Ramírez', '11 4777-2031'],
  ['sofia@clubnorte.com', 'Sofía Gómez', '11 4701-5567'],
  ['martina@correo.com', 'Martina García', '11 5555-0142'],
  ['juan.perez@correo.com', 'Juan Pérez', '11 6123-4567'],
  ['lucas.f@correo.com', 'Lucas Fernández', '11 3344-5566'],
  ['ana.ruiz@correo.com', 'Ana Ruiz', '11 2233-7788'],
  ['tomas.acosta@correo.com', 'Tomás Acosta', '11 4455-6677'],
  ['carlos.medina@correo.com', 'Carlos Medina', '11 7788-9900']
]

// Las claves nuevas (sb_secret_…) van solo en el encabezado apikey;
// la clave service_role anterior (un JWT) va también como Bearer.
const encabezados = { apikey: clave, 'Content-Type': 'application/json' }
if (!clave.startsWith('sb_secret_')) encabezados.Authorization = `Bearer ${clave}`

let creadas = 0
for (const [email, nombre, telefono] of cuentas) {
  const res = await fetch(`${url}/auth/v1/admin/users`, {
    method: 'POST',
    headers: encabezados,
    body: JSON.stringify({ email, password: contrasena, email_confirm: true, user_metadata: { nombre, telefono } })
  })
  const cuerpo = await res.json().catch(() => ({}))
  if (res.ok) {
    creadas += 1
    console.log(`✔ ${email}`)
  } else if (res.status === 422 || /already/i.test(cuerpo.msg || cuerpo.message || '')) {
    console.log(`• ${email} ya existía`)
  } else {
    console.error(`✖ ${email}: ${res.status} ${cuerpo.msg || cuerpo.message || cuerpo.error_description || ''}`)
    process.exitCode = 1
  }
}
console.log(`\nCuentas nuevas: ${creadas}. Ahora ejecutá supabase/04_datos_prueba.sql en el SQL Editor.`)
