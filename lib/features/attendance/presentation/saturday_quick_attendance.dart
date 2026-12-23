import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/domain/civil_date.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../shared/widgets/async_panel.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../members/data/supabase_members_repository.dart';
import '../application/attendance_providers.dart';
import '../application/attendance_sheet_provider.dart';
import '../data/supabase_attendance_repository.dart';
import '../domain/attendance_search.dart';

class SaturdayQuickAttendance extends ConsumerStatefulWidget {
  const SaturdayQuickAttendance({required this.date, this.onSave, super.key});
  final CivilDate date;
  final Future<void> Function(MemberDirectoryEntry entry, bool present)? onSave;
  @override
  ConsumerState<SaturdayQuickAttendance> createState() =>
      _SaturdayQuickAttendanceState();
}

class _SaturdayQuickAttendanceState
    extends ConsumerState<SaturdayQuickAttendance> {
  final _search = TextEditingController();
  String? _busyId;
  String? _error;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _save(MemberDirectoryEntry entry, bool present) async {
    if (_busyId != null) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null && widget.onSave == null) return;
    setState(() {
      _busyId = entry.member.id;
      _error = null;
    });
    var committed = false;
    try {
      if (widget.onSave != null) {
        await widget.onSave!(entry, present);
      } else {
        await SupabaseAttendanceRepository(client!).savePerson(
          date: widget.date,
          memberId: entry.member.id,
          expectedGroup: entry.membership!.groupId,
          present: present,
        );
      }
      committed = true;
      if (!mounted) return;
      ref.invalidate(attendanceDetailsProvider(widget.date));
      ref.invalidate(
        attendanceSheetProvider((
          date: widget.date,
          group: entry.membership!.groupId,
        )),
      );
      ref.invalidate(attendanceSummaryProvider);
      ref.invalidate(youthAttendanceSummaryProvider);
      ref.invalidate(dashboardInsightsProvider);
      await ref.read(attendanceDetailsProvider(widget.date).future);
    } catch (_) {
      if (mounted) {
        ref.invalidate(attendanceRosterProvider(widget.date));
        setState(
          () => _error = committed
              ? 'La asistencia se guardó, pero falta actualizar la lista. Vuelve a cargar los datos.'
              : 'No se pudo confirmar el guardado. Actualiza la lista antes de reintentar.',
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final searching = attendanceSearchKey(_search.text).length >= 2;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F5FD),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE1DAF6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Asistencia rápida',
            style: TextStyle(
              color: AppTheme.purple,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Busca en todos los grupos y categorías de esta reunión.',
            style: TextStyle(fontSize: 12, color: Color(0xFF79718D)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Buscar integrante',
              hintText: 'Nombre o apellidos',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () => setState(() => _search.clear()),
                      icon: const Icon(Icons.close),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (!searching)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Escribe al menos 2 letras para buscar.',
                style: TextStyle(fontSize: 12, color: Color(0xFF79718D)),
              ),
            ),
          if (searching)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: AsyncPanel(
                value: ref.watch(attendanceRosterProvider(widget.date)),
                onRetry: () =>
                    ref.invalidate(attendanceRosterProvider(widget.date)),
                builder: (roster) => AsyncPanel(
                  value: ref.watch(attendanceDetailsProvider(widget.date)),
                  onRetry: () =>
                      ref.invalidate(attendanceDetailsProvider(widget.date)),
                  builder: (records) {
                    final recordedIds = records.map((r) => r.memberId).toSet();
                    final presentIds = records
                        .where((r) => r.present)
                        .map((r) => r.memberId)
                        .toSet();
                    final matches = searchAttendanceRoster(
                      roster: roster,
                      date: widget.date,
                      query: _search.text,
                      recordedIds: recordedIds,
                    );
                    if (matches.isEmpty) {
                      return const Text(
                        'No encontramos integrantes para esta fecha. Prueba con otro nombre.',
                        style: TextStyle(color: Color(0xFF79718D)),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...matches.take(8).map((entry) {
                          final group = entry.membership!.groupId;
                          final present = presentIds.contains(entry.member.id);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Color(
                                  group.colorValue,
                                ).withValues(alpha: .25),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  entry.member.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      group.groupName,
                                      style: TextStyle(
                                        color: Color(group.colorValue),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${entry.membership!.classificationLabel} · ${entry.member.ageOn(CivilDate.today())} años',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF79718D),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: _busyId == entry.member.id
                                      ? const Padding(
                                          padding: EdgeInsets.all(10),
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      : FilledButton.tonalIcon(
                                          onPressed:
                                              _busyId != null ||
                                                  (ref.watch(
                                                            supabaseClientProvider,
                                                          ) ==
                                                          null &&
                                                      widget.onSave == null)
                                              ? null
                                              : () => _save(entry, !present),
                                          style: present
                                              ? FilledButton.styleFrom(
                                                  backgroundColor: const Color(
                                                    0xFFE7F5EE,
                                                  ),
                                                  foregroundColor: const Color(
                                                    0xFF218259,
                                                  ),
                                                )
                                              : null,
                                          icon: Icon(
                                            present
                                                ? Icons.check_circle_outline
                                                : Icons.how_to_reg_outlined,
                                            size: 18,
                                          ),
                                          label: Text(
                                            present
                                                ? 'Presente · desmarcar'
                                                : 'Marcar presente',
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (matches.length > 8)
                          Text(
                            'Mostrando 8 de ${matches.length}. Escribe más letras para precisar la búsqueda.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF79718D),
                            ),
                          ),
                        const SizedBox(height: 4),
                        const Text(
                          'Se guarda al marcar. Las personas sin marcar quedan ausentes hasta registrar su llegada.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF79718D),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
