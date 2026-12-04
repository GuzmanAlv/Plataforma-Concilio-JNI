-- Keep legacy storage buckets for historical attendance; all new UI groups are
-- the four colors or ninguno. Category and role become independent axes.
alter table public.grupos drop constraint grupos_id_check;
alter table public.grupos add constraint grupos_id_check check(id in
 ('amarillo','verde','rojo','celeste','adultos','ninos','visitantes','jovenes_adultos','ninguno'));
insert into public.grupos(id,nombre) values('ninguno','Ninguno');
alter table public.membresias_grupo add column categoria text not null default 'jovenes'
 check(categoria in ('ninos','adolescentes','jovenes','jovenes_adultos','adultos','visitante'));
-- Metadata backfill only; no group, date, role or attendance is changed.
-- Drain deferred leader checks before ALTER TABLE changes trigger state.
set constraints all immediate;
alter table public.membresias_grupo disable trigger membresias_validacion;
update public.membresias_grupo set categoria=case grupo_id
 when 'adultos' then 'adultos' when 'ninos' then 'ninos'
 when 'visitantes' then 'visitante' when 'jovenes_adultos' then 'jovenes_adultos' else 'jovenes' end;
alter table public.membresias_grupo enable trigger membresias_validacion;
set constraints all deferred;
alter table public.membresias_grupo drop constraint membresias_categoria_rol_check;
alter table public.membresias_grupo drop constraint membresias_grupo_rol_check;
alter table public.membresias_grupo alter column rol drop not null;
alter table public.membresias_grupo add constraint membresias_categoria_rol_check check(
 (grupo_id in ('amarillo','verde','rojo','celeste') and rol is not null and rol in ('integrante','lider','concilio')) or
 (grupo_id='ninguno' and rol is null) or
 (grupo_id='adultos' and rol is not null and rol='adulto') or
 (grupo_id='ninos' and rol is not null and rol='nino') or
 (grupo_id='visitantes' and rol is not null and rol='visitante') or
 (grupo_id='jovenes_adultos' and rol is not null and rol='joven_adulto'));

create function private.categoria_heredada() returns trigger language plpgsql set search_path='' as $$
begin
 if tg_op='INSERT' or new.grupo_id is distinct from old.grupo_id then
   new.categoria:=case new.grupo_id when 'adultos' then 'adultos' when 'ninos' then 'ninos'
     when 'visitantes' then 'visitante' when 'jovenes_adultos' then 'jovenes_adultos' else new.categoria end;
 end if;
 return new;
end $$;
create trigger membresias_categoria_heredada before insert or update on public.membresias_grupo
 for each row execute function private.categoria_heredada();
revoke all on function private.categoria_heredada() from public,anon,authenticated;

create function private.validar_clasificacion(p_grupo text,p_categoria text,p_rol text) returns void
language plpgsql security invoker set search_path='' as $$
begin
 if p_grupo is null or p_grupo not in ('amarillo','verde','rojo','celeste','ninguno')
   or p_categoria is null or p_categoria not in ('ninos','adolescentes','jovenes','jovenes_adultos','adultos','visitante') then
   raise exception 'Selecciona un grupo y una categoría válidos.';
 end if;
 if (p_grupo='ninguno' and p_rol is not null) or (p_grupo<>'ninguno' and (p_rol is null or p_rol not in ('integrante','lider','concilio'))) then
   raise exception 'El rol solo corresponde a integrantes de un grupo de color.';
 end if;
end $$;
revoke all on function private.validar_clasificacion(text,text,text) from public,anon,authenticated;

create function private.crear_integrante_v2(p_nombre_completo text,p_fecha_nacimiento date,p_grupo_id text,p_categoria text,p_rol text,p_fecha_inicio date)
returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 perform private.validar_clasificacion(p_grupo_id,p_categoria,p_rol);
 perform 1 from public.grupos order by id for update;
 insert into public.integrantes(nombre_completo,fecha_nacimiento) values(btrim(p_nombre_completo),p_fecha_nacimiento) returning id into v_id;
 insert into public.membresias_grupo(integrante_id,grupo_id,categoria,rol,fecha_inicio)
 values(v_id,p_grupo_id,p_categoria,p_rol,p_fecha_inicio);
 return v_id;
