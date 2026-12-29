-- One Web Push subscription per browser. No directory data leaves the database.
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;
create extension if not exists supabase_vault with schema vault;
create table private.avisos_web (
 destino text primary key,
 usuario uuid not null references auth.users(id) on delete cascade,
 enviado date,
 check (length(destino) between 32 and 2048)
);
create index avisos_usuario on private.avisos_web(usuario);
alter table private.avisos_web enable row level security;
revoke all on private.avisos_web from public, anon, authenticated;
select vault.create_secret(gen_random_uuid()::text || gen_random_uuid()::text,'jni_birthday_cron');

create function public.clave_cumpleanos() returns text
language sql stable security definer set search_path='' as $$
 select decrypted_secret::jsonb->>'publicKey' from vault.decrypted_secrets
 where name='jni_birthday_vapid' and private.es_miembro()
$$;
create function public.suscribir_cumpleanos(suscripcion jsonb) returns void
language plpgsql security definer set search_path='' as $$
declare url text:=suscripcion->>'endpoint';
begin
 if not private.es_miembro() or auth.uid() is null then raise exception 'Acceso denegado'; end if;
 if url is null or url !~ '^https://(web[.]push[.]apple[.]com|fcm[.]googleapis[.]com|updates[.]push[.]services[.]mozilla[.]com|[a-z0-9-]+[.]notify[.]windows[.]com)/[A-Za-z0-9_:/?&=.%~-]+$'
 then raise exception 'Servicio push no admitido'; end if;
 if exists(select 1 from private.avisos_web where usuario=auth.uid() and destino=url) then return; end if;
 if (select count(*) from private.avisos_web where usuario=auth.uid())>=15 then raise exception 'Demasiados dispositivos'; end if;
 insert into private.avisos_web(destino,usuario) values(url,auth.uid())
 on conflict(destino) do update set usuario=excluded.usuario;
end $$;
create function public.cancelar_cumpleanos(destino text) returns void
language sql security definer set search_path='' as $$
 delete from private.avisos_web a where a.destino=$1 and usuario=auth.uid()
$$;
revoke all on function public.clave_cumpleanos(), public.suscribir_cumpleanos(jsonb), public.cancelar_cumpleanos(text) from public,anon;
grant execute on function public.clave_cumpleanos(), public.suscribir_cumpleanos(jsonb), public.cancelar_cumpleanos(text) to authenticated;

create function private.hay_cumpleanos(d date) returns boolean
language sql stable set search_path='' as $$
 select exists(select 1 from public.integrantes where activo and
 (to_char(fecha_nacimiento,'MM-DD')=to_char(d,'MM-DD') or
 (to_char(fecha_nacimiento,'MM-DD')='02-29' and to_char(d,'MM-DD')='02-28' and extract(month from d+1)=3)))
$$;
revoke all on function private.hay_cumpleanos(date) from public,anon,authenticated;

-- Only the scheduled edge function may initialize keys or pull delivery targets.
create function public.lote_cumpleanos(token text, nuevas jsonb default null, preparar boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare claves jsonb; hoy date:=(now() at time zone 'America/Lima')::date;
begin
 if token is null or not exists(select 1 from vault.decrypted_secrets where name='jni_birthday_cron' and decrypted_secret=token) then raise exception 'Acceso denegado'; end if;
 select decrypted_secret::jsonb into claves from vault.decrypted_secrets where name='jni_birthday_vapid';
 if claves is null then
   if nuevas is null then return '{"init":true}'::jsonb; end if;
   perform vault.create_secret(nuevas::text,'jni_birthday_vapid');
   claves:=nuevas;
 end if;
 if preparar or not private.hay_cumpleanos(hoy+1) then return jsonb_build_object('targets','[]'::jsonb); end if;
 return jsonb_build_object('keys',claves,'date',hoy,'targets',coalesce((
 select jsonb_agg(a.destino) from private.avisos_web a join auth.users u on a.usuario=u.id
 where a.enviado is distinct from hoy and u.deleted_at is null and (u.banned_until is null or u.banned_until<now())
 ),'[]'::jsonb));
end $$;
create function public.fin_cumpleanos(enviados text[], caducados text[], dia date) returns void
language plpgsql security definer set search_path='' as $$
begin
 update private.avisos_web set enviado=dia where destino=any(enviados);
 delete from private.avisos_web where destino=any(caducados);
end $$;
revoke all on function public.lote_cumpleanos(text,jsonb,boolean), public.fin_cumpleanos(text[],text[],date) from public,anon,authenticated;
grant execute on function public.lote_cumpleanos(text,jsonb,boolean), public.fin_cumpleanos(text[],text[],date) to service_role;

create function private.avisar_cumpleanos(preparar boolean default false) returns bigint
language sql security definer set search_path='' as $$
 select net.http_post(
 url:='https://qxiirhtpwxqkcepuhokn.supabase.co/functions/v1/birthday-push',
 headers:=jsonb_build_object('Content-Type','application/json','x-job-token',
   (select decrypted_secret from vault.decrypted_secrets where name='jni_birthday_cron')),
 body:=jsonb_build_object('prepare',preparar), timeout_milliseconds:=55000)
$$;
revoke all on function private.avisar_cumpleanos(boolean) from public,anon,authenticated;
-- 09:00 Lima, with two retries for transient failures. Already delivered endpoints are skipped.
select cron.schedule('jni-birthday-push','0,15,30 14 * * *','select private.avisar_cumpleanos()');
