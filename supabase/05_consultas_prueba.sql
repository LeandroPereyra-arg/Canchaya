-- =====================================================================
-- CanchaYa · Etapa 6 · Script 05: consultas de comprobación
-- ---------------------------------------------------------------------
-- Selección, inserción, actualización y eliminación sobre los datos de
-- prueba, con consultas que unen varias tablas (JOIN). En el SQL Editor
-- de Supabase conviene ejecutarlas de a una: seleccionar la consulta y
-- presionar Ctrl + Enter (el editor muestra el resultado de la última).
--
-- Las consultas 8 a 16 modifican datos. Para volver al estado inicial,
-- ejecutar de nuevo 04_datos_prueba.sql.
-- =====================================================================

-- =========================== SELECCIÓN ===============================

-- 1. Catálogo: canchas activas con los datos de su complejo (JOIN)
select k.nombre as complejo, c.nombre as cancha, c.deporte, c.tipo_piso,
       public.pesos(c.precio_hora) as precio_hora, c.techada
  from public.canchas c
  join public.complejos k on k.id = c.complejo_id
 where c.activa and k.activo
 order by k.nombre, c.nombre;

-- 2. Agenda de hoy de El Potrero: reservas con cancha, titular y saldo (4 tablas)
select to_char(public.hora_arg(r.inicio), 'HH24:MI') || '–' || to_char(public.hora_arg(r.fin), 'HH24:MI') as horario,
       c.nombre as cancha,
       coalesce(p.nombre, r.nombre_contacto) as titular,
       r.estado,
       public.pesos(r.precio_total) as total,
       public.pesos(r.precio_total - coalesce(sum(g.monto) filter (where g.estado = 'registrado'), 0)) as saldo
  from public.reservas r
  join public.canchas c on c.id = r.cancha_id
  left join public.perfiles p on p.id = r.cliente_id
  left join public.pagos g on g.reserva_id = r.id
 where c.complejo_id = 'c0000000-0000-4000-8000-000000000001'
   and public.hora_arg(r.inicio)::date = public.hora_arg(now())::date
   and r.estado <> 'cancelada'
 group by r.id, c.nombre, p.nombre
 order by c.nombre, r.inicio;

-- 3. Historial de Martina con complejo, cancha y lo pagado (vista reservas_detalle)
select to_char(public.hora_arg(inicio), 'DD/MM HH24:MI') as turno,
       complejo ->> 'nombre' as complejo, cancha ->> 'nombre' as cancha,
       estado, public.pesos(precio_total) as total, public.pesos(pagado) as pagado, public.pesos(saldo) as saldo
  from public.reservas_detalle
 where cliente_id = (select id from public.perfiles where correo = 'martina@correo.com')
 order by inicio desc;

-- 4. Ingresos cobrados por complejo y método de pago en los últimos 30 días (4 tablas, GROUP BY)
select k.nombre as complejo,
       public.pesos(sum(g.monto) filter (where g.metodo = 'efectivo'))      as efectivo,
       public.pesos(sum(g.monto) filter (where g.metodo = 'transferencia')) as transferencia,
       public.pesos(sum(g.monto)) as total,
       count(*) as pagos
  from public.pagos g
  join public.reservas r  on r.id = g.reserva_id
  join public.canchas c   on c.id = r.cancha_id
  join public.complejos k on k.id = c.complejo_id
 where g.estado = 'registrado' and g.fecha >= now() - interval '30 days'
 group by k.nombre
 order by sum(g.monto) desc;

-- 5. Ocupación de los últimos 7 días por cancha (función con JOIN y generate_series)
select complejo, cancha, reservas, horas_reservadas, horas_disponibles,
       round(100 * horas_reservadas / nullif(horas_disponibles, 0)) || ' %' as ocupacion,
       public.pesos(ingresos) as ingresos
  from public.reporte_canchas(current_date - 6, current_date)
 order by horas_reservadas desc;

-- 6. Reservas activas con saldo pendiente (para cobrar)
select to_char(public.hora_arg(inicio), 'DD/MM HH24:MI') as turno, complejo ->> 'nombre' as complejo,
       cancha ->> 'nombre' as cancha, titular, telefono_titular, public.pesos(saldo) as saldo
  from public.reservas_detalle
 where estado in ('pendiente', 'confirmada') and saldo > 0
 order by inicio;

-- 7. Clientes con más reservas no canceladas (JOIN, GROUP BY y HAVING)
select p.nombre, p.correo, count(r.id) as reservas, public.pesos(sum(r.precio_total)) as facturado
  from public.perfiles p
  join public.reservas r on r.cliente_id = p.id and r.estado <> 'cancelada'
 where p.rol = 'cliente'
 group by p.id
having count(r.id) >= 2
 order by reservas desc, p.nombre;

-- =========================== INSERCIÓN ===============================

-- 8. Alta de un complejo, una cancha y su horario de lunes a domingo
insert into public.complejos (id, nombre, direccion, telefono, correo)
values ('c0000000-0000-4000-8000-000000000004', 'Complejo Oeste', 'Av. Rivadavia 9000, Floresta', '11 4600-1234', 'hola@complejooeste.com')
on conflict (id) do nothing
returning id, nombre;

