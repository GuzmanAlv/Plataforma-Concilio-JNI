import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/civil_date.dart';
import '../../../shared/widgets/async_panel.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/section_header.dart';
import '../../groups/domain/group.dart';
import '../application/members_providers.dart';
import '../data/supabase_members_repository.dart';
import '../domain/member.dart';
import '../../../core/supabase/supabase_providers.dart';
import 'new_member_dialog.dart';
import '../../attendance/domain/attendance_search.dart';
import 'member_directory_row.dart';
import '../../../shared/widgets/styled_select.dart';
import '../../attendance/application/attendance_sheet_provider.dart';
import '../../attendance/application/attendance_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';

class MembersPage extends ConsumerStatefulWidget {
  const MembersPage({super.key});
  @override
  ConsumerState<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends ConsumerState<MembersPage> {
  String _search = '';
  GroupId? _group;
  MemberCategory? _category;
  final _query = TextEditingController();
  void _updateFilters(VoidCallback change) {
    if (_directoryScroll.hasClients) _directoryScroll.jumpTo(0);
    setState(change);
  }

  final _directoryScroll = ScrollController();
  @override
  void dispose() {
    _query.dispose();
    _directoryScroll.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(memberDirectoryProvider);
    ref.invalidate(attendanceRosterProvider);
    ref.invalidate(attendanceSheetProvider);
    ref.invalidate(attendanceSummaryProvider);
    ref.invalidate(youthAttendanceSummaryProvider);
    ref.invalidate(attendanceDetailsProvider);
    ref.invalidate(dashboardInsightsProvider);
  }

  Future<void> _delete(MemberDirectoryEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Eliminar integrante'),
        content: Text(
          '¿Estás seguro de que quieres eliminar este integrante?\n\n${entry.member.fullName}\n\nSe conservarán sus asistencias anteriores.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFBA3E52),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      await SupabaseMembersRepository(client).deleteMember(entry.member.id);
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Integrante eliminado del directorio.')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo eliminar. Revisa tu conexión e inténtalo nuevamente.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _add([MemberDirectoryEntry? entry]) async {
    final client = ref.read(supabaseClientProvider);
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NewMemberDialog(
        initialEntry: entry,
        onSave: client == null
            ? null
            : (name, birth, group, category, role, start) async {
                if (entry != null) {
                  await SupabaseMembersRepository(client).edit(
                    memberId: entry.member.id,
                    fullName: name,
                    birthDate: birth,
                    groupId: group,
                    category: category,
                    role: role,
                  );
                  return;
                }
                await SupabaseMembersRepository(client).create(
                  fullName: name,
                  birthDate: birth,
                  groupId: group,
                  category: category,
                  role: role,
                  startDate: start,
                );
              },
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(memberDirectoryProvider);
      ref.invalidate(attendanceDetailsProvider);
      ref.invalidate(attendanceRosterProvider);
      ref.invalidate(attendanceSheetProvider);
      ref.invalidate(attendanceSummaryProvider);
      ref.invalidate(youthAttendanceSummaryProvider);
      ref.invalidate(dashboardInsightsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            entry == null
                ? 'Integrante registrado correctamente.'
                : 'Datos actualizados correctamente.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(
        title: 'Integrantes',
        subtitle: 'Cada nombre es parte de nuestra historia.',
      ),
      LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 830;
          final split = c.maxWidth >= 550;
          final dropdown = wide
              ? (c.maxWidth - 24) * .30
              : split
              ? (c.maxWidth - 12) / 2
              : c.maxWidth;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: wide ? (c.maxWidth - 24) * .40 : c.maxWidth,
                child: TextField(
                  controller: _query,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xfff7f5fd),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xffe2ddf2)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    labelText: 'Buscar por nombre',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: Color(0xff6354d9),
                    ),
                  ),
                  onChanged: (value) => _updateFilters(() {
                    _search = attendanceSearchKey(value);
                  }),
                ),
              ),
              SizedBox(
                width: dropdown,
                child: StyledSelect<GroupId?>(
                  value: _group,
                  label: 'Filtrar por grupo',
                  icon: Icons.groups_outlined,
                  items: [
                    const DropdownMenuItem<GroupId?>(
                      value: null,
                      child: Text('Todos los grupos'),
                    ),
                    ...GroupId.current.map(
                      (group) => DropdownMenuItem(
                        value: group,
                        child: Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 10,
                              color: AppTheme.groupColors[group.name],
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(group.groupName)),
                          ],
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => _updateFilters(() {
                    _group = value;
                  }),
                ),
              ),
              SizedBox(
                width: dropdown,
                child: StyledSelect<MemberCategory?>(
                  value: _category,
                  label: 'Filtrar por categoría',
                  icon: Icons.diversity_3_outlined,
                  items: [
                    const DropdownMenuItem<MemberCategory?>(
                      value: null,
                      child: Text('Todas las categorías'),
                    ),
                    ...MemberCategory.values.map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    ),
                  ],
                  onChanged: (value) => _updateFilters(() {
                    _category = value;
                  }),
                ),
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 6),
      AsyncPanel<List<MemberDirectoryEntry>>(
        value: ref.watch(memberDirectoryProvider),
        onRetry: () => ref.invalidate(memberDirectoryProvider),
        builder: (entries) {
          final today = CivilDate.today();
          final filtered = entries
              .where(
                (entry) =>
                    entry.member.active &&
                    (_search.isEmpty ||
                        attendanceSearchKey(
                          entry.member.fullName,
                        ).contains(_search)) &&
                    (_group == null || entry.membership?.groupId == _group),
              )
              .where(
                (entry) =>
                    _category == null ||
                    entry.membership?.category == _category,
              )
              .toList();
          final birthdays =
              entries
                  .where(
                    (entry) =>
                        entry.member.active &&
                        today.daysUntil(
                              entry.member.nextBirthdayOnOrAfter(today),
                            ) <=
                            30,
                  )
                  .toList()
                ..sort(
                  (a, b) => a.member
                      .nextBirthdayOnOrAfter(today)
                      .compareTo(b.member.nextBirthdayOnOrAfter(today)),
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      filtered.length == 1
                          ? '1 integrante'
                          : '${filtered.length} integrantes',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed:
                        _query.text.isEmpty &&
                            _category == null &&
                            _group == null
                        ? null
                        : () => _updateFilters(() {
                            _query.clear();
                            _search = '';
                            _group = null;
                            _category = null;
                          }),
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: const Text('Limpiar filtros'),
                  ),
                ],
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: filtered.isEmpty
                    ? EmptyState(
                        icon: Icons.people_outline,
                        title: entries.isEmpty
                            ? 'Nuestro directorio empieza aquí'
                            : 'Sin coincidencias',
                        message: entries.isEmpty
                            ? 'Los jóvenes registrados aparecerán en esta lista.'
                            : 'Prueba con otro nombre o grupo.',
                      )
                    : SizedBox(
                        height: (filtered.length * 82.0).clamp(
                          110.0,
                          (MediaQuery.sizeOf(context).height * .82).clamp(
                            520.0,
                            1150.0,
                          ),
                        ),
                        child: Scrollbar(
                          controller: _directoryScroll,
                          thumbVisibility: true,
                          child: ListView.builder(
                            controller: _directoryScroll,
                            primary: false,
                            padding: const EdgeInsets.only(right: 12),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final entry = filtered[index];
                              return MemberDirectoryRow(
                                entry: entry,
                                today: today,
                                onEdit: () => _add(entry),
                                onDelete: () => _delete(entry),
                              );
                            },
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              Center(
                child: FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Nuevo integrante'),
                ),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Próximos cumpleaños',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Celebremos juntos los próximos 30 días.',
                        style: TextStyle(color: Color(0xFF74798C)),
                      ),
                      if (birthdays.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Text(
                            'No hay cumpleaños próximos registrados.',
                          ),
                        ),
                      ...birthdays.map(
                        (entry) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.cake_outlined,
                            color: AppTheme.purple,
                          ),
                          title: Text(entry.member.fullName),
                          subtitle: Text(
                            DateFormat('d MMMM', 'es_PE').format(
                              entry.member
                                  .nextBirthdayOnOrAfter(today)
                                  .toDateTime(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ],
  );
}
