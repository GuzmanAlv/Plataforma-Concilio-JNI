alter table public.asistencia_sesiones drop constraint asistencia_sesiones_fecha_check,
 add constraint asistencia_sesiones_fecha_check check(fecha between date '2026-11-01' and date '2027-10-31' and extract(isodow from fecha) in (2,4,6,7));

create or replace function private.preparar_asistencia(p_grupo_id text,p_fecha date) returns void
language plpgsql security definer set search_path='' as $$
declare v_grupo text; v_sesion uuid;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 if p_fecha is null or p_fecha not between date '2026-11-01' and date '2027-10-31' or extract(isodow from p_fecha) not in (2,4,6,7) then
   raise exception 'Selecciona martes, jueves, sábado o domingo del ciclo.' using errcode='23514';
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
