import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/civil_date.dart';

final todayProvider = Provider<CivilDate>(
  (ref) => CivilDate.fromDateTime(
    DateTime.now().toUtc().subtract(const Duration(hours: 5)),
  ),
);
