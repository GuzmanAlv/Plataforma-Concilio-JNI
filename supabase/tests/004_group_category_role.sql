begin;
insert into auth.users(id,aud,role,email) values(gen_random_uuid(),'authenticated','authenticated','classification-test-'||gen_random_uuid()::text||'@example.invalid');
select set_config('request.jwt.claims',json_build_object('sub',id,'role','authenticated','is_anonymous',false)::text,true)
from auth.users where email like 'classification-test-%@example.invalid' order by created_at desc nulls first limit 1;
set local role authenticated;
do $$
declare v_a uuid;v_b uuid;v_c uuid;v_d uuid;v_e uuid;v_mark uuid;
begin
 v_a:=public.crear_integrante_v2('Prueba niño con grupo',date '2018-01-01','amarillo','ninos','concilio');
 v_b:=public.crear_integrante_v2('Prueba adolescente sin grupo',date '2010-01-01','ninguno','adolescentes',null);
 if not exists(select 1 from public.membresias_grupo where integrante_id=v_b and rol is null and categoria='adolescentes') then raise exception 'Ninguno guardó un rol o perdió categoría.'; end if;
 begin perform public.crear_integrante_v2('Rol inválido',date '2000-01-01','ninguno','jovenes','lider');
   raise exception 'Se aceptó rol sin grupo.' using errcode='P0002';
 exception when raise_exception then null; end;
 begin perform public.crear_integrante_v2('Rol faltante',date '2000-01-01','verde','jovenes',null);
   raise exception 'Se aceptó grupo sin rol.' using errcode='P0002';
 exception when raise_exception then null; end;
 v_c:=public.crear_integrante('Prueba adulto histórico',date '1980-01-01','adultos','adulto');
 v_d:=public.crear_integrante('Prueba joven adulto histórico',date '2000-01-01','jovenes_adultos','joven_adulto');
 perform public.guardar_asistencia('adultos',date '2026-11-28',array[v_c]);
 select r.id into v_mark from public.asistencia_registros r join public.asistencia_sesiones s on s.id=r.sesion_id where r.integrante_id=v_c and s.fecha=date '2026-11-28';
 perform public.guardar_asistencia('ninguno',date '2026-11-28',array[v_b,v_c,v_d]);
 if (select count(*) from public.detalle_asistencia_v2 where fecha=date '2026-11-28' and integrante_id in(v_b,v_c,v_d) and grupo_id='ninguno' and presente and rol is null)<>3 then raise exception 'Asistencia unificada incompleta.'; end if;
 if not exists(select 1 from public.asistencia_registros where id=v_mark and presente) then raise exception 'Se movió o perdió el registro histórico.'; end if;
 if (select count(*) from public.asistencia_por_sabado_v2 where fecha=date '2026-11-28' and grupo_id='ninguno')<>1 then raise exception 'Hay múltiples resúmenes Ninguno.'; end if;
 perform public.guardar_asistencia_persona(date '2026-11-28',v_c,'ninguno',false);
 if not exists(select 1 from public.detalle_asistencia_v2 where integrante_id=v_d and fecha=date '2026-11-28' and presente) then raise exception 'Corregir una marca afectó otra.'; end if;
 perform public.editar_integrante_v2(v_b,'Prueba adulto con grupo',date '2010-01-01','amarillo','adultos','concilio');
 if not exists(select 1 from public.detalle_asistencia_v2 where integrante_id=v_b and fecha=date '2026-11-28' and categoria='adolescentes' and grupo_id='ninguno' and rol is null) then raise exception 'La reclasificación alteró el historial.'; end if;
 if not exists(select 1 from public.membresias_grupo where integrante_id=v_b and fecha_fin is null and categoria='adultos' and rol='concilio' and grupo_id='amarillo') then raise exception 'No se separaron categoría y rol.'; end if;
 v_e:=public.crear_integrante_v2('Prueba joven con grupo',date '2000-01-01','amarillo','jovenes','integrante');
 perform public.guardar_asistencia_persona(date '2026-12-05',v_e,'amarillo',true);
 perform public.guardar_asistencia('amarillo',date '2026-12-05',array[v_a,v_b,v_e]);
 if not exists(select 1 from public.asistencia_juvenil_por_sabado where fecha=date '2026-12-05' and grupo_id='amarillo' and total_convocados>0 and total_presentes>0) then raise exception 'Dashboard perdió datos juveniles.'; end if;
 if (select count(*) from public.detalle_asistencia_v2 where fecha=date '2026-12-05' and integrante_id in(v_a,v_b) and categoria in ('ninos','adultos'))<>2 then raise exception 'El registro de grupo no incluye categorías independientes.'; end if;
 if (select total_presentes from public.asistencia_juvenil_por_sabado where fecha=date '2026-12-05' and grupo_id='amarillo')<>1 then raise exception 'El dashboard contó categorías ajenas al análisis juvenil.'; end if;
end $$;
reset role;
set local role anon;
do $$begin
 begin perform public.crear_integrante_v2('Sin autorización',date '2000-01-01','ninguno','jovenes',null);
   raise exception 'Anon pudo escribir.';
 exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
select 'group_category_role_tests_passed' as result;