end $$;
revoke all on function private.crear_integrante_v2(text,date,text,text,text,date) from public,anon;
grant execute on function private.crear_integrante_v2(text,date,text,text,text,date) to authenticated;
create function public.crear_integrante_v2(p_nombre_completo text,p_fecha_nacimiento date,p_grupo_id text,p_categoria text,p_rol text default null,p_fecha_inicio date default date '2026-11-01')
returns uuid language sql security invoker set search_path='' as $$
 select private.crear_integrante_v2(p_nombre_completo,p_fecha_nacimiento,p_grupo_id,p_categoria,p_rol,p_fecha_inicio);
$$;
revoke all on function public.crear_integrante_v2(text,date,text,text,text,date) from public,anon;
grant execute on function public.crear_integrante_v2(text,date,text,text,text,date) to authenticated;

create function private.asignar_clasificacion_actual(p_integrante_id uuid,p_grupo_id text,p_categoria text,p_rol text)
returns void language plpgsql security definer set search_path='' as $$
declare v_actual public.membresias_grupo%rowtype; v_fecha date;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 perform private.validar_clasificacion(p_grupo_id,p_categoria,p_rol);
 perform 1 from public.grupos order by id for update;
 perform 1 from public.integrantes where id=p_integrante_id and activo for update;
 if not found then raise exception 'Integrante activo no encontrado.'; end if;
 select * into v_actual from public.membresias_grupo where integrante_id=p_integrante_id and fecha_fin is null for update;
 if v_actual.id is not null and v_actual.grupo_id=p_grupo_id and v_actual.categoria=p_categoria and v_actual.rol is not distinct from p_rol then return; end if;
 v_fecha:=(now() at time zone 'America/Lima')::date;
 if v_actual.id is not null and v_actual.fecha_inicio>=v_fecha and not exists(
   select 1 from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
   where r.integrante_id=p_integrante_id and s.fecha>=v_actual.fecha_inicio
 ) then
   update public.membresias_grupo set grupo_id=p_grupo_id,categoria=p_categoria,rol=p_rol where id=v_actual.id;
 else
   if v_actual.id is not null then
     select greatest(v_fecha,v_actual.fecha_inicio+1,coalesce(max(s.fecha)+1,v_fecha)) into v_fecha
     from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
     where r.integrante_id=p_integrante_id and s.fecha>=v_actual.fecha_inicio;
     update public.membresias_grupo set fecha_fin=v_fecha where id=v_actual.id;
   end if;
   insert into public.membresias_grupo(integrante_id,grupo_id,categoria,rol,fecha_inicio)
   values(p_integrante_id,p_grupo_id,p_categoria,p_rol,v_fecha);
 end if;
end $$;
revoke all on function private.asignar_clasificacion_actual(uuid,text,text,text) from public,anon;
grant execute on function private.asignar_clasificacion_actual(uuid,text,text,text) to authenticated;
create function public.editar_integrante_v2(p_integrante_id uuid,p_nombre_completo text,p_fecha_nacimiento date,p_grupo_id text,p_categoria text,p_rol text default null)
returns void language plpgsql security invoker set search_path='' as $$
begin
 perform private.asignar_clasificacion_actual(p_integrante_id,p_grupo_id,p_categoria,p_rol);
 update public.integrantes set nombre_completo=btrim(p_nombre_completo),fecha_nacimiento=p_fecha_nacimiento where id=p_integrante_id and activo;
 if not found then raise exception 'No se pudo actualizar el integrante.'; end if;
end $$;
revoke all on function public.editar_integrante_v2(uuid,text,date,text,text,text) from public,anon;
grant execute on function public.editar_integrante_v2(uuid,text,date,text,text,text) to authenticated;

-- Merge legacy category sessions at read time, retaining their original IDs,
-- dates, authors and marks. None is a single logical group in the new UI.
-- Versioned views keep already installed APKs readable during rollout.
create view public.detalle_asistencia_v2 with (security_invoker=true) as
select r.id,s.fecha,case when s.grupo_id in ('adultos','ninos','visitantes','jovenes_adultos') then 'ninguno' else s.grupo_id end as grupo_id,
 r.integrante_id,i.nombre_completo,case when s.grupo_id in ('amarillo','verde','rojo','celeste') then m.rol end as rol,r.presente,m.categoria
from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
join public.integrantes i on i.id=r.integrante_id join public.membresias_grupo m
on m.integrante_id=r.integrante_id and m.grupo_id=s.grupo_id and m.fecha_inicio<=s.fecha and (m.fecha_fin is null or m.fecha_fin>s.fecha);
create view public.asistencia_por_sabado_v2 with (security_invoker=true) as
select s.fecha,case when s.grupo_id in ('adultos','ninos','visitantes','jovenes_adultos') then 'ninguno' else s.grupo_id end as grupo_id,
 count(r.id)::integer as total_convocados,count(r.id) filter(where r.presente)::integer as total_presentes
