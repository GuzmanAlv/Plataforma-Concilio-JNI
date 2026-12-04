import '../../groups/domain/group.dart';

enum MemberCategory {
  ninos('ninos', 'Niños'),
  adolescentes('adolescentes', 'Adolescentes'),
  jovenes('jovenes', 'Jóvenes'),
  jovenesAdultos('jovenes_adultos', 'Jóvenes Adultos'),
  adultos('adultos', 'Adultos'),
  visitante('visitante', 'Visitante');

  const MemberCategory(this.databaseValue, this.label);
  final String databaseValue;
  final String label;
  bool get inYouthDashboard => this == jovenes || this == adolescentes;
  static MemberCategory parse(String value) =>
      values.firstWhere((c) => c.databaseValue == value);
  static MemberCategory fromLegacyGroup(GroupId group) => switch (group) {
    GroupId.ninos => ninos,
    GroupId.adultos => adultos,
    GroupId.jovenes_adultos => jovenesAdultos,
    GroupId.visitantes => visitante,
    _ => jovenes,
  };
}
