import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/council_period.dart';
import '../../../core/providers/today_provider.dart';
import '../../../shared/widgets/async_panel.dart';
import '../../../shared/widgets/period_selector.dart';
import '../../../shared/widgets/styled_select.dart';
import '../../attendance/application/attendance_providers.dart';
import '../../attendance/domain/attendance_calendar.dart';
import '../../groups/domain/group.dart';
import '../../members/application/members_providers.dart';
import '../../members/domain/member.dart';
import '../application/dashboard_providers.dart';
import '../domain/dashboard_filter.dart';
import 'insights_panel.dart';
import 'dashboard_information.dart';
import 'meeting_charts.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});
  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  final search = TextEditingController();
  PeriodFilter? period;
  GroupId? group;
  MemberCategory? category;
  MemberRole? role;
  int? day;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Widget select<T>(
    String label,
    IconData icon,
    T? selected,
    Map<T, String> options,
    ValueChanged<T?> change,
  ) => SizedBox(
    width: MediaQuery.sizeOf(context).width < 600 ? double.infinity : 270,
    child: StyledSelect<T?>(
      label: label,
      icon: icon,
      value: selected,
      items: [
        DropdownMenuItem<T?>(
          value: null,
          child: Text(
            label == 'Categoría' && group != GroupId.ninguno
                ? 'Juvenil'
                : 'Todos',
          ),
        ),
        for (final e in options.entries)
          DropdownMenuItem<T?>(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) => setState(() => change(v)),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final cycle = CouncilPeriod.official;
    final key = (start: cycle.start, end: cycle.end);
    final provider = dashboardInsightsProvider(key);
    void reload() {
      ref.invalidate(todayProvider);
      ref.invalidate(memberDirectoryProvider);
      ref.invalidate(youthAttendanceSummaryProvider);
      ref.invalidate(provider);
    }

    return AsyncPanel(
      value: ref.watch(provider),
      onRetry: reload,
      builder: (source) {
        final start = AttendanceCalendar.start;
        final last =
            [
                  ...source.sessions.map((p) => p.date),
                  ...source.details.map((r) => r.date),
                ]
                .where((d) => d <= today && d >= start)
                .fold(start, (a, b) => a > b ? a : b);
        final range = period ?? PeriodFilter.range(start, last);
        final data = DashboardFilter(
          name: search.text,
          group: group,
          category: category,
          role: role,
          day: day,
        ).apply(source, range, today);
        final fmt = DateFormat('d MMM yyyy', 'es_PE');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [Color(0xff4433a1), Color(0xff8270df)],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Dashboard',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Text(
                          'Cada encuentro cuenta.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${fmt.format(range.dates.start.toDateTime())} — ${fmt.format(range.dates.end.toDateTime())}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Actualizar dashboard',
                    onPressed: reload,
                    icon: const Icon(Icons.refresh, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                initiallyExpanded: MediaQuery.sizeOf(context).width >= 720,
                leading: const Icon(Icons.tune),
                title: const Text('Periodo y filtros'),
                subtitle: Text(
                  [
                    if (group != null) group!.label,
                    category?.label ??
                        (group == GroupId.ninguno
                            ? 'Todas las categorías'
                            : 'Jóvenes y adolescentes'),
                    if (role != null) role!.label,
                    if (day != null) AttendanceCalendar.days[day]!,
                    if (search.text.isNotEmpty) search.text,
                  ].join(' · '),
                ),
                childrenPadding: const EdgeInsets.all(12),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PeriodSelector(
                    value: range,
                    onChanged: (v) => setState(() => period = v),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Hasta el último registro'),
                        selected: period == null,
                        onSelected: (_) => setState(() => period = null),
                      ),
                      for (final n in [7, 30, 90])
                        ActionChip(
                          label: Text('Últimos $n días'),
                          onPressed: () => setState(() {
                            final end = today > cycle.end
                                ? cycle.end
                                : today < start
                                ? start
                                : today;
                            final from = end.addDays(1 - n);
                            period = PeriodFilter.range(
                              from < start ? start : from,
                              end,
                            );
                          }),
                        ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          search.clear();
                          period = null;
                          group = null;
                          role = null;
                          category = null;
                          day = null;
                        }),
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('Restablecer'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 14,
                    children: [
                      SizedBox(
                        width: MediaQuery.sizeOf(context).width < 600
                            ? double.infinity
                            : 270,
                        child: TextField(
                          controller: search,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Buscar integrante',
                            prefixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      select<GroupId>(
                        'Grupo',
                        Icons.groups_outlined,
                        group,
                        {for (final g in GroupId.current) g: g.label},
                        (v) {
                          group = v;
                          if (v?.hasRole != true) role = null;
                        },
                      ),
                      select<MemberCategory>(
                        'Categoría',
                        Icons.diversity_3_outlined,
                        category,
                        {for (final c in MemberCategory.values) c: c.label},
                        (v) => category = v,
                      ),
                      if (group?.hasRole == true)
                        select<MemberRole>('Rol', Icons.badge_outlined, role, {
                          for (final r in MemberRole.selectable) r: r.label,
                        }, (v) => role = v),
                      select<int>(
                        'Día de asistencia',
                        Icons.event_outlined,
                        day,
                        AttendanceCalendar.days,
                        (v) => day = v,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            InsightsPanel(
              insights: data,
              charts: MeetingCharts(
                data: data,
                range: range,
                group: group,
                today: today,
              ),
            ),
            const SizedBox(height: 20),
            const DashboardInformation(),
          ],
        );
      },
    );
  }
}
