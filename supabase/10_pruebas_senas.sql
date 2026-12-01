-- =====================================================================
-- CanchaYa · Versión 1.1 · Script 10: pruebas de la seña anticipada,
-- los métodos de pago y el restablecimiento de contraseñas (script 09)
-- ---------------------------------------------------------------------
-- Igual que 06: cada prueba entra a la base como un usuario y compara el
-- resultado con el esperado. Usa una cancha de pruebas en El Potrero y
-- deja la configuración del complejo como estaba. Se puede repetir.
-- =====================================================================

create temp table if not exists resultados (
  n int, usuario text, prueba text, esperado text, obtenido text, ok boolean
);
truncate resultados;

create or replace function pg_temp.en_dia(p_dias int, p_hora time) returns timestamptz
language sql as $$
  select (((now() at time zone 'America/Argentina/Buenos_Aires')::date + p_dias) + p_hora)
         at time zone 'America/Argentina/Buenos_Aires'
$$;

create or replace function pg_temp.id_de(p_correo text) returns uuid
language sql as $$ select id from public.perfiles where correo = p_correo $$;

-- Ejecuta p_sql como p_correo (null = visitante) y deshace lo que hizo
create or replace function pg_temp.probar(p_prueba text, p_correo text, p_sql text, p_esperado text)
returns void
language plpgsql as $$
declare
  v_obtenido text;
  v_cant bigint;
  v_valor text;
begin
  begin
    if p_correo is null then
      perform set_config('request.jwt.claims', '{"role":"anon"}', true);
      perform set_config('role', 'anon', true);
    else
      perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id_de(p_correo), 'role', 'authenticated')::text, true);
      perform set_config('role', 'authenticated', true);
    end if;
    if p_esperado like 'valor=%' then
      execute p_sql into v_valor;
      v_obtenido := 'valor=' || coalesce(v_valor, 'null');
    else
      execute p_sql;
      get diagnostics v_cant = row_count;
      v_obtenido := 'afectadas=' || v_cant;
    end if;
    raise exception using errcode = 'CYZZZ', message = v_obtenido;
  exception
    when sqlstate 'CYZZZ' then v_obtenido := sqlerrm;
    when others then v_obtenido := 'error: ' || sqlerrm;
  end;
  insert into resultados values ((select count(*) + 1 from resultados), coalesce(p_correo, 'visitante'), p_prueba, p_esperado, v_obtenido,
    v_obtenido = p_esperado or (p_esperado = 'error' and v_obtenido like 'error:%')
    or (p_esperado like 'error: %' and v_obtenido like p_esperado || '%'));
end;
$$;

-- Crea una reserva que queda guardada, como la haría p_correo
create or replace function pg_temp.reservar_como(p_correo text, p_id uuid, p_dia int, p_desde time, p_hasta time)
returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id_de(p_correo), 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
  insert into public.reservas (id, cancha_id, inicio, fin, cliente_id, nombre_contacto, telefono_contacto)
  values (p_id, 'aa000000-0000-4000-8000-000000000010', pg_temp.en_dia(p_dia, p_desde), pg_temp.en_dia(p_dia, p_hasta),
          case when p_correo like '%@correo.com' then pg_temp.id_de(p_correo) end,
          case when p_correo not like '%@correo.com' then 'Contacto de prueba' end,
          case when p_correo not like '%@correo.com' then '11 5555-0000' end);
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claims', '', true);
end;
$$;

-- Informa la seña y devuelve cómo quedó (en otra consulta, para ver el cambio)
create or replace function pg_temp.informar_y_ver(p_reserva uuid, p_comprobante text) returns text
language plpgsql as $$
declare v text;
begin
  perform public.informar_sena(p_reserva, p_comprobante);
  select sena_comprobante || ' · ' || sena_estado into v from public.reservas_detalle where id = p_reserva;
  return v;
end;
$$;

create or replace function pg_temp.anotar(p_prueba text, p_esperado text, p_obtenido text) returns void
language sql as $$
  insert into resultados values ((select count(*) + 1 from resultados), 'sistema (pg_cron)', p_prueba, p_esperado, p_obtenido, p_obtenido = p_esperado)
