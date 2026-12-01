# CanchaYa – Documentación técnica

*Versión 1.1 · 01/12/2026*

## 1. Descripción general

CanchaYa es un sistema web para reservar canchas deportivas (fútbol 5, 7 y 8, pádel y tenis) en complejos de la zona. Reemplaza la reserva por teléfono o WhatsApp: el cliente ve en tiempo real qué turnos están libres y reserva en tres pasos, y el complejo lleva su agenda, los pagos y los horarios bloqueados desde un panel.

Hay cuatro tipos de usuario:

| Usuario | Qué hace |
| --- | --- |
| Visitante (sin cuenta) | Recorre el catálogo, filtra canchas y ve el calendario de turnos libres, reservados y bloqueados. |
| Cliente | Se registra, reserva, ve sus reservas próximas y su historial, cancela hasta 12 h antes y edita su perfil. |
| Encargado | Ve la agenda del día de su complejo, confirma y cancela reservas, registra asistencia, señas y pagos, carga reservas manuales y bloquea horarios. |
| Administrador | Además de lo anterior, para todos los complejos: alta y baja de complejos y canchas, horarios de apertura, precios, cuentas del personal y reportes de ocupación e ingresos. |

La aplicación es una *single page application* hecha con **Vue 3**, **Vue Router 4** y **Vite**, que se comunica con **Supabase** (PostgreSQL, Auth, API REST y Realtime). Las reglas de negocio y los permisos están en la base de datos: aunque alguien saltee la interfaz y llame a la API directamente, no puede reservar un turno ocupado ni leer datos que no le corresponden.

![Arquitectura: la aplicación Vue habla con Supabase solo a través de los servicios y del cliente supabase-js.](img/arquitectura.svg)

| Tecnología | Versión | Para qué se usa |
| --- | --- | --- |
| Vue | 3.5 | Componentes con `<script setup>` y reactividad (`ref`, `reactive`, `computed`, `watch`) |
| Vue Router | 4.5 | 24 rutas, carga diferida de pantallas y guardia por rol |
| Vite | 6 | Servidor de desarrollo y compilación de producción |
| @supabase/supabase-js | 2 | Autenticación, consultas, funciones (`rpc`) y canales de Realtime |
| PostgreSQL (Supabase) | 17 | Tablas, restricciones, disparadores, vistas, funciones y Row Level Security |
| Vitest | 5 | 38 pruebas automáticas de servicios, utilidades y composables |
| Playwright y axe-core | 1.49 / 4.10 | Pruebas en el navegador, de accesibilidad, diseño adaptable y rendimiento |

## 2. Estructura de carpetas y archivos principales

```
canchaya-web/
├── index.html                 Página base donde se monta la aplicación
├── package.json               Dependencias y comandos (dev, build, test, e2e, formularios, calidad)
├── vite.config.js             Plugin de Vue, alias "@" → src/ y configuración de Vitest
├── .env.example               Variables de entorno de ejemplo (se copia como .env.local)
├── .env.scripts.example       Variables del script de cuentas de prueba (se copia como .env.scripts)
├── public/                    Archivos que se copian tal cual (favicon)
├── docs/                      Esta documentación, el manual de usuario e imágenes
├── supabase/                  Scripts SQL: 01 esquema · 02 reglas · 03 seguridad · 04 datos · 05 a 08 pruebas ·
│                              09 seña y contraseñas · 10 sus pruebas · entrega/ (instalación en dos pasos)
├── scripts/                   crear-cuentas-prueba.mjs (usa la clave secreta, solo en la computadora del equipo)
├── tests/                     Pruebas: *.test.js (Vitest) y e2e/ (Playwright: recorrido, formularios, calidad)
└── src/
    ├── main.js                Crea la app, registra el router, carga estilos y el manejador global de errores
    ├── App.vue                Componente raíz: elige el layout según la ruta
    ├── assets/                styles/ (tokens.css y main.css), canchas/ (dibujos SVG), iconos.js
    ├── components/            35 componentes reutilizables en 6 grupos (ver sección 3)
    ├── composables/           Estado y lógica compartida: sesión, carga, tiempo real, avisos, confirmación
    ├── data/constantes.js     Estados, roles, motivos, deportes y reglas numéricas (iguales a los enum de la base)
    ├── layouts/               PublicLayout (encabezado y pie) y StaffLayout (menú lateral)
    ├── lib/supabase.js        Cliente de Supabase configurado con las variables de entorno
    ├── router/                rutas.js (24 rutas), index.js (guardia), menus.js (menús por rol)
    ├── services/              Acceso a datos: una función por operación; traducción de errores
    ├── utils/                 fechas.js, formato.js (pesos), orden.js (ordenar tablas), validaciones.js
    └── views/                 23 pantallas: publicas/, cliente/, personal/, admin/, errores/
```

