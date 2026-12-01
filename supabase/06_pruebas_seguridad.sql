-- =====================================================================
-- CanchaYa · Etapa 6 · Script 06: pruebas de reglas de negocio y RLS
-- ---------------------------------------------------------------------
-- Ejecuta 72 pruebas automáticas haciéndose pasar por cada tipo de
-- usuario (visitante, cliente, encargado, administrador y cuenta
-- desactivada), igual que lo haría una petición de la aplicación con su
-- token. Cada prueba se deshace al terminar, así que no modifica los
-- datos. Al final muestra una tabla con el resultado esperado, el
-- obtenido y si coinciden (columna ok).
--
-- Requiere haber ejecutado los scripts 01 a 04. Las cantidades esperadas
-- son las de los datos recién cargados: si se ejecutó 05_consultas_prueba.sql,
-- volver a ejecutar 04_datos_prueba.sql antes. Se puede repetir todas las
-- veces que se quiera desde el SQL Editor de Supabase.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Mecanismo de prueba
-- ---------------------------------------------------------------------
create temp table if not exists resultados (
  n         int,
  usuario   text,
  prueba    text,
  esperado  text,
  obtenido  text,
  ok        boolean
);
truncate resultados;

-- Fecha y hora de Argentina "dentro de N días a las HH:MM"
create or replace function pg_temp.en_dia(p_dias int, p_hora time) returns timestamptz
language sql as $$
  select (((now() at time zone 'America/Argentina/Buenos_Aires')::date + p_dias) + p_hora)
         at time zone 'America/Argentina/Buenos_Aires'
$$;

-- Ejecuta p_sql como p_correo (null = visitante sin sesión) y compara.
-- p_esperado:  'filas=N'      cantidad de filas que devuelve un SELECT
--              'afectadas=N'  filas modificadas por un INSERT/UPDATE/DELETE
--              'valor=X'      primer valor que devuelve la consulta
--              'error'        la operación tiene que fallar
--              'error: texto' tiene que fallar con un mensaje que empiece así
create or replace function pg_temp.probar(p_prueba text, p_correo text, p_sql text, p_esperado text)
returns void
language plpgsql as $$
declare
  v_id       uuid;
  v_obtenido text;
  v_cant     bigint;
  v_valor    text;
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
    -- Se fuerza un error para deshacer lo que hizo la prueba
    raise exception using errcode = 'CYZZZ', message = v_obtenido;
  exception
    when sqlstate 'CYZZZ' then v_obtenido := sqlerrm;
    when others then v_obtenido := 'error: ' || sqlerrm;
  end;
  insert into resultados
  values ((select count(*) + 1 from resultados), coalesce(p_correo, 'visitante'), p_prueba, p_esperado, v_obtenido,
          v_obtenido = p_esperado
          or (p_esperado = 'error' and v_obtenido like 'error:%')
          or (p_esperado like 'error: %' and v_obtenido like p_esperado || '%'));
end;
$$;

-- ---------------------------------------------------------------------
-- Datos auxiliares de las pruebas: una cancha de El Potrero abierta de
-- 8 a 23 todos los días, con reservas, bloqueos y un pago conocidos.
-- (Se borran al final del script.)
-- ---------------------------------------------------------------------
delete from public.pagos where id = 'ad000000-0000-4000-8000-000000000001';
delete from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000001';
delete from public.bloqueos where cancha_id = 'aa000000-0000-4000-8000-000000000001';
delete from public.horarios_disponibles where cancha_id = 'aa000000-0000-4000-8000-000000000001';
delete from public.canchas where id = 'aa000000-0000-4000-8000-000000000001';

insert into public.canchas (id, complejo_id, nombre, deporte, tipo_piso, precio_hora)
values ('aa000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001', 'Cancha de pruebas', 'Fútbol 5', 'Sintético', 20000);
insert into public.horarios_disponibles (cancha_id, dia_semana, hora_apertura, hora_cierre)
select 'aa000000-0000-4000-8000-000000000001', d, '08:00', '23:00' from generate_series(1, 7) d;