from public.asistencia_sesiones s left join public.asistencia_registros r on r.sesion_id=s.id
group by s.fecha,case when s.grupo_id in ('adultos','ninos','visitantes','jovenes_adultos') then 'ninguno' else s.grupo_id end;
create view public.asistencia_juvenil_por_sabado with (security_invoker=true) as
select s.fecha,s.grupo_id,
 count(r.id) filter(where m.categoria in ('jovenes','adolescentes'))::integer as total_convocados,
 count(r.id) filter(where r.presente and m.categoria in ('jovenes','adolescentes'))::integer as total_presentes
from public.asistencia_sesiones s left join public.asistencia_registros r on r.sesion_id=s.id
left join public.membresias_grupo m on m.integrante_id=r.integrante_id and m.grupo_id=s.grupo_id
 and m.fecha_inicio<=s.fecha and (m.fecha_fin is null or m.fecha_fin>s.fecha)
where s.grupo_id in ('amarillo','verde','rojo','celeste') group by s.id,s.fecha,s.grupo_id;
revoke all on public.asistencia_juvenil_por_sabado,public.detalle_asistencia_v2,public.asistencia_por_sabado_v2 from public,anon;
grant select on public.asistencia_juvenil_por_sabado,public.detalle_asistencia_v2,public.asistencia_por_sabado_v2 to authenticated;

-- Seed missing sessions without replacing saved marks. A logical None group
-- can contain several historical storage buckets.
create function private.preparar_asistencia(p_grupo_id text,p_fecha date) returns void
language plpgsql security definer set search_path='' as $$
declare v_grupo text; v_sesion uuid;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 if p_fecha is null or p_fecha not between date '2026-11-01' and date '2027-10-31' or extract(isodow from p_fecha)<>6 then
   raise exception 'Selecciona un sábado del ciclo.' using errcode='23514';
 end if;
 if p_grupo_id is null or not exists(select 1 from public.grupos where id=p_grupo_id) then raise exception 'Grupo inválido.'; end if;
 perform 1 from public.grupos order by id for update;
 for v_grupo in select g.id from public.grupos g where
   (g.id=p_grupo_id or (p_grupo_id='ninguno' and g.id in ('adultos','ninos','visitantes','jovenes_adultos')))
   and (g.id=p_grupo_id or exists(select 1 from public.membresias_grupo m where m.grupo_id=g.id and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha)))
 loop
   v_sesion:=null;
   insert into public.asistencia_sesiones(grupo_id,fecha) values(v_grupo,p_fecha)
   on conflict(grupo_id,fecha) do nothing returning id into v_sesion;
   if v_sesion is not null then
     insert into public.asistencia_registros(sesion_id,integrante_id,presente)
     select v_sesion,m.integrante_id,false from public.membresias_grupo m join public.integrantes i on i.id=m.integrante_id
     where m.grupo_id=v_grupo and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha)
     and (i.activo or (i.eliminado_at is not null and p_fecha<=(i.eliminado_at at time zone 'America/Lima')::date))
     on conflict(sesion_id,integrante_id) do nothing;
   end if;
 end loop;
end $$;
revoke all on function private.preparar_asistencia(text,date) from public,anon,authenticated;

create or replace function private.guardar_asistencia_persona(p_fecha date,p_integrante_id uuid,p_grupo_id text,p_presente boolean)
returns void language plpgsql security definer set search_path='' as $$
declare v_grupo text; v_sesion uuid;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 if p_presente is null then raise exception 'Marca inválida.'; end if;
 perform 1 from public.grupos order by id for update;
 select m.grupo_id into v_grupo from public.membresias_grupo m join public.integrantes i on i.id=m.integrante_id
 where i.id=p_integrante_id and (m.grupo_id=p_grupo_id or (p_grupo_id='ninguno' and m.grupo_id in ('adultos','ninos','visitantes','jovenes_adultos')))
 and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha)
 and (i.activo or (i.eliminado_at is not null and p_fecha<=(i.eliminado_at at time zone 'America/Lima')::date)
 or exists(select 1 from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id where r.integrante_id=i.id and s.fecha=p_fecha));
 if v_grupo is null then raise exception 'La asignación cambió. Actualiza la búsqueda.'; end if;
 perform private.preparar_asistencia(p_grupo_id,p_fecha);
 select id into strict v_sesion from public.asistencia_sesiones where grupo_id=v_grupo and fecha=p_fecha;
 update public.asistencia_sesiones set updated_at=now(),updated_by=auth.uid() where id=v_sesion;
 insert into public.asistencia_registros(sesion_id,integrante_id,presente) values(v_sesion,p_integrante_id,p_presente)
 on conflict(sesion_id,integrante_id) do update set presente=excluded.presente where asistencia_registros.presente is distinct from excluded.presente;