La regla de organización es una sola: **las vistas no hablan con Supabase**. Una vista arma la pantalla con componentes y llama a funciones de `services/`, que son las únicas que usan el cliente de Supabase y que convierten los errores de la base en mensajes para el usuario.

## 3. Vistas y componentes

### 3.1 Pantallas

Cada pantalla tiene el código que se le dio en el mapa de navegación de la Etapa 4. El campo `meta.roles` de la ruta dice quién puede entrar.

| Código | Pantalla | Ruta | Archivo (src/views/) | Acceso |
| --- | --- | --- | --- | --- |
| S01 | Inicio | `/` | publicas/InicioView.vue | Todos |
| S02 | Catálogo de canchas | `/canchas` | publicas/CatalogoView.vue | Todos |
| S03 | Cancha y calendario de turnos | `/canchas/:id` | publicas/CanchaView.vue | Todos |
| S04 | Iniciar sesión | `/ingresar` | publicas/IngresarView.vue | Sin sesión |
| S05 | Crear cuenta | `/registro` | publicas/RegistroView.vue | Sin sesión |
| S06 | Recuperar y restablecer contraseña | `/recuperar`, `/restablecer-clave` | publicas/RecuperarView.vue, RestablecerClaveView.vue | Todos |
| S07 | Confirmar reserva | `/reservar` | cliente/ConfirmarReservaView.vue | Cliente |
| S08 | Mis reservas | `/mis-reservas` | cliente/MisReservasView.vue | Cliente |
| S09 | Mi perfil | `/perfil` | cliente/PerfilView.vue | Con sesión |
| S10 | Agenda del día | `/panel` | personal/AgendaView.vue | Encargado y administrador |
| S11 | Detalle de reserva | `/panel/reservas/:id` | personal/DetalleReservaView.vue | Encargado y administrador |
| S12 | Nueva reserva manual | `/panel/reservas/nueva` | personal/NuevaReservaView.vue | Encargado y administrador |
| S13 | Bloqueos | `/panel/bloqueos` | personal/BloqueosView.vue | Encargado y administrador |
| S14 | Panel de administración | `/admin` | admin/PanelAdminView.vue | Administrador |
| S15 | Complejos | `/admin/complejos` | admin/ComplejosView.vue | Administrador |
| S16 | Canchas y horarios (lista, alta y edición) | `/admin/canchas`, `/admin/canchas/nueva`, `/admin/canchas/:id` | admin/CanchasAdminView.vue, CanchaFormView.vue | Administrador |
| S17 | Usuarios | `/admin/usuarios` | admin/UsuariosView.vue | Administrador |
| S18 | Reportes | `/admin/reportes` | admin/ReportesView.vue | Administrador |
| S19 | Acceso denegado y página no encontrada | `/403`, cualquier otra | errores/AccesoDenegadoView.vue, NoEncontradaView.vue | Todos |
| S20 | Cómo usamos tus datos (nueva en la Etapa 8) | `/privacidad` | publicas/PrivacidadView.vue | Todos |

### 3.2 Componentes

