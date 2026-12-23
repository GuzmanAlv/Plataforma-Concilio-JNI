import '../../../core/domain/civil_date.dart';
import '../../../core/domain/council_period.dart';
import '../../attendance/domain/attendance_point.dart';
import '../../attendance/domain/attendance_search.dart';
import '../../groups/domain/group.dart';
import '../../members/domain/member.dart';
import 'attendance_insights.dart';

class DashboardFilter {
  const DashboardFilter({
    this.memberId,
    this.name = '',
    this.group,
    this.category,
    this.role,
    this.day,
  });
  final String? memberId;
  final String name;
  final GroupId? group;
  final MemberCategory? category;
  final MemberRole? role;
  final int? day;
  bool matches(String fullName, GroupId? g, MemberCategory? c, MemberRole? r) {
    final normalized = name.isEmpty ? "" : attendanceSearchKey(fullName);
    return (memberId != null ||
            name.isEmpty ||
            attendanceSearchKey(name).split(' ').every(normalized.contains)) &&
        (group == null
            ? (category != null || g?.isYouth == true)
            : group == g) &&
        (category == null
            ? (group == GroupId.ninguno || c?.inYouthDashboard == true)
            : category == c) &&
        (role == null || role == r);
  }

  AttendanceInsights apply(
    AttendanceInsights source,
    PeriodFilter range,
    CivilDate today,
  ) {
    final rows = source.details
        .where(
          (r) =>
              range.contains(r.date) &&
              r.date <= today &&
              (day == null || r.date.weekday == day) &&
              (memberId == null || r.memberId == memberId) &&
              matches(r.name, r.group, r.category, r.role),
        )
        .toList();
    final counts = <(CivilDate, GroupId), (int, int)>{};
    for (final r in rows) {
      final key = (r.date, r.group);
      final old = counts[key] ?? (0, 0);
      counts[key] = (old.$1 + 1, old.$2 + (r.present ? 1 : 0));
    }
    final clean =
        memberId == null &&
        name.trim().isEmpty &&
        category == null &&
        role == null &&
        group != GroupId.ninguno;
    final points = clean
        ? source.sessions
              .where(
                (p) =>
                    range.contains(p.date) &&
                    (day == null || day == p.date.weekday) &&
                    (group == null || group == p.groupId),
              )
              .toList()
        : counts.entries
              .map(
                (e) => AttendancePoint(
                  date: e.key.$1,
                  groupId: e.key.$2,
                  present: e.value.$2,
                  invited: e.value.$1,
                ),
              )
              .toList();
    points.sort((a, b) => a.date.compareTo(b.date));
    final ids = rows.map((r) => r.memberId).toSet();
    final members = source.directory
        .where(
          (e) =>
              ids.contains(e.member.id) ||
              (memberId == null || memberId == e.member.id) &&
                  matches(
                    e.member.fullName,
                    e.membership?.groupId,
                    e.membership?.category,
                    e.membership?.role,
                  ),
        )
        .toList();
    return AttendanceInsights(
      scoped: true,
      directory: members,
      details: rows,
      members: members.map((e) => e.member),
      memberships: {
        for (final e in members)
          if (e.membership != null) e.member.id: e.membership!,
      },
      snapshots: rows.map(
        (r) => AttendanceSnapshot(
          memberId: r.memberId,
          date: r.date,
          present: r.present,
        ),
      ),
      points: points,
      start: range.dates.start,
      end: range.dates.end,
      today: today,
    );
  }
}