insert into public.reservas (id, cancha_id, cliente_id, inicio, fin, estado, precio_total, creada_por, cancelada_en)
select r.id::uuid, 'aa000000-0000-4000-8000-000000000001', p.id, pg_temp.en_dia(r.dia, r.desde), pg_temp.en_dia(r.dia, r.hasta),
       r.estado::public.estado_reserva, 1, p.id, case when r.estado = 'cancelada' then now() end
  from (values
    ('ab000000-0000-4000-8000-000000000001', 'martina@correo.com',    0, '08:00'::time, '09:00'::time, 'confirmada'),
    ('ab000000-0000-4000-8000-000000000002', 'martina@correo.com',    3, '10:00', '11:00', 'pendiente'),
    ('ab000000-0000-4000-8000-000000000003', 'juan.perez@correo.com', 3, '15:00', '16:00', 'pendiente'),
    ('ab000000-0000-4000-8000-000000000004', 'juan.perez@correo.com', 3, '17:00', '18:00', 'cancelada'),
    ('ab000000-0000-4000-8000-000000000005', 'juan.perez@correo.com', 3, '19:00', '20:00', 'confirmada')
  ) as r(id, correo, dia, desde, hasta, estado)
  join public.perfiles p on p.correo = r.correo;

insert into public.bloqueos (id, cancha_id, inicio, fin, motivo, detalle, creado_por)
select b.id::uuid, 'aa000000-0000-4000-8000-000000000001', pg_temp.en_dia(b.dia, b.desde), pg_temp.en_dia(b.dia, b.hasta),
       'mantenimiento', 'Prueba', (select id from public.perfiles where correo = 'diego@elpotrero.com')
  from (values
    ('ac000000-0000-4000-8000-000000000001',  4, '10:00'::time, '12:00'::time),
    ('ac000000-0000-4000-8000-000000000002', -1, '10:00', '11:00')
  ) as b(id, dia, desde, hasta);

insert into public.pagos (id, reserva_id, tipo, monto, metodo, registrado_por)
values ('ad000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000005', 'sena', 5000, 'efectivo',
        (select id from public.perfiles where correo = 'diego@elpotrero.com'));

-- ---------------------------------------------------------------------
-- Visitante (sin sesión)
-- ---------------------------------------------------------------------
select pg_temp.probar('Ve el catálogo: 9 canchas activas + la de pruebas', null,
  'select * from canchas', 'filas=10');
select pg_temp.probar('No ve canchas desactivadas', null,
  'select * from canchas where not activa', 'filas=0');
select pg_temp.probar('No puede leer reservas', null,
  'select * from reservas', 'error');
select pg_temp.probar('No puede leer perfiles', null,
  'select * from perfiles', 'error');
select pg_temp.probar('Ve los turnos ocupados de una cancha (4 reservas y 1 bloqueo en la de pruebas)', null,
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(0, ''00:00''), pg_temp.en_dia(7, ''00:00''))', 'filas=5');
select pg_temp.probar('No ve el motivo de los bloqueos', null,
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(0, ''00:00''), pg_temp.en_dia(7, ''00:00'')) where motivo is not null', 'filas=0');
select pg_temp.probar('No puede reservar sin iniciar sesión', null,
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''), 1)', 'error');

-- ---------------------------------------------------------------------
-- Cliente: Martina
-- ---------------------------------------------------------------------
select pg_temp.probar('Ve solo sus reservas (6 de los datos de prueba + 2 auxiliares)', 'martina@correo.com',
  'select * from reservas', 'filas=8');
select pg_temp.probar('No ve reservas de otros clientes', 'martina@correo.com',
  'select * from reservas_detalle where cliente_id <> auth.uid()', 'filas=0');
select pg_temp.probar('No ve perfiles de otras personas', 'martina@correo.com',
  'select * from perfiles where id <> auth.uid()', 'filas=0');
select pg_temp.probar('Ve los pagos de sus reservas y de nadie más', 'martina@correo.com',
  'select * from pagos', 'filas=4');