| Carpeta | Componentes | Uso |
| --- | --- | --- |
| `base/` | BaseButton, BaseInput, BaseSelect, BaseCheckbox, BaseModal, BaseIcon | Controles con etiqueta, mensaje de error asociado (`aria-describedby`), estados de carga y foco visible. BaseModal maneja una pila de modales (Escape cierra solo el de arriba). |
| `layout/` | AppHeader, AppFooter, SideNav, BottomNav, MenuUsuario, BrandLogo, TarjetaAcceso | Encabezado público, menú lateral del personal, barra inferior en el celular y menú de cuenta. |
| `feedback/` | ToastContainer, AlertBanner, ModalConfirmacion, ErrorCarga, EmptyState, SkeletonLoader | Avisos flotantes, confirmaciones de acciones importantes, aviso de error con «Reintentar», estados vacíos y esqueletos de carga. |
| `canchas/` | CanchaCard, FiltroCanchas, SelectorFecha, CalendarioTurnos, TurnoSlot | Catálogo y calendario de turnos con selección de rango. |
| `reservas/` | EstadoBadge, ReservaItem, ResumenReserva, PagosList, PagoForm, PanelReserva | Estado con texto e ícono, tarjetas de reserva, pagos y panel de acciones del personal. |
| `panel/` | AgendaGrid, DataTable, StatCard, NavegadorFecha | Grilla de la agenda, tabla ordenable con búsqueda, indicadores y navegación por días. |

### 3.3 Composables y servicios

| Archivo | Responsabilidad |
| --- | --- |
| `composables/useSesion.js` | Perfil de la persona con sesión (Supabase Auth + tabla `perfiles`); `sesionLista()` para el router; recuerda el último perfil si se corta la conexión; `useCerrarSesion()`. |
| `composables/useCarga.js` | Estado `cargando`/`error` de una pantalla y recarga silenciosa que descarta respuestas viejas. |
| `composables/useCambiosEnVivo.js` | Suscripción a Realtime (cambios de filas y aviso público por cancha) con consulta periódica de respaldo. |
| `composables/useValidacionEnVivo.js` | Validación al salir de cada campo sin mover el botón de enviar (corrección B7). |
| `composables/useConfirmacion.js`, `useToast.js`, `useMediaQuery.js` | Cuadro de confirmación con promesa, avisos flotantes y tamaño de pantalla. |
| `services/base.js` | `ejecutar()` envuelve cada consulta; `traducirError()` convierte restricciones y errores de la base en mensajes y campo del formulario. |
| `services/canchasService.js` | Complejos, canchas y horarios: listar con filtros, obtener, guardar (alta y modificación). |
| `services/reservasService.js` | Turnos de una cancha, crear, cancelar, cambiar estado, agenda e indicadores del día, reservas del cliente. |
| `services/pagosService.js` | Registrar y anular pagos. |
| `services/bloqueosService.js` | Listar, crear y quitar bloqueos (con las reservas que impiden crear uno). |
| `services/usuariosService.js` | Registro, ingreso, recuperación de contraseña, perfil propio y administración de cuentas. |
| `services/reportesService.js` | Reporte por cancha y mapa de ocupación por día y franja (funciones `rpc`). |

## 4. Modelo de base de datos

La base tiene 7 tablas en el esquema `public`, más la tabla `auth.users` que administra Supabase Auth. Todas las claves primarias son `uuid`. Los valores con opciones fijas (rol, estado de la reserva, motivo del bloqueo, tipo, método y estado del pago) son tipos enumerados, de modo que la base rechaza cualquier otro valor.

![Diagrama entidad-relación de la base de datos de CanchaYa.](img/der.svg)

## 5. Tablas y relaciones

