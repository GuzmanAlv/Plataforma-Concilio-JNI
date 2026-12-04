# Grupo, categoría y rol

La versión 1.3.0 separa tres datos del integrante:

- Grupo: Amarillo, Rojo, Celeste, Verde o Ninguno.
- Categoría: Niños, Adolescentes, Jóvenes, Jóvenes Adultos, Adultos o Visitante.
- Rol: Integrante, Líder o Concilio. Solo se solicita en los cuatro grupos de color; para Ninguno se guarda `NULL`.

La categoría es una selección manual, independiente del grupo y de la edad. Los antiguos grupos Adultos, Niños, Visitantes y Jóvenes Adultos se presentan como categorías con grupo Ninguno. Las asignaciones anteriores de los cuatro colores parten de la categoría Jóvenes y se pueden editar.

La migración `20261204001251_separate_group_category_role.sql` agrega `categoria` a las membresías con vigencia. Conserva los identificadores de los registros y sesiones anteriores. Al cambiar grupo, categoría o rol se cierra la asignación anterior y se abre una nueva sin invalidar las asistencias guardadas. No se pide una fecha de modificación al usuario.

Las vistas con sufijo `_v2` agrupan los antiguos grupos de categorías como Ninguno al consultar. La toma de asistencia mantiene las sesiones físicas originales para poder corregir sábados anteriores sin duplicar registros. El buscador del sábado muestra grupo, categoría, rol cuando corresponde y edad; marcar una persona no reemplaza las marcas de otras.

El directorio y Ver Asistencia permiten filtrar grupo y categoría por separado. El filtro de rol aparece al seleccionar un grupo de color. El dashboard mantiene el análisis juvenil de los cuatro colores y categorías Jóvenes/Adolescentes; las demás categorías se registran en asistencia sin sumarse a ese análisis. Concilio se considera liderazgo para ordenar el ranking después de Integrantes.

Las RPC públicas nuevas usan `SECURITY INVOKER`, delegan la escritura histórica a funciones privadas con comprobación de sesión y mantienen los permisos existentes. Las vistas usan `security_invoker=true`. No se modifican las políticas de acceso ni tesorería.

Validación: `flutter test`, `flutter analyze` y `supabase/tests/004_group_category_role.sql`. La prueba SQL es transaccional y termina en `ROLLBACK`; comprueba categorías independientes, roles condicionados, acceso autenticado, conservación del historial, corrección individual y exclusión de otras categorías del dashboard.