insert into public.canchas (id, complejo_id, nombre, deporte, tipo_piso, precio_hora, techada, descripcion)
values ('ca000000-0000-4000-8000-000000000041', 'c0000000-0000-4000-8000-000000000004',
        'Fútbol 5 – Cancha Única', 'Fútbol 5', 'Sintético', 19000, false, 'Cancha nueva para probar el alta.')
on conflict (id) do nothing
returning id, nombre, precio_hora;

insert into public.horarios_disponibles (cancha_id, dia_semana, hora_apertura, hora_cierre)
select 'ca000000-0000-4000-8000-000000000041', d, '10:00', '23:00' from generate_series(1, 7) d
on conflict (cancha_id, dia_semana) do nothing
returning dia_semana, hora_apertura, hora_cierre;

-- 9. Reserva manual para pasado mañana de 20 a 21:30. El precio lo calcula
--    el disparador (1,5 h × $ 19.000 = $ 28.500) aunque se envíe 1.
insert into public.reservas (cancha_id, nombre_contacto, telefono_contacto, inicio, fin, estado, precio_total, creada_por)
values ('ca000000-0000-4000-8000-000000000041', 'Equipo Los Cóndores', '11 4321-5678',
        ((public.hora_arg(now())::date + 2) + time '20:00') at time zone 'America/Argentina/Buenos_Aires',
        ((public.hora_arg(now())::date + 2) + time '21:30') at time zone 'America/Argentina/Buenos_Aires',
        'confirmada', 1, (select id from public.perfiles where correo = 'admin@canchaya.com'))
returning id, estado, public.pesos(precio_total) as precio_total;

-- 10. Seña de $ 10.000 para esa reserva
insert into public.pagos (reserva_id, tipo, monto, metodo, comprobante, registrado_por)
select r.id, 'sena', 10000, 'transferencia', 'MP-70001', (select id from public.perfiles where correo = 'admin@canchaya.com')
  from public.reservas r
 where r.cancha_id = 'ca000000-0000-4000-8000-000000000041' and r.estado = 'confirmada'
 order by r.creada_en desc
 limit 1
returning reserva_id, public.pesos(monto) as monto;

-- ========================== ACTUALIZACIÓN ============================

-- 11. Aumento de precio de la cancha nueva: la reserva ya hecha conserva su precio (RN03)
update public.canchas set precio_hora = 21000
 where id = 'ca000000-0000-4000-8000-000000000041'
returning nombre, public.pesos(precio_hora) as precio_nuevo;

select c.nombre, public.pesos(c.precio_hora) as precio_actual, public.pesos(r.precio_total) as precio_de_la_reserva
  from public.reservas r join public.canchas c on c.id = r.cancha_id
 where c.id = 'ca000000-0000-4000-8000-000000000041';

-- 12. Confirmar la reserva Pendiente de Martina para mañana
update public.reservas set estado = 'confirmada'
 where id = 'e0000000-0000-4000-8000-000000000012' and estado = 'pendiente'
returning id, estado;

-- 13. Cancelar la reserva de Lucas en Polideportivo Sur (guarda fecha y motivo)
update public.reservas set estado = 'cancelada', motivo_cancelacion = 'Lluvia pronosticada'
 where id = 'e0000000-0000-4000-8000-000000000016' and estado in ('pendiente', 'confirmada')
returning id, estado, to_char(public.hora_arg(cancelada_en), 'DD/MM HH24:MI') as cancelada_en, motivo_cancelacion;

-- =========================== ELIMINACIÓN =============================

-- 14. La cancha nueva deja de abrir los domingos: se elimina ese horario
delete from public.horarios_disponibles
 where cancha_id = 'ca000000-0000-4000-8000-000000000041' and dia_semana = 7
returning cancha_id, dia_semana;

-- 15. Se quita el bloqueo por torneo de pasado mañana (todavía no empezó)
delete from public.bloqueos where id = 'b0000000-0000-4000-8000-000000000002'
returning id, motivo, detalle;

-- 16. Baja lógica: no se borra la cancha (tiene historial), se desactiva.
--     Primero hay que cancelar su reserva activa (RN09).
update public.reservas set estado = 'cancelada', motivo_cancelacion = 'Cierre de la cancha'
 where cancha_id = 'ca000000-0000-4000-8000-000000000041' and estado in ('pendiente', 'confirmada');
update public.canchas set activa = false
 where id = 'ca000000-0000-4000-8000-000000000041'
returning nombre, activa;

-- Comprobación final: la cancha ya no aparece en el catálogo pero conserva su reserva y su pago
select c.nombre, c.activa, count(distinct r.id) as reservas, count(g.id) as pagos
  from public.canchas c
  left join public.reservas r on r.cancha_id = c.id
  left join public.pagos g on g.reserva_id = r.id
 where c.id = 'ca000000-0000-4000-8000-000000000041'
 group by c.id;
