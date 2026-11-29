-- Always roll back: verifies production permissions without retaining test data.
begin;
insert into auth.users(id,aud,role,email) values(gen_random_uuid(),'authenticated','authenticated','registry-test-'||gen_random_uuid()::text||'@example.invalid');
select set_config('request.jwt.claims',json_build_object('sub',id,'role','authenticated','is_anonymous',false)::text,true)
from auth.users where email like 'registry-test-%@example.invalid' order by created_at desc nulls first limit 1;
set local role authenticated;
do $$
declare v_member uuid; v_same_day uuid; v_expense uuid:=gen_random_uuid(); v_balance numeric; v_today date:=(now() at time zone 'America/Lima')::date;
begin
 select saldo_actual into v_balance from public.resumen_caja;
 v_member:=public.crear_integrante('Prueba adulto',date '1980-02-01','adultos','adulto',date '2026-11-01');
 perform public.editar_integrante(v_member,'Adulto actualizado',date '1980-02-02','adultos','adulto');
 if (select nombre_completo from public.integrantes where id=v_member)<>'Adulto actualizado' then raise exception 'Edición sin fecha falló.'; end if;
 perform public.guardar_asistencia('adultos',date '2026-11-28',array[v_member]);
 perform public.editar_integrante(v_member,'Adulto actualizado',date '1980-02-02','visitantes','visitante');
 if (select count(*) from public.membresias_grupo where integrante_id=v_member)<>2 then raise exception 'Historial de cambio perdido.'; end if;
 if not exists(select 1 from public.detalle_asistencia where integrante_id=v_member and grupo_id='adultos' and rol='adulto' and presente) then raise exception 'El reporte perdió su categoría histórica.'; end if;
 perform public.eliminar_integrante(v_member);
 perform public.eliminar_integrante(v_member);
 if (select activo from public.integrantes where id=v_member) then raise exception 'No se eliminó del directorio.'; end if;
 if not exists(select 1 from public.detalle_asistencia where integrante_id=v_member) then raise exception 'Se borró la asistencia anterior.'; end if;
 -- Correction after deletion keeps the old Saturday accessible.
 perform public.guardar_asistencia('adultos',date '2026-11-28',array[v_member]);
 v_same_day:=public.crear_integrante('Prueba niño',date '2015-01-01','ninos','nino',v_today);
 perform public.editar_integrante(v_same_day,'Prueba visitante',date '2015-01-01','visitantes','visitante');
 if (select count(*) from public.membresias_grupo where integrante_id=v_same_day)<>1 then raise exception 'Cambio del mismo día generó intervalos vacíos.'; end if;
 perform public.eliminar_integrante(v_same_day);
 perform public.guardar_asistencia('visitantes',date '2026-12-05',array[]::uuid[]);
 if exists(select 1 from public.detalle_asistencia where integrante_id in(v_member,v_same_day) and fecha=date '2026-12-05') then raise exception 'Eliminados aparecen en nuevas asistencias.'; end if;
 insert into public.egresos(id,fecha,monto,concepto,nombre,estado) values(v_expense,date '2026-11-28',50,'Préstamo de prueba','Devolución a Ana','deuda');
 if (select saldo_actual from public.resumen_caja)<>v_balance then raise exception 'Deuda descontó caja antes de pagar.'; end if;
 update public.egresos set estado='pagado' where id=v_expense;
 if (select saldo_actual from public.resumen_caja)<>v_balance-50 then raise exception 'Pago no descontó caja.'; end if;
 if (select fecha_pago from public.egresos where id=v_expense)<>v_today then raise exception 'Fecha de devolución incorrecta.'; end if;
 update public.egresos set estado='pagado' where id=v_expense;
 if (select saldo_actual from public.resumen_caja)<>v_balance-50 then raise exception 'Pago repetido duplicó descuento.'; end if;
 if (select egresos from public.evolucion_caja where fecha=v_today)<50 then raise exception 'Pago no aparece en evolución.'; end if;
 update public.egresos set estado='deuda' where id=v_expense;
 if (select saldo_actual from public.resumen_caja)<>v_balance then raise exception 'Corrección de estado no restauró saldo.'; end if;
end $$;
reset role;
set local role anon;
do $$begin
 begin perform 1 from public.detalle_asistencia; raise exception 'Anon leyó asistencias.';
 exception when insufficient_privilege then null; end;
 begin perform public.eliminar_integrante(gen_random_uuid()); raise exception 'Anon eliminó integrante.';
 exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
select 'registry_and_cash_tests_passed' as result;
