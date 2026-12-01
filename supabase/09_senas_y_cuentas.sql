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
