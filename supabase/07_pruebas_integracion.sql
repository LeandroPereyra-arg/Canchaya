-- =====================================================================
-- CanchaYa · Etapa 7 · Script 07: pruebas de integración entre módulos
-- ---------------------------------------------------------------------
-- Recorre tres procesos completos del sistema, paso a paso y con el
-- usuario que corresponde a cada paso (visitante, cliente, encargado,
-- administradora), igual que lo haría la aplicación. A diferencia del
-- script 06, acá cada paso SÍ se guarda, para comprobar que lo que se hace
-- en un módulo se ve en los demás:
--   P1 Reserva en línea: catálogo → reserva → agenda → confirmación → pago → historial → reporte
--   P2 Mantenimiento: bloqueo → calendario → reserva rechazada → desbloqueo → reserva aceptada
--   P3 Gestión: alta de cancha → catálogo → precio → encargado nuevo → agenda → baja lógica
-- Al final borra todo lo que creó y muestra la tabla de resultados.
-- Requiere los scripts 01 a 04 (datos recién cargados).
-- =====================================================================

create temp table if not exists pasos (
  proceso text, n int, usuario text, paso text, esperado text, obtenido text, ok boolean
);
truncate pasos;

create or replace function pg_temp.en_dia(p_dias int, p_hora time) returns timestamptz
language sql as $$
  select (((now() at time zone 'America/Argentina/Buenos_Aires')::date + p_dias) + p_hora)
         at time zone 'America/Argentina/Buenos_Aires'
$$;

-- Ejecuta un paso como p_correo (null = visitante) y GUARDA sus cambios.
-- p_esperado: 'filas=N', 'afectadas=N', 'valor=X', 'error' o 'error: texto'
create or replace function pg_temp.paso(p_proceso text, p_correo text, p_paso text, p_sql text, p_esperado text)
returns void
language plpgsql as $$
declare
  v_id uuid;
  v_obtenido text;
  v_cant bigint;
  v_valor text;
begin
  if p_correo is not null then
    select id into v_id from public.perfiles where correo = p_correo;
  end if;
  begin
    if p_correo is null then
      perform set_config('request.jwt.claims', '{"role":"anon"}', true);
      perform set_config('role', 'anon', true);
    else
      perform set_config('request.jwt.claims', json_build_object('sub', v_id, 'role', 'authenticated')::text, true);
      perform set_config('role', 'authenticated', true);
    end if;
    if p_esperado like 'filas=%' then
      execute 'select count(*) from (' || p_sql || ') as q' into v_cant;
      v_obtenido := 'filas=' || v_cant;
    elsif p_esperado like 'valor=%' then
      execute p_sql into v_valor;
      v_obtenido := 'valor=' || coalesce(v_valor, 'null');
    else
      execute p_sql;
      get diagnostics v_cant = row_count;
      v_obtenido := 'afectadas=' || v_cant;
    end if;
    perform set_config('role', 'none', true);
    perform set_config('request.jwt.claims', '', true);
  exception when others then
    v_obtenido := 'error: ' || sqlerrm; -- el subbloque se deshace y el rol vuelve solo
  end;
  insert into pasos values (p_proceso, (select count(*) + 1 from pasos where proceso = p_proceso), coalesce(p_correo, 'visitante'), p_paso, p_esperado, v_obtenido,
    v_obtenido = p_esperado
    or (p_esperado = 'error' and v_obtenido like 'error:%')
    or (p_esperado like 'error: %' and v_obtenido like p_esperado || '%'));
end;
$$;

-- Datos auxiliares: una cancha de El Potrero abierta de 8 a 23 todos los días
insert into public.canchas (id, complejo_id, nombre, deporte, tipo_piso, precio_hora)
values ('aa000000-0000-4000-8000-000000000007', 'c0000000-0000-4000-8000-000000000001', 'Cancha de integración', 'Fútbol 5', 'Sintético', 20000);
insert into public.horarios_disponibles (cancha_id, dia_semana, hora_apertura, hora_cierre)
select 'aa000000-0000-4000-8000-000000000007', d, '08:00', '23:00' from generate_series(1, 7) d;

-- =====================================================================
-- P1 · Reserva en línea, de punta a punta
-- =====================================================================
select pg_temp.paso('P1 Reserva en línea', null, 'El visitante ve la cancha en el catálogo',
  'select * from canchas where id = ''aa000000-0000-4000-8000-000000000007'' and activa', 'filas=1');