select pg_temp.probar('Reserva un horario libre', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:30''), 1)', 'afectadas=1');
select pg_temp.probar('El precio lo calcula la base: 1,5 h × $ 20.000 aunque mande $ 1 (RN03)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:30''), 1) returning precio_total', 'valor=30000.00');
select pg_temp.probar('Aunque mande otro cliente y estado Confirmada, la reserva queda a su nombre y Pendiente', 'martina@correo.com',
  format('insert into reservas (cancha_id, inicio, fin, precio_total, estado, cliente_id) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''), 1, ''confirmada'', %L) returning (cliente_id = auth.uid())::text || '' '' || estado',
         (select id from public.perfiles where correo = 'juan.perez@correo.com')), 'valor=true pendiente');
select pg_temp.probar('No reserva un horario ocupado (RN01)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''15:30''), pg_temp.en_dia(3, ''16:30''), 1)', 'error: El horario elegido ya está ocupado');
select pg_temp.probar('No reserva un horario bloqueado (RN01)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(4, ''11:00''), pg_temp.en_dia(4, ''12:00''), 1)', 'error: El horario elegido está bloqueado');
select pg_temp.probar('Puede reservar justo cuando termina otro turno (límite compartido)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''16:00''), pg_temp.en_dia(3, ''17:00''), 1)', 'afectadas=1');
select pg_temp.probar('No reserva fuera del horario de apertura (RN02)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''ca000000-0000-4000-8000-000000000011'', pg_temp.en_dia(3, ''07:00''), pg_temp.en_dia(3, ''08:00''), 1)', 'error: El horario está fuera de la apertura');
select pg_temp.probar('No reserva menos de 1 hora (RN02)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''12:30''), 1)', 'error: La reserva tiene que durar al menos 1 hora');
select pg_temp.probar('No reserva fuera de los bloques de 30 minutos (RN02)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:15''), pg_temp.en_dia(3, ''13:15''), 1)', 'error: Los horarios se reservan en bloques de 30 minutos');
select pg_temp.probar('No reserva en el pasado (RN02)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(-1, ''12:00''), pg_temp.en_dia(-1, ''13:00''), 1)', 'error: El horario elegido ya pasó');
select pg_temp.probar('No reserva una cancha desactivada (RN09)', 'martina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''ca000000-0000-4000-8000-000000000024'', pg_temp.en_dia(3, ''10:00''), pg_temp.en_dia(3, ''11:00''), 1)', 'error: La cancha no está disponible para reservar');
select pg_temp.probar('Cancela su reserva con más de 12 h de anticipación (RN04)', 'martina@correo.com',
  'update reservas set estado = ''cancelada'', motivo_cancelacion = ''Prueba'' where id = ''ab000000-0000-4000-8000-000000000002''', 'afectadas=1');
select pg_temp.probar('No cancela con menos de 12 h de anticipación (RN04)', 'martina@correo.com',
  'update reservas set estado = ''cancelada'' where id = ''ab000000-0000-4000-8000-000000000001''', 'error: Faltan menos de 12 horas');
select pg_temp.probar('No puede confirmar su propia reserva (RN05)', 'martina@correo.com',
  'update reservas set estado = ''confirmada'' where id = ''ab000000-0000-4000-8000-000000000002''', 'error: Solo podés cancelar tus reservas');
select pg_temp.probar('No puede cancelar reservas de otro cliente (RN08)', 'martina@correo.com',
  'update reservas set estado = ''cancelada'' where id = ''ab000000-0000-4000-8000-000000000003''', 'afectadas=0');
select pg_temp.probar('No puede cambiar el horario de una reserva', 'martina@correo.com',
  'update reservas set inicio = inicio + interval ''1 hour'' where id = ''ab000000-0000-4000-8000-000000000002''', 'error');
select pg_temp.probar('No puede borrar reservas (RN07)', 'martina@correo.com',
  'delete from reservas where id = ''ab000000-0000-4000-8000-000000000002''', 'error');
