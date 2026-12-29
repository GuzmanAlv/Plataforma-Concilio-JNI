begin;
do $$
begin
 if has_function_privilege('authenticated','public.lote_cumpleanos(text,jsonb,boolean)','execute')
   or has_function_privilege('anon','public.suscribir_cumpleanos(jsonb)','execute')
   or has_function_privilege('authenticated','private.avisar_cumpleanos(boolean)','execute')
 then raise exception 'Permisos excesivos'; end if;
 if not exists(select 1 from cron.job where jobname='jni-birthday-push' and active and schedule='0,15,30 14 * * *')
 then raise exception 'Falta programación'; end if;
end $$;
select set_config('request.jwt.claims',json_build_object('sub',(select id from auth.users where email_confirmed_at is not null and deleted_at is null limit 1),'role','authenticated')::text,true);
set local role authenticated;
do $$
declare url text:='https://web.push.apple.com/Q-prueba-'||gen_random_uuid();
begin
 if length(public.clave_cumpleanos()) is distinct from 87 then raise exception 'Falta clave pública'; end if;
 perform public.suscribir_cumpleanos(jsonb_build_object('endpoint',url));
 perform public.suscribir_cumpleanos(jsonb_build_object('endpoint',url));
 perform public.cancelar_cumpleanos(url);
end $$;
rollback;
select 'birthday_test_ok' as result;
