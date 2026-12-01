-- =====================================================================
-- CanchaYa · Versión 1.1 · Script de entrega 2 de 2: datos ficticios
-- ---------------------------------------------------------------------
-- Carga datos de demostración después de canchaya_1_base.sql:
--   · 9 cuentas de prueba en Supabase Auth (1 administradora, 2 encargados,
--     5 clientes y 1 cuenta desactivada), ya confirmadas
--   · 3 complejos, 10 canchas, 66 horarios, 23 reservas, 15 pagos y
--     4 bloqueos, con fechas calculadas a partir del día en que se ejecuta
--   · El Potrero pide una seña del 30 % (alias de prueba: no transferir)
--
-- ANTES DE EJECUTARLO: reemplazá, en la línea marcada con ▶, el texto
-- ESCRIBI-ACA-LA-CONTRASEÑA por la contraseña que van a usar las cuentas
-- de prueba (8 o más caracteres). La contraseña no queda guardada en
-- ningún archivo: Supabase Auth la guarda cifrada.
--
-- Se puede volver a ejecutar para volver a los datos iniciales: las
-- cuentas que ya existen no se tocan y los datos se recargan.
-- (Alternativa sin este paso: crear las cuentas con
-- scripts/crear-cuentas-prueba.mjs y ejecutar 04_datos_prueba.sql.)
-- =====================================================================

-- ▶ Contraseña de las cuentas de prueba:
select set_config('canchaya.clave_demo', 'ESCRIBI-ACA-LA-CONTRASEÑA', false);

-- ---------------------------------------------------------------------
-- A. Cuentas de prueba en Supabase Auth
-- ---------------------------------------------------------------------
-- Al insertar en auth.users, el disparador al_crear_usuario crea cada
-- perfil con rol Cliente; la parte B asigna roles y complejos.
do $$
declare
  v_clave text := current_setting('canchaya.clave_demo', true);
  v_id uuid;
  c record;
begin
  if v_clave is null or v_clave = 'ESCRIBI-ACA-LA-CONTRASEÑA' or char_length(v_clave) < 8 then
    raise exception 'Falta la contraseña de las cuentas de prueba: reemplazá ESCRIBI-ACA-LA-CONTRASEÑA (línea marcada con ▶) por una de 8 o más caracteres y volvé a ejecutar.';
  end if;
  for c in
    select * from (values
      ('admin@canchaya.com', 'Laura Méndez', '11 4000-1000'),
      ('diego@elpotrero.com', 'Diego Ramírez', '11 4777-2031'),
      ('sofia@clubnorte.com', 'Sofía Gómez', '11 4701-5567'),
      ('martina@correo.com', 'Martina García', '11 5555-0142'),
      ('juan.perez@correo.com', 'Juan Pérez', '11 6123-4567'),
      ('lucas.f@correo.com', 'Lucas Fernández', '11 3344-5566'),
      ('ana.ruiz@correo.com', 'Ana Ruiz', '11 2233-7788'),
      ('tomas.acosta@correo.com', 'Tomás Acosta', '11 4455-6677'),
      ('carlos.medina@correo.com', 'Carlos Medina', '11 7788-9900')
    ) as t(correo, nombre, telefono)
  loop
    if exists (select 1 from auth.users where email = c.correo) then
      continue;
    end if;
    v_id := gen_random_uuid();
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change,
      email_change_token_current, phone_change, phone_change_token, reauthentication_token)
    values (
      '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', c.correo,
      extensions.crypt(v_clave, extensions.gen_salt('bf')), now(),
      '{"provider": "email", "providers": ["email"]}'::jsonb,
      jsonb_build_object('nombre', c.nombre, 'telefono', c.telefono), now(), now(),
      '', '', '', '', '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text,
            jsonb_build_object('sub', v_id::text, 'email', c.correo, 'email_verified', true),
            'email', now(), now(), now());
  end loop;
end $$;

-- La contraseña no queda en la sesión
select set_config('canchaya.clave_demo', '', false);

-- ---------------------------------------------------------------------
-- B. Datos de demostración (04_datos_prueba.sql, sin cambios)
-- ---------------------------------------------------------------------

