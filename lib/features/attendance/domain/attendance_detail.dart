import '../../../core/domain/civil_date.dart';
import '../../../core/domain/json_fields.dart';
import '../../groups/domain/group.dart';
import '../../members/domain/member.dart';

class AttendanceDetail {
  const AttendanceDetail({
    required this.id,
    required this.date,
    required this.group,
    required this.memberId,
    required this.name,
    required this.role,
    required this.present,
  });
  factory AttendanceDetail.fromJson(JsonMap json) => AttendanceDetail(
    id: jsonString(json, 'id'),
    date: jsonDate(json, 'fecha'),
    group: GroupId.parse(jsonString(json, 'grupo_id')),
    memberId: jsonString(json, 'integrante_id'),
    name: jsonString(json, 'nombre_completo'),
    role: MemberRole.parse(jsonString(json, 'rol')),
    present: jsonBool(json, 'presente'),
  );
  final String id, memberId, name;
  final CivilDate date;
  final GroupId group;
  final MemberRole role;
  final bool present;
}
