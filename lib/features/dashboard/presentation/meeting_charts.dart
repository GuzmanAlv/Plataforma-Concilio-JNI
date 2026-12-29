import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/domain/civil_date.dart';
import '../../../core/domain/council_period.dart';
import '../../../shared/widgets/timeline_chart.dart';
import '../../attendance/domain/attendance_calendar.dart';
import '../../groups/domain/group.dart';
import '../domain/attendance_insights.dart';
import '../../birthdays/birthday_switch.dart';

class MeetingCharts extends StatelessWidget {
  const MeetingCharts({
    required this.data,
    required this.range,
    required this.group,
    required this.today,
    super.key,
  });
  final AttendanceInsights data;
  final PeriodFilter range;
  final GroupId? group;
  final CivilDate today;
  Widget panel(BuildContext context, String title, List<Widget> children) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final groups = group == null
        ? [
            ...GroupId.youth,
            if (data.sessions.any((p) => p.groupId == GroupId.ninguno))
              GroupId.ninguno,
          ]
        : [group!];
    final rows = {
      for (final g in groups)
        g: data.sessions.where((p) => p.groupId == g).toList(),
    };
    final lines = {
      for (final g in groups)
        if (rows[g]!.isNotEmpty)
          g: (
            color: Color(g.colorValue),
            points: rows[g]!
                .map((p) => (date: p.date, value: p.present.toDouble()))
                .toList(),
          ),
    };
    Widget plot(List<GroupId> selection) => TimelineChart(
      start: range.dates.start,
      end: range.dates.end,
      lines: [
        for (final g in selection)
          if (lines.containsKey(g)) lines[g]!,
      ],
    );
    final birthdays =
        data.directory
            .where((e) => e.member.active)
            .map(
              (e) => (
                name: e.member.fullName,
                date: e.member.nextBirthdayOnOrAfter(today),
              ),
            )
            .where((e) => today.daysUntil(e.date) <= 30)
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        panel(context, 'Asistencia por grupo', [
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final g in groups)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 11, color: Color(g.colorValue)),
                    const SizedBox(width: 6),
                    Text(g.label),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (lines.isEmpty)
            const Text('Sin reuniones registradas para estos filtros.')
          else
            plot(groups),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final width = c.maxWidth >= 700
                ? (c.maxWidth - 16) / 2
                : c.maxWidth;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                if (groups.length > 1)
                  for (final g in groups)
                    SizedBox(
                      width: width,
                      child: Builder(
                        builder: (context) {
                          final invited = rows[g]!.fold<int>(
                            0,
                            (s, p) => s + p.invited,
                          );
                          final present = rows[g]!.fold<int>(
                            0,
                            (s, p) => s + p.present,
                          );
                          return panel(context, g.groupName, [
                            Text(
                              invited == 0
                                  ? 'Aún sin asistencias'
                                  : '${(present * 100 / invited).toStringAsFixed(1)}% de participación',
                              style: TextStyle(
                                color: Color.lerp(
                                  Color(g.colorValue),
                                  Colors.black,
                                  .32,
                                ),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (lines.containsKey(g)) plot([g]),
                          ]);
                        },
                      ),
                    ),
                SizedBox(
                  width: width,
                  child: panel(context, 'Participación por día', [
                    for (final day in AttendanceCalendar.days.entries)
                      Builder(
                        builder: (context) {
                          final subset = data.sessions.where(
                            (p) => p.date.weekday == day.key,
                          );
                          final total = subset.fold<int>(
                            0,
                            (s, p) => s + p.invited,
                          );
                          final yes = subset.fold<int>(
                            0,
                            (s, p) => s + p.present,
                          );
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(day.value)),
                                    Text(
                                      total == 0
                                          ? 'Sin datos'
                                          : '$yes/$total · ${(100 * yes / total).round()}%',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                LinearProgressIndicator(
                                  value: total == 0 ? 0 : yes / total,
                                  minHeight: 9,
                                  borderRadius: BorderRadius.circular(8),
                                  color: const {
                                    2: Color(0xff7454cc),
                                    4: Color(0xffd98224),
                                    6: Color(0xff229f83),
                                    7: Color(0xff2796c5),
                                  }[day.key],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ]),
                ),
                SizedBox(
                  width: width,
                  child: panel(context, 'Presencias y ausencias', [
                    if (data.invited == 0)
                      const Text('Sin convocatorias')
                    else
                      Wrap(
                        spacing: 22,
                        runSpacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox.square(
                            dimension: 110,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox.square(
                                  dimension: 94,
                                  child: CircularProgressIndicator(
                                    value: data.rate,
                                    strokeWidth: 12,
                                    color: const Color(0xff279c83),
                                    backgroundColor: const Color(0xfff09a97),
                                  ),
                                ),
                                Text(
                                  '${(data.rate * 100).round()}%',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${data.present} presencias',
                                style: const TextStyle(
                                  color: Color(0xff16785f),
                                ),
                              ),
                              Text(
                                '${data.invited - data.present} ausencias',
                                style: const TextStyle(
                                  color: Color(0xffae4048),
                                ),
                              ),
                              Text('${data.invited} convocatorias'),
                            ],
                          ),
                        ],
                      ),
                  ]),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        panel(context, 'Cumpleaños · próximos 30 días', [
          const BirthdaySwitch(),
          if (birthdays.isEmpty)
            const Text('Sin cumpleaños próximos en esta selección.'),
          for (final b in birthdays)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(child: Icon(Icons.cake_outlined)),
              title: Text(b.name),
              subtitle: Text(
                b.date == today
                    ? 'Hoy'
                    : today.daysUntil(b.date) == 1
                    ? 'Mañana'
                    : DateFormat(
                        'EEEE d MMMM',
                        'es_PE',
                      ).format(b.date.toDateTime()),
              ),
            ),
        ]),
      ],
    );
  }
}
