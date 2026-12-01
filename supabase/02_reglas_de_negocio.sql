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