select pg_temp.probar('No puede registrar pagos', 'martina@correo.com',
  'insert into pagos (reserva_id, tipo, monto, metodo) values (''ab000000-0000-4000-8000-000000000002'', ''pago'', 20000, ''efectivo'')', 'error');
select pg_temp.probar('Edita su nombre y teléfono', 'martina@correo.com',
  'update perfiles set telefono = ''11 5555-0143'' where id = auth.uid()', 'afectadas=1');
select pg_temp.probar('No puede darse rol de administrador', 'martina@correo.com',
  'update perfiles set rol = ''administrador'' where id = auth.uid()', 'error: Solo el administrador puede cambiar el rol');
select pg_temp.probar('No puede buscar clientes', 'martina@correo.com',
  'select * from buscar_clientes('''')', 'error');

-- ---------------------------------------------------------------------
-- Encargado: Diego (El Potrero)
-- ---------------------------------------------------------------------
select pg_temp.probar('Ve solo reservas de su complejo', 'diego@elpotrero.com',
  'select * from reservas_detalle where complejo_id <> ''c0000000-0000-4000-8000-000000000001''', 'filas=0');
select pg_temp.probar('Ve todas las reservas de su complejo (18 + 5 auxiliares)', 'diego@elpotrero.com',
  'select * from reservas', 'filas=23');
select pg_temp.probar('Ve el motivo de los bloqueos de su complejo', 'diego@elpotrero.com',
  'select * from ocupacion_cancha(''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(0, ''00:00''), pg_temp.en_dia(7, ''00:00'')) where motivo is not null', 'filas=1');
select pg_temp.probar('No ve perfiles de clientes ajenos a su complejo', 'diego@elpotrero.com',
  'select * from perfiles where correo = ''carlos.medina@correo.com''', 'filas=0');
-- (Lo esperado se cuenta en la base: así la prueba sirve aunque se agreguen cuentas de prueba)
select pg_temp.probar('Busca clientes para una reserva manual: solo los activos (Carlos está desactivado)', 'diego@elpotrero.com',
  'select * from buscar_clientes('''')', 'filas=' || (select count(*) from public.perfiles where rol = 'cliente' and activo));
select pg_temp.probar('Carga una reserva manual: nace Confirmada (RN11)', 'diego@elpotrero.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total, nombre_contacto, telefono_contacto) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''), 1, ''Los Halcones'', ''11 4000-2222'') returning estado', 'valor=confirmada');
select pg_temp.probar('Reserva manual sin nombre ni teléfono: rechazada (RN11)', 'diego@elpotrero.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''), 1)', 'error: Ingresá el nombre y el teléfono');
select pg_temp.probar('No carga reservas en otro complejo (RN08)', 'diego@elpotrero.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total, nombre_contacto, telefono_contacto) values (''ca000000-0000-4000-8000-000000000031'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''), 1, ''Los Halcones'', ''11 4000-2222'')', 'error');
select pg_temp.probar('Confirma una reserva Pendiente (RN05)', 'diego@elpotrero.com',
  'update reservas set estado = ''confirmada'' where id = ''ab000000-0000-4000-8000-000000000003''', 'afectadas=1');
select pg_temp.probar('No reactiva una reserva Cancelada (RN05)', 'diego@elpotrero.com',
  'update reservas set estado = ''confirmada'' where id = ''ab000000-0000-4000-8000-000000000004''', 'error: No se puede pasar de Cancelada a Confirmada');
select pg_temp.probar('No marca asistencia antes de la hora de inicio (RN05)', 'diego@elpotrero.com',
  'update reservas set estado = ''completada'' where id = ''ab000000-0000-4000-8000-000000000005''', 'error: La asistencia se marca desde la hora de inicio');
select pg_temp.probar('Registra una seña dentro del saldo (RN06)', 'diego@elpotrero.com',
  'insert into pagos (reserva_id, tipo, monto, metodo) values (''ab000000-0000-4000-8000-000000000003'', ''sena'', 5000, ''transferencia'')', 'afectadas=1');
