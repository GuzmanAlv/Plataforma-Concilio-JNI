begin;
insert into auth.users(id,aud,role,email) values(gen_random_uuid(),'authenticated','authenticated','direct-attendance-'||gen_random_uuid()::text||'@example.invalid');
select set_config('request.jwt.claims',json_build_object('sub',id,'role','authenticated','is_anonymous',false)::text,true)
from auth.users where email like 'direct-attendance-%@example.invalid' order by created_at desc nulls first limit 1;
set local role authenticated;
do $$
declare v_a uuid; v_b uuid; v_sesion uuid;
begin
 v_a:=public.crear_integrante('Prueba joven adulto A',date '2000-01-01','jovenes_adultos','joven_adulto',date '2026-11-01');
 v_b:=public.crear_integrante('Prueba joven adulto B',date '2000-01-01','jovenes_adultos','joven_adulto',date '2026-11-01');
 perform public.guardar_asistencia_persona(date '2026-12-05',v_a,'jovenes_adultos',true);
 select id into strict v_sesion from public.asistencia_sesiones where fecha=date '2026-12-05' and grupo_id='jovenes_adultos';
 if (select count(*) from public.asistencia_registros where sesion_id=v_sesion and integrante_id in(v_a,v_b))<>2 then raise exception 'Snapshot incompleto.'; end if;
 perform public.guardar_asistencia_persona(date '2026-12-05',v_b,'jovenes_adultos',true);
 if (select count(*) from public.asistencia_registros where sesion_id=v_sesion and integrante_id in(v_a,v_b) and presente)<>2 then raise exception 'Se sobrescribió la asistencia de otra persona.'; end if;
 perform public.guardar_asistencia_persona(date '2026-12-05',v_a,'jovenes_adultos',false);
 if not (select presente from public.asistencia_registros where sesion_id=v_sesion and integrante_id=v_b) then raise exception 'Desmarcar A cambió B.'; end if;
 perform public.guardar_asistencia_persona(date '2026-12-05',v_b,'jovenes_adultos',true);
 if (select count(*) from public.asistencia_registros where sesion_id=v_sesion and integrante_id in(v_a,v_b))<>2 then raise exception 'Guardado repetido duplicó marcas.'; end if;
 if not exists(select 1 from public.detalle_asistencia where integrante_id=v_b and rol='joven_adulto' and grupo_id='jovenes_adultos' and presente) then raise exception 'Reporte no contiene la nueva categoría.'; end if;
 begin
   perform public.guardar_asistencia_persona(date '2026-12-05',v_a,'adultos',true);
   raise exception 'Se aceptó grupo incorrecto.' using errcode='P0002';
 exception when raise_exception then null; end;
 begin
   perform public.guardar_asistencia_persona(date '2026-12-04',v_a,'jovenes_adultos',true);
   raise exception 'Se aceptó un viernes.';
 exception when check_violation then null; end;
end $$;
reset role;
set local role anon;
do $$begin
 begin perform public.guardar_asistencia_persona(date '2026-12-05',gen_random_uuid(),'jovenes_adultos',true);
   raise exception 'Anon pudo registrar.';
 exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
select 'direct_attendance_tests_passed' as result;
