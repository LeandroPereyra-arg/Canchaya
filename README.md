# CanchaYa · Vue + Supabase (versión 1.1)

Sistema web de reservas de canchas deportivas, hecho con **Vue 3**, **Vite** y **Vue Router**, conectado a **Supabase** (PostgreSQL, Auth y Row Level Security). Los datos de prueba de la Etapa 5 se reemplazaron por consultas reales a la base, y desde la Etapa 7 la agenda, el calendario y las reservas se actualizan solos cuando otro usuario hace un cambio (Supabase Realtime). En la Etapa 8 se probó todo el sistema, se corrigieron los errores encontrados y se escribió la documentación:

- [Documentación técnica](docs/DOCUMENTACION_TECNICA.md): arquitectura, carpetas, vistas y componentes, base de datos, permisos e instalación.
- [Manual de usuario](docs/MANUAL_DE_USUARIO.md): cómo usar CanchaYa como visitante, cliente, encargado y administrador.
- [Todas las entregas del proyecto](docs/README.md): las etapas 1 a 9 en PDF.

## Novedades de la versión 1.1

- **Seña anticipada** para evitar que la gente no vaya al turno: cada complejo elige qué porcentaje se paga por adelantado, el plazo y el alias o link de Mercado Pago. El cliente ve cuánto y hasta cuándo pagar y avisa con el número de operación; el encargado la registra y confirma. Si no se paga a tiempo, la reserva se cancela sola (pg_cron).
- **Métodos de pago**: efectivo, transferencia, Mercado Pago y tarjeta, también en los reportes.
- **Contraseñas**: cambio desde Mi perfil y contraseña temporal que pone el administrador cuando el correo de recuperación no llega. El registro ya no pide confirmar el correo.

## Requisitos

- Node.js 22.12 o superior (las versiones con soporte vigente son la 22 y la 24)
- Un proyecto de Supabase (plan gratuito)

## Puesta en marcha

1. **Base de datos.** En un proyecto nuevo de Supabase, abrí *SQL Editor* y ejecutá `supabase/entrega/canchaya_1_base.sql` (estructura, reglas y seguridad) y después `supabase/entrega/canchaya_2_datos_demo.sql` (cuentas y datos ficticios; antes reemplazá en la línea marcada con ▶ la contraseña que van a usar las cuentas). Los pasos por separado y las pruebas `06`, `07`, `10` y `08` están en [`supabase/README.md`](supabase/README.md).
2. **Variables de entorno.** Copiá `.env.example` como `.env.local` y completá `VITE_SUPABASE_URL` y `VITE_SUPABASE_PUBLISHABLE_KEY` (Supabase › *Project Settings* › *API Keys*). Es la clave **pública**; la secreta no va nunca en la app. `.env.local` no se sube al repositorio.
3. **Aplicación.**

```bash
npm install      # instala Vue, Vue Router, Supabase, Vite y Vitest
npm run dev      # abre la app en http://localhost:5173
npm test         # 38 pruebas de servicios, utilidades y composables (con un cliente de Supabase falso)
npm run build    # versión de producción en dist/
```

Pruebas en el navegador (con la app corriendo y la base cargada con `04_datos_prueba.sql`):

```bash
npx playwright install chromium                                       # una sola vez
CLAVE_CUENTAS_PRUEBA=<contraseña de las cuentas> npm run e2e          # 19 casos de prueba → tests/e2e/resultados.json
CLAVE_CUENTAS_PRUEBA=<contraseña de las cuentas> npm run formularios  # 17 casos con datos inválidos → tests/e2e/formularios.json
CLAVE_CUENTAS_PRUEBA=<contraseña de las cuentas> npm run calidad      # accesibilidad, adaptable, rendimiento, errores y teclado → tests/e2e/calidad.json
```

Si falta `.env.local`, la app abre igual y muestra un aviso arriba en vez de fallar.

## Publicación

El repositorio tiene dos flujos de GitHub Actions (`.github/workflows/`) (por ahora se ejecutan solo a mano desde la pestaña *Actions*, porque la cuenta tiene GitHub Actions bloqueado por un aviso de facturación; la app publicada se actualiza subiendo la versión compilada a la rama `gh-pages`):

- **Pruebas y compilación** (`ci.yml`): en cada push corre `npm test` y `npm run build`.
- **Publicar en GitHub Pages** (`pages.yml`): en cada push a `main` compila la app y la deja en la rama `gh-pages`, que GitHub Pages sirve en `https://<usuario>.github.io/<repositorio>/` (*Settings › Pages › Deploy from a branch › gh-pages*). La configuración pública de Supabase está en `.env.production`; la dirección publicada tiene que figurar en Supabase › *Authentication › URL Configuration*.

También se puede publicar en Netlify (`public/_redirects`) o Vercel (`vercel.json`): en los dos casos, cargar las mismas dos variables en el panel del servicio.

## Cuentas de prueba

Las crea `scripts/crear-cuentas-prueba.mjs` (o se cargan a mano en *Authentication*). La contraseña la elige el equipo al crearlas: **no está escrita en el código**. En modo desarrollo, la pantalla *Iniciar sesión* tiene botones que completan el correo.

