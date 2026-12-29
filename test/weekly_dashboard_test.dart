import 'package:flutter_test/flutter_test.dart';
import 'package:concilio_jni_dreamrs/core/domain/civil_date.dart';
import 'package:concilio_jni_dreamrs/core/domain/council_period.dart';
import 'package:concilio_jni_dreamrs/features/attendance/domain/attendance_detail.dart';
import 'package:concilio_jni_dreamrs/features/dashboard/domain/attendance_insights.dart';
import 'package:concilio_jni_dreamrs/features/dashboard/domain/dashboard_filter.dart';
import 'package:concilio_jni_dreamrs/features/groups/domain/group.dart';
import 'package:concilio_jni_dreamrs/features/members/domain/member.dart';

void main() {
  test(
    'El filtro respeta el grupo y rol de cada reunión y los límites inclusivos',
    () {
      final day = CivilDate(2026, 12, 1);
      final data = AttendanceInsights(
        members: [],
        snapshots: [],
        points: [],
        start: day,
        end: day.addDays(10),
        today: day.addDays(10),
        details: [
          for (final i in [0, 2, 5, 7])
            AttendanceDetail(
              id: '$i',
              date: day.addDays(i),
              group: i == 7 ? GroupId.verde : GroupId.rojo,
              memberId: 'a',
              name: 'María López',
              role: i == 7 ? MemberRole.lider : MemberRole.integrante,
              category: MemberCategory.adolescentes,
              present: i == 0,
            ),
          AttendanceDetail(
            id: 'b',
            date: day,
            group: GroupId.rojo,
            memberId: 'b',
            name: 'Mario',
            role: MemberRole.integrante,
            present: false,
          ),
        ],
      );
      final result = const DashboardFilter(
        name: 'lopez maria',
        group: GroupId.rojo,
        category: MemberCategory.adolescentes,
        role: MemberRole.integrante,
        day: 2,
      ).apply(data, PeriodFilter.range(day, day.addDays(7)), day.addDays(10));
      expect(result.sessions.single.date, day);
      expect(result.rate, 1);
      final thursday = const DashboardFilter(
        day: DateTime.thursday,
        category: MemberCategory.adolescentes,
      ).apply(data, PeriodFilter.range(day, day.addDays(7)), day.addDays(10));
      expect(thursday.sessions.single.date, CivilDate(2026, 12, 3));
      expect(thursday.details.single.name, 'María López');
      final sunday = const DashboardFilter(
        day: 7,
        category: MemberCategory.adolescentes,
      ).apply(data, PeriodFilter.range(day, day.addDays(5)), day.addDays(10));
      expect(sunday.invited, 1);
      expect(sunday.present, 0);
    },
  );
}