select pg_temp.probar('No registra un pago mayor que el saldo (RN06)', 'diego@elpotrero.com',
  'insert into pagos (reserva_id, tipo, monto, metodo) values (''ab000000-0000-4000-8000-000000000005'', ''pago'', 20000, ''efectivo'')', 'error: El monto supera el saldo pendiente ($ 15.000)');
select pg_temp.probar('No registra pagos en reservas canceladas (RN06)', 'diego@elpotrero.com',
  'insert into pagos (reserva_id, tipo, monto, metodo) values (''ab000000-0000-4000-8000-000000000004'', ''pago'', 1000, ''efectivo'')', 'error: No se registran pagos en reservas canceladas');
select pg_temp.probar('Anula un pago (RN07)', 'diego@elpotrero.com',
  'update pagos set estado = ''anulado'' where id = ''ad000000-0000-4000-8000-000000000001''', 'afectadas=1');
select pg_temp.probar('No modifica el monto de un pago (RN07)', 'diego@elpotrero.com',
  'update pagos set monto = 1 where id = ''ad000000-0000-4000-8000-000000000001''', 'error');
select pg_temp.probar('No bloquea encima de una reserva activa (RN10)', 'diego@elpotrero.com',
  'insert into bloqueos (cancha_id, inicio, fin, motivo) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''09:00''), pg_temp.en_dia(3, ''11:00''), ''mantenimiento'')', 'error: Hay una reserva activa en esa franja');
select pg_temp.probar('Bloquea una franja libre de su complejo', 'diego@elpotrero.com',
  'insert into bloqueos (cancha_id, inicio, fin, motivo) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(5, ''10:00''), pg_temp.en_dia(5, ''12:00''), ''torneo'')', 'afectadas=1');
select pg_temp.probar('Bloqueo con motivo «otro» sin detalle: rechazado (RN10)', 'diego@elpotrero.com',
  'insert into bloqueos (cancha_id, inicio, fin, motivo) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(5, ''14:00''), pg_temp.en_dia(5, ''15:00''), ''otro'')', 'error: Contá brevemente el motivo');
select pg_temp.probar('No bloquea canchas de otro complejo', 'diego@elpotrero.com',
  'insert into bloqueos (cancha_id, inicio, fin, motivo) values (''ca000000-0000-4000-8000-000000000031'', pg_temp.en_dia(5, ''10:00''), pg_temp.en_dia(5, ''12:00''), ''torneo'')', 'error');
select pg_temp.probar('Quita un bloqueo que todavía no empezó', 'diego@elpotrero.com',
  'delete from bloqueos where id = ''ac000000-0000-4000-8000-000000000001''', 'afectadas=1');
select pg_temp.probar('No quita un bloqueo que ya empezó (CU02)', 'diego@elpotrero.com',
  'delete from bloqueos where id = ''ac000000-0000-4000-8000-000000000002''', 'error: Solo se pueden quitar bloqueos que todavía no empezaron');
select pg_temp.probar('No cambia precios de canchas (solo consulta)', 'diego@elpotrero.com',
  'update canchas set precio_hora = 1 where id = ''ca000000-0000-4000-8000-000000000011''', 'afectadas=0');
select pg_temp.probar('No crea complejos', 'diego@elpotrero.com',
  'insert into complejos (nombre, direccion, telefono) values (''Nuevo'', ''Calle 123'', ''11 4000-0000'')', 'error');
select pg_temp.probar('No ve el reporte de otros complejos', 'diego@elpotrero.com',
  'select * from reporte_canchas(current_date - 30, current_date, ''c0000000-0000-4000-8000-000000000002'') where reservas > 0 or ingresos > 0', 'filas=0');

-- ---------------------------------------------------------------------
-- Administradora: Laura
-- ---------------------------------------------------------------------
select pg_temp.probar('Ve todas las reservas (23 + 5 auxiliares)', 'admin@canchaya.com',
  'select * from reservas', 'filas=28');
select pg_temp.probar('Ve todas las cuentas', 'admin@canchaya.com',
  'select * from perfiles', 'filas=' || (select count(*) from public.perfiles));
