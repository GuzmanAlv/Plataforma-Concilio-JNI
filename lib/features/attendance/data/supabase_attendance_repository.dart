import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/domain/civil_date.dart';
import '../../../core/domain/council_period.dart';
import '../../../core/domain/json_fields.dart';
import '../../../core/supabase/pagination.dart';
import '../../groups/domain/group.dart';
import '../domain/attendance.dart';
import '../domain/attendance_point.dart';
import '../domain/attendance_detail.dart';

export '../domain/attendance_point.dart';

final class SupabaseAttendanceRepository {
  const SupabaseAttendanceRepository(this._client);
  final SupabaseClient _client;

  Future<void> savePerson({
    required CivilDate date,
    required String memberId,
    required GroupId expectedGroup,
    required bool present,
  }) async {
    CouncilPeriod.official.requireDate(date, saturday: true);
    requireNonEmpty(memberId, 'El integrante');
    await _client.rpc(
      'guardar_asistencia_persona',
      params: {
        'p_fecha': date.toString(),
        'p_integrante_id': memberId,
        'p_grupo_id': expectedGroup.name,
        'p_presente': present,
      },
    );
  }

  Future<List<AttendanceDetail>> loadDetails(CivilDate date) async {
    CouncilPeriod.official.requireDate(date, saturday: true);
    final rows = await loadAllRows(
      (from, to) async => await _client
          .from('detalle_asistencia_v2')
          .select()
          .eq('fecha', date.toString())
          .order('nombre_completo')
          .order('id')
          .range(from, to),
    );
    return rows.map(AttendanceDetail.fromJson).toList(growable: false);
  }

  Future<List<AttendancePoint>> loadSummary({
    required CivilDate start,
    required CivilDate end,
    bool youthOnly = false,
  }) async {
    PeriodFilter.range(start, end);
    final rows = await loadAllRows(
      (from, to) async => await _client
          .from(
            youthOnly
                ? 'asistencia_juvenil_por_sabado'
                : 'asistencia_por_sabado_v2',
          )
          .select()
          .gte('fecha', start.toString())
          .lte('fecha', end.toString())
          .order('fecha')
          .order('grupo_id')
          .range(from, to),
    );
    return rows.map(AttendancePoint.fromJson).toList(growable: false);
  }

  Future<AttendanceSession?> loadSession({
    required GroupId groupId,
    required CivilDate date,
  }) async {
    CouncilPeriod.official.requireDate(date, saturday: true);
    final row = await _client
        .from('asistencia_sesiones')
        .select()
        .eq('grupo_id', groupId.name)
        .eq('fecha', date.toString())
        .maybeSingle();
    return row == null ? null : AttendanceSession.fromJson(row);
  }

  Future<List<AttendanceSession>> loadSessions({
    required GroupId groupId,
    required CivilDate date,
  }) async {
    CouncilPeriod.official.requireDate(date, saturday: true);
    final rows = await _client
        .from('asistencia_sesiones')
        .select()
        .inFilter('grupo_id', groupId.attendanceStorageIds)
        .eq('fecha', date.toString())
        .order('id');
    return rows.map(AttendanceSession.fromJson).toList(growable: false);
  }

  Future<List<AttendanceRecord>> loadRecordsForSessions(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return [];
    final rows = await loadAllRows(
      (from, to) async => await _client
          .from('asistencia_registros')
          .select()
          .inFilter('sesion_id', ids)
          .order('id')
          .range(from, to),
    );
    return rows.map(AttendanceRecord.fromJson).toList(growable: false);
  }

  Future<List<AttendanceRecord>> loadRecords(String sessionId) async {
    requireNonEmpty(sessionId, 'La sesión');
    final rows = await loadAllRows(
      (from, to) async => await _client
          .from('asistencia_registros')
          .select()
          .eq('sesion_id', sessionId)
          .order('id')
          .range(from, to),
    );
    return rows.map(AttendanceRecord.fromJson).toList(growable: false);
  }

  Future<String> save(AttendanceSubmission submission) async =>
      await _client.rpc('guardar_asistencia', params: submission.toRpcParams())
          as String;
}
