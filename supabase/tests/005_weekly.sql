-- Transactional test. Requires the confirmed treasurer account.
begin;
select set_config('test.editor',(select id::text from auth.users where lower(email)='ansleyalvarado15@gmail.com' and email_confirmed_at is not null),true);
select set_config('test.reader',gen_random_uuid()::text,true);
insert into auth.users(id,email,email_confirmed_at) values(current_setting('test.reader')::uuid,'read-'||gen_random_uuid()||'@example.invalid',now());
select set_config('request.jwt.claims',json_build_object('sub',current_setting('test.editor'),'role','authenticated')::text,true);
set local role authenticated;
do $$
declare expense uuid:=gen_random_uuid(); original numeric; day_lima date:=(clock_timestamp() at time zone 'America/Lima')::date;
begin
 select saldo_actual into strict original from public.resumen_caja;
 insert into public.egresos(id,nombre,fecha,monto,concepto) values(expense,'Prueba',date '2026-12-01',1,'Prueba de permisos');
 perform set_config('request.jwt.claims',json_build_object('sub',current_setting('test.reader'),'role','authenticated')::text,true);
 if not exists(select 1 from public.egresos where id=expense) then raise exception 'No se pudo consultar'; end if;
 update public.egresos set monto=12 where id=expense;
 if found then raise exception 'Lector editó';end if;
 delete from public.egresos where id=expense;
 if found then raise exception 'Lector eliminó';end if;
 update public.configuracion_caja set saldo_inicial=10;
 if found then raise exception 'Lector cambió saldo';end if;
 begin
 insert into public.ofrendas_sabatinas(fecha,monto_bruto) values('2027-10-30',1);
 raise exception 'Lector registró ofrenda';
 exception when insufficient_privilege then null;end;
 begin
 perform public.guardar_asistencia('verde',case when day_lima='2026-11-28' then date '2026-12-01' else date '2026-11-28' end,'{}');
 raise exception 'Registro fuera del día';
 exception when check_violation then null;end;
 if extract(isodow from day_lima) in (2,4,6,7) and day_lima between date '2026-11-28' and date '2027-10-31' then
 perform public.guardar_asistencia('verde',day_lima,'{}');
 if not exists(select 1 from public.asistencia_por_sabado_v2 where fecha=day_lima and grupo_id='verde' and autor like 'read-%@example.invalid') then raise exception 'Falta autor';end if;
 end if;
 perform set_config('request.jwt.claims',json_build_object('sub',current_setting('test.editor'),'role','authenticated')::text,true);
 delete from public.egresos where id=expense;
 if not found or (select saldo_actual from public.resumen_caja)<>original then raise exception 'Error al revertir egreso';end if;
end $$;
rollback;
select 'weekly_distribution_ok' as result;
