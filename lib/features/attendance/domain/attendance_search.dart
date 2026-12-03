import '../../../core/domain/civil_date.dart';
import '../../members/data/supabase_members_repository.dart';

String attendanceSearchKey(String value) {
  const source = 'áéíóúüñ';
  const target = 'aeiouun';
  var text = value.trim().toLowerCase();
  for (var i = 0; i < source.length; i++) {
    text = text.replaceAll(source[i], target[i]);
  }
  return text
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
}

List<MemberDirectoryEntry> searchAttendanceRoster({
  required List<MemberDirectoryEntry> roster,
  required CivilDate date,
  required String query,
  required Set<String> recordedIds,
}) {
  final tokens = attendanceSearchKey(
    query,
  ).split(' ').where((s) => s.isNotEmpty).toList();
  if (tokens.isEmpty) return [];
  return roster
      .where((entry) {
        if (entry.membership == null) return false;
        final eligible =
            entry.member.active ||
            (entry.member.deletedOn != null &&
                date <= entry.member.deletedOn!) ||
            recordedIds.contains(entry.member.id);
        final name = attendanceSearchKey(entry.member.fullName);
        return eligible && tokens.every(name.contains);
      })
      .toList(growable: false);
}