| Tabla | Qué guarda | Relaciones | Restricciones principales |
| --- | --- | --- | --- |
| `perfiles` | Datos de cada cuenta: nombre, teléfono, correo, rol, complejo (si es encargado) y si está activa. | 1 a 1 con `auth.users` (se crea sola con un disparador al registrarse). N a 1 con `complejos`. | Correo único; teléfono válido; un encargado debe tener complejo y solo él (RN12). |
| `complejos` | Complejos deportivos: nombre, dirección, teléfono, correo, activo; desde la versión 1.1, la seña que piden (porcentaje y plazo) y los datos para pagarla (alias, titular, link). | 1 a N con `canchas` y con `perfiles` (encargados). | Nombre único sin distinguir mayúsculas; no se borra, se da de baja (`activo = false`) y solo si no tiene reservas futuras (RN09). |
| `canchas` | Canchas reservables: deporte, piso, precio por hora, techada, descripción, activa. | N a 1 con `complejos`; 1 a N con `horarios_disponibles`, `reservas` y `bloqueos`. | Precio entre $ 1 y $ 1.000.000; nombre único dentro del complejo; baja lógica (RN09). |
| `horarios_disponibles` | Apertura y cierre de cada cancha por día de la semana (1 = lunes). | N a 1 con `canchas` (se borran con la cancha). | Un horario por cancha y día; cierre posterior a la apertura; horas en punto o y media. |
| `reservas` | Turnos: cancha, cliente o contacto, inicio, fin, estado, precio total, quién la creó, cancelación y observaciones; desde la versión 1.1, la seña requerida, su vencimiento y el aviso del cliente (fecha y número de operación). | N a 1 con `canchas` y con `perfiles` (cliente y quien la creó); 1 a N con `pagos`. | **Exclusión** con `btree_gist`: dos reservas activas de la misma cancha no pueden superponerse (RN01). Mínimo 1 h, bloques de 30 min (RN02). Titular: cliente o nombre y teléfono (RN11). Nunca se borra (RN07). |
| `pagos` | Señas y pagos: tipo, monto, método, fecha, estado (registrado o anulado), comprobante. | N a 1 con `reservas` y con `perfiles` (quién lo registró). | Monto positivo; la suma no supera el precio (RN06); nunca se borra, se anula (RN07). |
| `bloqueos` | Franjas no reservables por mantenimiento, torneo u otro motivo. | N a 1 con `canchas` y con `perfiles` (quién lo creó). | Exclusión: no se superponen entre sí; no pueden caer sobre reservas activas (RN10); detalle obligatorio si el motivo es «otro». |

Además, la vista `reservas_detalle` junta cada reserva con su cancha, complejo, cliente, total pagado y saldo, para que la agenda y el historial se lean con una sola consulta. El saldo no se guarda: se calcula (precio total − pagos registrados), así nunca queda desactualizado.

### 5.1 Reglas de negocio en la base

`02_reglas_de_negocio.sql` define funciones y disparadores `before insert/update` que aplican las reglas de la Etapa 3 antes de guardar:

| Regla | Dónde se aplica |
| --- | --- |
| RN01 Sin superposiciones | Restricciones de exclusión en `reservas` y `bloqueos` + `validar_reserva_nueva` (no reservar sobre un bloqueo). Error CY001: la app recarga el calendario. |
| RN02 Horario válido | `validar_reserva_nueva`: mismo día, a futuro, dentro del horario de apertura, mínimo 1 h, bloques de 30 min. |
| RN03 Precio | `validar_reserva_nueva` calcula el precio con el valor vigente de la cancha; el navegador no lo puede fijar. |
| RN04 y RN05 Cancelación y estados | `validar_cambio_reserva`: el cliente cancela hasta 12 h antes; transiciones permitidas; asistencia desde la hora de inicio. |
| RN06 y RN07 Pagos | `validar_pago`: monto ≤ saldo, no en reservas canceladas; sin permiso DELETE sobre reservas y pagos. |
| RN09 Bajas | `validar_baja_complejo` y `validar_cancha`: no se desactivan con reservas futuras; inactivas no admiten reservas. |
| RN10 Bloqueos | `validar_bloqueo`: lista las reservas activas que lo impiden. |
| RN11 Reserva manual | `validar_reserva_nueva`: sin cliente exige contacto y queda Confirmada. |
| RN12 Cuentas | `crear_perfil_de_usuario`, `proteger_perfil`: cada usuario solo cambia su nombre y teléfono; solo el administrador cambia roles; una cuenta inactiva no opera. |
| Seña anticipada (09) | `calcular_sena` (al crear una reserva en línea: porcentaje del total redondeado a $ 100, vence al terminar el plazo o al empezar el turno), `proteger_sena`, `informar_sena` (solo el cliente de la reserva, pendiente y en plazo) y `vencer_senas`, que **pg_cron** ejecuta cada minuto para cancelar las vencidas sin pagar ni informar. |

