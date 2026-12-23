import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/domain/civil_date.dart';
import '../../../shared/widgets/async_panel.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/styled_select.dart';
import '../../groups/domain/group.dart';
import '../../members/domain/member.dart';
import '../application/attendance_providers.dart';
import '../domain/attendance_detail.dart';

class AttendanceReport extends ConsumerStatefulWidget {
  const AttendanceReport({required this.dates, super.key});
  final List<CivilDate> dates;
  @override
  ConsumerState<AttendanceReport> createState() => _AttendanceReportState();
}

class _AttendanceReportState extends ConsumerState<AttendanceReport> {
  late CivilDate _date;
  GroupId? _group;
  MemberCategory? _category;
  MemberRole? _role;
  bool? _present;
  final _scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    _date =
        widget.dates.where((d) => d <= CivilDate.today()).lastOrNull ??
        widget.dates.first;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = attendanceDetailsProvider(_date);
    final summaries = ref
        .watch(
          attendanceSummaryProvider((
            start: widget.dates.first,
            end: widget.dates.last,
          )),
        )
        .asData
        ?.value;
    final latest =
        (summaries
                ?.where(
                  (p) =>
                      p.date == _date &&
                      p.updatedAt != null &&
                      (_group == null || _group == p.groupId),
                )
                .toList()
              ?..sort((a, b) => b.updatedAt!.compareTo(a.updatedAt!)))
            ?.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: LayoutBuilder(
              builder: (context, c) {
                final width = math.min(250.0, c.maxWidth);
                return Wrap(
                  spacing: 12,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: width,
                      child: StyledSelect<CivilDate>(
                        value: _date,
                        label: 'Reunión',
                        icon: Icons.calendar_month_outlined,
                        items: widget.dates
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(
                                  DateFormat(
                                    'EEE d MMM yyyy',
                                    'es_PE',
                                  ).format(d.toDateTime()),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (d) => setState(() => _date = d!),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: StyledSelect<GroupId?>(
                        value: _group,
                        label: 'Grupo',
                        icon: Icons.groups_outlined,
                        items: [
                          const DropdownMenuItem<GroupId?>(
                            value: null,
                            child: Text('Todos los grupos'),
                          ),
                          ...GroupId.current.map(
                            (g) => DropdownMenuItem(
                              value: g,
                              child: Text(g.groupName),
                            ),
                          ),
                        ],
                        onChanged: (g) => setState(() {
                          _group = g;
                          if (!(g?.hasRole ?? false)) _role = null;
                        }),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: StyledSelect<MemberCategory?>(
                        value: _category,
                        label: 'Categoría',
                        icon: Icons.diversity_3_outlined,
                        items: [
                          const DropdownMenuItem<MemberCategory?>(
                            value: null,
                            child: Text('Todas las categorías'),
                          ),
                          ...MemberCategory.values.map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c.label),
                            ),
                          ),
                        ],
                        onChanged: (c) => setState(() => _category = c),
                      ),
                    ),
                    if (_group?.hasRole == true)
                      SizedBox(
                        width: width,
                        child: StyledSelect<MemberRole?>(
                          value: _role,
                          label: 'Rol',
                          icon: Icons.badge_outlined,
                          items: [
                            const DropdownMenuItem<MemberRole?>(
                              value: null,
                              child: Text('Todos los roles'),
                            ),
                            ...MemberRole.selectable.map(
                              (r) => DropdownMenuItem(
                                value: r,
                                child: Text(r.label),
                              ),
                            ),
                          ],
                          onChanged: (r) => setState(() => _role = r),
                        ),
                      ),
                    SizedBox(
                      width: width,
                      child: StyledSelect<bool?>(
                        value: _present,
                        label: 'Asistencia',
                        icon: Icons.fact_check_outlined,
                        items: const [
                          DropdownMenuItem<bool?>(
                            value: null,
                            child: Text('Todos'),
                          ),
                          DropdownMenuItem(
                            value: true,
                            child: Text('Presentes'),
                          ),
                          DropdownMenuItem(
                            value: false,
                            child: Text('Ausentes'),
                          ),
                        ],
                        onChanged: (v) => setState(() => _present = v),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        AsyncPanel<List<AttendanceDetail>>(
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          builder: (records) {
            final visible = records
                .where(
                  (r) =>
                      (_group == null || r.group.normalized == _group) &&
                      (_category == null || r.category == _category) &&
                      (_role == null || r.role == _role) &&
                      (_present == null || r.present == _present),
                )
                .toList();
            final present = visible.where((r) => r.present).length;
            return Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Asistencia de la reunión',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${visible.length} registros · $present presentes · ${visible.length - present} ausentes',
                          style: const TextStyle(color: AppTheme.purple),
                        ),
                        if (latest?.author != null)
                          Text(
                            'Último registro · ${latest!.author}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xff666478),
                            ),
                          ),
                        if (records.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'Incluye solo grupos con asistencia guardada. Los pendientes no cuentan como ausencias.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF79718D),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (visible.isEmpty)
                    const EmptyState(
                      icon: Icons.fact_check_outlined,
                      title: 'Sin registros para mostrar',
                      message: 'Selecciona otra fecha o cambia los filtros.',
                    )
                  else
                    SizedBox(
                      height: math.min(440.0, visible.length * 80.0),
                      child: Scrollbar(
                        controller: _scroll,
                        thumbVisibility: true,
                        child: ListView.builder(
                          controller: _scroll,
                          primary: false,
                          itemCount: visible.length,
                          padding: const EdgeInsets.only(right: 12),
                          itemBuilder: (context, index) {
                            final row = visible[index];
                            final color = Color(row.group.colorValue);
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: color.withValues(alpha: .12),
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(color: color, fontSize: 13),
                                ),
                              ),
                              title: Text(
                                row.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                '${row.group.normalized.label} · ${row.classificationLabel}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Tooltip(
                                message: row.present ? 'Presente' : 'Ausente',
                                child: Icon(
                                  row.present
                                      ? Icons.check_circle_outline
                                      : Icons.cancel_outlined,
                                  color: row.present
                                      ? const Color(0xFF218259)
                                      : const Color(0xFFBA3E52),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
