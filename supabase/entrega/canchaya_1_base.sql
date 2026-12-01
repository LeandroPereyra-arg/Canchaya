-- =====================================================================
-- CanchaYa · Versión 1.1 · Script de entrega 1 de 2: base de datos
-- ---------------------------------------------------------------------
-- Crea la base completa en un proyecto de Supabase vacío, en una sola
-- ejecución (SQL Editor › New query › pegar todo › Run):
--
--   Parte 1 (01_esquema.sql)            7 tablas, tipos, claves primarias y
--                                       foráneas, restricciones e índices
--   Parte 2 (02_reglas_de_negocio.sql)  disparadores con las reglas RN01 a
--                                       RN12, vista y funciones de la app,
--                                       aviso de cambios en tiempo real
--   Parte 3 (03_seguridad_rls.sql)      permisos, 34 políticas de Row Level
--                                       Security y tablas en Realtime
--   Parte 4 (09_senas_y_cuentas.sql)    seña anticipada, métodos de pago
--                                       (Mercado Pago y tarjeta), vencimiento
--                                       con pg_cron y restablecer contraseñas
--
-- Es la unión, sin cambios, de los scripts 01, 02, 03 y 09 de la carpeta
-- supabase/. Después se ejecuta canchaya_2_datos_demo.sql.
-- No contiene contraseñas ni claves.
-- =====================================================================




-- #####################################################################
-- PARTE 1: 01_esquema.sql
-- #####################################################################

-- =====================================================================
-- CanchaYa · Etapa 6 · Script 01: esquema de la base de datos
-- ---------------------------------------------------------------------
-- Crea los tipos enumerados, las 7 tablas del modelo relacional, sus
-- claves primarias y foráneas, las restricciones de integridad y los
-- índices. Se ejecuta una sola vez, en el SQL Editor de Supabase, sobre
-- un proyecto vacío. Orden completo: ver supabase/README.md.
-- =====================================================================

-- Extensión necesaria para la restricción de no superposición (RN01):
-- permite combinar "misma cancha" (=) con "rangos que se cruzan" (&&)
-- en un mismo índice GiST.
create extension if not exists btree_gist with schema extensions;

-- ---------------------------------------------------------------------
-- Tipos enumerados: los valores fijos de la Etapa 3
-- ---------------------------------------------------------------------
create type public.rol_usuario    as enum ('cliente', 'encargado', 'administrador');
create type public.estado_reserva as enum ('pendiente', 'confirmada', 'cancelada', 'completada', 'ausente');
create type public.motivo_bloqueo as enum ('mantenimiento', 'torneo', 'otro');
create type public.tipo_pago      as enum ('sena', 'pago');
create type public.metodo_pago    as enum ('efectivo', 'transferencia');
create type public.estado_pago    as enum ('registrado', 'anulado');

-- Teléfono válido: entre 8 y 15 dígitos, admitiendo espacios, guiones,
-- paréntesis y el signo +. Es la misma regla que valida el formulario.
create function public.telefono_valido(t text)
returns boolean
language sql
immutable
as $$
  select t ~ '^[0-9 +()-]+$' and length(regexp_replace(t, '\D', '', 'g')) between 8 and 15
$$;

