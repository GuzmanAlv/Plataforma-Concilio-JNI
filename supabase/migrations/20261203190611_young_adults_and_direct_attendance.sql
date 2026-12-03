alter table public.grupos drop constraint grupos_id_check;
alter table public.grupos add constraint grupos_id_check check
 (id in ('amarillo','verde','rojo','celeste','adultos','ninos','visitantes','jovenes_adultos'));
insert into public.grupos(id,nombre) values ('jovenes_adultos','Jóvenes Adultos');
alter table public.membresias_grupo drop constraint membresias_grupo_rol_check;
alter table public.membresias_grupo add constraint membresias_grupo_rol_check
 check (rol in ('lider','integrante','adulto','nino','visitante','joven_adulto'));
alter table public.membresias_grupo drop constraint membresias_categoria_rol_check;
alter table public.membresias_grupo add constraint membresias_categoria_rol_check check (
 (grupo_id in ('amarillo','verde','rojo','celeste') and rol in ('lider','integrante')) or
 (grupo_id='adultos' and rol='adulto') or (grupo_id='ninos' and rol='nino') or
 (grupo_id='visitantes' and rol='visitante') or (grupo_id='jovenes_adultos' and rol='joven_adulto'));

-- Privileged writes stay private. The exposed RPC preserves invoker security.
-- Use the same lock order as whole-group attendance and assignment changes.
create function private.guardar_asistencia_persona(
 p_fecha date,p_integrante_id uuid,p_grupo_id text,p_presente boolean
) returns void language plpgsql security definer set search_path='' as $$
declare v_sesion uuid; v_nueva boolean;
begin
 if not private.tiene_rol(array['admin','secretaria']) then
   raise exception 'Acceso denegado.' using errcode='42501';
 end if;
 if p_fecha is null or p_fecha not between date '2026-11-01' and date '2027-10-31'
   or extract(isodow from p_fecha)<>6 or p_presente is null then
   raise exception 'Selecciona un sábado del ciclo y una marca válida.' using errcode='23514';
 end if;
 perform 1 from public.grupos order by id for update;
 if not exists (
   select 1 from public.membresias_grupo m join public.integrantes i on i.id=m.integrante_id
   where i.id=p_integrante_id and m.grupo_id=p_grupo_id and m.fecha_inicio<=p_fecha
   and (m.fecha_fin is null or m.fecha_fin>p_fecha)
   and (i.activo or (i.eliminado_at is not null and p_fecha<=(i.eliminado_at at time zone 'America/Lima')::date)
     or exists(select 1 from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id
       where r.integrante_id=i.id and s.grupo_id=p_grupo_id and s.fecha=p_fecha))
 ) then raise exception 'La asignación cambió o no corresponde a esta fecha. Actualiza la búsqueda.'; end if;
 insert into public.asistencia_sesiones(grupo_id,fecha) values(p_grupo_id,p_fecha)
 on conflict(grupo_id,fecha) do nothing
 returning id into v_sesion;
 v_nueva:=found;
 if not v_nueva then
   select id into strict v_sesion from public.asistencia_sesiones where grupo_id=p_grupo_id and fecha=p_fecha for update;
   update public.asistencia_sesiones set updated_at=now(),updated_by=auth.uid() where id=v_sesion;
 end if;
 -- Match whole-group snapshots without overwriting anyone's existing marks.
 if v_nueva then
 insert into public.asistencia_registros(sesion_id,integrante_id,presente)
 select v_sesion,m.integrante_id,false from public.membresias_grupo m
 join public.integrantes i on i.id=m.integrante_id
 where m.grupo_id=p_grupo_id and m.fecha_inicio<=p_fecha and (m.fecha_fin is null or m.fecha_fin>p_fecha)
 and (i.activo or (i.eliminado_at is not null and p_fecha<=(i.eliminado_at at time zone 'America/Lima')::date))
 on conflict(sesion_id,integrante_id) do nothing;
 end if;
 insert into public.asistencia_registros(sesion_id,integrante_id,presente)
 values(v_sesion,p_integrante_id,p_presente)
 on conflict(sesion_id,integrante_id) do update set presente=excluded.presente
 where asistencia_registros.presente is distinct from excluded.presente;
end $$;
revoke all on function private.guardar_asistencia_persona(date,uuid,text,boolean) from public,anon;
grant execute on function private.guardar_asistencia_persona(date,uuid,text,boolean) to authenticated;
create function public.guardar_asistencia_persona(
 p_fecha date,p_integrante_id uuid,p_grupo_id text,p_presente boolean
) returns void language sql security invoker set search_path='' as $$
 select private.guardar_asistencia_persona(p_fecha,p_integrante_id,p_grupo_id,p_presente);
$$;
revoke all on function public.guardar_asistencia_persona(date,uuid,text,boolean) from public,anon;
grant execute on function public.guardar_asistencia_persona(date,uuid,text,boolean) to authenticated;
