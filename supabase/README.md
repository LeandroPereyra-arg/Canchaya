# Base de datos de CanchaYa en Supabase

Scripts SQL para reproducir la base de datos desde cero. Se ejecutan en orden en el **SQL Editor** del proyecto de Supabase.

| Script | Qué hace | Cuándo |
| --- | --- | --- |
| `01_esquema.sql` | Tipos, 7 tablas, claves primarias y foráneas, restricciones e índices | Una vez |
| `02_reglas_de_negocio.sql` | Disparadores con las reglas RN01 a RN12, vista `reservas_detalle`, funciones que llama la app y aviso público de cambios de turnos (Realtime Broadcast) | Una vez |
| `03_seguridad_rls.sql` | Permisos, políticas de Row Level Security por rol y tablas publicadas en Realtime | Una vez |
| `04_datos_prueba.sql` | Complejos, canchas, horarios, reservas, pagos y bloqueos de prueba | Cuando se quiera volver a los datos iniciales |
| `05_consultas_prueba.sql` | Consultas de selección, inserción, actualización y eliminación con JOIN | Para comprobar la base |
| `06_pruebas_seguridad.sql` | 72 pruebas automáticas de reglas y permisos, como cada tipo de usuario | Después de cada cambio |
| `07_pruebas_integracion.sql` | 3 procesos completos en 36 pasos (reserva, bloqueo, gestión), con el usuario de cada paso | Después de cada cambio |
| `08_verificacion_integridad.sql` | 25 controles de integridad sobre los datos guardados: relaciones, duplicados, superposiciones, saldos, señas, RLS y permisos | Después de cada corrida de pruebas o antes de entregar |
| `09_senas_y_cuentas.sql` | Versión 1.1: seña anticipada (configuración por complejo, cálculo, aviso del cliente y vencimiento con **pg_cron** cada minuto), métodos Mercado Pago y tarjeta, y `admin_restablecer_clave` | Una vez, después de `03` |
| `10_pruebas_senas.sql` | 29 pruebas de la seña, los métodos de pago y el restablecimiento de contraseñas | Después de cada cambio |


## Instalación rápida (entrega)

En `entrega/` están los mismos scripts listos para un proyecto vacío, en dos ejecuciones del *SQL Editor*:

| Archivo | Qué hace |
| --- | --- |
| `entrega/canchaya_1_base.sql` | Une `01`, `02`, `03` y `09`: tablas, relaciones, restricciones, reglas de negocio, funciones, Row Level Security, Realtime y la seña anticipada. |
| `entrega/canchaya_2_datos_demo.sql` | Crea las 9 cuentas de prueba en Supabase Auth (con la contraseña que se escribe en la línea marcada con ▶; si no se cambia, el script se detiene) y carga los datos de `04`. |

Se verificó en el proyecto real (versión 1.1, 01/12/2026): con la base vacía, las dos ejecuciones dejan 9 cuentas, 3 complejos, 10 canchas, 66 horarios, 23 reservas, 15 pagos y 4 bloqueos, y las cuentas pueden iniciar sesión.

## Puesta en marcha

1. **Crear el proyecto.** En [supabase.com](https://supabase.com) › *New project*, con el nombre `canchaya`, región *South America (São Paulo)* y una contraseña de base de datos que se guarda en un gestor de contraseñas (no se usa en la app).
2. **Crear la estructura.** En *SQL Editor* › *New query*, pegar y ejecutar `01_esquema.sql`, después `02_reglas_de_negocio.sql` y después `03_seguridad_rls.sql`.
3. **Crear las 9 cuentas de prueba.** Hay dos formas:
   - Con el script del proyecto (recomendado): copiar `.env.scripts.example` como `.env.scripts`, completar la URL, la clave secreta y una contraseña para las cuentas, y ejecutar `node --env-file=.env.scripts scripts/crear-cuentas-prueba.mjs` (Node 20.6 o superior).
   - A mano: *Authentication* › *Users* › *Add user* › *Create new user*, con *Auto Confirm User* marcado, para cada correo de la tabla de abajo.
4. **Cargar los datos de prueba.** Ejecutar `04_datos_prueba.sql`. Completa nombre, teléfono, rol y complejo de cada cuenta y carga el resto de los datos con fechas a partir de hoy.
5. **Probar.** Ejecutar `06_pruebas_seguridad.sql` (tiene que decir «72 de 72 pruebas correctas»), `07_pruebas_integracion.sql` («36 de 36 pasos correctos») y `08_verificacion_integridad.sql` («23 de 23 controles correctos»). Se pueden repetir: deshacen o borran lo que crean, y el 08 solo consulta.
6. **Configurar la autenticación.** En *Authentication* › *URL Configuration*, *Site URL* = `http://localhost:5173` y, en *Redirect URLs*, agregar `http://localhost:5173/restablecer-clave` (para el enlace de recuperación de contraseña).

| Cuenta | Rol | Complejo |
| --- | --- | --- |
| admin@canchaya.com | Administrador | — |
| diego@elpotrero.com | Encargado | El Potrero |
| sofia@clubnorte.com | Encargado | Club Norte |
| martina@correo.com, juan.perez@correo.com, lucas.f@correo.com, ana.ruiz@correo.com, tomas.acosta@correo.com | Cliente | — |
| carlos.medina@correo.com | Cliente (cuenta desactivada) | — |

## Seguridad

- La app usa solo la **clave pública** (*publishable* o *anon*), que respeta Row Level Security.
- La **clave secreta** (*secret* o *service_role*) saltea RLS: se usa únicamente en `scripts/crear-cuentas-prueba.mjs`, desde `.env.scripts`, que no se sube al repositorio.
- Ninguna contraseña está escrita en el código ni en estos scripts.

## Actualización en tiempo real

- **Personal y clientes con sesión:** las tablas `reservas`, `pagos` y `bloqueos` están publicadas en Realtime (`03_seguridad_rls.sql`, sección 3). Cada usuario recibe solo los cambios de las filas que RLS le deja ver.
- **Visitantes:** como no pueden leer reservas, la base avisa por un canal público por cancha (`turnos:<id de la cancha>`) cada vez que cambia una reserva o un bloqueo, con el disparador `avisar_cambio_de_turnos` (`02_reglas_de_negocio.sql`). El aviso lleva solo el id de la cancha, sin datos personales; la app vuelve a pedir los turnos libres. Si Realtime no está disponible, la operación se guarda igual y la app consulta cada 60 s.