-- ---------------------------------------------------------------------
-- complejos: lugar físico que agrupa canchas y encargados
-- ---------------------------------------------------------------------
create table public.complejos (
  id         uuid        primary key default gen_random_uuid(),
  nombre     text        not null,
  direccion  text        not null,
  telefono   text        not null,
  correo     text,
  activo     boolean     not null default true,
  creado_en  timestamptz not null default now(),
  constraint complejos_nombre_largo    check (char_length(btrim(nombre)) between 2 and 80),
  constraint complejos_direccion_largo check (char_length(btrim(direccion)) between 5 and 120),
  constraint complejos_telefono_valido check (public.telefono_valido(telefono)),
  constraint complejos_correo_valido   check (correo is null or correo ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$')
);
-- Nombre único sin distinguir mayúsculas
create unique index complejos_nombre_unico on public.complejos (lower(btrim(nombre)));

-- ---------------------------------------------------------------------
-- perfiles: datos de cada cuenta. El id es el de Supabase Auth (1 a 1).
-- El correo y la contraseña los guarda auth.users; el correo se copia
-- acá (lo mantiene un disparador) para que el administrador pueda
-- listar y buscar cuentas sin acceder al esquema auth.
-- ---------------------------------------------------------------------
create table public.perfiles (
  id           uuid        primary key references auth.users (id) on delete cascade,
  nombre       text        not null,
  telefono     text        not null default '',
  correo       text        not null,
  rol          public.rol_usuario not null default 'cliente',
  complejo_id  uuid        references public.complejos (id) on delete restrict,
  activo       boolean     not null default true,
  creado_en    timestamptz not null default now(),
  constraint perfiles_nombre_largo check (char_length(btrim(nombre)) between 3 and 80),
  -- Vacío solo en cuentas creadas desde el panel de Supabase, hasta que se completen
  constraint perfiles_telefono_valido check (telefono = '' or public.telefono_valido(telefono)),
  -- RN12: un encargado está vinculado a un complejo; clientes y administradores, a ninguno
  constraint perfiles_encargado_con_complejo check ((rol = 'encargado') = (complejo_id is not null))
);
-- RN12: correo único
create unique index perfiles_correo_unico on public.perfiles (lower(correo));
create index perfiles_complejo_idx on public.perfiles (complejo_id);

-- ---------------------------------------------------------------------
-- canchas: lo que se reserva
-- ---------------------------------------------------------------------
create table public.canchas (
  id           uuid          primary key default gen_random_uuid(),
  complejo_id  uuid          not null references public.complejos (id) on delete restrict,
  nombre       text          not null,
  deporte      text          not null,
  tipo_piso    text          not null,
  precio_hora  numeric(12,2) not null,
  techada      boolean       not null default false,
  descripcion  text,
  activa       boolean       not null default true,
  creada_en    timestamptz   not null default now(),
  constraint canchas_nombre_largo      check (char_length(btrim(nombre)) between 2 and 60),
  constraint canchas_deporte_largo     check (char_length(btrim(deporte)) between 3 and 30),
  constraint canchas_tipo_piso_largo   check (char_length(btrim(tipo_piso)) between 3 and 30),
  constraint canchas_precio_positivo   check (precio_hora > 0),
  constraint canchas_precio_maximo     check (precio_hora <= 1000000),
  constraint canchas_descripcion_largo check (descripcion is null or char_length(descripcion) <= 300)
);
-- CU03 A3: el nombre no se repite dentro del mismo complejo
create unique index canchas_nombre_unico on public.canchas (complejo_id, lower(btrim(nombre)));

-- ---------------------------------------------------------------------
-- horarios_disponibles: apertura y cierre de cada cancha por día
-- ---------------------------------------------------------------------
create table public.horarios_disponibles (
  id             uuid     primary key default gen_random_uuid(),
  cancha_id      uuid     not null references public.canchas (id) on delete cascade,
  dia_semana     smallint not null,
  hora_apertura  time     not null,
  hora_cierre    time     not null,
  constraint horarios_dia_valido      check (dia_semana between 1 and 7),   -- 1 = lunes … 7 = domingo
  constraint horarios_cierre_posterior check (hora_cierre > hora_apertura),
  constraint horarios_media_hora      check (
    extract(minute from hora_apertura) in (0, 30) and extract(second from hora_apertura) = 0 and
    extract(minute from hora_cierre)   in (0, 30) and extract(second from hora_cierre)   = 0),
  -- Como máximo un horario por cancha y día
  constraint horarios_uno_por_dia unique (cancha_id, dia_semana)
);

-- ---------------------------------------------------------------------
-- bloqueos: franjas en las que una cancha no se puede reservar
-- ---------------------------------------------------------------------
create table public.bloqueos (
  id          uuid        primary key default gen_random_uuid(),
  cancha_id   uuid        not null references public.canchas (id) on delete restrict,
  inicio      timestamptz not null,
  fin         timestamptz not null,
  motivo      public.motivo_bloqueo not null,
  detalle     text,
  creado_por  uuid        not null default auth.uid() references public.perfiles (id) on delete restrict,
  creado_en   timestamptz not null default now(),
  constraint bloqueos_fin_posterior  check (fin > inicio),
  constraint bloqueos_detalle_largo  check (detalle is null or char_length(detalle) <= 200),
  -- RN10: si el motivo es «otro», el detalle es obligatorio
  constraint bloqueos_detalle_si_otro check (motivo <> 'otro' or char_length(btrim(coalesce(detalle, ''))) > 0),
  -- Dos bloqueos de la misma cancha no se cruzan
  constraint bloqueos_sin_superposicion
    exclude using gist (cancha_id with =, tstzrange(inicio, fin, '[)') with &&)
);

-- ---------------------------------------------------------------------
-- reservas: quién ocupa qué cancha, cuándo, en qué estado y a qué precio.
-- Es la entidad intermedia que resuelve la relación muchos a muchos
-- entre clientes y canchas.
-- ---------------------------------------------------------------------
create table public.reservas (
  id                  uuid          primary key default gen_random_uuid(),
  cancha_id           uuid          not null references public.canchas (id) on delete restrict,
  cliente_id          uuid          references public.perfiles (id) on delete restrict,
  nombre_contacto     text,
  telefono_contacto   text,
  inicio              timestamptz   not null,
  fin                 timestamptz   not null,
  estado              public.estado_reserva not null default 'pendiente',
  precio_total        numeric(12,2) not null,
  creada_por          uuid          not null default auth.uid() references public.perfiles (id) on delete restrict,
  creada_en           timestamptz   not null default now(),
  cancelada_en        timestamptz,
  motivo_cancelacion  text,
  observaciones       text,
  constraint reservas_fin_posterior    check (fin > inicio),
  -- RN02: al menos 1 hora, en bloques de 30 minutos
  constraint reservas_duracion_minima  check (fin - inicio >= interval '1 hour'),
  constraint reservas_bloques_30       check (
    extract(epoch from inicio)::bigint % 1800 = 0 and extract(epoch from fin)::bigint % 1800 = 0),
  constraint reservas_precio_positivo  check (precio_total > 0),
  -- RN11: sin cliente registrado, nombre y teléfono del contacto son obligatorios
  constraint reservas_titular          check (
    cliente_id is not null or
    (char_length(btrim(coalesce(nombre_contacto, ''))) >= 3 and public.telefono_valido(coalesce(telefono_contacto, '')))),
  constraint reservas_cancelacion      check ((estado = 'cancelada') = (cancelada_en is not null)),
  constraint reservas_textos_largo     check (
    coalesce(char_length(nombre_contacto), 0) <= 80 and
    coalesce(char_length(motivo_cancelacion), 0) <= 200 and
    coalesce(char_length(observaciones), 0) <= 300),
  -- RN01: dos reservas activas de la misma cancha no se cruzan.
  -- Rango semiabierto [inicio, fin): compartir solo el límite está permitido.
  constraint reservas_sin_superposicion
    exclude using gist (cancha_id with =, tstzrange(inicio, fin, '[)') with &&)
    where (estado in ('pendiente', 'confirmada'))
);
create index reservas_cancha_inicio_idx on public.reservas (cancha_id, inicio);
create index reservas_cliente_idx       on public.reservas (cliente_id);

-- ---------------------------------------------------------------------
-- pagos: señas y pagos de cada reserva
-- ---------------------------------------------------------------------
create table public.pagos (
  id              uuid          primary key default gen_random_uuid(),
  reserva_id      uuid          not null references public.reservas (id) on delete restrict,
  tipo            public.tipo_pago   not null,
  monto           numeric(12,2) not null,
  metodo          public.metodo_pago not null,
  fecha           timestamptz   not null default now(),
  estado          public.estado_pago not null default 'registrado',
  comprobante     text,
  registrado_por  uuid          not null default auth.uid() references public.perfiles (id) on delete restrict,
  constraint pagos_monto_positivo   check (monto > 0),
  constraint pagos_comprobante_largo check (comprobante is null or char_length(comprobante) <= 40)
);
create index pagos_reserva_idx on public.pagos (reserva_id);

comment on table public.perfiles             is 'Datos de cada cuenta de Supabase Auth: rol, complejo y estado.';
comment on table public.complejos            is 'Complejos deportivos. Baja lógica con activo = false.';
comment on table public.canchas              is 'Canchas reservables. Baja lógica con activa = false.';
comment on table public.horarios_disponibles is 'Apertura y cierre de cada cancha por día de la semana (1 = lunes).';
comment on table public.bloqueos             is 'Franjas no reservables (mantenimiento, torneo u otro).';
comment on table public.reservas             is 'Reservas de turnos. Nunca se borran: se cancelan (RN07).';
comment on table public.pagos                is 'Señas y pagos. Nunca se borran: se anulan (RN07).';

-- #####################################################################
-- PARTE 2: 02_reglas_de_negocio.sql
-- #####################################################################

-- =====================================================================
-- CanchaYa · Etapa 6 · Script 02: funciones, disparadores y vistas
-- ---------------------------------------------------------------------
-- Lleva a la base de datos las reglas de negocio de la Etapa 3 que no
-- alcanza con una restricción CHECK: horarios de apertura, plazos,
-- transiciones de estado, saldo de los pagos, etc. Así se cumplen
-- aunque alguien intente saltear la interfaz.
--
-- Convención: cuando la operación la hace un usuario de la aplicación,
-- auth.uid() tiene su id. Cuando la hace el administrador del proyecto
-- desde el SQL Editor (auth.uid() vacío), se permite cargar datos
-- históricos (fechas pasadas, estados finales) para los datos de prueba.
--
-- Los errores se lanzan con mensajes pensados para el usuario final.
-- El campo HINT indica a qué campo del formulario corresponden.
-- Código CY001 = horario ocupado (la interfaz recarga el calendario).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Ayudas generales
-- ---------------------------------------------------------------------

-- Fecha y hora de Argentina (las reglas de horario se piensan en hora local)
create function public.hora_arg(t timestamptz)
returns timestamp
language sql
immutable
as $$ select t at time zone 'America/Argentina/Buenos_Aires' $$;

-- $ 20.000 (formato de importes de la interfaz)
create function public.pesos(n numeric)
returns text
language sql
immutable
as $$ select '$ ' || replace(to_char(n, 'FM999,999,999,990'), ',', '.') $$;

-- ---------------------------------------------------------------------
-- Ayudas de seguridad. Son SECURITY DEFINER para leer perfiles y
-- canchas sin pasar por RLS (si no, las políticas se llamarían a sí
-- mismas). Solo devuelven datos del usuario que hace la consulta.
-- Una cuenta inactiva no tiene rol: no puede hacer nada (RN12).
-- ---------------------------------------------------------------------
create function public.rol_actual()
returns public.rol_usuario
language sql
stable
security definer
set search_path = public
as $$ select rol from perfiles where id = auth.uid() and activo $$;

create function public.complejo_actual()
returns uuid
language sql
stable
security definer
set search_path = public
as $$ select complejo_id from perfiles where id = auth.uid() and activo and rol = 'encargado' $$;

create function public.es_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$ select coalesce(public.rol_actual() = 'administrador', false) $$;

create function public.es_personal()
returns boolean
language sql
stable
security definer
set search_path = public
as $$ select coalesce(public.rol_actual() in ('encargado', 'administrador'), false) $$;

-- ¿El usuario actual administra este complejo? (administrador: todos; encargado: el suyo)
create function public.gestiona_complejo(p_complejo uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$ select public.es_admin() or (p_complejo is not null and p_complejo = public.complejo_actual()) $$;

create function public.gestiona_cancha(p_cancha uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$ select public.gestiona_complejo((select complejo_id from canchas where id = p_cancha)) $$;

-- ¿El usuario actual tiene reservas en esta cancha / este complejo?
-- (un cliente sigue viendo la cancha de su historial aunque se desactive)
create function public.tiene_reserva_en_cancha(p_cancha uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$ select exists (select 1 from reservas where cancha_id = p_cancha and cliente_id = auth.uid()) $$;

create function public.tiene_reserva_en_complejo(p_complejo uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from reservas r join canchas c on c.id = r.cancha_id
    where c.complejo_id = p_complejo and r.cliente_id = auth.uid())
$$;

-- ¿Este perfil es cliente de alguna reserva del complejo del encargado actual?
create function public.es_cliente_de_mi_complejo(p_perfil uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from reservas r join canchas c on c.id = r.cancha_id
    where r.cliente_id = p_perfil and c.complejo_id = public.complejo_actual())
$$;

-- =====================================================================
-- PERFILES
-- =====================================================================

-- Al registrarse una cuenta en Supabase Auth se crea su perfil con rol
-- Cliente (RF01). El rol NUNCA se toma de los datos que manda el
-- navegador: solo el administrador puede cambiarlo.
create function public.crear_perfil_de_usuario()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_nombre text := btrim(coalesce(new.raw_user_meta_data ->> 'nombre', ''));
  v_telefono text := btrim(coalesce(new.raw_user_meta_data ->> 'telefono', ''));
begin
  if char_length(v_nombre) < 3 then
    v_nombre := 'Usuario ' || split_part(new.email, '@', 1);
  end if;
  if v_telefono <> '' and not public.telefono_valido(v_telefono) then
    v_telefono := '';
  end if;
  insert into perfiles (id, nombre, telefono, correo)
  values (new.id, left(v_nombre, 80), v_telefono, lower(new.email));
  return new;
end;
$$;

create trigger al_crear_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil_de_usuario();

-- Si la persona cambia su correo en Supabase Auth, se actualiza la copia
create function public.sincronizar_correo()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update perfiles set correo = lower(new.email) where id = new.id;
  return new;
end;
$$;

create trigger al_cambiar_correo
  after update of email on auth.users
  for each row
  when (old.email is distinct from new.email)
  execute function public.sincronizar_correo();

-- Cada usuario edita su nombre y teléfono; solo el administrador cambia
-- rol, complejo y estado, y no puede quitarse su propio acceso.
create function public.proteger_perfil()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new; -- SQL Editor del proyecto
  end if;
  if new.id <> old.id or new.correo <> old.correo or new.creado_en <> old.creado_en then
    raise exception 'El correo se cambia desde la configuración de la cuenta.';
  end if;
  if (new.rol, new.complejo_id, new.activo) is distinct from (old.rol, old.complejo_id, old.activo) then
    if not public.es_admin() then
      raise exception 'Solo el administrador puede cambiar el rol, el complejo o el estado de una cuenta.';
    end if;
    if old.id = auth.uid() then
      raise exception 'No podés cambiar tu propio rol ni desactivar tu cuenta.';
    end if;
  end if;
  new.nombre := btrim(new.nombre);
  new.telefono := btrim(new.telefono);
  return new;
end;
$$;

create trigger antes_de_modificar_perfil
  before update on public.perfiles
  for each row execute function public.proteger_perfil();

-- =====================================================================
-- COMPLEJOS Y CANCHAS (RN09)
-- =====================================================================

create function public.validar_baja_complejo()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.nombre := btrim(new.nombre);
  if old.activo and not new.activo and exists (
    select 1 from reservas r join canchas c on c.id = r.cancha_id
    where c.complejo_id = new.id and r.estado in ('pendiente', 'confirmada') and r.fin > now()
  ) then
    raise exception 'No se puede dar de baja: el complejo tiene reservas activas futuras. Cancelalas primero.'
      using hint = 'activo';
  end if;
  return new;
end;
$$;

create trigger antes_de_modificar_complejo
  before update on public.complejos
  for each row execute function public.validar_baja_complejo();

create function public.validar_cancha()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.nombre := btrim(new.nombre);
  new.deporte := btrim(new.deporte);
  new.tipo_piso := btrim(new.tipo_piso);
  if tg_op = 'UPDATE' then
    if new.complejo_id <> old.complejo_id and exists (select 1 from reservas where cancha_id = old.id) then
      raise exception 'La cancha ya tiene reservas: no se puede pasar a otro complejo.' using hint = 'complejo_id';
    end if;
    if old.activa and not new.activa and exists (
      select 1 from reservas where cancha_id = new.id and estado in ('pendiente', 'confirmada') and fin > now()
    ) then
      raise exception 'No se puede desactivar: la cancha tiene reservas activas futuras. Cancelalas primero.'
        using hint = 'activa';
    end if;
  end if;
  return new;
end;
$$;

create trigger antes_de_guardar_cancha
  before insert or update on public.canchas
  for each row execute function public.validar_cancha();

-- =====================================================================
-- RESERVAS
-- =====================================================================

-- Alta de una reserva: RN01, RN02, RN03, RN09, RN11
create function public.validar_reserva_nueva()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid    uuid := auth.uid();
  v_rol    public.rol_usuario := public.rol_actual();
  v_cancha canchas%rowtype;
  v_activo boolean;
  v_hor    horarios_disponibles%rowtype;
  v_ini    timestamp := public.hora_arg(new.inicio);
  v_fin    timestamp := public.hora_arg(new.fin);
begin
  -- Quién la carga y en qué estado nace
  if v_uid is not null then
    if v_rol is null then
      raise exception 'Tu cuenta no está habilitada para reservar.' using errcode = '42501';
    end if;
    new.creada_por := v_uid;
    new.creada_en := now();
    if v_rol = 'cliente' then
      -- Reserva en línea: siempre a nombre de quien la hace, Pendiente (P03)
      new.cliente_id := v_uid;
      new.estado := 'pendiente';
    else
      -- Reserva manual del personal: nace Confirmada (RN11)
      new.estado := 'confirmada';
    end if;
    new.cancelada_en := null;
    new.motivo_cancelacion := null;
  end if;

  if new.cliente_id is not null then
    new.nombre_contacto := null;
    new.telefono_contacto := null;
  else
    new.nombre_contacto := nullif(btrim(new.nombre_contacto), '');
    new.telefono_contacto := nullif(btrim(new.telefono_contacto), '');
    if new.nombre_contacto is null or new.telefono_contacto is null then
      raise exception 'Ingresá el nombre y el teléfono de quien reserva.' using hint = 'nombre_contacto';
    end if;
  end if;
  new.observaciones := nullif(btrim(new.observaciones), '');

  -- La cancha y su complejo tienen que estar activos (RN09)
  select * into v_cancha from canchas where id = new.cancha_id;
  select activo into v_activo from complejos where id = v_cancha.complejo_id;
  if not found or not v_cancha.activa or not v_activo then
    raise exception 'La cancha no está disponible para reservar.' using hint = 'cancha_id';
  end if;

  -- RN02: mismo día, a futuro, mínimo 1 h, bloques de 30 min, dentro del horario
  if new.fin <= new.inicio then
    raise exception 'La hora de fin tiene que ser posterior a la de inicio.' using hint = 'fin';
  end if;
  if v_ini::date <> v_fin::date then
    raise exception 'La reserva tiene que empezar y terminar el mismo día.' using hint = 'fin';
  end if;
  if v_uid is not null and new.inicio <= now() then
    raise exception 'El horario elegido ya pasó. Elegí uno a partir de ahora.' using hint = 'inicio';
  end if;
  if new.fin - new.inicio < interval '1 hour' then
    raise exception 'La reserva tiene que durar al menos 1 hora.' using hint = 'fin';
  end if;
  if extract(minute from v_ini)::int % 30 <> 0 or extract(minute from v_fin)::int % 30 <> 0
     or extract(second from v_ini) <> 0 or extract(second from v_fin) <> 0 then
    raise exception 'Los horarios se reservan en bloques de 30 minutos.' using hint = 'inicio';
  end if;
  select * into v_hor from horarios_disponibles
   where cancha_id = new.cancha_id and dia_semana = extract(isodow from v_ini);
  if not found then
    raise exception 'La cancha no abre ese día.' using hint = 'inicio';
  end if;
  if v_ini::time < v_hor.hora_apertura or v_fin::time > v_hor.hora_cierre then
    raise exception 'El horario está fuera de la apertura de la cancha (% a %).',
      to_char(v_hor.hora_apertura, 'HH24:MI'), to_char(v_hor.hora_cierre, 'HH24:MI')
      using hint = 'inicio';
  end if;

  -- RN01: ni bloqueos ni otras reservas activas en la franja.
  -- (La restricción de exclusión de la tabla vuelve a comprobarlo y
  -- resuelve el caso de dos personas que reservan al mismo tiempo.)
  if exists (select 1 from bloqueos b where b.cancha_id = new.cancha_id
             and tstzrange(b.inicio, b.fin, '[)') && tstzrange(new.inicio, new.fin, '[)')) then
    raise exception 'El horario elegido está bloqueado. Elegí otro.' using errcode = 'CY001';
  end if;
  if new.estado in ('pendiente', 'confirmada') and exists (
       select 1 from reservas r where r.cancha_id = new.cancha_id and r.estado in ('pendiente', 'confirmada')
       and tstzrange(r.inicio, r.fin, '[)') && tstzrange(new.inicio, new.fin, '[)')) then
    raise exception 'El horario elegido ya está ocupado. Elegí otro.' using errcode = 'CY001';
  end if;

  -- RN03: el precio lo calcula la base, no el navegador, y queda fijo
  new.precio_total := v_cancha.precio_hora * extract(epoch from new.fin - new.inicio) / 3600;
  return new;
end;
$$;

create trigger antes_de_crear_reserva
  before insert on public.reservas
  for each row execute function public.validar_reserva_nueva();

-- Cambios de una reserva: RN04, RN05 y datos que no se modifican
create function public.validar_cambio_reserva()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_rol public.rol_usuario := public.rol_actual();
  v_etiqueta_vieja text := initcap(old.estado::text);
  v_etiqueta_nueva text := initcap(new.estado::text);
begin
  if (new.cancha_id, new.inicio, new.fin, new.precio_total, new.cliente_id, new.creada_por, new.creada_en)
     is distinct from
     (old.cancha_id, old.inicio, old.fin, old.precio_total, old.cliente_id, old.creada_por, old.creada_en) then
    raise exception 'La cancha, el horario, el precio y el titular de una reserva no se modifican. Cancelala y cargá una nueva.';
  end if;

  if new.estado <> old.estado then
    -- RN05: transiciones permitidas
    if not (
      (old.estado = 'pendiente'  and new.estado in ('confirmada', 'cancelada')) or
      (old.estado = 'confirmada' and new.estado in ('cancelada', 'completada', 'ausente'))
    ) then
      raise exception 'No se puede pasar de % a %.', v_etiqueta_vieja, v_etiqueta_nueva using hint = 'estado';
    end if;

    if v_uid is not null then
      if v_rol = 'cliente' and new.estado <> 'cancelada' then
        raise exception 'Solo podés cancelar tus reservas. El complejo confirma y registra la asistencia.';
      end if;
      if new.estado in ('completada', 'ausente') and now() < old.inicio then
        raise exception 'La asistencia se marca desde la hora de inicio (%).', to_char(public.hora_arg(old.inicio), 'HH24:MI')
          using hint = 'estado';
      end if;
      -- RN04: el cliente cancela hasta 12 h antes; el personal, sin plazo
      if new.estado = 'cancelada' and v_rol = 'cliente' and old.inicio - now() < interval '12 hours' then
        raise exception 'Faltan menos de 12 horas para el turno. Para cancelar, comunicate con el complejo.';
      end if;
    end if;

    if new.estado = 'cancelada' then
      new.cancelada_en := now();
      new.motivo_cancelacion := nullif(btrim(new.motivo_cancelacion), '');
    end if;
  else
    new.cancelada_en := old.cancelada_en;
    new.motivo_cancelacion := old.motivo_cancelacion;
  end if;

  if new.observaciones is distinct from old.observaciones then
    if v_uid is not null and v_rol = 'cliente' then
      raise exception 'Las observaciones las carga el complejo.';
    end if;
    new.observaciones := nullif(btrim(new.observaciones), '');
  end if;
  return new;
end;
$$;

create trigger antes_de_modificar_reserva
  before update on public.reservas
  for each row execute function public.validar_cambio_reserva();

-- =====================================================================
-- PAGOS (RN06, RN07)
-- =====================================================================

create function public.validar_pago()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_reserva reservas%rowtype;
  v_pagado  numeric;
  v_saldo   numeric;
begin
  if tg_op = 'INSERT' then
    -- Se bloquea la reserva para que dos pagos simultáneos no superen el total
    select * into v_reserva from reservas where id = new.reserva_id for update;
    if v_reserva.estado = 'cancelada' then
      raise exception 'No se registran pagos en reservas canceladas.';
    end if;
    select coalesce(sum(monto), 0) into v_pagado
      from pagos where reserva_id = new.reserva_id and estado = 'registrado';
    v_saldo := v_reserva.precio_total - v_pagado;
    if v_saldo <= 0 then
      raise exception 'La reserva ya está paga.' using hint = 'monto';
    end if;
    if new.monto > v_saldo then
      raise exception 'El monto supera el saldo pendiente (%).', public.pesos(v_saldo) using hint = 'monto';
    end if;
    new.estado := 'registrado';
    new.comprobante := nullif(btrim(new.comprobante), '');
    if auth.uid() is not null then
      new.registrado_por := auth.uid();
      if new.fecha > now() then
        raise exception 'La fecha del pago no puede ser futura.' using hint = 'fecha';
      end if;
    end if;
    return new;
  end if;

  -- UPDATE: lo único permitido es anular un pago registrado
  if (new.reserva_id, new.tipo, new.monto, new.metodo, new.fecha, new.comprobante, new.registrado_por)
     is distinct from
     (old.reserva_id, old.tipo, old.monto, old.metodo, old.fecha, old.comprobante, old.registrado_por) then
    raise exception 'Un pago no se modifica: anulalo y registrá uno nuevo.';
  end if;
  if old.estado = 'anulado' then
    raise exception 'El pago ya estaba anulado.';
  end if;
  return new;
end;
$$;

create trigger antes_de_guardar_pago
  before insert or update on public.pagos
  for each row execute function public.validar_pago();

-- =====================================================================
-- BLOQUEOS (RN10, CU02)
-- =====================================================================

create function public.validar_bloqueo()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_activa boolean;
  v_cant   int;
begin
  if tg_op = 'DELETE' then
    -- CU02 A5: solo se quitan bloqueos que todavía no empezaron
    if auth.uid() is not null and old.inicio <= now() then
      raise exception 'Solo se pueden quitar bloqueos que todavía no empezaron.';
    end if;
    return old;
  end if;

  new.detalle := nullif(btrim(new.detalle), '');
  if tg_op = 'INSERT' and auth.uid() is not null then
    new.creado_por := auth.uid();
    new.creado_en := now();
  end if;
  if tg_op = 'UPDATE' and (new.creado_por, new.creado_en) is distinct from (old.creado_por, old.creado_en) then
    raise exception 'No se puede cambiar quién cargó el bloqueo.';
  end if;

  if new.fin <= new.inicio then
    raise exception 'La hora de fin tiene que ser posterior a la de inicio.' using hint = 'fin';
  end if;
  if auth.uid() is not null and new.inicio <= now() then
    raise exception 'El inicio del bloqueo ya pasó.' using hint = 'inicio';
  end if;
  if new.motivo = 'otro' and new.detalle is null then
    raise exception 'Contá brevemente el motivo del bloqueo.' using hint = 'detalle';
  end if;

  select activa into v_activa from canchas where id = new.cancha_id;
  if not coalesce(v_activa, false) then
    raise exception 'La cancha está desactivada: no admite bloqueos nuevos.' using hint = 'cancha_id';
  end if;

  if exists (select 1 from bloqueos b where b.cancha_id = new.cancha_id and b.id <> new.id
             and tstzrange(b.inicio, b.fin, '[)') && tstzrange(new.inicio, new.fin, '[)')) then
    raise exception 'Ya hay un bloqueo en esa franja para esta cancha.' using hint = 'inicio';
  end if;

  -- RN10: no se bloquea encima de reservas activas
  select count(*) into v_cant from reservas r
   where r.cancha_id = new.cancha_id and r.estado in ('pendiente', 'confirmada')
     and tstzrange(r.inicio, r.fin, '[)') && tstzrange(new.inicio, new.fin, '[)');
  if v_cant = 1 then
    raise exception 'Hay una reserva activa en esa franja. Cancelala avisando al cliente antes de bloquear.'
      using errcode = 'CY002';
  elsif v_cant > 1 then
    raise exception 'Hay % reservas activas en esa franja. Cancelalas avisando a los clientes antes de bloquear.', v_cant
      using errcode = 'CY002';
  end if;
  return new;
end;
$$;

create trigger antes_de_guardar_bloqueo
  before insert or update or delete on public.bloqueos
  for each row execute function public.validar_bloqueo();

-- =====================================================================
-- VISTA reservas_detalle
-- Une cada reserva con su cancha, complejo y cliente, y calcula lo
-- pagado, el saldo y la duración (RN06: el saldo no se guarda, se
-- calcula). security_invoker = true: la vista respeta el RLS de las
-- tablas, así cada usuario solo ve las filas que puede ver.
-- =====================================================================
create view public.reservas_detalle
with (security_invoker = true)
as
select
  r.*,
  c.complejo_id,
  public.hora_arg(r.inicio)::date as fecha,
  jsonb_build_object(
    'id', c.id, 'nombre', c.nombre, 'deporte', c.deporte, 'tipo_piso', c.tipo_piso,
    'precio_hora', c.precio_hora, 'techada', c.techada, 'complejo_id', c.complejo_id, 'activa', c.activa
  ) as cancha,
  jsonb_build_object(
    'id', k.id, 'nombre', k.nombre, 'direccion', k.direccion, 'telefono', k.telefono
  ) as complejo,
  case when p.id is null then null
       else jsonb_build_object('id', p.id, 'nombre', p.nombre, 'telefono', p.telefono, 'correo', p.correo)
  end as cliente,
  coalesce(p.nombre, r.nombre_contacto, 'Cliente') as titular,
  coalesce(p.telefono, r.telefono_contacto) as telefono_titular,
  coalesce(pg.pagado, 0) as pagado,
  greatest(r.precio_total - coalesce(pg.pagado, 0), 0) as saldo,
  (extract(epoch from r.fin - r.inicio) / 60)::int as duracion_min
from public.reservas r
join public.canchas c on c.id = r.cancha_id
join public.complejos k on k.id = c.complejo_id
left join public.perfiles p on p.id = r.cliente_id
left join lateral (
  select sum(x.monto) as pagado
  from public.pagos x
  where x.reserva_id = r.id and x.estado = 'registrado'
) pg on true;

-- =====================================================================
-- FUNCIONES QUE LLAMA LA APLICACIÓN (supabase.rpc)
-- =====================================================================

-- Franjas ocupadas de una cancha (RF05). Cualquiera puede ver que un
-- turno está ocupado, pero no quién lo reservó; el motivo de un bloqueo
-- solo lo ve el personal del complejo (Etapa 3, sección 10).
create function public.ocupacion_cancha(p_cancha uuid, p_desde timestamptz, p_hasta timestamptz)
returns table (inicio timestamptz, fin timestamptz, tipo text, motivo public.motivo_bloqueo)
language sql
stable
security definer
set search_path = public
as $$
  select r.inicio, r.fin, 'reserva'::text, null::public.motivo_bloqueo
    from reservas r
   where r.cancha_id = p_cancha and r.estado in ('pendiente', 'confirmada')
     and r.inicio < p_hasta and r.fin > p_desde
  union all
  select b.inicio, b.fin, 'bloqueo'::text, case when public.gestiona_cancha(b.cancha_id) then b.motivo end
    from bloqueos b
   where b.cancha_id = p_cancha and b.inicio < p_hasta and b.fin > p_desde
  order by 1
$$;

-- Clientes activos para asignar una reserva manual (RF12). Solo para
-- el personal y solo con los datos de contacto necesarios.
create function public.buscar_clientes(p_texto text default '')
returns table (id uuid, nombre text, telefono text)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.es_personal() then
    raise exception 'Solo el personal de un complejo puede buscar clientes.' using errcode = '42501';
  end if;
  return query
    select p.id, p.nombre, p.telefono
      from perfiles p
     where p.rol = 'cliente' and p.activo
       and (coalesce(p_texto, '') = ''
            or p.nombre ilike '%' || p_texto || '%'
            or p.telefono ilike '%' || p_texto || '%'
            or p.correo ilike '%' || p_texto || '%')
     order by p.nombre
     limit 100;
end;
$$;

-- Reporte de ocupación e ingresos por cancha (RF20, RF21). Se ejecuta
-- con los permisos de quien lo pide (security invoker): el RLS decide
-- qué reservas y pagos entran en el cálculo.
create function public.reporte_canchas(p_desde date, p_hasta date, p_complejo uuid default null)
returns table (
  cancha_id uuid, cancha text, deporte text, complejo_id uuid, complejo text,
  reservas bigint, horas_disponibles numeric, horas_reservadas numeric,
  ingresos numeric, efectivo numeric, transferencia numeric
)
language sql
stable
security invoker
set search_path = public
as $$
  with dias as (
    select d::date as dia from generate_series(p_desde::timestamp, p_hasta::timestamp, interval '1 day') d
  ),
  disponibles as (
    select h.cancha_id, sum(extract(epoch from h.hora_cierre - h.hora_apertura) / 3600) as horas
      from dias join horarios_disponibles h on h.dia_semana = extract(isodow from dias.dia)
     group by h.cancha_id
  ),
  reservadas as (
    select r.cancha_id, count(*) as cantidad, sum(extract(epoch from r.fin - r.inicio) / 3600) as horas
      from reservas r
     where r.estado <> 'cancelada' and public.hora_arg(r.inicio)::date between p_desde and p_hasta
     group by r.cancha_id
  ),
  cobrados as (
    select r.cancha_id,
           sum(p.monto) as total,
           sum(p.monto) filter (where p.metodo = 'efectivo') as efectivo,
           sum(p.monto) filter (where p.metodo = 'transferencia') as transferencia
      from pagos p join reservas r on r.id = p.reserva_id
     where p.estado = 'registrado' and public.hora_arg(p.fecha)::date between p_desde and p_hasta
     group by r.cancha_id
  )
  select c.id, c.nombre, c.deporte, k.id, k.nombre,
         coalesce(rs.cantidad, 0), round(coalesce(d.horas, 0), 2), round(coalesce(rs.horas, 0), 2),
         coalesce(cb.total, 0), coalesce(cb.efectivo, 0), coalesce(cb.transferencia, 0)
    from canchas c
    join complejos k on k.id = c.complejo_id
    left join disponibles d on d.cancha_id = c.id
    left join reservadas rs on rs.cancha_id = c.id
    left join cobrados cb on cb.cancha_id = c.id
   where c.activa and (p_complejo is null or c.complejo_id = p_complejo)
   order by k.nombre, c.nombre
$$;

-- Ocupación por día de la semana y franja horaria (RF20, Etapa 7).
-- Franjas: mañana (hasta las 12), tarde (12 a 18) y noche (desde las 18).
-- Horas disponibles: intersección de cada horario de apertura con la franja,
-- por cada día del período. Horas reservadas: intersección de cada reserva no
-- cancelada con la franja. Se ejecuta con el RLS de quien consulta.
create function public.reporte_franjas(p_desde date, p_hasta date, p_complejo uuid default null)
returns table (dia_semana smallint, franja text, orden smallint, horas_disponibles numeric, horas_reservadas numeric)
language sql
stable
security invoker
set search_path = public
as $$
  with franjas (franja, orden, desde, hasta) as (
    values ('manana', 1::smallint, time '00:00', time '12:00'),
           ('tarde',  2::smallint, time '12:00', time '18:00'),
           ('noche',  3::smallint, time '18:00', time '24:00')
  ),
  dias as (
    select d::date as dia from generate_series(p_desde::timestamp, p_hasta::timestamp, interval '1 day') d
  ),
  canchas_elegidas as (
    select c.id from canchas c where c.activa and (p_complejo is null or c.complejo_id = p_complejo)
  ),
  disponibles as (
    select extract(isodow from dias.dia)::smallint as dia_semana, f.franja, f.orden,
           sum(greatest(0, extract(epoch from least(h.hora_cierre, f.hasta) - greatest(h.hora_apertura, f.desde)))) / 3600 as horas
      from dias
      cross join franjas f
      join horarios_disponibles h on h.dia_semana = extract(isodow from dias.dia)
      join canchas_elegidas c on c.id = h.cancha_id
     group by 1, 2, 3
  ),
  reservadas as (
    select extract(isodow from public.hora_arg(r.inicio))::smallint as dia_semana, f.franja,
           sum(greatest(0, extract(epoch from least(public.hora_arg(r.fin)::time, f.hasta)
                                            - greatest(public.hora_arg(r.inicio)::time, f.desde)))) / 3600 as horas
      from reservas r
      join canchas_elegidas c on c.id = r.cancha_id
      cross join franjas f
     where r.estado <> 'cancelada' and public.hora_arg(r.inicio)::date between p_desde and p_hasta
     group by 1, 2
  )
  select d.dia_semana, d.franja, d.orden, round(d.horas, 2), round(coalesce(r.horas, 0), 2)
    from disponibles d
    left join reservadas r on r.dia_semana = d.dia_semana and r.franja = d.franja
   order by d.dia_semana, d.orden
$$;

-- Aviso en tiempo real a TODOS los que miran el calendario de una cancha
-- (RF19, RNF06: menos de 5 s; Etapa 8). Los visitantes no pueden leer la
-- tabla de reservas, así que Realtime no les avisaba los cambios. Este aviso
-- usa Realtime Broadcast en un canal público por cancha y solo lleva el id
-- de la cancha: ningún dato personal. La app, al recibirlo, vuelve a pedir
-- los turnos con ocupacion_cancha().
create function public.avisar_cambio_de_turnos()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_cancha uuid := coalesce(new.cancha_id, old.cancha_id);
begin
  begin
    perform realtime.send(jsonb_build_object('cancha_id', v_cancha), 'turnos', 'turnos:' || v_cancha, false);
  exception when others then
    null; -- si Realtime no está disponible, la operación se guarda igual
  end;
  return null;
end;
$$;

create trigger al_cambiar_reservas_avisar
  after insert or update or delete on public.reservas
  for each row execute function public.avisar_cambio_de_turnos();

create trigger al_cambiar_bloqueos_avisar
  after insert or update or delete on public.bloqueos
  for each row execute function public.avisar_cambio_de_turnos();

-- #####################################################################
-- PARTE 3: 03_seguridad_rls.sql
-- #####################################################################

-- =====================================================================
-- CanchaYa · Etapa 6 · Script 03: permisos y Row Level Security
-- ---------------------------------------------------------------------
-- Aplica la matriz de roles y la tabla CRUD de la Etapa 3 (secciones 2
-- y 10) y la regla RN08. Dos capas:
--   1. GRANT: qué operaciones existen para cada rol de PostgreSQL
--      (anon = visitante sin sesión, authenticated = usuario con sesión).
--      Por ejemplo, nadie tiene DELETE sobre reservas ni pagos (RN07).
--   2. POLÍTICAS RLS: sobre qué filas puede operar cada usuario según
--      su rol de CanchaYa (cliente, encargado, administrador).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Permisos por tabla (se parte de cero)
-- ---------------------------------------------------------------------
revoke all on all tables in schema public from anon, authenticated;
revoke execute on all functions in schema public from public, anon, authenticated;

-- Catálogo público: cualquiera puede consultarlo
grant select on public.complejos, public.canchas, public.horarios_disponibles to anon, authenticated;

-- Con sesión iniciada
grant insert, update on public.complejos to authenticated;                    -- sin DELETE: baja lógica
grant insert, update on public.canchas to authenticated;                      -- sin DELETE: baja lógica
grant insert, update, delete on public.horarios_disponibles to authenticated;
grant select on public.perfiles to authenticated;
grant update (nombre, telefono, rol, complejo_id, activo) on public.perfiles to authenticated;
grant select, insert on public.reservas to authenticated;
grant update (estado, motivo_cancelacion, observaciones) on public.reservas to authenticated;  -- sin DELETE (RN07)
grant select, insert on public.pagos to authenticated;
grant update (estado) on public.pagos to authenticated;                       -- solo para anular (RN07)
grant select, insert, update, delete on public.bloqueos to authenticated;
grant select on public.reservas_detalle to authenticated;

-- Funciones: las de seguridad las usan las políticas; las demás, la app
grant execute on function
  public.telefono_valido(text), public.hora_arg(timestamptz), public.pesos(numeric),
  public.rol_actual(), public.complejo_actual(), public.es_admin(), public.es_personal(),
  public.gestiona_complejo(uuid), public.gestiona_cancha(uuid),
  public.tiene_reserva_en_cancha(uuid), public.tiene_reserva_en_complejo(uuid),
  public.es_cliente_de_mi_complejo(uuid),
  public.ocupacion_cancha(uuid, timestamptz, timestamptz)
  to anon, authenticated;
grant execute on function public.buscar_clientes(text) to authenticated;
grant execute on function public.reporte_canchas(date, date, uuid) to authenticated;
grant execute on function public.reporte_franjas(date, date, uuid) to authenticated;

-- ---------------------------------------------------------------------
-- 2. Row Level Security en las 7 tablas
-- ---------------------------------------------------------------------
alter table public.perfiles             enable row level security;
alter table public.complejos            enable row level security;
alter table public.canchas              enable row level security;
alter table public.horarios_disponibles enable row level security;
alter table public.bloqueos             enable row level security;
alter table public.reservas             enable row level security;
alter table public.pagos                enable row level security;

-- ---------- perfiles ----------
create policy "perfiles: cada usuario ve el suyo"
  on public.perfiles for select to authenticated
  using (id = auth.uid());

create policy "perfiles: el administrador ve todos"
  on public.perfiles for select to authenticated
  using (public.es_admin());

create policy "perfiles: el personal ve al personal"
  on public.perfiles for select to authenticated
  using (public.es_personal() and rol in ('encargado', 'administrador'));

create policy "perfiles: el encargado ve a los clientes de su complejo"
  on public.perfiles for select to authenticated
  using (public.es_cliente_de_mi_complejo(id));

create policy "perfiles: cada usuario edita sus datos"
  on public.perfiles for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

create policy "perfiles: el administrador edita cualquier cuenta"
  on public.perfiles for update to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- ---------- complejos ----------
create policy "complejos: activos visibles para todos"
  on public.complejos for select to anon, authenticated
  using (activo);

create policy "complejos: el personal ve el suyo aunque esté inactivo"
  on public.complejos for select to authenticated
  using (public.gestiona_complejo(id));

create policy "complejos: el cliente ve los de su historial"
  on public.complejos for select to authenticated
  using (public.tiene_reserva_en_complejo(id));

create policy "complejos: alta solo del administrador"
  on public.complejos for insert to authenticated
  with check (public.es_admin());

create policy "complejos: cambios solo del administrador"
  on public.complejos for update to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- ---------- canchas ----------
create policy "canchas: activas de complejos activos, visibles para todos"
  on public.canchas for select to anon, authenticated
  using (activa and exists (select 1 from public.complejos k where k.id = complejo_id and k.activo));

create policy "canchas: el personal ve las de su complejo"
  on public.canchas for select to authenticated
  using (public.gestiona_complejo(complejo_id));

create policy "canchas: el cliente ve las de su historial"
  on public.canchas for select to authenticated
  using (public.tiene_reserva_en_cancha(id));

create policy "canchas: alta solo del administrador"
  on public.canchas for insert to authenticated
  with check (public.es_admin());

create policy "canchas: cambios solo del administrador"
  on public.canchas for update to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- ---------- horarios_disponibles ----------
create policy "horarios: visibles para todos"
  on public.horarios_disponibles for select to anon, authenticated
  using (true);

create policy "horarios: alta solo del administrador"
  on public.horarios_disponibles for insert to authenticated
  with check (public.es_admin());

create policy "horarios: cambios solo del administrador"
  on public.horarios_disponibles for update to authenticated
  using (public.es_admin())
  with check (public.es_admin());

create policy "horarios: bajas solo del administrador"
  on public.horarios_disponibles for delete to authenticated
  using (public.es_admin());

-- ---------- reservas (RN08) ----------
create policy "reservas: el cliente ve las suyas"
  on public.reservas for select to authenticated
  using (cliente_id = auth.uid());

create policy "reservas: el personal ve las de su complejo"
  on public.reservas for select to authenticated
  using (public.gestiona_cancha(cancha_id));

create policy "reservas: el cliente reserva a su nombre"
  on public.reservas for insert to authenticated
  with check (public.rol_actual() = 'cliente' and cliente_id = auth.uid());

create policy "reservas: el personal carga reservas manuales de su complejo"
  on public.reservas for insert to authenticated
  with check (public.gestiona_cancha(cancha_id));

create policy "reservas: el cliente cancela las suyas"
  on public.reservas for update to authenticated
  using (public.rol_actual() = 'cliente' and cliente_id = auth.uid())
  with check (cliente_id = auth.uid());

create policy "reservas: el personal gestiona las de su complejo"
  on public.reservas for update to authenticated
  using (public.gestiona_cancha(cancha_id))
  with check (public.gestiona_cancha(cancha_id));

-- ---------- pagos ----------
create policy "pagos: el cliente ve los de sus reservas"
  on public.pagos for select to authenticated
  using (exists (select 1 from public.reservas r where r.id = reserva_id and r.cliente_id = auth.uid()));

create policy "pagos: el personal ve los de su complejo"
  on public.pagos for select to authenticated
  using (exists (select 1 from public.reservas r where r.id = reserva_id and public.gestiona_cancha(r.cancha_id)));

create policy "pagos: el personal registra pagos de su complejo"
  on public.pagos for insert to authenticated
  with check (exists (select 1 from public.reservas r where r.id = reserva_id and public.gestiona_cancha(r.cancha_id)));

create policy "pagos: el personal anula pagos de su complejo"
  on public.pagos for update to authenticated
  using (exists (select 1 from public.reservas r where r.id = reserva_id and public.gestiona_cancha(r.cancha_id)))
  with check (estado = 'anulado');

-- ---------- bloqueos ----------
-- Visitantes y clientes ven las franjas bloqueadas, sin el motivo, con
-- la función ocupacion_cancha(); la tabla solo la lee el personal.
create policy "bloqueos: el personal ve los de su complejo"
  on public.bloqueos for select to authenticated
  using (public.gestiona_cancha(cancha_id));

create policy "bloqueos: el personal bloquea canchas de su complejo"
  on public.bloqueos for insert to authenticated
  with check (public.gestiona_cancha(cancha_id));

create policy "bloqueos: el personal modifica los de su complejo"
  on public.bloqueos for update to authenticated
  using (public.gestiona_cancha(cancha_id))
  with check (public.gestiona_cancha(cancha_id));

create policy "bloqueos: el personal quita los de su complejo"
  on public.bloqueos for delete to authenticated
  using (public.gestiona_cancha(cancha_id));

-- ---------------------------------------------------------------------
-- 3. Tiempo real (RF19, Etapa 7)
-- Supabase Realtime avisa a la app cuando cambian estas tablas. Los avisos
-- respetan RLS: cada usuario solo recibe cambios de filas que puede ver.
-- ---------------------------------------------------------------------
alter publication supabase_realtime add table public.reservas, public.pagos, public.bloqueos;

-- #####################################################################
-- PARTE 4: 09_senas_y_cuentas.sql
-- #####################################################################

-- =====================================================================
-- CanchaYa · Versión 1.1 · Script 09: seña anticipada, métodos de pago
-- y restablecimiento de contraseñas
-- ---------------------------------------------------------------------
-- Se ejecuta DESPUÉS de 01, 02 y 03 (en una base nueva o en una que ya
-- los tiene). Se puede volver a ejecutar.
--
-- 1. Métodos de pago: se suman Mercado Pago y tarjeta.
-- 2. Seña anticipada para reservas en línea (para evitar que la gente no
--    vaya al turno): cada complejo decide el porcentaje, el plazo para
--    pagarla y los datos para transferir. El cliente avisa que pagó; el
--    encargado registra la seña y confirma. Si no se paga a tiempo, la
--    reserva se cancela sola y el turno se libera.
-- 3. El administrador puede restablecer la contraseña de una cuenta
--    (cuando el correo de recuperación no llega), y el nombre de cada
--    cuenta se ve en el panel de Supabase.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Métodos de pago
-- ---------------------------------------------------------------------
alter type public.metodo_pago add value if not exists 'mercado_pago';
alter type public.metodo_pago add value if not exists 'tarjeta';

-- ---------------------------------------------------------------------
-- 2. Seña anticipada
-- ---------------------------------------------------------------------
-- Configuración de cada complejo
alter table public.complejos
  add column if not exists sena_porcentaje smallint not null default 0,
  add column if not exists sena_plazo_min integer not null default 120,
  add column if not exists pago_alias text,
  add column if not exists pago_titular text,
  add column if not exists pago_link text;

alter table public.complejos drop constraint if exists complejos_sena_porcentaje;
alter table public.complejos add constraint complejos_sena_porcentaje check (sena_porcentaje between 0 and 100);
alter table public.complejos drop constraint if exists complejos_sena_plazo;
alter table public.complejos add constraint complejos_sena_plazo check (sena_plazo_min between 15 and 1440);
alter table public.complejos drop constraint if exists complejos_datos_pago;
alter table public.complejos add constraint complejos_datos_pago check (
  coalesce(char_length(pago_alias), 0) <= 60 and coalesce(char_length(pago_titular), 0) <= 80
  and (pago_link is null or (pago_link ~ '^https://[^ ]+$' and char_length(pago_link) <= 300)));
-- Si se pide seña, el cliente tiene que saber cómo pagarla
alter table public.complejos drop constraint if exists complejos_sena_con_datos;
alter table public.complejos add constraint complejos_sena_con_datos check (
  sena_porcentaje = 0 or nullif(btrim(pago_alias), '') is not null or pago_link is not null);

-- Seña de cada reserva (la calcula la base; el navegador no la puede fijar)
alter table public.reservas
  add column if not exists sena_requerida numeric(12, 2),
  add column if not exists sena_vence timestamptz,
  add column if not exists sena_informada_en timestamptz,
  add column if not exists sena_comprobante text;

alter table public.reservas drop constraint if exists reservas_sena_comprobante;
alter table public.reservas add constraint reservas_sena_comprobante check (coalesce(char_length(sena_comprobante), 0) <= 80);

create index if not exists reservas_sena_pendiente_idx on public.reservas (sena_vence)
  where estado = 'pendiente' and sena_requerida is not null;

-- Al crear una reserva en línea: seña = porcentaje del total, redondeado
-- hacia arriba a $ 100; vence al terminar el plazo o al empezar el turno.
-- Las reservas manuales del personal no piden seña (nacen confirmadas).
create or replace function public.calcular_sena()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_porcentaje smallint;
  v_plazo integer;
begin
  new.sena_requerida := null;
  new.sena_vence := null;
  new.sena_informada_en := null;
  new.sena_comprobante := null;
  if auth.uid() is not null and public.rol_actual() = 'cliente' then
    select k.sena_porcentaje, k.sena_plazo_min into v_porcentaje, v_plazo
      from canchas c join complejos k on k.id = c.complejo_id
     where c.id = new.cancha_id;
    if coalesce(v_porcentaje, 0) > 0 then
      new.sena_requerida := ceil(new.precio_total * v_porcentaje / 100 / 100) * 100;
      new.sena_vence := least(now() + make_interval(mins => v_plazo), new.inicio);
    end if;
  end if;
  return new;
end;
$$;

-- Se llama «antes_de_crear_reserva_sena» para ejecutarse después de
-- «antes_de_crear_reserva», que calcula el precio (orden alfabético)
drop trigger if exists antes_de_crear_reserva_sena on public.reservas;
create trigger antes_de_crear_reserva_sena
  before insert on public.reservas
  for each row execute function public.calcular_sena();

-- La seña calculada no se modifica después
create or replace function public.proteger_sena()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (new.sena_requerida, new.sena_vence) is distinct from (old.sena_requerida, old.sena_vence) then
    raise exception 'La seña de una reserva no se modifica.';
  end if;
  return new;
end;
$$;

drop trigger if exists antes_de_modificar_reserva_sena on public.reservas;
create trigger antes_de_modificar_reserva_sena
  before update on public.reservas
  for each row execute function public.proteger_sena();

-- El cliente avisa que pagó la seña (número de operación o comprobante)
create or replace function public.informar_sena(p_reserva uuid, p_comprobante text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  r reservas%rowtype;
  v_comprobante text := btrim(coalesce(p_comprobante, ''));
begin
  select * into r from reservas where id = p_reserva for update;
  if not found or r.cliente_id is distinct from auth.uid() then
    raise exception 'No encontramos esa reserva entre las tuyas.';
  end if;
  if r.sena_requerida is null then
    raise exception 'Esta reserva no pide seña.';
  end if;
  if r.estado <> 'pendiente' then
    raise exception 'La reserva ya no está pendiente.';
  end if;
  if r.sena_vence < now() then
    raise exception 'Venció el plazo para pagar la seña. Si ya pagaste, comunicate con el complejo.';
  end if;
  if char_length(v_comprobante) < 3 or char_length(v_comprobante) > 80 then
    raise exception 'Ingresá el número de operación o del comprobante.' using hint = 'comprobante';
  end if;
  update reservas
     set sena_informada_en = now(), sena_comprobante = v_comprobante
   where id = p_reserva;
end;
$$;

-- Cancela las reservas cuya seña venció sin pagarse ni informarse.
-- La ejecuta pg_cron cada minuto; también se puede llamar a mano.
create or replace function public.vencer_senas()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_cantidad integer;
begin
  -- Se cancela como el sistema, no como quien la llama: sin usuario, las
  -- reglas de plazos del cliente (RN04) no se aplican a esta cancelación.
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '', true);
  update reservas r
     set estado = 'cancelada',
         motivo_cancelacion = 'Se canceló sola: la seña no se pagó dentro del plazo.'
   where r.estado = 'pendiente'
     and r.sena_requerida is not null
     and r.sena_informada_en is null
     and r.sena_vence < now()
     and coalesce((select sum(p.monto) from pagos p where p.reserva_id = r.id and p.estado = 'registrado'), 0) < r.sena_requerida;
  get diagnostics v_cantidad = row_count;
  return v_cantidad;
end;
$$;

-- pg_cron: cada minuto
create extension if not exists pg_cron;
select cron.unschedule(jobid) from cron.job where jobname = 'canchaya-vencer-senas';
select cron.schedule('canchaya-vencer-senas', '* * * * *', 'select public.vencer_senas()');

-- La vista de reservas suma la seña y cómo pagarla
drop view if exists public.reservas_detalle;
create view public.reservas_detalle
with (security_invoker = true)
as
select
  r.*,
  c.complejo_id,
  public.hora_arg(r.inicio)::date as fecha,
  jsonb_build_object(
    'id', c.id, 'nombre', c.nombre, 'deporte', c.deporte, 'tipo_piso', c.tipo_piso,
    'precio_hora', c.precio_hora, 'techada', c.techada, 'complejo_id', c.complejo_id, 'activa', c.activa
  ) as cancha,
  jsonb_build_object(
    'id', k.id, 'nombre', k.nombre, 'direccion', k.direccion, 'telefono', k.telefono,
    'pago_alias', k.pago_alias, 'pago_titular', k.pago_titular, 'pago_link', k.pago_link
  ) as complejo,
  case when p.id is null then null
       else jsonb_build_object('id', p.id, 'nombre', p.nombre, 'telefono', p.telefono, 'correo', p.correo)
  end as cliente,
  coalesce(p.nombre, r.nombre_contacto, 'Cliente') as titular,
  coalesce(p.telefono, r.telefono_contacto) as telefono_titular,
  coalesce(pg.pagado, 0) as pagado,
  greatest(r.precio_total - coalesce(pg.pagado, 0), 0) as saldo,
  (extract(epoch from r.fin - r.inicio) / 60)::int as duracion_min,
  -- Estado de la seña: no_requerida, pendiente, informada, pagada o vencida
  case
    when r.sena_requerida is null then 'no_requerida'
    when coalesce(pg.pagado, 0) >= r.sena_requerida then 'pagada'
    when r.estado = 'cancelada' and r.sena_informada_en is null and r.cancelada_en >= r.sena_vence then 'vencida'
    when r.sena_informada_en is not null then 'informada'
    else 'pendiente'
  end as sena_estado
from public.reservas r
join public.canchas c on c.id = r.cancha_id
join public.complejos k on k.id = c.complejo_id
left join public.perfiles p on p.id = r.cliente_id
left join lateral (
  select sum(x.monto) as pagado
  from public.pagos x
  where x.reserva_id = r.id and x.estado = 'registrado'
) pg on true;

-- Reporte por cancha: ingresos separados por los cuatro métodos
drop function if exists public.reporte_canchas(date, date, uuid);
create function public.reporte_canchas(p_desde date, p_hasta date, p_complejo uuid default null)
returns table (
  cancha_id uuid, cancha text, deporte text, complejo_id uuid, complejo text,
  reservas bigint, horas_disponibles numeric, horas_reservadas numeric,
  ingresos numeric, efectivo numeric, transferencia numeric, mercado_pago numeric, tarjeta numeric
)
language sql
stable
security invoker
set search_path = public
as $$
  with dias as (
    select d::date as dia from generate_series(p_desde::timestamp, p_hasta::timestamp, interval '1 day') d
  ),
  disponibles as (
    select h.cancha_id, sum(extract(epoch from h.hora_cierre - h.hora_apertura) / 3600) as horas
      from dias join horarios_disponibles h on h.dia_semana = extract(isodow from dias.dia)
     group by h.cancha_id
  ),
  reservadas as (
    select r.cancha_id, count(*) as cantidad, sum(extract(epoch from r.fin - r.inicio) / 3600) as horas
      from reservas r
     where r.estado <> 'cancelada' and public.hora_arg(r.inicio)::date between p_desde and p_hasta
     group by r.cancha_id
  ),
  cobrados as (
    select r.cancha_id,
           sum(p.monto) as total,
           sum(p.monto) filter (where p.metodo::text = 'efectivo') as efectivo,
           sum(p.monto) filter (where p.metodo::text = 'transferencia') as transferencia,
           sum(p.monto) filter (where p.metodo::text = 'mercado_pago') as mercado_pago,
           sum(p.monto) filter (where p.metodo::text = 'tarjeta') as tarjeta
      from pagos p join reservas r on r.id = p.reserva_id
     where p.estado = 'registrado' and public.hora_arg(p.fecha)::date between p_desde and p_hasta
     group by r.cancha_id
  )
  select c.id, c.nombre, c.deporte, k.id, k.nombre,
         coalesce(rs.cantidad, 0), round(coalesce(d.horas, 0), 2), round(coalesce(rs.horas, 0), 2),
         coalesce(cb.total, 0), coalesce(cb.efectivo, 0), coalesce(cb.transferencia, 0),
         coalesce(cb.mercado_pago, 0), coalesce(cb.tarjeta, 0)
    from canchas c
    join complejos k on k.id = c.complejo_id
    left join disponibles d on d.cancha_id = c.id
    left join reservadas rs on rs.cancha_id = c.id
    left join cobrados cb on cb.cancha_id = c.id
   where c.activa and (p_complejo is null or c.complejo_id = p_complejo)
   order by k.nombre, c.nombre
$$;

-- ---------------------------------------------------------------------
-- 3. El administrador restablece la contraseña de una cuenta
-- ---------------------------------------------------------------------
-- Para cuando el correo de recuperación no llega. La contraseña nueva se
-- guarda cifrada (bcrypt), como lo hace Supabase Auth.
create or replace function public.admin_restablecer_clave(p_usuario uuid, p_clave text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.es_admin() then
    raise exception 'Solo el administrador puede restablecer contraseñas.' using errcode = '42501';
  end if;
  if p_usuario = auth.uid() then
    raise exception 'Tu propia contraseña la cambiás desde Mi perfil.';
  end if;
  if char_length(coalesce(p_clave, '')) < 8 then
    raise exception 'La contraseña tiene que tener al menos 8 caracteres.' using hint = 'clave';
  end if;
  update auth.users
     set encrypted_password = extensions.crypt(p_clave, extensions.gen_salt('bf')),
         updated_at = now()
   where id = p_usuario;
  if not found then
    raise exception 'No encontramos esa cuenta.';
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- 3b. Nombre visible en el panel de Supabase (Authentication › Users)
-- ---------------------------------------------------------------------
-- El panel muestra la columna «Display name» a partir de los metadatos de
-- la cuenta (display_name, full_name o name). La app guarda el nombre en
-- perfiles; este disparador lo copia a los metadatos cada vez que se crea
-- o cambia, así el panel muestra el mismo nombre que la app.
create or replace function public.copiar_nombre_a_auth()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update auth.users
     set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
           || jsonb_build_object('display_name', new.nombre, 'full_name', new.nombre, 'name', new.nombre)
   where id = new.id
     and coalesce(raw_user_meta_data ->> 'display_name', '') is distinct from new.nombre;
  return null;
end;
$$;

drop trigger if exists al_guardar_perfil_copiar_nombre on public.perfiles;
create trigger al_guardar_perfil_copiar_nombre
  after insert or update of nombre on public.perfiles
  for each row execute function public.copiar_nombre_a_auth();

-- Supabase Auth reescribe los metadatos al terminar el registro (agrega
-- email_verified). Este otro disparador, en auth.users, vuelve a completar
-- el nombre visible cada vez que se guardan los metadatos.
create or replace function public.completar_nombre_visible()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_nombre text := coalesce((select nombre from public.perfiles where id = new.id), nullif(btrim(new.raw_user_meta_data ->> 'nombre'), ''));
begin
  if v_nombre is not null and coalesce(new.raw_user_meta_data ->> 'display_name', '') is distinct from v_nombre then
    new.raw_user_meta_data := coalesce(new.raw_user_meta_data, '{}'::jsonb)
      || jsonb_build_object('display_name', v_nombre, 'full_name', v_nombre, 'name', v_nombre);
  end if;
  return new;
end;
$$;

drop trigger if exists antes_de_guardar_usuario_nombre on auth.users;
create trigger antes_de_guardar_usuario_nombre
  before insert or update of raw_user_meta_data on auth.users
  for each row execute function public.completar_nombre_visible();

-- Cuentas que ya existían
update auth.users u
   set raw_user_meta_data = coalesce(u.raw_user_meta_data, '{}'::jsonb)
         || jsonb_build_object('display_name', p.nombre, 'full_name', p.nombre, 'name', p.nombre)
  from public.perfiles p
 where p.id = u.id
   and coalesce(u.raw_user_meta_data ->> 'display_name', '') is distinct from p.nombre;

-- ---------------------------------------------------------------------
-- 4. Permisos
-- ---------------------------------------------------------------------
grant select on public.reservas_detalle to authenticated;
revoke execute on function public.calcular_sena(), public.proteger_sena(), public.vencer_senas(), public.copiar_nombre_a_auth(), public.completar_nombre_visible(),
  public.informar_sena(uuid, text), public.admin_restablecer_clave(uuid, text),
  public.reporte_canchas(date, date, uuid) from public, anon, authenticated;
grant execute on function public.informar_sena(uuid, text) to authenticated;
grant execute on function public.admin_restablecer_clave(uuid, text) to authenticated;
grant execute on function public.reporte_canchas(date, date, uuid) to authenticated;
-- vencer_senas también la puede pedir la app al abrir el calendario
-- (respaldo si pg_cron no estuviera disponible): solo cancela vencidas.
grant execute on function public.vencer_senas() to anon, authenticated;