-- =====================================================================
-- CanchaYa · Script 04: datos de prueba (requiere 01, 02, 03 y 09)
-- ---------------------------------------------------------------------
-- Datos ficticios, coherentes con las relaciones y restricciones:
-- 3 complejos, 10 canchas, 66 horarios, 23 reservas, 15 pagos y
-- 4 bloqueos. Son los mismos de la Etapa 5, con las fechas calculadas
-- a partir del día en que se ejecuta el script.
--
-- ANTES de ejecutarlo tienen que existir las 9 cuentas de prueba en
-- Authentication (ver supabase/README.md, paso 3). Este script NO crea
-- contraseñas: solo completa los perfiles que Supabase Auth ya creó.
--
-- Se puede volver a ejecutar: borra los datos de prueba anteriores y los
-- vuelve a cargar (las cuentas de Auth no se tocan).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Ayudas temporales (solo existen durante esta sesión)
-- ---------------------------------------------------------------------
-- Id de una cuenta a partir de su correo
create or replace function pg_temp.usuario(p_correo text) returns uuid
language plpgsql as $$
declare v uuid;
begin
  select id into v from public.perfiles where correo = p_correo;
  if v is null then
    raise exception 'Falta la cuenta % en Authentication. Creala antes de cargar los datos de prueba (ver supabase/README.md).', p_correo;
  end if;
  return v;
end $$;

-- Fecha y hora de Argentina "dentro de N días a las HH:MM" (N puede ser negativo)
create or replace function pg_temp.en_dia(p_dias int, p_hora time) returns timestamptz
language sql as $$
  select (((now() at time zone 'America/Argentina/Buenos_Aires')::date + p_dias) + p_hora)
         at time zone 'America/Argentina/Buenos_Aires'
$$;

-- Igual, pero si cae domingo pasa al lunes (Club Norte cierra los domingos)
create or replace function pg_temp.en_dia_habil(p_dias int, p_hora time) returns timestamptz
language sql as $$
  select pg_temp.en_dia(
    p_dias + case when extract(isodow from (now() at time zone 'America/Argentina/Buenos_Aires')::date + p_dias) = 7 then 1 else 0 end,
    p_hora)
$$;

-- Estado coherente con la hora: si el turno ya empezó, el estado "pasado"
create or replace function pg_temp.segun_hora(p_inicio timestamptz, p_futuro text, p_pasado text)
returns public.estado_reserva
language sql as $$
  select (case when p_inicio <= now() then p_pasado else p_futuro end)::public.estado_reserva
$$;

-- ---------------------------------------------------------------------
-- 0. Limpieza de una carga anterior
-- ---------------------------------------------------------------------
update public.perfiles set rol = 'cliente', complejo_id = null where complejo_id is not null;
delete from public.pagos;
delete from public.reservas;
delete from public.bloqueos;
delete from public.horarios_disponibles;
delete from public.canchas;
delete from public.complejos;

-- ---------------------------------------------------------------------
-- 1. Complejos
-- ---------------------------------------------------------------------
insert into public.complejos (id, nombre, direccion, telefono, correo) values
  ('c0000000-0000-4000-8000-000000000001', 'El Potrero',        'Av. Corrientes 5200, Villa Crespo',  '11 4777-2030', 'contacto@elpotrero.com'),
  ('c0000000-0000-4000-8000-000000000002', 'Club Norte',        'Av. del Libertador 7400, Núñez',      '11 4701-5566', 'reservas@clubnorte.com'),
  ('c0000000-0000-4000-8000-000000000003', 'Polideportivo Sur', 'Av. Caseros 3100, Parque Patricios', '11 4911-8800', null);

