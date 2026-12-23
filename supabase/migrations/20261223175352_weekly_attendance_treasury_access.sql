-- Check the confirmed account in Auth, independent of editable client metadata.
create function private.edita_tesoreria() returns boolean
language sql stable security definer set search_path='' as $$
 select private.es_miembro() and exists(select 1 from auth.users
 where id=auth.uid() and email_confirmed_at is not null
 and lower(email)='ansleyalvarado15@gmail.com' and deleted_at is null);
$$;
revoke all on function private.edita_tesoreria() from public,anon;
grant execute on function private.edita_tesoreria() to authenticated;
alter policy egresos_escritura on public.egresos using ((select private.edita_tesoreria())) with check ((select private.edita_tesoreria()));
alter policy ofrendas_escritura on public.ofrendas_sabatinas using ((select private.edita_tesoreria())) with check ((select private.edita_tesoreria()));
alter policy ofrendas_mensuales_escritura on public.ofrendas_mensuales using ((select private.edita_tesoreria())) with check ((select private.edita_tesoreria()));
alter policy caja_escritura on public.configuracion_caja using ((select private.edita_tesoreria())) with check ((select private.edita_tesoreria()));
alter policy comprobantes_insert on storage.objects with check(bucket_id='comprobantes' and (select private.edita_tesoreria()));
alter policy comprobantes_update on storage.objects using(bucket_id='comprobantes' and (select private.edita_tesoreria())) with check(bucket_id='comprobantes' and (select private.edita_tesoreria()));
alter policy comprobantes_delete on storage.objects using(bucket_id='comprobantes' and (select private.edita_tesoreria()));

alter table public.asistencia_sesiones drop constraint asistencia_sesiones_fecha_check,
 add constraint asistencia_sesiones_fecha_check check(fecha between date '2026-11-01' and date '2027-10-31' and extract(isodow from fecha) in (2,6,7)),
 add column autor text;
alter table public.asistencia_sesiones disable trigger sesiones_autor;
update public.asistencia_sesiones s set autor=u.email from auth.users u where u.id=coalesce(s.updated_by,s.created_by);
alter table public.asistencia_sesiones enable trigger sesiones_autor;

create function private.registro_del_dia() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.fecha<>(clock_timestamp() at time zone 'America/Lima')::date or new.fecha<date '2026-11-28' then
 raise exception 'Solo puedes registrar asistencia el día de la reunión (hora de Perú).' using errcode='23514';
 end if;
 select email into new.autor from auth.users where id=auth.uid();
 return new;
end $$;
revoke all on function private.registro_del_dia() from public,anon,authenticated;
create trigger registro_del_dia before insert or update of fecha,updated_at,updated_by on public.asistencia_sesiones
for each row execute function private.registro_del_dia();

create or replace view public.asistencia_por_sabado_v2 with(security_invoker=true) as
with sesiones as (
 select s.fecha,case when s.grupo_id in ('adultos','ninos','visitantes','jovenes_adultos') then 'ninguno' else s.grupo_id end as grupo_id,
 s.updated_at,s.autor,s.id,count(r.id)::integer as convocados,count(r.id) filter(where r.presente)::integer as presentes
 from public.asistencia_sesiones s left join public.asistencia_registros r on r.sesion_id=s.id group by s.id
)
select fecha,grupo_id,sum(convocados)::integer as total_convocados,sum(presentes)::integer as total_presentes,
 (array_agg(autor order by updated_at desc,id))[1] as autor,max(updated_at) as ultima_marca
from sesiones group by fecha,grupo_id;

create or replace function private.preparar_asistencia(p_grupo_id text,p_fecha date) returns void
language plpgsql security definer set search_path='' as $$
declare v_grupo text; v_sesion uuid;
begin
 if not private.tiene_rol(array['admin','secretaria']) then raise exception 'Acceso denegado.' using errcode='42501'; end if;
 if p_fecha is null or p_fecha not between date '2026-11-01' and date '2027-10-31' or extract(isodow from p_fecha) not in (2,6,7) then
   raise exception 'Selecciona martes, sábado o domingo del ciclo.' using errcode='23514';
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