## 6. Autenticación y permisos de acceso

### 6.1 Autenticación

- **Supabase Auth** guarda las cuentas y las contraseñas cifradas. La app usa `signUp`, `signInWithPassword`, `resetPasswordForEmail`, `updateUser` y `signOut` (en `usuariosService.js`).
- Al registrarse, el disparador `al_crear_usuario` crea la fila de `perfiles` con rol **cliente**. Las cuentas del personal se crean registrándose y el administrador les asigna el rol desde la pantalla Usuarios.
- **Confirmación del correo desactivada.** El servidor de correo gratuito de Supabase solo envía a los miembros del proyecto y hasta 2 correos por hora, así que la confirmación se desactivó (*mailer_autoconfirm*): la cuenta queda lista al registrarse.
- **Contraseñas.** Hay tres caminos: el enlace por correo (`resetPasswordForEmail`, depende del servidor de correo), **Mi perfil › Cambiar contraseña** (`updateUser`, con la sesión iniciada) y **Usuarios › Restablecer contraseña**, donde el administrador pone una contraseña temporal con la función `admin_restablecer_clave` (security definer: comprueba `es_admin()`, no permite la propia y guarda la contraseña cifrada con bcrypt en `auth.users`).
- La sesión (token JWT) queda guardada en el navegador y se renueva sola. Al abrir la app, `useSesion` la recupera y lee el perfil; si el perfil está desactivado, cierra la sesión con el aviso «Tu cuenta está desactivada».

### 6.2 Protección de rutas

`src/router/index.js` tiene una guardia `beforeEach` que **espera a que la sesión esté lista** (`sesionLista()`) antes de decidir:

1. Si la ruta tiene `meta.roles` y no hay sesión → va a *Iniciar sesión* con `?redirect=` para volver después.
2. Si hay sesión pero el rol no está en `meta.roles` → va a *Acceso denegado* (`/403`).
3. Si la ruta es solo para visitantes (ingresar, registro) y ya hay sesión → va a la pantalla inicial del rol (cliente: inicio; encargado: agenda; administrador: panel).

Los menús (`router/menus.js`) muestran solo las opciones del rol. Esto es comodidad: la seguridad real está en la base.

### 6.3 Row Level Security

Todas las tablas tienen RLS activado y **34 políticas**. Primero se quitan todos los permisos a los roles `anon` y `authenticated` y después se otorga solo lo necesario (por ejemplo, ningún rol tiene DELETE sobre `reservas` ni `pagos`, y en `perfiles` solo se pueden actualizar algunas columnas). Funciones auxiliares como `rol_actual()`, `es_admin()`, `gestiona_cancha()` y `es_cliente_de_mi_complejo()` resuelven cada política.

| Tabla | Visitante | Cliente | Encargado | Administrador |
| --- | --- | --- | --- | --- |
| complejos, canchas, horarios | Lee los activos | Lee los activos | Lee los activos y los de su complejo | Lee y modifica todos |
| perfiles | — | Lee y modifica el suyo (nombre y teléfono) | Lee el suyo y el de los clientes de su complejo | Lee y modifica todos |
| reservas | — (ve la ocupación con `ocupacion_cancha`, sin datos personales) | Lee y crea las suyas; cancela las suyas | Lee, crea y cambia las de su complejo | Todas |
| pagos | — | Lee los de sus reservas | Registra y anula en su complejo | Todos |
| bloqueos | — (ve el turno como «Bloqueado», sin motivo) | — | Crea, modifica y quita en su complejo | Todos |

Las 72 pruebas de `06_pruebas_seguridad.sql` comprueban estas políticas entrando como cada tipo de usuario, y el caso CP14 lo repite desde el navegador con el token de un cliente.