$$;

-- ---------------------------------------------------------------------
-- Preparación: cancha de pruebas en El Potrero con seña del 30 % y 60 min
-- ---------------------------------------------------------------------
create temp table config_anterior as
  select sena_porcentaje, sena_plazo_min, pago_alias, pago_titular, pago_link
    from public.complejos where id = 'c0000000-0000-4000-8000-000000000001';

delete from public.pagos where reserva_id in (select id from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000010');
delete from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000010';
delete from public.horarios_disponibles where cancha_id = 'aa000000-0000-4000-8000-000000000010';
delete from public.canchas where id = 'aa000000-0000-4000-8000-000000000010';

update public.complejos
   set sena_porcentaje = 30, sena_plazo_min = 60, pago_alias = 'ALIAS.DE.PRUEBA', pago_titular = 'El Potrero (prueba)'
 where id = 'c0000000-0000-4000-8000-000000000001';
insert into public.canchas (id, complejo_id, nombre, deporte, tipo_piso, precio_hora)
values ('aa000000-0000-4000-8000-000000000010', 'c0000000-0000-4000-8000-000000000001', 'Cancha de pruebas de seña', 'Fútbol 5', 'Sintético', 20000);
insert into public.horarios_disponibles (cancha_id, dia_semana, hora_apertura, hora_cierre)
select 'aa000000-0000-4000-8000-000000000010', d, '08:00', '23:00' from generate_series(1, 7) d;

-- Reservas que quedan guardadas para las pruebas
select pg_temp.reservar_como('martina@correo.com',  'ab000000-0000-4000-8000-000000000101', 3, '10:00', '11:30'); -- seña pendiente
select pg_temp.reservar_como('martina@correo.com',  'ab000000-0000-4000-8000-000000000102', 3, '12:00', '13:00'); -- vencerá
select pg_temp.reservar_como('juan.perez@correo.com', 'ab000000-0000-4000-8000-000000000103', 3, '14:00', '15:00'); -- informada
select pg_temp.reservar_como('juan.perez@correo.com', 'ab000000-0000-4000-8000-000000000104', 3, '16:00', '17:00'); -- pagada
select pg_temp.reservar_como('diego@elpotrero.com', 'ab000000-0000-4000-8000-000000000105', 3, '18:00', '19:00'); -- manual

-- ---------------------------------------------------------------------
-- Seña al reservar
-- ---------------------------------------------------------------------
select pg_temp.probar('Reserva en línea de 1,5 h a $ 20.000: seña del 30 % = $ 9.000', 'martina@correo.com',
  'select sena_requerida::int::text from reservas where id = ''ab000000-0000-4000-8000-000000000101''', 'valor=9000');
select pg_temp.probar('La seña vence dentro del plazo del complejo (60 min)', 'martina@correo.com',
  'select (sena_vence between now() + interval ''55 min'' and now() + interval ''61 min'')::text from reservas where id = ''ab000000-0000-4000-8000-000000000101''', 'valor=true');
select pg_temp.probar('La reserva manual del encargado no pide seña y nace confirmada', 'diego@elpotrero.com',
  'select coalesce(sena_requerida::text, ''sin seña'') || '' · '' || estado from reservas where id = ''ab000000-0000-4000-8000-000000000105''', 'valor=sin seña · confirmada');
select pg_temp.probar('La vista muestra la seña como pendiente', 'martina@correo.com',
  'select sena_estado from reservas_detalle where id = ''ab000000-0000-4000-8000-000000000101''', 'valor=pendiente');
select pg_temp.probar('El cliente no puede cambiar el monto de la seña', 'martina@correo.com',
  'update reservas set sena_requerida = 1 where id = ''ab000000-0000-4000-8000-000000000101''', 'error');
select pg_temp.probar('El encargado tampoco puede cambiarla', 'diego@elpotrero.com',
  'update reservas set sena_requerida = 1 where id = ''ab000000-0000-4000-8000-000000000101''', 'error');

-- ---------------------------------------------------------------------
-- El cliente informa que pagó
-- ---------------------------------------------------------------------
select pg_temp.probar('Informar la seña sin número de operación: rechazado', 'martina@correo.com',
  'select informar_sena(''ab000000-0000-4000-8000-000000000101'', '' '')', 'error: Ingresá el número de operación');
select pg_temp.probar('Informa la seña con el número de operación', 'martina@correo.com',
  'select pg_temp.informar_y_ver(''ab000000-0000-4000-8000-000000000101'', ''OP 4471-2290'')', 'valor=OP 4471-2290 · informada');
select pg_temp.probar('No puede informar la seña de una reserva ajena', 'juan.perez@correo.com',
  'select informar_sena(''ab000000-0000-4000-8000-000000000101'', ''OP 1'')', 'error: No encontramos esa reserva');
select pg_temp.probar('Una reserva manual no pide seña para informar', 'diego@elpotrero.com',
  'select informar_sena(''ab000000-0000-4000-8000-000000000105'', ''OP 1'')', 'error');

-- Estado guardado para la prueba del vencimiento
do $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id_de('juan.perez@correo.com'), 'role', 'authenticated')::text, true);
  perform public.informar_sena('ab000000-0000-4000-8000-000000000103', 'MP 99881');
  perform set_config('request.jwt.claims', '', true);
