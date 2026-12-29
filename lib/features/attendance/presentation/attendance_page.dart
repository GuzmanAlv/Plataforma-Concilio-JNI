import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/domain/civil_date.dart';
import '../../../shared/widgets/async_panel.dart';
import '../../../shared/widgets/section_header.dart';
import '../../groups/domain/group.dart';
import '../application/attendance_providers.dart';
import '../domain/attendance_calendar.dart';
import '../domain/attendance_point.dart';
import 'attendance_editor.dart';
import 'attendance_month_selector.dart';
import 'saturday_attendance_card.dart';
import 'attendance_report.dart';

class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({super.key});
  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  late DateTime _month;
  Timer? _timer;
  void _schedule() {
    final now = DateTime.now().toUtc().subtract(const Duration(hours: 5));
    _timer = Timer(
      DateTime.utc(now.year, now.month, now.day + 1).difference(now),
      () {
        if (mounted) {
          setState(() {});
          _schedule();
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool _viewAttendance = false;
  @override
  void initState() {
    super.initState();
    _schedule();
    final dates = AttendanceCalendar.meetings;
    final next =
        dates
            .where((d) => d >= AttendanceCalendar.limaDay(DateTime.now()))
            .firstOrNull ??
        dates.last;
    _month = DateTime(next.year, next.month);
  }

  Future<void> _open(CivilDate date, GroupId group) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AttendanceEditor(date: date, group: group),
    );
    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Asistencia guardada correctamente.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dates = AttendanceCalendar.inMonth(_month.year, _month.month);
    final provider = attendanceSummaryProvider((
      start: dates.first,
      end: dates.last,
    ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Asistencia',
          subtitle:
              'Martes, jueves, sábados y domingos · Registro hasta medianoche, hora de Perú.',
        ),
        AttendanceMonthSelector(
          value: _month,
          onChanged: (month) => setState(() => _month = month),
        ),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              icon: Icon(Icons.edit_calendar_outlined),
              label: Text('Tomar asistencia'),
            ),
            ButtonSegment(
              value: true,
              icon: Icon(Icons.list_alt_rounded),
              label: Text('Ver asistencia'),
            ),
          ],
          selected: {_viewAttendance},
          showSelectedIcon: false,
          onSelectionChanged: (selection) =>
              setState(() => _viewAttendance = selection.first),
        ),
        const SizedBox(height: 20),
        if (_viewAttendance)
          AttendanceReport(key: ValueKey(_month), dates: dates)
        else
          AsyncPanel<List<AttendancePoint>>(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            builder: (points) => Column(
              children: dates
                  .map(
                    (date) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: SaturdayAttendanceCard(
                        key: ValueKey(date),
                        date: date,
                        points: points.where((p) => p.date == date).toList(),
                        initiallyExpanded: AttendanceCalendar.editable(
                          date,
                          DateTime.now(),
                        ),
                        editable: AttendanceCalendar.editable(
                          date,
                          DateTime.now(),
                        ),
                        onOpen: (group) => _open(date, group),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }
}