## 7. Principales funcionalidades implementadas

| Módulo | Funcionalidad | Requerimientos |
| --- | --- | --- |
| Acceso | Registro con validaciones y consentimiento, ingreso, recuperación de contraseña, cierre de sesión, sesión persistente, página de privacidad | RF01, RF02, RNF01, RNF03 |
| Catálogo | Búsqueda por deporte y complejo, orden por precio o nombre, tarjetas con precio y características | RF04 |
| Calendario | Turnos libres, reservados y bloqueados por día; selección de rango; se actualiza solo para todos los usuarios | RF05, RF19, RNF06 |
| Reservas | Reserva en 3 pasos con precio calculado por la base; rechazo de superposiciones; cancelación hasta 12 h antes; próximas e historial con filtros | RF06 a RF09 |
| Agenda | Grilla del día por cancha con indicadores; confirmación, cancelación, asistencia; actualización en tiempo real | RF10, RF11, RF19 |
| Pagos | Señas y pagos en efectivo, transferencia, Mercado Pago o tarjeta con saldo; anulación | RF13 |
| Seña anticipada (versión 1.1) | Cada complejo pide un porcentaje por adelantado; el cliente lo paga y avisa con el número de operación; el encargado lo registra y confirma; si vence sin pagar, la reserva se cancela sola | RF23 (adaptado) |
| Reservas manuales | Para clientes registrados o contactos sin cuenta | RF12 |
| Bloqueos | Por mantenimiento, torneo u otro; rechazo con lista de reservas afectadas | RF17 |
| Administración | Complejos, canchas, horarios y precios con baja lógica; usuarios y roles; búsqueda, filtros y orden en todas las tablas | RF14, RF15, RF16, RF18 |
| Reportes | Ocupación e ingresos por cancha y mapa de ocupación por día y franja horaria | RF20, RF21 |

### 7.1 Actualización en tiempo real

`useCambiosEnVivo` combina dos mecanismos de Supabase Realtime:

- **Cambios de filas** (`postgres_changes`) de `reservas`, `pagos` y `bloqueos`, para el personal y los clientes. Respetan RLS: cada uno recibe solo los cambios de lo que puede ver.
- **Aviso público por cancha** (Realtime Broadcast, canal `turnos:<id>`), que envía la base con el disparador `avisar_cambio_de_turnos`. Lo usa el calendario, porque los visitantes no pueden leer reservas. El aviso no lleva datos personales: solo dice que esa cancha cambió.

Al recibir un aviso, la pantalla vuelve a pedir los datos sin parpadear (recarga silenciosa). Si el canal se corta, una consulta periódica actúa de respaldo. En la última corrida de pruebas, los cambios aparecieron en otras pantallas en 0,8 a 1,8 segundos (RNF06 pide menos de 5).

## 8. Instalación, configuración y ejecución

### 8.1 Requisitos

