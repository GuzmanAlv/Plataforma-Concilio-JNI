import '../../../core/domain/civil_date.dart';
import '../../../core/domain/json_fields.dart';
import '../../groups/domain/group.dart';
import 'member_category.dart';
export 'member_category.dart';

enum MemberRole {
  lider('Líder'),
  integrante('Integrante'),
  concilio('Concilio'),
  adulto('Adulto'),
  nino('Niño'),
  visitante('Visitante'),
  // Matches the persisted SQL identifier used by Enum.name serialization.
  // ignore: constant_identifier_names
  joven_adulto('Joven adulto');

  const MemberRole(this.label);
  final String label;
  static const selectable = [integrante, lider, concilio];
  bool get isLeadership => this == lider || this == concilio;
  static List<MemberRole> forGroup(GroupId group) => switch (group) {
    GroupId.adultos => const [adulto],
    GroupId.ninos => const [nino],
    GroupId.visitantes => const [visitante],
    GroupId.jovenes_adultos => const [joven_adulto],
    GroupId.ninguno => const [],
    _ => selectable,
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
    required GroupId groupId,
    required MemberRole? role,
    MemberCategory? category,
    required this.startDate,
    this.endDate,
  }) : sourceGroupId = groupId,
       sourceRole = role,
       category = category ?? MemberCategory.fromLegacyGroup(groupId) {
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
    role: json['rol'] == null
        ? null
        : MemberRole.parse(jsonString(json, 'rol')),
    category: json['categoria'] == null
        ? null
        : MemberCategory.parse(jsonString(json, 'categoria')),
    startDate: jsonDate(json, 'fecha_inicio'),
    endDate: jsonNullableDate(json, 'fecha_fin'),
  );

  final String id;
  final String memberId;
  final GroupId sourceGroupId;
  final MemberRole? sourceRole;
  GroupId get groupId => sourceGroupId.normalized;
  MemberRole? get role => groupId.hasRole ? sourceRole : null;
  final MemberCategory category;
  String get classificationLabel =>
      [category.label, if (role != null) role!.label].join(' · ');
  final CivilDate startDate;
  final CivilDate? endDate;
  bool get isCurrent => endDate == null;
  bool contains(CivilDate date) =>
      date >= startDate && (endDate == null || date < endDate!);

  JsonMap toJson() => {
    'id': id,
    'integrante_id': memberId,
    'grupo_id': sourceGroupId.name,
    'rol': sourceRole?.name,
    'categoria': category.databaseValue,
    'fecha_inicio': startDate.toString(),
    'fecha_fin': endDate?.toString(),
  };
}