-- ---------------------------------------------------------------------
-- 2. Perfiles: nombre, teléfono, rol y complejo de las cuentas de prueba
-- ---------------------------------------------------------------------
update public.perfiles p set nombre = d.nombre, telefono = d.telefono, rol = d.rol::public.rol_usuario,
       complejo_id = d.complejo::uuid, activo = d.activo
  from (values
    ('admin@canchaya.com',       'Laura Méndez',    '11 4000-1000', 'administrador', null,                                   true),
    ('diego@elpotrero.com',      'Diego Ramírez',   '11 4777-2031', 'encargado',     'c0000000-0000-4000-8000-000000000001', true),
    ('sofia@clubnorte.com',      'Sofía Gómez',     '11 4701-5567', 'encargado',     'c0000000-0000-4000-8000-000000000002', true),
    ('martina@correo.com',       'Martina García',  '11 5555-0142', 'cliente',       null,                                   true),
    ('juan.perez@correo.com',    'Juan Pérez',      '11 6123-4567', 'cliente',       null,                                   true),
    ('lucas.f@correo.com',       'Lucas Fernández', '11 3344-5566', 'cliente',       null,                                   true),
    ('ana.ruiz@correo.com',      'Ana Ruiz',        '11 2233-7788', 'cliente',       null,                                   true),
    ('tomas.acosta@correo.com',  'Tomás Acosta',    '11 4455-6677', 'cliente',       null,                                   true),
    ('carlos.medina@correo.com', 'Carlos Medina',   '11 7788-9900', 'cliente',       null,                                   false)
  ) as d(correo, nombre, telefono, rol, complejo, activo)
 where p.correo = d.correo;

-- Comprueba que estén las 9 cuentas (si falta alguna, se detiene acá)
select count(pg_temp.usuario(c)) as cuentas_encontradas from unnest(array[
  'admin@canchaya.com', 'diego@elpotrero.com', 'sofia@clubnorte.com', 'martina@correo.com',
  'juan.perez@correo.com', 'lucas.f@correo.com', 'ana.ruiz@correo.com', 'tomas.acosta@correo.com',
  'carlos.medina@correo.com']) as c;

-- ---------------------------------------------------------------------
-- 3. Canchas
-- ---------------------------------------------------------------------
insert into public.canchas (id, complejo_id, nombre, deporte, tipo_piso, precio_hora, techada, descripcion, activa) values
  ('ca000000-0000-4000-8000-000000000011', 'c0000000-0000-4000-8000-000000000001', 'Fútbol 5 – Cancha 1', 'Fútbol 5', 'Sintético',         20000, true,  'Césped sintético de última generación, iluminación LED y vestuarios con duchas.', true),
  ('ca000000-0000-4000-8000-000000000012', 'c0000000-0000-4000-8000-000000000001', 'Fútbol 5 – Cancha 2', 'Fútbol 5', 'Sintético',         20000, false, 'Cancha al aire libre con red perimetral alta.', true),
  ('ca000000-0000-4000-8000-000000000013', 'c0000000-0000-4000-8000-000000000001', 'Fútbol 7 – Cancha 3', 'Fútbol 7', 'Sintético',         28000, false, 'La más grande del complejo, ideal para torneos.', true),
  ('ca000000-0000-4000-8000-000000000014', 'c0000000-0000-4000-8000-000000000001', 'Pádel 1',             'Pádel',    'Sintético',         16000, true,  'Paredes de vidrio y préstamo de paletas sin cargo.', true),
  ('ca000000-0000-4000-8000-000000000021', 'c0000000-0000-4000-8000-000000000002', 'Pádel – Cancha Azul', 'Pádel',    'Cemento',           16000, false, 'Cancha de cemento con iluminación nocturna.', true),
  ('ca000000-0000-4000-8000-000000000022', 'c0000000-0000-4000-8000-000000000002', 'Pádel – Cancha Verde','Pádel',    'Sintético',         18000, true,  'Techada y climatizada.', true),
  ('ca000000-0000-4000-8000-000000000023', 'c0000000-0000-4000-8000-000000000002', 'Tenis – Cancha 2',    'Tenis',    'Polvo de ladrillo', 14000, false, 'Polvo de ladrillo con riego diario.', true),
  ('ca000000-0000-4000-8000-000000000024', 'c0000000-0000-4000-8000-000000000002', 'Tenis – Cancha 1',    'Tenis',    'Polvo de ladrillo', 14000, false, 'En refacción hasta fin de mes.', false),
  ('ca000000-0000-4000-8000-000000000031', 'c0000000-0000-4000-8000-000000000003', 'Fútbol 5 – Cancha A', 'Fútbol 5', 'Sintético',         18000, false, 'Estacionamiento propio y buffet.', true),
  ('ca000000-0000-4000-8000-000000000032', 'c0000000-0000-4000-8000-000000000003', 'Fútbol 8 – Cancha B', 'Fútbol 8', 'Sintético',         30000, false, 'Arcos reglamentarios y tribuna.', true);