end $$;

-- Preserve legacy whole-group API; None routes each person to its historical
-- bucket, so correcting an old Saturday never moves or duplicates its records.
create function private.guardar_asistencia_clasificada(p_grupo_id text,p_fecha date,p_presentes uuid[]) returns uuid
language plpgsql security definer set search_path='' as $$
declare v_grupo text; v_sesion uuid; v_resultado uuid;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 if p_presentes is null or array_position(p_presentes,null) is not null then raise exception 'Lista de presentes inválida.'; end if;
 perform 1 from public.grupos order by id for update;
 if exists(select 1 from unnest(p_presentes) p(id) where not exists(select 1 from public.membresias_grupo m where m.integrante_id=p.id
   and (m.grupo_id=p_grupo_id or (p_grupo_id='ninguno' and m.grupo_id in ('adultos','ninos','visitantes','jovenes_adultos')))
   and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha))) then raise exception 'Hay personas ajenas a ese grupo en esa fecha.'; end if;
 perform private.preparar_asistencia(p_grupo_id,p_fecha);
 for v_sesion,v_grupo in select id,grupo_id from public.asistencia_sesiones where fecha=p_fecha
   and (grupo_id=p_grupo_id or (p_grupo_id='ninguno' and grupo_id in ('adultos','ninos','visitantes','jovenes_adultos')))
 loop
   update public.asistencia_sesiones set updated_at=now(),updated_by=auth.uid() where id=v_sesion;
   insert into public.asistencia_registros(sesion_id,integrante_id,presente)
   select v_sesion,m.integrante_id,m.integrante_id=any(p_presentes) from public.membresias_grupo m join public.integrantes i on i.id=m.integrante_id
   where m.grupo_id=v_grupo and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha)
   and (i.activo or (i.eliminado_at is not null and p_fecha<=(i.eliminado_at at time zone 'America/Lima')::date))
   on conflict(sesion_id,integrante_id) do update set presente=excluded.presente;
   v_resultado:=v_sesion;
 end loop;
 return v_resultado;
end $$;
revoke all on function private.guardar_asistencia_clasificada(text,date,uuid[]) from public,anon;
grant execute on function private.guardar_asistencia_clasificada(text,date,uuid[]) to authenticated;
create or replace function public.guardar_asistencia(p_grupo_id text,p_fecha date,p_presentes uuid[]) returns uuid
language sql security invoker set search_path='' as $$
 select private.guardar_asistencia_clasificada(p_grupo_id,p_fecha,p_presentes);
$$;
create or replace function private.validar_membresia() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op <> 'DELETE' then
    if not exists (select 1 from public.integrantes where id = new.integrante_id and activo) then
      raise exception 'Solo se puede asignar un integrante activo.';
    end if;
    if new.fecha_inicio < (select fecha_nacimiento from public.integrantes where id = new.integrante_id) then
      raise exception 'La membresía no puede empezar antes del nacimiento.';
    end if;
  end if;
  if tg_op <> 'INSERT' then
    if exists (
      select 1 from public.asistencia_registros r
      join public.asistencia_sesiones s on s.id = r.sesion_id
      where r.integrante_id = old.integrante_id and s.grupo_id = old.grupo_id
        and s.fecha >= old.fecha_inicio and (old.fecha_fin is null or s.fecha < old.fecha_fin)
        and (tg_op = 'DELETE' or new.integrante_id <> old.integrante_id
          or new.grupo_id <> s.grupo_id or s.fecha < new.fecha_inicio
          or (new.fecha_fin is not null and s.fecha >= new.fecha_fin))
    ) then
      raise exception 'El cambio invalidaría asistencia histórica. Elige una fecha posterior a los registros existentes.';
    end if;
  end if;
  if tg_op = 'UPDATE' and (new.categoria is distinct from old.categoria or new.rol is distinct from old.rol)
    and exists(select 1 from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
      where r.integrante_id=old.integrante_id and s.grupo_id=old.grupo_id and s.fecha>=old.fecha_inicio
      and (old.fecha_fin is null or s.fecha<old.fecha_fin)) then
    raise exception 'Conserva el historial mediante una nueva asignación.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