select pg_temp.probar('Crea un complejo', 'admin@canchaya.com',
  'insert into complejos (nombre, direccion, telefono) values (''Complejo Oeste'', ''Av. Rivadavia 9000'', ''11 4600-1234'')', 'afectadas=1');
select pg_temp.probar('No repite el nombre de un complejo', 'admin@canchaya.com',
  'insert into complejos (nombre, direccion, telefono) values (''el potrero'', ''Otra calle 123'', ''11 4600-1234'')', 'error');
select pg_temp.probar('Cambia el precio de una cancha', 'admin@canchaya.com',
  'update canchas set precio_hora = 22000 where id = ''aa000000-0000-4000-8000-000000000001''', 'afectadas=1');
select pg_temp.probar('No guarda un precio menor o igual a cero', 'admin@canchaya.com',
  'update canchas set precio_hora = 0 where id = ''aa000000-0000-4000-8000-000000000001''', 'error');
select pg_temp.probar('No desactiva una cancha con reservas futuras (RN09)', 'admin@canchaya.com',
  'update canchas set activa = false where id = ''aa000000-0000-4000-8000-000000000001''', 'error: No se puede desactivar');
select pg_temp.probar('Desactiva una cancha sin reservas futuras (baja lógica)', 'admin@canchaya.com',
  'update canchas set activa = false where id = ''ca000000-0000-4000-8000-000000000032''', 'afectadas=1');
select pg_temp.probar('No puede borrar canchas (solo baja lógica)', 'admin@canchaya.com',
  'delete from canchas where id = ''ca000000-0000-4000-8000-000000000032''', 'error');
select pg_temp.probar('Asigna un encargado a un complejo', 'admin@canchaya.com',
  'update perfiles set rol = ''encargado'', complejo_id = ''c0000000-0000-4000-8000-000000000003'' where correo = ''tomas.acosta@correo.com''', 'afectadas=1');
select pg_temp.probar('Un encargado sin complejo: rechazado (RN12)', 'admin@canchaya.com',
  'update perfiles set rol = ''encargado'' where correo = ''lucas.f@correo.com''', 'error');
select pg_temp.probar('No puede quitarse su propio rol', 'admin@canchaya.com',
  'update perfiles set rol = ''cliente'' where id = auth.uid()', 'error: No podés cambiar tu propio rol');
select pg_temp.probar('No puede borrar reservas (RN07)', 'admin@canchaya.com',
  'delete from reservas where id = ''ab000000-0000-4000-8000-000000000002''', 'error');
select pg_temp.probar('Obtiene el reporte de las 10 canchas activas', 'admin@canchaya.com',
  'select * from reporte_canchas(current_date - 30, current_date)', 'filas=10');

-- ---------------------------------------------------------------------
-- Cuenta desactivada: Carlos (RN12)
-- ---------------------------------------------------------------------
select pg_temp.probar('Una cuenta desactivada no puede reservar', 'carlos.medina@correo.com',
  'insert into reservas (cancha_id, inicio, fin, precio_total) values (''aa000000-0000-4000-8000-000000000001'', pg_temp.en_dia(3, ''12:00''), pg_temp.en_dia(3, ''13:00''), 1)', 'error');

-- ---------------------------------------------------------------------
-- Limpieza de los datos auxiliares y resultado
-- ---------------------------------------------------------------------
delete from public.pagos where reserva_id in (select id from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000001');
delete from public.reservas where cancha_id = 'aa000000-0000-4000-8000-000000000001';
delete from public.bloqueos where cancha_id = 'aa000000-0000-4000-8000-000000000001';
delete from public.horarios_disponibles where cancha_id = 'aa000000-0000-4000-8000-000000000001';
delete from public.canchas where id = 'aa000000-0000-4000-8000-000000000001';

select n, usuario, prueba, esperado, obtenido, ok,
       (select count(*) filter (where ok) || ' de ' || count(*) || ' pruebas correctas' from resultados) as resumen
  from resultados
 order by n;