-- ---------------------------------------------------------------------
-- 4. Horarios de apertura (66 filas)
--    El Potrero: lunes a sábado 9 a 23, domingo 10 a 22
--    Club Norte: lunes a viernes 8 a 22, sábado 8 a 20, domingo cerrado
--    Polideportivo Sur: todos los días 10 a 23
-- ---------------------------------------------------------------------
insert into public.horarios_disponibles (cancha_id, dia_semana, hora_apertura, hora_cierre)
select c.id, d.dia,
       case when k = 1 and d.dia = 7 then '10:00' when k = 1 then '09:00' when k = 2 then '08:00' else '10:00' end::time,
       case when k = 1 and d.dia = 7 then '22:00' when k = 1 then '23:00'
            when k = 2 and d.dia = 6 then '20:00' when k = 2 then '22:00' else '23:00' end::time
  from public.canchas c
  cross join generate_series(1, 7) as d(dia)
  cross join lateral (select right(c.complejo_id::text, 1)::int as k) x
 where not (k = 2 and d.dia = 7);

-- ---------------------------------------------------------------------
-- 5. Bloqueos (antes que las reservas, como en la realidad)
-- ---------------------------------------------------------------------
insert into public.bloqueos (id, cancha_id, inicio, fin, motivo, detalle, creado_por, creado_en) values
  ('b0000000-0000-4000-8000-000000000001', 'ca000000-0000-4000-8000-000000000013', pg_temp.en_dia(0, '18:00'),        pg_temp.en_dia(0, '21:00'),        'mantenimiento', 'Cambio de red',                     pg_temp.usuario('diego@elpotrero.com'), pg_temp.en_dia(-2, '11:00')),
  ('b0000000-0000-4000-8000-000000000002', 'ca000000-0000-4000-8000-000000000011', pg_temp.en_dia(2, '20:00'),        pg_temp.en_dia(2, '22:00'),        'torneo',        'Fecha de la liga barrial',          pg_temp.usuario('diego@elpotrero.com'), pg_temp.en_dia(-1, '16:30')),
  ('b0000000-0000-4000-8000-000000000003', 'ca000000-0000-4000-8000-000000000021', pg_temp.en_dia_habil(3, '09:00'),  pg_temp.en_dia_habil(3, '13:00'),  'torneo',        'Torneo interno de pádel',           pg_temp.usuario('sofia@clubnorte.com'), pg_temp.en_dia(-1, '10:00')),
  ('b0000000-0000-4000-8000-000000000004', 'ca000000-0000-4000-8000-000000000032', pg_temp.en_dia(-4, '10:00'),       pg_temp.en_dia(-4, '14:00'),       'otro',          'Evento de la escuelita de fútbol',  pg_temp.usuario('admin@canchaya.com'),  pg_temp.en_dia(-9, '09:00'));

-- ---------------------------------------------------------------------
-- 6. Reservas (23). El precio_total lo calcula el disparador (RN03).
-- ---------------------------------------------------------------------
insert into public.reservas (id, cancha_id, cliente_id, nombre_contacto, telefono_contacto, inicio, fin, estado,
                             precio_total, creada_por, creada_en, cancelada_en, motivo_cancelacion, observaciones)
