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
