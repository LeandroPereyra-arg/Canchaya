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
