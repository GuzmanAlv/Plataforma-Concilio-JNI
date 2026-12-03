# Jóvenes Adultos y asistencia directa · 1.2.0

- Categoría **Jóvenes Adultos**, rol **Joven adulto**, disponible en el directorio, los filtros y la toma de asistencia. Queda fuera del dashboard de los cuatro grupos juveniles.
- Cada sábado incluye un buscador de todos sus grupos y categorías. Escribe al menos dos letras del nombre o apellido; no hace falta escribir las tildes. Los resultados muestran nombre, grupo de ese sábado, rol y edad actual.
- **Marcar presente** guarda inmediatamente. **Presente · desmarcar** permite corregir esa marca. El formulario de cada grupo sigue disponible.
- El primer registro de un grupo crea su lista de convocados; quienes no tienen marca quedan ausentes hasta registrar su llegada, igual que en el guardado del formulario completo. Los grupos que todavía no se han iniciado siguen pendientes.

La RPC `guardar_asistencia_persona` valida el sábado y la asignación histórica en la base. Serializa sus cambios con los guardados de grupo y los cambios de asignación. En un grupo ya iniciado, modifica exclusivamente la marca de la persona seleccionada; no vuelve a enviar ni sustituye la lista completa. Las operaciones repetidas no duplican registros.

El buscador reutiliza el directorio por sábado y la caché de las marcas. Solo los carga al escribir al menos dos letras, filtra localmente y limita a ocho los resultados visibles. Después de guardar, refresca las marcas y los resúmenes. Si no se puede confirmar un envío, solicita actualizar la lista antes de reintentar.

`supabase/tests/003_direct_attendance.sql` comprueba la categoría, la conservación de otras marcas, las correcciones, la repetición, el grupo incorrecto, las fechas inválidas y el acceso anónimo. Todas sus inserciones se revierten al finalizar.

Android requiere instalar el APK 1.2.0 o posterior para reconocer la categoría nueva. Los datos existentes y los grupos anteriores se conservan.