select pg_temp.paso('P1 Reserva en línea', null, 'El turno de dentro de 3 días a las 19 está libre en el calendario',
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(3, ''19:00''), pg_temp.en_dia(3, ''20:30''))', 'filas=0');
select pg_temp.paso('P1 Reserva en línea', 'martina@correo.com', 'Martina reserva de 19 a 20:30: queda Pendiente y a $ 30.000',
  'insert into reservas (id, cancha_id, inicio, fin) values (''ab000000-0000-4000-8000-000000000071'', ''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(3, ''19:00''), pg_temp.en_dia(3, ''20:30'')) returning estado || '' '' || precio_total', 'valor=pendiente 30000.00');
select pg_temp.paso('P1 Reserva en línea', null, 'El calendario público ya muestra el turno ocupado, sin datos personales',
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(3, ''19:00''), pg_temp.en_dia(3, ''20:30'')) where tipo = ''reserva''', 'filas=1');
select pg_temp.paso('P1 Reserva en línea', 'juan.perez@correo.com', 'Juan intenta el mismo horario: rechazado',
  'insert into reservas (cancha_id, inicio, fin) values (''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(3, ''19:30''), pg_temp.en_dia(3, ''20:30''))', 'error: El horario elegido ya está ocupado');
select pg_temp.paso('P1 Reserva en línea', 'diego@elpotrero.com', 'La reserva aparece en la agenda de Diego con la titular y el saldo',
  'select * from reservas_detalle where complejo_id = ''c0000000-0000-4000-8000-000000000001'' and fecha = (pg_temp.en_dia(3, ''19:00'') at time zone ''America/Argentina/Buenos_Aires'')::date and titular = ''Martina García'' and saldo = 30000', 'filas=1');
select pg_temp.paso('P1 Reserva en línea', 'diego@elpotrero.com', 'Diego confirma la reserva',
  'update reservas set estado = ''confirmada'' where id = ''ab000000-0000-4000-8000-000000000071''', 'afectadas=1');
select pg_temp.paso('P1 Reserva en línea', 'diego@elpotrero.com', 'Diego registra una seña de $ 10.000 por transferencia',
  'insert into pagos (id, reserva_id, tipo, monto, metodo, comprobante) values (''ad000000-0000-4000-8000-000000000071'', ''ab000000-0000-4000-8000-000000000071'', ''sena'', 10000, ''transferencia'', ''MP-99001'')', 'afectadas=1');
select pg_temp.paso('P1 Reserva en línea', 'martina@correo.com', 'En Mis reservas, Martina ve la reserva Confirmada con $ 10.000 pagados y $ 20.000 de saldo',
  'select estado || '' '' || pagado || '' '' || saldo from reservas_detalle where id = ''ab000000-0000-4000-8000-000000000071''', 'valor=confirmada 10000.00 20000.00');
select pg_temp.paso('P1 Reserva en línea', 'martina@correo.com', 'Martina ve el pago y quién lo registró no es ella (lo cargó el complejo)',
  'select * from pagos where reserva_id = ''ab000000-0000-4000-8000-000000000071'' and registrado_por <> auth.uid()', 'filas=1');
select pg_temp.paso('P1 Reserva en línea', 'diego@elpotrero.com', 'Diego no puede marcarla Completada antes de que empiece',
  'update reservas set estado = ''completada'' where id = ''ab000000-0000-4000-8000-000000000071''', 'error: La asistencia se marca desde la hora de inicio');
select pg_temp.paso('P1 Reserva en línea', 'admin@canchaya.com', 'El reporte de la administradora suma la reserva y la seña cobrada hoy',
  'select reservas || '' '' || ingresos || '' '' || transferencia from reporte_canchas(current_date, current_date + 3) where cancha_id = ''aa000000-0000-4000-8000-000000000007''', 'valor=1 10000.00 10000.00');
select pg_temp.paso('P1 Reserva en línea', 'diego@elpotrero.com', 'Diego no puede cobrar más que el saldo restante',
  'insert into pagos (reserva_id, tipo, monto, metodo) values (''ab000000-0000-4000-8000-000000000071'', ''pago'', 25000, ''efectivo'')', 'error: El monto supera el saldo pendiente ($ 20.000)');