select ('e0000000-0000-4000-8000-0000000000' || lpad(n::text, 2, '0'))::uuid,
       ('ca000000-0000-4000-8000-0000000000' || cancha)::uuid,
       case when cliente is null then null else pg_temp.usuario(cliente) end,
       contacto, telefono, ini, fin,
       pg_temp.segun_hora(ini, futuro, pasado),
       1, -- se reemplaza por precio por hora × duración
       pg_temp.usuario(cargada_por),
       pg_temp.en_dia(least(dia, 0) - 2, '10:15'),
       case when pasado = 'cancelada' then pg_temp.en_dia(dia - 1, '09:40') end,
       case when pasado = 'cancelada' then 'No llegábamos a juntar jugadores.' end,
       obs
  from (values
    -- Hoy, El Potrero (agenda de Diego)
    ( 1, 0, '11', '17:00', '18:00', 'juan.perez@correo.com',   null, null, 'confirmada', 'completada', 'juan.perez@correo.com',   null, false),
    ( 2, 0, '11', '18:00', '19:00', null, 'Grupo Bermúdez', '11 4123-9988', 'confirmada', 'ausente',  'diego@elpotrero.com',     null, false),
    ( 3, 0, '11', '19:00', '20:30', 'martina@correo.com',      null, null, 'confirmada', 'completada', 'martina@correo.com',      null, false),
    ( 4, 0, '11', '21:00', '22:00', 'lucas.f@correo.com',      null, null, 'pendiente',  'completada', 'lucas.f@correo.com',      null, false),
    ( 5, 0, '12', '17:00', '18:30', 'tomas.acosta@correo.com', null, null, 'confirmada', 'completada', 'tomas.acosta@correo.com', null, false),
    ( 6, 0, '12', '19:00', '20:00', 'ana.ruiz@correo.com',     null, null, 'pendiente',  'completada', 'ana.ruiz@correo.com',     null, false),
    ( 7, 0, '12', '20:30', '22:00', null, 'Liga Barrial',   '11 4987-1122', 'confirmada', 'completada', 'diego@elpotrero.com', 'Traen pelota propia. Piden pecheras.', false),
    ( 8, 0, '13', '21:00', '22:00', null, 'Equipo Los Pibes','11 3456-7788','confirmada', 'completada', 'diego@elpotrero.com',     null, false),
    ( 9, 0, '14', '17:30', '19:00', null, 'Paula y Nico',   '11 2345-6789', 'confirmada', 'completada', 'diego@elpotrero.com',     null, false),
    (10, 0, '14', '19:00', '20:30', null, 'Federico Sosa',  '11 6677-8899', 'confirmada', 'completada', 'diego@elpotrero.com',     null, false),
    (11, 0, '14', '21:00', '22:00', null, 'Gimena López',   '11 5566-7788', 'pendiente',  'completada', 'diego@elpotrero.com',     null, false),
    -- Próximos días
    (12, 1, '11', '18:00', '19:30', 'martina@correo.com',      null, null, 'pendiente',  'pendiente',  'martina@correo.com',      null, false),
    (13, 1, '12', '19:00', '20:00', 'juan.perez@correo.com',   null, null, 'confirmada', 'confirmada', 'juan.perez@correo.com',   null, false),
    (14, 1, '21', '10:00', '11:30', 'ana.ruiz@correo.com',     null, null, 'confirmada', 'confirmada', 'ana.ruiz@correo.com',     null, true),
    (15, 2, '23', '17:00', '18:00', 'martina@correo.com',      null, null, 'confirmada', 'confirmada', 'martina@correo.com',      null, true),
    (16, 2, '31', '20:00', '21:00', 'lucas.f@correo.com',      null, null, 'pendiente',  'pendiente',  'lucas.f@correo.com',      null, false),
    (17, 5, '13', '20:00', '21:30', 'tomas.acosta@correo.com', null, null, 'pendiente',  'pendiente',  'tomas.acosta@correo.com', null, false),
    -- Historial
    (18, -3,  '11', '19:00', '20:00', 'martina@correo.com',    null, null, 'completada', 'completada', 'martina@correo.com',      null, false),
    (19, -7,  '21', '18:00', '19:30', 'martina@correo.com',    null, null, 'cancelada',  'cancelada',  'martina@correo.com',      null, true),
    (20, -10, '12', '20:00', '21:00', 'martina@correo.com',    null, null, 'ausente',    'ausente',    'martina@correo.com',      null, false),
    (21, -2,  '31', '21:00', '22:00', 'juan.perez@correo.com', null, null, 'completada', 'completada', 'juan.perez@correo.com',   null, false),
    (22, -1,  '11', '20:00', '21:00', 'ana.ruiz@correo.com',   null, null, 'completada', 'completada', 'ana.ruiz@correo.com',     null, false),
    (23, -1,  '13', '19:00', '20:30', null, 'Club Atlético Vecinal', '11 4567-1234', 'completada', 'completada', 'diego@elpotrero.com', null, false)
  ) as f(n, dia, cancha, desde, hasta, cliente, contacto, telefono, futuro, pasado, cargada_por, obs, norte)
  cross join lateral (
    select case when f.norte then pg_temp.en_dia_habil(f.dia, f.desde::time) else pg_temp.en_dia(f.dia, f.desde::time) end as ini,
           case when f.norte then pg_temp.en_dia_habil(f.dia, f.hasta::time) else pg_temp.en_dia(f.dia, f.hasta::time) end as fin
  ) t;

