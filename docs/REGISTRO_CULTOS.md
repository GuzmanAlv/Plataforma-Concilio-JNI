# Registro de cultos y gastos pendientes · 1.1.0

El directorio y la asistencia admiten los cuatro grupos juveniles y tres categorías adicionales: Adultos (rol Adulto), Niños (rol Niño) y Visitantes (rol Visitante). Los indicadores y las cuatro gráficas del dashboard siguen considerando exclusivamente los grupos juveniles.

## Integrantes e historial

- El menú de cada fila permite editar o eliminar con confirmación. Eliminar es una baja lógica: conserva las asistencias y el nombre para los reportes históricos.
- La lista tiene desplazamiento interno, altura máxima de 440 píxeles y páginas de 30 personas.
- Editar ya no requiere una fecha de modificación. La base gestiona el cambio de asignación y los intervalos históricos. Si hoy ya existe asistencia registrada para esa persona, la nueva asignación comienza al día siguiente; los datos personales se actualizan inmediatamente.
- Los reportes obtienen el grupo y el rol que correspondían al sábado registrado. Un grupo sin sesión guardada no se interpreta como ausencia.

## Caja y deudas

- Los gastos existentes conservan el estado Pagado y su efecto anterior en caja.
- Una Deuda se registra y aparece en los movimientos y en Deudas pendientes, sin descontar caja.
- Al pasar a Pagado se registra automáticamente la fecha de devolución en Lima y se descuenta el importe una sola vez. La gráfica refleja el pago en esa fecha.
- Corregir el estado a Deuda revierte el efecto en caja y limpia la fecha de pago. Es una corrección del registro, no un nuevo movimiento.
- El interruptor está disponible en el formulario y en la tabla. Las boletas siguen siendo opcionales y privadas.

## Verificación y actualización

La migración `20261129160030_worship_registry_and_expense_status.sql` añade columnas y categorías sin borrar datos. `supabase/tests/002_worship_registry.sql` comprueba edición sin fecha, cambios del mismo día, historial, eliminación, permisos anónimos y transiciones Deuda/Pagado en una transacción revertida. Ejecutar en el ciclo de noviembre de 2026, porque sus sábados de prueba pertenecen a ese mes.

Los permisos de acceso conservan la decisión actual: cualquier cuenta registrada y no anónima puede utilizar los módulos. Las funciones privilegiadas nuevas están en el esquema privado, con comprobación de acceso. El reporte nuevo usa `security_invoker` y no es accesible de forma anónima.

Actualizar Android a 1.1.0 antes de registrar personas de las nuevas categorías: las versiones anteriores solo reconocen los cuatro grupos juveniles. La firma de Android se conserva para permitir instalar esta actualización sobre el APK de producción anterior.