-- =====================================================================
-- P2 · Mantenimiento de una cancha (bloqueo)
-- =====================================================================
select pg_temp.paso('P2 Bloqueo', 'diego@elpotrero.com', 'Diego bloquea la cancha dentro de 4 días de 10 a 12 por mantenimiento',
  'insert into bloqueos (id, cancha_id, inicio, fin, motivo, detalle) values (''ac000000-0000-4000-8000-000000000071'', ''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(4, ''10:00''), pg_temp.en_dia(4, ''12:00''), ''mantenimiento'', ''Cambio de red'')', 'afectadas=1');
select pg_temp.paso('P2 Bloqueo', null, 'El calendario público muestra la franja bloqueada, sin el motivo',
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(4, ''00:00''), pg_temp.en_dia(5, ''00:00'')) where tipo = ''bloqueo'' and motivo is null', 'filas=1');
select pg_temp.paso('P2 Bloqueo', 'martina@correo.com', 'Martina no puede reservar dentro del bloqueo',
  'insert into reservas (cancha_id, inicio, fin) values (''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(4, ''11:00''), pg_temp.en_dia(4, ''12:00''))', 'error: El horario elegido está bloqueado');
select pg_temp.paso('P2 Bloqueo', 'sofia@clubnorte.com', 'Sofía (Club Norte) no ve el bloqueo de otro complejo',
  'select * from bloqueos where id = ''ac000000-0000-4000-8000-000000000071''', 'filas=0');
select pg_temp.paso('P2 Bloqueo', 'diego@elpotrero.com', 'Terminado el arreglo antes de lo previsto, Diego quita el bloqueo',
  'delete from bloqueos where id = ''ac000000-0000-4000-8000-000000000071''', 'afectadas=1');
select pg_temp.paso('P2 Bloqueo', 'martina@correo.com', 'Ahora Martina sí puede reservar ese horario',
  'insert into reservas (id, cancha_id, inicio, fin) values (''ab000000-0000-4000-8000-000000000072'', ''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(4, ''11:00''), pg_temp.en_dia(4, ''12:00''))', 'afectadas=1');
select pg_temp.paso('P2 Bloqueo', 'martina@correo.com', 'Martina cancela esa reserva (faltan más de 12 h) y el horario vuelve a quedar libre',
  'update reservas set estado = ''cancelada'', motivo_cancelacion = ''Cambio de planes'' where id = ''ab000000-0000-4000-8000-000000000072''', 'afectadas=1');
select pg_temp.paso('P2 Bloqueo', null, 'El calendario ya no muestra la reserva cancelada',
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000007'', pg_temp.en_dia(4, ''00:00''), pg_temp.en_dia(5, ''00:00''))', 'filas=0');

-- =====================================================================
-- P3 · Gestión: una cancha nueva con su encargado
-- =====================================================================
select pg_temp.paso('P3 Gestión', 'admin@canchaya.com', 'Laura crea una cancha de pádel en Polideportivo Sur',
  'insert into canchas (id, complejo_id, nombre, deporte, tipo_piso, precio_hora, techada) values (''aa000000-0000-4000-8000-000000000008'', ''c0000000-0000-4000-8000-000000000003'', ''Pádel – Cancha C'', ''Pádel'', ''Sintético'', 15000, true)', 'afectadas=1');
select pg_temp.paso('P3 Gestión', 'admin@canchaya.com', 'Laura carga su horario de lunes a domingo, de 9 a 23',
  'insert into horarios_disponibles (cancha_id, dia_semana, hora_apertura, hora_cierre) select ''aa000000-0000-4000-8000-000000000008'', d, ''09:00'', ''23:00'' from generate_series(1, 7) d', 'afectadas=7');
select pg_temp.paso('P3 Gestión', null, 'La cancha nueva ya aparece en el catálogo con su complejo',
  'select c.* from canchas c join complejos k on k.id = c.complejo_id where c.id = ''aa000000-0000-4000-8000-000000000008'' and k.nombre = ''Polideportivo Sur''', 'filas=1');
select pg_temp.paso('P3 Gestión', 'juan.perez@correo.com', 'Juan la reserva dentro de 2 días de 20 a 21 a $ 15.000',
  'insert into reservas (id, cancha_id, inicio, fin) values (''ab000000-0000-4000-8000-000000000081'', ''aa000000-0000-4000-8000-000000000008'', pg_temp.en_dia(2, ''20:00''), pg_temp.en_dia(2, ''21:00'')) returning precio_total', 'valor=15000.00');
select pg_temp.paso('P3 Gestión', 'admin@canchaya.com', 'Laura sube el precio a $ 17.000',
  'update canchas set precio_hora = 17000 where id = ''aa000000-0000-4000-8000-000000000008''', 'afectadas=1');