-- ---------------------------------------------------------------------
-- 7. Pagos (15). El disparador controla que no superen el saldo (RN06).
-- ---------------------------------------------------------------------
insert into public.pagos (id, reserva_id, tipo, monto, metodo, fecha, comprobante, registrado_por)
select ('f0000000-0000-4000-8000-0000000000' || lpad(n::text, 2, '0'))::uuid,
       ('e0000000-0000-4000-8000-0000000000' || lpad(reserva::text, 2, '0'))::uuid,
       tipo::public.tipo_pago, monto, metodo::public.metodo_pago,
       least(pg_temp.en_dia(dia, '12:00'), now()), comprobante, pg_temp.usuario(por)
  from (values
    ( 1,  1, 'pago', 20000, 'efectivo',        0, null,        'diego@elpotrero.com'),
    ( 2,  3, 'sena', 10000, 'transferencia',  -1, 'MP-58213',  'diego@elpotrero.com'),
    ( 3,  5, 'pago', 30000, 'efectivo',        0, null,        'diego@elpotrero.com'),
    ( 4,  7, 'pago', 30000, 'transferencia',  -1, 'BNA-77120', 'diego@elpotrero.com'),
    ( 5,  8, 'sena', 16000, 'mercado_pago',   -1, 'MP-58977',  'diego@elpotrero.com'),
    ( 6,  9, 'pago', 24000, 'efectivo',        0, null,        'diego@elpotrero.com'),
    ( 7, 10, 'sena', 16000, 'efectivo',       -2, null,        'diego@elpotrero.com'),
    ( 8, 14, 'sena',  8000, 'transferencia',   0, 'MP-60011',  'sofia@clubnorte.com'),
    ( 9, 15, 'sena',  7000, 'transferencia',   0, 'MP-60104',  'sofia@clubnorte.com'),
    (10, 18, 'pago', 20000, 'efectivo',       -3, null,        'diego@elpotrero.com'),
    (11, 20, 'sena', 10000, 'transferencia', -11, 'MP-51002',  'diego@elpotrero.com'),
    (12, 21, 'pago', 18000, 'tarjeta',        -2, null,        'admin@canchaya.com'),
    (13, 22, 'pago', 20000, 'transferencia',  -1, 'BNA-77001', 'diego@elpotrero.com'),
    (14, 23, 'sena', 20000, 'efectivo',       -3, null,        'diego@elpotrero.com'),
    (15, 23, 'pago', 22000, 'efectivo',       -1, null,        'diego@elpotrero.com')
  ) as f(n, reserva, tipo, monto, metodo, dia, comprobante, por);

-- ---------------------------------------------------------------------
-- Seña anticipada (script 09): El Potrero pide el 30 % del turno a
-- quien reserva en línea, a pagar dentro de 2 horas. Los otros dos
-- complejos no piden seña. El alias es de prueba: no transferir.
-- ---------------------------------------------------------------------
update public.complejos
   set sena_porcentaje = case when id = 'c0000000-0000-4000-8000-000000000001' then 30 else 0 end,
       sena_plazo_min = 120,
       pago_alias = case when id = 'c0000000-0000-4000-8000-000000000001' then 'ALIAS.DE.PRUEBA' end,
       pago_titular = case when id = 'c0000000-0000-4000-8000-000000000001' then 'El Potrero (datos de prueba)' end,
       pago_link = null
 where id in ('c0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000003');

-- ---------------------------------------------------------------------
-- Resumen de lo cargado
-- ---------------------------------------------------------------------
select 'complejos' as tabla, count(*) as filas from public.complejos
union all select 'perfiles', count(*) from public.perfiles
union all select 'canchas', count(*) from public.canchas
union all select 'horarios_disponibles', count(*) from public.horarios_disponibles
union all select 'bloqueos', count(*) from public.bloqueos
union all select 'reservas', count(*) from public.reservas
union all select 'pagos', count(*) from public.pagos;
