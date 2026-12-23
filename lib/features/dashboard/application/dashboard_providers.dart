import '../../attendance/domain/attendance_detail.dart';
import '../../../core/providers/request_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/domain/civil_date.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/supabase/pagination.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../attendance/application/attendance_providers.dart';
import '../../members/application/members_providers.dart';
import '../domain/attendance_insights.dart';

final dashboardInsightsProvider = FutureProvider.autoDispose
    .family<AttendanceInsights, ({CivilDate start, CivilDate end})>((
      ref,
      dates,
    ) async {
      ref.watch(authIdentityProvider);
      final client = ref.watch(supabaseClientProvider);
      final today = ref.watch(todayProvider);
      final membersFuture = ref.watch(memberDirectoryProvider.future);
      final pointsFuture = ref.watch(
        youthAttendanceSummaryProvider(dates).future,
      );
      final rowsFuture = client == null
          ? Future.value(<Map<String, dynamic>>[])
          : loadAllRows(
              (from, to) async => await client
                  .from('detalle_asistencia_v2')
                  .select()
                  .gte('fecha', dates.start.toString())
                  .lte('fecha', dates.end.toString())
                  .order('id')
                  .range(from, to),
            );
      final results = await (membersFuture, pointsFuture, rowsFuture).wait;
      final insights = AttendanceInsights(
        directory: results.$1,
        details: results.$3.map(AttendanceDetail.fromJson).toList(),
        members: results.$1.map((e) => e.member),
        memberships: {
          for (final entry in results.$1)
            if (entry.membership != null) entry.member.id: entry.membership!,
        },
        points: results.$2,
        snapshots: const [],
        start: dates.start,
        end: dates.end,
        today: today,
      );
      if (client != null) ref.cacheSuccess();
      return insights;
    });