select pg_temp.paso('P3 Gestión', 'juan.perez@correo.com', 'La reserva de Juan conserva el precio de $ 15.000 (RN03)',
  'select precio_total from reservas where id = ''ab000000-0000-4000-8000-000000000081''', 'valor=15000.00');
select pg_temp.paso('P3 Gestión', 'admin@canchaya.com', 'Laura asigna a Tomás como encargado de Polideportivo Sur',
  'update perfiles set rol = ''encargado'', complejo_id = ''c0000000-0000-4000-8000-000000000003'' where correo = ''tomas.acosta@correo.com''', 'afectadas=1');
select pg_temp.paso('P3 Gestión', 'tomas.acosta@correo.com', 'Tomás ve en su agenda la reserva de Juan en Polideportivo Sur',
  'select * from reservas_detalle where id = ''ab000000-0000-4000-8000-000000000081'' and titular = ''Juan Pérez''', 'filas=1');
select pg_temp.paso('P3 Gestión', 'tomas.acosta@correo.com', 'Tomás no ve las reservas de otras personas en El Potrero',
  'select * from reservas_detalle where complejo_id = ''c0000000-0000-4000-8000-000000000001'' and cliente_id is distinct from auth.uid()', 'filas=0');
select pg_temp.paso('P3 Gestión', 'tomas.acosta@correo.com', 'Pero sigue viendo las 2 reservas que él mismo hizo como cliente en El Potrero',
  'select * from reservas_detalle where complejo_id = ''c0000000-0000-4000-8000-000000000001'' and cliente_id = auth.uid()', 'filas=2');
select pg_temp.paso('P3 Gestión', 'admin@canchaya.com', 'Laura no puede desactivar la cancha mientras tenga la reserva de Juan (RN09)',
  'update canchas set activa = false where id = ''aa000000-0000-4000-8000-000000000008''', 'error: No se puede desactivar');
select pg_temp.paso('P3 Gestión', 'tomas.acosta@correo.com', 'Tomás cancela la reserva avisando a Juan',
  'update reservas set estado = ''cancelada'', motivo_cancelacion = ''Cierre de la cancha'' where id = ''ab000000-0000-4000-8000-000000000081''', 'afectadas=1');
select pg_temp.paso('P3 Gestión', 'admin@canchaya.com', 'Ahora Laura sí la desactiva (baja lógica)',
  'update canchas set activa = false where id = ''aa000000-0000-4000-8000-000000000008''', 'afectadas=1');
select pg_temp.paso('P3 Gestión', null, 'La cancha desactivada ya no aparece en el catálogo',
  'select * from canchas where id = ''aa000000-0000-4000-8000-000000000008''', 'filas=0');
select pg_temp.paso('P3 Gestión', 'juan.perez@correo.com', 'Juan sigue viendo la reserva cancelada en su historial, con el motivo',
  'select estado || '': '' || motivo_cancelacion from reservas_detalle where id = ''ab000000-0000-4000-8000-000000000081''', 'valor=cancelada: Cierre de la cancha');

-- ---------------------------------------------------------------------
-- Limpieza: se borra lo creado y Tomás vuelve a ser cliente
-- ---------------------------------------------------------------------
reset role;
update public.perfiles set rol = 'cliente', complejo_id = null where correo = 'tomas.acosta@correo.com';
delete from public.pagos where reserva_id in (select id from public.reservas where cancha_id in ('aa000000-0000-4000-8000-000000000007', 'aa000000-0000-4000-8000-000000000008'));
delete from public.reservas where cancha_id in ('aa000000-0000-4000-8000-000000000007', 'aa000000-0000-4000-8000-000000000008');
delete from public.bloqueos where cancha_id in ('aa000000-0000-4000-8000-000000000007', 'aa000000-0000-4000-8000-000000000008');
delete from public.horarios_disponibles where cancha_id in ('aa000000-0000-4000-8000-000000000007', 'aa000000-0000-4000-8000-000000000008');
delete from public.canchas where id in ('aa000000-0000-4000-8000-000000000007', 'aa000000-0000-4000-8000-000000000008');

select proceso, n, usuario, paso, esperado, obtenido, ok,
       (select count(*) filter (where ok) || ' de ' || count(*) || ' pasos correctos' from pasos) as resumen
  from pasos
 order by proceso, n;
