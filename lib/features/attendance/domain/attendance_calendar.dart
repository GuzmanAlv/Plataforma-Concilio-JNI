import '../../../core/domain/civil_date.dart';
import '../../../core/domain/council_period.dart';

abstract final class AttendanceCalendar {
  static final start = CivilDate(2026, 11, 28);
  static List<CivilDate> get saturdays =>
      CouncilPeriod.official.saturdays.where((d) => d >= start).toList();
  static const days = {2: 'Martes', 4: 'Jueves', 6: 'Sábado', 7: 'Domingo'};
  static final meetings = List<CivilDate>.unmodifiable([
    for (var d = start; d <= CouncilPeriod.official.end; d = d.addDays(1))
      if (days.containsKey(d.weekday)) d,
  ]);
  static void validate(CivilDate date) {
    CouncilPeriod.official.requireDate(date);
    if (!days.containsKey(date.weekday)) {
      throw ArgumentError('Elige martes, jueves, sábado o domingo.');
    }
  }

  static CivilDate limaDay(DateTime now) =>
      CivilDate.fromDateTime(now.toUtc().subtract(const Duration(hours: 5)));
  static bool editable(CivilDate date, DateTime now) =>
      date == limaDay(now) &&
      date >= start &&
      days.containsKey(date.weekday) &&
      CouncilPeriod.official.contains(date);
  static List<CivilDate> inMonth(int year, int month) =>
      meetings.where((d) => d.year == year && d.month == month).toList();
}
