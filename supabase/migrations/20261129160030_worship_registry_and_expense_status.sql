-- Additive registry changes; existing people, attendance and cash are retained.
alter table public.grupos drop constraint grupos_id_check;
alter table public.grupos add constraint grupos_id_check check
 (id in ('amarillo','verde','rojo','celeste','adultos','ninos','visitantes'));
alter table public.grupos alter column nombre drop expression;
alter table public.grupos alter column nombre set not null;
insert into public.grupos(id,nombre) values
 ('adultos','Adultos'),('ninos','Niños'),('visitantes','Visitantes');
alter table public.membresias_grupo drop constraint membresias_grupo_rol_check;
alter table public.membresias_grupo add constraint membresias_grupo_rol_check
 check (rol in ('lider','integrante','adulto','nino','visitante'));
alter table public.membresias_grupo add constraint membresias_categoria_rol_check check (
 (grupo_id in ('amarillo','verde','rojo','celeste') and rol in ('lider','integrante')) or
 (grupo_id='adultos' and rol='adulto') or (grupo_id='ninos' and rol='nino') or
 (grupo_id='visitantes' and rol='visitante'));

alter table public.integrantes add column eliminado_at timestamptz;
create or replace function private.validar_integrante() returns trigger
language plpgsql set search_path='' as $$
begin
 if new.fecha_nacimiento > (now() at time zone 'America/Lima')::date then
   raise exception 'La fecha de nacimiento no puede estar en el futuro.';
 end if;
 if tg_op='UPDATE' and new.activo is distinct from old.activo and not new.activo
   and new.eliminado_at is null and exists(select 1 from public.membresias_grupo
     where integrante_id=new.id and fecha_fin is null) then
   raise exception 'Utiliza la opción de eliminar para conservar el historial.';
 end if;
 return new;
end $$;

-- Reuse the existing lock order. Same-day changes are safe when no marks exist.
-- If today's roster was already recorded, the new assignment starts tomorrow.
create function private.asignar_integrante_actual(
 p_integrante_id uuid,p_grupo_id text,p_rol text
) returns void language plpgsql security definer set search_path='' as $$
declare v_actual public.membresias_grupo%rowtype; v_fecha date;
begin
 if not private.tiene_rol(array['admin','secretaria']) then
   raise exception 'Acceso denegado.' using errcode='42501';
 end if;
 perform 1 from public.grupos order by id for update;
 perform 1 from public.integrantes where id=p_integrante_id and activo for update;
 if not found then raise exception 'Integrante activo no encontrado.'; end if;
 select * into v_actual from public.membresias_grupo where integrante_id=p_integrante_id
   and fecha_fin is null for update;
 if v_actual.id is null or v_actual.grupo_id<>p_grupo_id or v_actual.rol<>p_rol then
   v_fecha:= (now() at time zone 'America/Lima')::date;
   if v_actual.id is not null and v_actual.fecha_inicio>=v_fecha and not exists(
     select 1 from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
     where r.integrante_id=p_integrante_id and s.fecha>=v_actual.fecha_inicio
   ) then
     update public.membresias_grupo set grupo_id=p_grupo_id,rol=p_rol where id=v_actual.id;
   else
     if v_actual.id is not null then
       select greatest(v_fecha,v_actual.fecha_inicio+1,coalesce(max(s.fecha)+1,v_fecha)) into v_fecha
       from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
       where r.integrante_id=p_integrante_id and s.fecha>=v_actual.fecha_inicio;
     end if;
     if v_actual.id is not null then
       update public.membresias_grupo set fecha_fin=v_fecha where id=v_actual.id;
     end if;
     insert into public.membresias_grupo(integrante_id,grupo_id,rol,fecha_inicio)
     values(p_integrante_id,p_grupo_id,p_rol,v_fecha);
   end if;
 end if;
end $$;
revoke all on function private.asignar_integrante_actual(uuid,text,text) from public,anon;
grant execute on function private.asignar_integrante_actual(uuid,text,text) to authenticated;
create or replace function public.editar_integrante(
 p_integrante_id uuid,p_nombre_completo text,p_fecha_nacimiento date,
 p_grupo_id text,p_rol text,p_fecha date default null
) returns void language plpgsql security invoker set search_path='' as $$
begin
 perform private.asignar_integrante_actual(p_integrante_id,p_grupo_id,p_rol);
 update public.integrantes set nombre_completo=btrim(p_nombre_completo),fecha_nacimiento=p_fecha_nacimiento
 where id=p_integrante_id and activo;
 if not found then raise exception 'No se pudo actualizar el integrante.'; end if;
end $$;

create function private.eliminar_integrante(p_integrante_id uuid) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not private.tiene_rol(array['admin','secretaria']) then
   raise exception 'Acceso denegado.' using errcode='42501';
 end if;
 perform 1 from public.grupos order by id for update;
 update public.integrantes set activo=false,eliminado_at=coalesce(eliminado_at,now())
 where id=p_integrante_id;
 if not found then raise exception 'Integrante no encontrado.'; end if;
end $$;
revoke all on function private.eliminar_integrante(uuid) from public,anon;
grant execute on function private.eliminar_integrante(uuid) to authenticated;
create function public.eliminar_integrante(p_integrante_id uuid) returns void
language sql security invoker set search_path='' as $$
 select private.eliminar_integrante(p_integrante_id);
$$;
revoke all on function public.eliminar_integrante(uuid) from public,anon;
grant execute on function public.eliminar_integrante(uuid) to authenticated;

