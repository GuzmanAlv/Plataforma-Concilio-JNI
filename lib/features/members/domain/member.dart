import '../../../core/domain/civil_date.dart';
import '../../../core/domain/json_fields.dart';
import '../../groups/domain/group.dart';

enum MemberRole {
  lider('Líder'),
  integrante('Integrante'),
  adulto('Adulto'),
  nino('Niño'),
  visitante('Visitante'),
  // Matches the persisted SQL identifier used by Enum.name serialization.
  // ignore: constant_identifier_names
  joven_adulto('Joven adulto');

  const MemberRole(this.label);
  final String label;
  static List<MemberRole> forGroup(GroupId group) => switch (group) {
    GroupId.adultos => const [adulto],
    GroupId.ninos => const [nino],
    GroupId.visitantes => const [visitante],
    GroupId.jovenes_adultos => const [joven_adulto],
    _ => const [integrante, lider],
  };
  static MemberRole parse(String value) => values.firstWhere(
    (role) => role.name == value,
    orElse: () => throw FormatException('Rol desconocido: $value'),
  );
}

final class Member {
  Member({
    required this.id,
    required this.fullName,
    required this.birthDate,
    required this.active,
    this.deletedOn,
  }) {
    requireNonEmpty(id, 'El identificador');
    requireNonEmpty(fullName, 'El nombre completo');
  }

  factory Member.fromJson(JsonMap json) => Member(
    id: jsonString(json, 'id'),
    fullName: jsonString(json, 'nombre_completo'),
    birthDate: jsonDate(json, 'fecha_nacimiento'),
    active: jsonBool(json, 'activo'),
    deletedOn: json['eliminado_at'] == null
        ? null
        : CivilDate.fromDateTime(
            DateTime.parse(
              json['eliminado_at'] as String,
            ).toUtc().subtract(const Duration(hours: 5)),
          ),
  );

  final String id;
  final String fullName;
  final CivilDate birthDate;
  final bool active;
  final CivilDate? deletedOn;
  int ageOn(CivilDate date) => birthDate.ageOn(date);
  CivilDate nextBirthdayOnOrAfter(CivilDate date) =>
      birthDate.nextBirthdayOnOrAfter(date);

  JsonMap toJson() => {
    'id': id,
    'nombre_completo': fullName,
    'fecha_nacimiento': birthDate.toString(),
    'activo': active,
  };

  Member copyWith({String? fullName, CivilDate? birthDate, bool? active}) =>
      Member(
        id: id,
        fullName: fullName ?? this.fullName,
        birthDate: birthDate ?? this.birthDate,
        active: active ?? this.active,
        deletedOn: deletedOn,
      );
}

/// Membership history uses [startDate, endDate): endDate is exclusive.
final class GroupMembership {
  GroupMembership({
    required this.id,
    required this.memberId,
    required this.groupId,
    required this.role,
    required this.startDate,
    this.endDate,
  }) {
    requireNonEmpty(id, 'El identificador');
    requireNonEmpty(memberId, 'El integrante');
    if (endDate != null && endDate! <= startDate) {
      throw ArgumentError('El intervalo de membresía debe ser positivo.');
    }
  }

  factory GroupMembership.fromJson(JsonMap json) => GroupMembership(
    id: jsonString(json, 'id'),
    memberId: jsonString(json, 'integrante_id'),
    groupId: GroupId.parse(jsonString(json, 'grupo_id')),
    role: MemberRole.parse(jsonString(json, 'rol')),
    startDate: jsonDate(json, 'fecha_inicio'),
    endDate: jsonNullableDate(json, 'fecha_fin'),
  );

  final String id;
  final String memberId;
  final GroupId groupId;
  final MemberRole role;
  final CivilDate startDate;
  final CivilDate? endDate;
  bool get isCurrent => endDate == null;
  bool contains(CivilDate date) =>
      date >= startDate && (endDate == null || date < endDate!);

  JsonMap toJson() => {
    'id': id,
    'integrante_id': memberId,
    'grupo_id': groupId.name,
    'rol': role.name,
    'fecha_inicio': startDate.toString(),
    'fecha_fin': endDate?.toString(),
  };
}
