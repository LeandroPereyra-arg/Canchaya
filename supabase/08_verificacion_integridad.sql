-- =====================================================================
-- CanchaYa · Etapa 8 · Script 08: verificación de integridad de los datos
-- ---------------------------------------------------------------------
-- Revisa los datos guardados (no los modifica) y cuenta los registros que
-- violarían una regla. En una base sana, la columna «problemas» es 0 en
-- todas las filas. Sirve para revisar la base después de cargar datos,
-- de una importación o de cambios hechos a mano desde el panel.
-- =====================================================================
with controles (orden, control, regla, problemas) as (
  -- Relaciones
  select 1, 'Perfiles sin cuenta de Auth', 'Relación 1 a 1 con auth.users',
         (select count(*) from public.perfiles p where not exists (select 1 from auth.users u where u.id = p.id))
  union all
  select 2, 'Cuentas de Auth sin perfil', 'El disparador crea el perfil al registrarse',
         (select count(*) from auth.users u where not exists (select 1 from public.perfiles p where p.id = u.id))
  union all
  select 3, 'Canchas de complejos inexistentes', 'FK canchas.complejo_id',
         (select count(*) from public.canchas c where not exists (select 1 from public.complejos k where k.id = c.complejo_id))
  union all
  select 4, 'Reservas de canchas o clientes inexistentes', 'FK reservas.cancha_id y cliente_id',
         (select count(*) from public.reservas r
           where not exists (select 1 from public.canchas c where c.id = r.cancha_id)
              or (r.cliente_id is not null and not exists (select 1 from public.perfiles p where p.id = r.cliente_id)))
  union all
  select 5, 'Pagos de reservas inexistentes', 'FK pagos.reserva_id',
         (select count(*) from public.pagos g where not exists (select 1 from public.reservas r where r.id = g.reserva_id))
  -- Duplicados
  union all
  select 6, 'Correos repetidos', 'RN12: correo único',
         (select count(*) from (select lower(correo) from public.perfiles group by 1 having count(*) > 1) d)
  union all
  select 7, 'Complejos con el mismo nombre', 'Nombre único',
         (select count(*) from (select lower(btrim(nombre)) from public.complejos group by 1 having count(*) > 1) d)
  union all
  select 8, 'Canchas repetidas dentro de un complejo', 'Nombre único por complejo',
         (select count(*) from (select complejo_id, lower(btrim(nombre)) from public.canchas group by 1, 2 having count(*) > 1) d)
  union all
  select 9, 'Más de un horario por cancha y día', 'Único (cancha_id, dia_semana)',
         (select count(*) from (select cancha_id, dia_semana from public.horarios_disponibles group by 1, 2 having count(*) > 1) d)
  -- Reglas de negocio sobre los datos guardados
  union all
  select 10, 'Reservas activas superpuestas', 'RN01',
         (select count(*) from public.reservas a join public.reservas b
             on a.cancha_id = b.cancha_id and a.id < b.id
            and a.estado in ('pendiente', 'confirmada') and b.estado in ('pendiente', 'confirmada')
            and tstzrange(a.inicio, a.fin, '[)') && tstzrange(b.inicio, b.fin, '[)'))
  union all
  select 11, 'Reservas activas sobre un bloqueo', 'RN01 / RN10',
         (select count(*) from public.reservas r join public.bloqueos b
             on b.cancha_id = r.cancha_id and r.estado in ('pendiente', 'confirmada')
            and tstzrange(r.inicio, r.fin, '[)') && tstzrange(b.inicio, b.fin, '[)'))
  union all
  select 12, 'Reservas de menos de 1 hora o fuera de los bloques de 30 min', 'RN02',
         (select count(*) from public.reservas
           where fin - inicio < interval '1 hour'
              or extract(epoch from inicio)::bigint % 1800 <> 0 or extract(epoch from fin)::bigint % 1800 <> 0)
  union all
  select 13, 'Reservas fuera del horario de apertura', 'RN02',
         (select count(*) from public.reservas r
           where not exists (select 1 from public.horarios_disponibles h
                              where h.cancha_id = r.cancha_id
                                and h.dia_semana = extract(isodow from public.hora_arg(r.inicio))
                                and public.hora_arg(r.inicio)::time >= h.hora_apertura
                                and public.hora_arg(r.fin)::time <= h.hora_cierre))
  union all
  select 14, 'Reservas con precio total no positivo', 'RN03',
         (select count(*) from public.reservas where precio_total <= 0)
  union all
  select 15, 'Pagos que superan el total de la reserva', 'RN06',
         (select count(*) from public.reservas r
           where (select coalesce(sum(monto), 0) from public.pagos g where g.reserva_id = r.id and g.estado = 'registrado') > r.precio_total)
  union all
  select 16, 'Pagos registrados en reservas canceladas', 'RN06',
         (select count(*) from public.pagos g join public.reservas r on r.id = g.reserva_id
           where r.estado = 'cancelada' and g.estado = 'registrado' and g.fecha > r.cancelada_en)
  union all
  select 17, 'Estado cancelada sin fecha de cancelación (o al revés)', 'Consistencia de reservas',
         (select count(*) from public.reservas where (estado = 'cancelada') <> (cancelada_en is not null))
  union all
  select 18, 'Reservas sin cliente ni contacto', 'RN11',
         (select count(*) from public.reservas where cliente_id is null and (nombre_contacto is null or telefono_contacto is null))
  union all
  select 19, 'Encargados sin complejo o no encargados con complejo', 'RN12',
         (select count(*) from public.perfiles where (rol = 'encargado') <> (complejo_id is not null))
  union all
  select 20, 'Bloqueos con motivo «otro» sin detalle', 'RN10',
         (select count(*) from public.bloqueos where motivo = 'otro' and btrim(coalesce(detalle, '')) = '')
  union all
  select 21, 'Reservas activas futuras en canchas o complejos inactivos', 'RN09',
         (select count(*) from public.reservas r join public.canchas c on c.id = r.cancha_id join public.complejos k on k.id = c.complejo_id
           where r.estado in ('pendiente', 'confirmada') and r.fin > now() and (not c.activa or not k.activo))
  -- Seguridad
  union all
  select 22, 'Tablas sin Row Level Security', 'RNF02',
         (select count(*) from pg_tables t join pg_class c on c.relname = t.tablename and c.relnamespace = 'public'::regnamespace
           where t.schemaname = 'public' and not c.relrowsecurity)
  union all
  select 23, 'Permiso de borrado sobre reservas o pagos para usuarios de la app', 'RN07',
         (select count(*) from information_schema.role_table_grants
           where table_schema = 'public' and table_name in ('reservas', 'pagos')
             and grantee in ('anon', 'authenticated') and privilege_type = 'DELETE')
  union all
  -- Script 09: pg_cron cancela cada minuto las señas vencidas (se da 5 min de margen)
  select 24, 'Reservas pendientes con la seña vencida hace más de 5 minutos, sin pagar ni informar', 'Seña (09)',
         (select count(*) from public.reservas_detalle
           where estado = 'pendiente' and sena_estado = 'pendiente' and sena_vence < now() - interval '5 minutes')
  union all
  select 25, 'Reservas con seña mayor que el precio o sin fecha de vencimiento', 'Seña (09)',
         (select count(*) from public.reservas
           where sena_requerida is not null and (sena_requerida > precio_total or sena_vence is null))
)
select orden, control, regla, problemas,
       case when problemas = 0 then 'Correcto' else 'Revisar' end as resultado,
       (select count(*) filter (where problemas = 0) || ' de ' || count(*) || ' controles correctos' from controles) as resumen
  from controles
 order by orden;