| Rol | Correo | Qué ve al ingresar |
| --- | --- | --- |
| Cliente | martina@correo.com | Vuelve a la pantalla donde estaba (o al inicio) |
| Encargado (El Potrero) | diego@elpotrero.com | Agenda del día de su complejo |
| Encargado (Club Norte) | sofia@clubnorte.com | Agenda del día de su complejo |
| Administrador | admin@canchaya.com | Panel de administración |
| Cuenta desactivada | carlos.medina@correo.com | No puede ingresar |

## Estructura de carpetas

```
canchaya-web/
├── index.html                 Página base donde se monta la aplicación
├── vite.config.js             Configuración de Vite, alias "@" y pruebas
├── public/                    Archivos que se copian tal cual (favicon)
├── .env.example               Variables de entorno de ejemplo (copiar como .env.local)
├── supabase/                  Scripts SQL de la base: esquema, reglas, RLS, datos y pruebas
├── scripts/                   Script para crear las cuentas de prueba en Supabase Auth
├── docs/                      Documentación técnica y manual de usuario (con capturas)
├── tests/                     Pruebas: *.test.js (Vitest) y e2e/ (Playwright: casos, formularios y calidad)
└── src/
    ├── main.js                Punto de entrada: crea la app, registra el router y carga estilos
    ├── App.vue                Componente raíz: elige el diseño según la ruta
    ├── assets/                Recursos gráficos: estilos globales, íconos e ilustraciones de canchas
    │   ├── styles/            tokens.css (paleta, tipografía, medidas) y main.css (base y utilidades)
    │   ├── canchas/           Dibujos SVG por deporte
    │   └── iconos.js          Trazos de los íconos (estilo Lucide)
    ├── components/            Componentes reutilizables
    │   ├── base/              Botón, campo de texto, lista desplegable, casilla, modal, ícono
    │   ├── layout/            Encabezado, pie, menú lateral, barra inferior, logo, menú de cuenta
    │   ├── feedback/          Avisos flotantes, alertas, confirmación, estado vacío, esqueleto de carga
    │   ├── canchas/           Tarjeta de cancha, filtros, selector de fecha, calendario de turnos
    │   ├── reservas/          Estado, ítem de reserva, resumen, pagos, formulario de pago, panel de reserva
    │   └── panel/             Grilla de agenda, tabla de datos, indicadores, navegador de fechas
    ├── layouts/               Estructuras de página: pública (encabezado y pie) y del personal (menú lateral)
    ├── views/                 Una vista por pantalla de la Etapa 4 (S01 a S19) y la de privacidad (S20)
    │   ├── publicas/          Inicio, catálogo, cancha, ingresar, registro, recuperar, privacidad
    │   ├── cliente/           Confirmar reserva, mis reservas, mi perfil
    │   ├── personal/          Agenda, detalle de reserva, nueva reserva, bloqueos
    │   ├── admin/             Panel, complejos, canchas, formulario de cancha, usuarios, reportes
    │   └── errores/           Acceso denegado y página no encontrada
    ├── router/                Rutas, guardia por rol y menús de navegación
    ├── composables/           Estado compartido: sesión, carga, tiempo real, validación, avisos, confirmación
    ├── lib/                   supabase.js: cliente de Supabase configurado con variables de entorno
    ├── data/                  Valores fijos del sistema (estados, roles, motivos), iguales a los enum de la base
    ├── services/              Acceso a los datos: consultas a Supabase y traducción de errores
    └── utils/                 Funciones de fechas, formato de importes y validaciones
```

## Cómo se conecta con Supabase

- `src/lib/supabase.js` crea el cliente con `createClient(url, clavePublica)` a partir de las variables de entorno.
- Las vistas nunca hablan con Supabase directamente: llaman a `src/services` (por ejemplo `listarCanchas`, `crearReserva`, `registrarPago`), que arman las consultas (`select`, `insert`, `update`, `delete`, `rpc`) y traducen los errores de la base a mensajes para el usuario (`services/base.js`).
- Las reglas de negocio (no superposición, horarios, precio, plazos, saldo) y los permisos por rol están en la base: `supabase/02_reglas_de_negocio.sql` y `03_seguridad_rls.sql`. Aunque alguien saltee la interfaz, la base las aplica igual.
- `src/composables/useSesion.js` mantiene el perfil de la persona con sesión en Supabase Auth; el router espera a recuperar la sesión antes de decidir a qué pantalla puede entrar.

## Pendiente

Están implementados los 21 requerimientos de la primera versión (RF01 a RF21). Quedan para versiones futuras los opcionales de la Etapa 2:

- RF22 Recordatorios y avisos por correo o WhatsApp.
- RF23 Pago de la seña en línea: en la versión 1.1 la seña se paga por transferencia o link de Mercado Pago y el complejo la verifica; falta el cobro automático con una pasarela de pagos.
- RF24 Turnos fijos semanales.
- RF25 Lista de espera.

Limitaciones conocidas: las cuentas del personal se crean registrándose y el administrador les asigna el rol; los correos de recuperación salen del servidor gratuito de Supabase, que solo envía a los miembros del proyecto (para enviarlos a cualquiera hace falta configurar un SMTP propio); las pruebas automáticas usan Chromium.