end $$;
insert into public.pagos (reserva_id, tipo, monto, metodo, comprobante, registrado_por)
values ('ab000000-0000-4000-8000-000000000104', 'sena', 6000, 'mercado_pago', 'MP 12345', pg_temp.id_de('diego@elpotrero.com'));

-- ---------------------------------------------------------------------
-- Vencimiento: se simula que pasó el plazo
-- ---------------------------------------------------------------------
alter table public.reservas disable trigger antes_de_modificar_reserva_sena;
update public.reservas set sena_vence = now() - interval '1 minute'
 where id in ('ab000000-0000-4000-8000-000000000102', 'ab000000-0000-4000-8000-000000000103', 'ab000000-0000-4000-8000-000000000104');
alter table public.reservas enable trigger antes_de_modificar_reserva_sena;

select public.vencer_senas();

select pg_temp.anotar('Seña vencida sin pagar ni informar: la reserva se cancela sola', 'cancelada',
  (select estado::text from public.reservas where id = 'ab000000-0000-4000-8000-000000000102'));
select pg_temp.anotar('…con el motivo y como vencida en la vista', 'vencida',
  (select sena_estado from public.reservas_detalle where id = 'ab000000-0000-4000-8000-000000000102'));
select pg_temp.anotar('Seña informada por el cliente: no se cancela (la verifica el complejo)', 'pendiente',
  (select estado::text from public.reservas where id = 'ab000000-0000-4000-8000-000000000103'));
select pg_temp.anotar('Seña ya registrada por el encargado: no se cancela', 'pendiente · pagada',
  (select estado || ' · ' || sena_estado from public.reservas_detalle where id = 'ab000000-0000-4000-8000-000000000104'));
select pg_temp.anotar('Seña que todavía no venció: no se cancela', 'pendiente',
  (select estado::text from public.reservas where id = 'ab000000-0000-4000-8000-000000000101'));
select pg_temp.anotar('pg_cron tiene programado el vencimiento cada minuto', '* * * * *',
  (select schedule from cron.job where jobname = 'canchaya-vencer-senas'));

select pg_temp.probar('Un visitante puede pedir el vencimiento (respaldo del calendario)', null,
  'select (vencer_senas() >= 0)::text', 'valor=true');
select pg_temp.probar('El turno de la reserva vencida vuelve a estar libre', 'lucas.f@correo.com',
  'insert into reservas (cancha_id, inicio, fin) values (''aa000000-0000-4000-8000-000000000010'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''))', 'afectadas=1');