- Node.js 22.12 o superior y npm.
- Una cuenta en [supabase.com](https://supabase.com) (alcanza el plan gratuito).
- Un navegador actualizado (Chrome, Firefox, Safari o Edge).

### 8.2 Base de datos

1. En Supabase, crear un proyecto (*New project*), por ejemplo `canchaya`, región *South America (São Paulo)*.
2. En *SQL Editor*, ejecutar `supabase/entrega/canchaya_1_base.sql` (une 01, 02, 03 y 09) y después `canchaya_2_datos_demo.sql`, reemplazando antes la contraseña de las cuentas de prueba en la línea marcada con ▶. Con eso alcanza: los pasos 3 y 4 son la alternativa por partes.
   Por partes: ejecutar en orden `01_esquema.sql`, `02_reglas_de_negocio.sql`, `03_seguridad_rls.sql` y `09_senas_y_cuentas.sql`.
3. Crear las cuentas de prueba: copiar `.env.scripts.example` como `.env.scripts`, completar la URL del proyecto, la **clave secreta** y una contraseña para las cuentas, y ejecutar `npm run crear-cuentas`. (También se pueden crear a mano en *Authentication › Users*.)
4. Ejecutar `supabase/04_datos_prueba.sql` para cargar complejos, canchas, horarios, reservas, pagos y bloqueos con fechas a partir de hoy.
5. Comprobar con `06_pruebas_seguridad.sql` («72 de 72»), `07_pruebas_integracion.sql` («36 de 36»), `10_pruebas_senas.sql` («29 de 29») y, al final, `08_verificacion_integridad.sql` («25 de 25»).
6. En *Authentication › Sign In / Providers › Email*, desactivar *Confirm email* si no hay un servidor de correo propio (ver 8.6).
7. En *Authentication › URL Configuration*, poner como *Site URL* la dirección de la app y agregar `<dirección>/restablecer-clave` en *Redirect URLs*.

### 8.3 Aplicación

```bash
git clone <repositorio> canchaya-web && cd canchaya-web
npm install                     # instala Vue, Vue Router, Supabase, Vite y las herramientas de prueba
cp .env.example .env.local      # completar VITE_SUPABASE_URL y VITE_SUPABASE_PUBLISHABLE_KEY
npm run dev                     # abre la app en http://localhost:5173
```

`VITE_SUPABASE_PUBLISHABLE_KEY` es la clave **pública** (Supabase › *Project Settings* › *API Keys*), que respeta RLS. La clave secreta nunca va en la app ni en el repositorio: `.env.local` y `.env.scripts` están en `.gitignore`. Si falta `.env.local`, la app abre igual y muestra un aviso en lugar de fallar.

### 8.4 Pruebas y versión de producción

| Comando | Qué hace |
| --- | --- |
| `npm test` | 38 pruebas de servicios, utilidades y composables con un cliente de Supabase falso (no necesita conexión). |
| `npm run e2e` | 19 casos de punta a punta en Chromium contra la base real (necesita la app corriendo y `CLAVE_CUENTAS_PRUEBA`). |
| `npm run formularios` | 17 casos de formularios con datos inválidos. |
| `npm run calidad` | Accesibilidad (axe-core) en 15 pantallas, diseño adaptable en 5 anchos, rendimiento, manejo de errores sin conexión y uso con teclado. |
| `npm run build` | Genera la versión de producción en `dist/`. |
| `npm run preview` | Sirve `dist/` para revisarla antes de publicar. |

Para las pruebas en el navegador hace falta Playwright con Chromium: `npx playwright install chromium` (una sola vez).

### 8.5 Publicación

`dist/` es un sitio estático: se puede publicar en Netlify, Vercel o cualquier hosting estático, configurando las dos variables `VITE_SUPABASE_…` en el panel del servicio y una regla para que todas las rutas sirvan `index.html` (la app usa el historial del navegador). Después hay que agregar la dirección publicada en *Site URL* y *Redirect URLs* de Supabase Auth.

### 8.6 Problemas frecuentes

| Síntoma | Causa y solución |
| --- | --- |
| Aviso «Falta conectar la base de datos» arriba de todo | No existe `.env.local` o le falta una variable. Copiarlo de `.env.example` y reiniciar `npm run dev`. |
| «Correo o contraseña incorrectos» con una cuenta de prueba | La cuenta no se creó en Auth o la contraseña es otra. Volver a ejecutar el script de cuentas. |
| El catálogo aparece vacío | Faltó ejecutar `04_datos_prueba.sql`, o se ejecutó antes de crear las cuentas. |
| El enlace para restablecer la contraseña abre otra dirección | Falta la dirección en *Redirect URLs* de Supabase Auth. |
| No llega el correo de recuperación | El servidor de correo gratuito de Supabase solo envía a los miembros del proyecto (y 2 por hora). Usar **Restablecer contraseña** desde Usuarios, o configurar un servidor de correo propio en *Authentication › SMTP*. |
| `06_pruebas_seguridad.sql` falla en pruebas de fechas | Los datos de prueba se cargaron hace más de un día: volver a ejecutar `04_datos_prueba.sql`. |