create view public.detalle_asistencia with (security_invoker=true) as
 select r.id,s.fecha,s.grupo_id,r.integrante_id,i.nombre_completo,m.rol,r.presente
 from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
 join public.integrantes i on i.id=r.integrante_id
 join public.membresias_grupo m on m.integrante_id=r.integrante_id and m.grupo_id=s.grupo_id
 and m.fecha_inicio<=s.fecha and (m.fecha_fin is null or m.fecha_fin>s.fecha);
revoke all on public.detalle_asistencia from public,anon;
grant select on public.detalle_asistencia to authenticated;
create index asistencia_sesiones_fecha_idx on public.asistencia_sesiones(fecha);

alter table public.egresos add column estado text not null default 'pagado'
 check(estado in ('deuda','pagado'));
alter table public.egresos add column fecha_pago date;
update public.egresos set fecha_pago=fecha;
create function private.fecha_pago_egreso() returns trigger
language plpgsql security invoker set search_path='' as $$
begin
 if new.estado='deuda' then new.fecha_pago:=null;
 elsif tg_op='INSERT' then new.fecha_pago:=new.fecha;
 elsif old.estado='deuda' then new.fecha_pago:= (now() at time zone 'America/Lima')::date;
 elsif new.fecha<>old.fecha and old.fecha_pago=old.fecha then new.fecha_pago:=new.fecha;
 else new.fecha_pago:=old.fecha_pago;
 end if;
 if new.fecha_pago is not null and new.fecha_pago not between date '2026-11-01' and date '2027-10-31' then
   raise exception 'El pago debe corresponder al ciclo del concilio.';
 end if;
 return new;
end $$;
create trigger egresos_fecha_pago before insert or update on public.egresos
for each row execute function private.fecha_pago_egreso();
revoke all on function private.fecha_pago_egreso() from public,anon,authenticated;
grant insert(estado),update(estado) on public.egresos to authenticated;

create or replace view public.resumen_caja with (security_invoker=true) as
with ingresos as (select coalesce(sum(monto_bruto),0) as bruto,coalesce(sum(aporte_distrito),0) as distrito,
 coalesce(sum(colaboracion_fija),0) as colaboracion,coalesce(sum(monto_neto),0) as neto from public.ofrendas_mensuales),
gastos as (select coalesce(sum(monto) filter(where estado='pagado'),0) as monto,
 coalesce(sum(monto) filter(where estado='deuda'),0) as deuda from public.egresos)
select c.saldo_inicial,i.bruto::numeric(14,2) as ingresos_brutos,i.distrito::numeric(14,2) as aportes_distrito,
 i.colaboracion::numeric(14,2) as colaboraciones,i.neto::numeric(14,2) as ingresos_netos,g.monto::numeric(14,2) as egresos,
 (c.saldo_inicial+i.neto-g.monto)::numeric(14,2) as saldo_actual,
 g.deuda::numeric(14,2) as deudas_pendientes
from public.configuracion_caja c cross join ingresos i cross join gastos g;
create or replace view public.evolucion_caja with (security_invoker=true) as
with dias as (select date '2026-11-01'+n as fecha from generate_series(0,364) as g(n)),
movimientos as (
 select fecha_caja as fecha,monto_neto as ingreso,0::numeric as egreso from public.ofrendas_mensuales
 union all select fecha_pago,0::numeric,monto from public.egresos where estado='pagado'
), diario as (
 select d.fecha,coalesce(sum(m.ingreso),0) as ingresos_netos,coalesce(sum(m.egreso),0) as egresos
 from dias d left join movimientos m using(fecha) group by d.fecha
)
select d.fecha,d.ingresos_netos::numeric(14,2),d.egresos::numeric(14,2),
(c.saldo_inicial+sum(d.ingresos_netos-d.egresos) over(order by d.fecha))::numeric(14,2) as saldo_caja
from diario d cross join public.configuracion_caja c;
create or replace function public.guardar_asistencia(p_grupo_id text,p_fecha date,p_presentes uuid[])
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_sesion uuid;
begin
  if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
  if p_fecha is null or p_fecha < date '2026-11-01' or p_fecha > date '2027-10-31'
    or extract(isodow from p_fecha) <> 6 then
    raise exception 'Selecciona un sábado del ciclo noviembre 2026–octubre 2027.' using errcode='23514';
  end if;
  if p_presentes is null or array_position(p_presentes,null) is not null then
    raise exception 'Envía una lista de UUID presentes (puede estar vacía).';
  end if;
  -- Serializa correcciones con movimientos de grupo y otros guardados.
  perform 1 from public.grupos order by id for update;
  if exists (select 1 from unnest(p_presentes) as p(id) where not exists (
    select 1 from public.membresias_grupo m where m.integrante_id=p.id and m.grupo_id=p_grupo_id
      and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha)
  )) then raise exception 'La lista contiene un integrante ajeno al grupo en esa fecha.'; end if;
  insert into public.asistencia_sesiones(grupo_id,fecha) values (p_grupo_id,p_fecha)
    on conflict(grupo_id,fecha) do update set updated_at=now(),updated_by=auth.uid()
    returning id into v_sesion;
  -- Snapshot completo: los convocados no marcados quedan como ausentes.
  insert into public.asistencia_registros(sesion_id,integrante_id,presente)
    select v_sesion,m.integrante_id,m.integrante_id=any(p_presentes)
    from public.membresias_grupo m join public.integrantes i on i.id=m.integrante_id where (i.activo or (i.eliminado_at is not null and p_fecha <= (i.eliminado_at at time zone 'America/Lima')::date)) and m.grupo_id=p_grupo_id and m.fecha_inicio<=p_fecha
      and (m.fecha_fin is null or m.fecha_fin>p_fecha)
    on conflict(sesion_id,integrante_id) do update set presente=excluded.presente;
  return v_sesion;
end;
$$;