-- ---------------------------------------------------------------------
-- Métodos de pago y reporte
-- ---------------------------------------------------------------------
select pg_temp.probar('El encargado registra la seña pagada por Mercado Pago', 'diego@elpotrero.com',
  'insert into pagos (reserva_id, tipo, monto, metodo, comprobante) values (''ab000000-0000-4000-8000-000000000101'', ''sena'', 9000, ''mercado_pago'', ''OP 4471-2290'')', 'afectadas=1');
select pg_temp.probar('Registra un pago con tarjeta', 'diego@elpotrero.com',
  'insert into pagos (reserva_id, tipo, monto, metodo) values (''ab000000-0000-4000-8000-000000000105'', ''pago'', 20000, ''tarjeta'')', 'afectadas=1');
select pg_temp.probar('El reporte separa los ingresos por Mercado Pago', 'admin@canchaya.com',
  'select mercado_pago::int::text from reporte_canchas(current_date - 1, current_date + 1) where cancha_id = ''aa000000-0000-4000-8000-000000000010''', 'valor=6000');
select pg_temp.probar('Un complejo no puede pedir seña sin alias ni link de pago', 'admin@canchaya.com',
  'update complejos set pago_alias = null, pago_link = null where id = ''c0000000-0000-4000-8000-000000000001''', 'error');
select pg_temp.probar('El link de pago tiene que ser una dirección https', 'admin@canchaya.com',
  'update complejos set pago_link = ''mercadopago'' where id = ''c0000000-0000-4000-8000-000000000001''', 'error');
select pg_temp.probar('El encargado no cambia la configuración de la seña', 'diego@elpotrero.com',
  'update complejos set sena_porcentaje = 0 where id = ''c0000000-0000-4000-8000-000000000001''', 'afectadas=0');

-- ---------------------------------------------------------------------
-- Restablecer contraseñas
-- ---------------------------------------------------------------------
select pg_temp.probar('El administrador restablece la contraseña de un cliente', 'admin@canchaya.com',
  'select (admin_restablecer_clave(pg_temp.id_de(''lucas.f@correo.com''), ''Temporal-2026'')::text = '''')::text', 'valor=true');
select pg_temp.probar('La contraseña temporal tiene que tener 8 caracteres o más', 'admin@canchaya.com',
  'select admin_restablecer_clave(pg_temp.id_de(''lucas.f@correo.com''), ''corta'')', 'error: La contraseña tiene que tener al menos 8');
select pg_temp.probar('El administrador no restablece la suya por acá', 'admin@canchaya.com',
  'select admin_restablecer_clave(auth.uid(), ''Temporal-2026'')', 'error: Tu propia contraseña');
select pg_temp.probar('Un cliente no puede restablecer contraseñas', 'martina@correo.com',
  'select admin_restablecer_clave(pg_temp.id_de(''lucas.f@correo.com''), ''Temporal-2026'')', 'error: Solo el administrador');
select pg_temp.probar('Un encargado tampoco', 'diego@elpotrero.com',
  'select admin_restablecer_clave(pg_temp.id_de(''lucas.f@correo.com''), ''Temporal-2026'')', 'error: Solo el administrador');

-- ---------------------------------------------------------------------
-- Limpieza y resultado
-- ---------------------------------------------------------------------
delete from public.pagos where reserva_id in (select id from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000010');
delete from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000010';
delete from public.horarios_disponibles where cancha_id = 'aa000000-0000-4000-8000-000000000010';
delete from public.canchas where id = 'aa000000-0000-4000-8000-000000000010';
update public.complejos k
   set sena_porcentaje = a.sena_porcentaje, sena_plazo_min = a.sena_plazo_min,
       pago_alias = a.pago_alias, pago_titular = a.pago_titular, pago_link = a.pago_link
  from config_anterior a
 where k.id = 'c0000000-0000-4000-8000-000000000001';
drop table config_anterior;

select n, usuario, prueba, esperado, obtenido, ok,
       (select count(*) filter (where ok) || ' de ' || count(*) || ' pruebas correctas' from resultados) as resumen
  from resultados
 order by n;
