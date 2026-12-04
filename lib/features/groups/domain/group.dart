import '../../../core/domain/json_fields.dart';

enum GroupId {
  amarillo('Amarillo', 0xFFF5B800),
  verde('Verde', 0xFF2E9E5B),
  rojo('Rojo', 0xFFE5484D),
  celeste('Celeste', 0xFF2FA8E0),
  adultos('Adultos', 0xFF7965B2),
  ninos('Niños', 0xFFE38B35),
  visitantes('Visitantes', 0xFF498C91),
  // Matches the persisted SQL identifier used by Enum.name serialization.
  // ignore: constant_identifier_names
  jovenes_adultos('Jóvenes Adultos', 0xFF9164C7),
  ninguno('Ninguno', 0xFF79718D);

  const GroupId(this.label, this.colorValue);
  final String label;
  final int colorValue;
  bool get isYouth => index < 4;
  static const youth = [amarillo, verde, rojo, celeste];
  static const current = [amarillo, rojo, celeste, verde, ninguno];
  bool get isLegacyCategory => !isYouth && this != ninguno;
  GroupId get normalized => isLegacyCategory ? ninguno : this;
  bool get hasRole => isYouth;
  List<String> get attendanceStorageIds => this == ninguno
      ? [
          ninguno.name,
          adultos.name,
          ninos.name,
          visitantes.name,
          jovenes_adultos.name,
        ]
      : [name];
  String get groupName => isYouth ? 'Grupo $label' : label;

  static GroupId parse(String value) => GroupId.values.firstWhere(
    (id) => id.name == value,
    orElse: () => throw FormatException('Grupo desconocido: $value'),
  );
}

final class Group {
  const Group({required this.id, required this.active});
  factory Group.fromJson(JsonMap json) => Group(
    id: GroupId.parse(jsonString(json, 'id')),
    active: jsonBool(json, 'activo'),
  );

  final GroupId id;
  final bool active;
  String get name => id.groupName;
  JsonMap toJson() => {'id': id.name, 'nombre': name, 'activo': active};
}
