import 'package:concilio_jni_dreamrs/features/attendance/domain/attendance_detail.dart';
import 'package:concilio_jni_dreamrs/app/app.dart';
import 'package:concilio_jni_dreamrs/app/router/app_router.dart';
import 'package:concilio_jni_dreamrs/core/domain/civil_date.dart';
import 'package:concilio_jni_dreamrs/core/domain/council_period.dart';
import 'package:concilio_jni_dreamrs/features/attendance/application/attendance_providers.dart';
import 'package:concilio_jni_dreamrs/features/attendance/data/supabase_attendance_repository.dart';
import 'package:concilio_jni_dreamrs/features/groups/domain/group.dart';
import 'package:concilio_jni_dreamrs/features/members/application/members_providers.dart';
import 'package:concilio_jni_dreamrs/features/members/data/supabase_members_repository.dart';
import 'package:concilio_jni_dreamrs/features/members/domain/member.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:concilio_jni_dreamrs/core/providers/today_provider.dart';
import 'package:concilio_jni_dreamrs/features/dashboard/application/dashboard_providers.dart';
import 'package:concilio_jni_dreamrs/features/dashboard/domain/attendance_insights.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('Populated dashboard rankings fit narrow mobile screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final period = CouncilPeriod.official;
    final data = AttendanceInsights(
      directory: [
        MemberDirectoryEntry(
          member: Member(
            id: 'ana',
            fullName: 'Ana María Pérez de la Cruz',
            birthDate: CivilDate(2000, 6, 1),
            active: true,
          ),
          membership: GroupMembership(
            id: 'm',
            memberId: 'ana',
            groupId: GroupId.verde,
            role: MemberRole.integrante,
            startDate: period.start,
          ),
        ),
      ],
      details: [
        for (var i = 0; i < 3; i++)
          AttendanceDetail(
            id: i.toString(),
            date: CivilDate(2026, 11, 28).addDays(i * 7),
            group: GroupId.verde,
            memberId: 'ana',
            name: 'Ana María Pérez de la Cruz',
            role: MemberRole.integrante,
            present: false,
          ),
      ],
      members: [
        Member(
          id: 'ana',
          fullName: 'Ana María Pérez de la Cruz',
          birthDate: CivilDate(2000, 1, 1),
          active: true,
        ),
      ],
      snapshots: [
        for (var i = 0; i < 3; i++)
          AttendanceSnapshot(
            memberId: 'ana',
            date: CivilDate(2026, 11, 28).addDays(i * 7),
            present: false,
          ),
      ],
      points: [],
      start: period.start,
      end: period.end,
      today: CivilDate(2026, 12, 12),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayProvider.overrideWithValue(CivilDate(2026, 12, 12)),
          dashboardInsightsProvider((
            start: period.start,
            end: period.end,
          )).overrideWith((ref) async => data),
        ],
        child: const ConcilioApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Seguimiento prioritario'), findsOneWidget);
    expect(find.text('Ana María Pérez de la Cruz'), findsNWidgets(2));
    await tester.tap(find.text('Periodo y filtros'));
    await tester.pumpAndSettle();
    final search = find.widgetWithText(TextField, 'Buscar integrante');
    await tester.ensureVisible(search);
    await tester.enterText(search, 'perez ana');
    await tester.pumpAndSettle();
    final option = find.byKey(const ValueKey('suggestion-ana'));
    expect(option, findsOneWidget);
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(search).controller!.text,
      'Ana María Pérez de la Cruz',
    );
    expect(option, findsNothing);
    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Expense action is centered below the cash chart', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ConcilioApp(),
      ),
    );
    container.read(appRouterProvider).go('/tesoreria');
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Agregar egreso');
    expect(tester.getCenter(button).dx, closeTo(187.5, 1));
    expect(
      tester.getTopLeft(button).dy,
      greaterThan(
        tester.getBottomLeft(find.widgetWithText(Card, 'Evolución de caja')).dy,
      ),
    );
  });

  testWidgets(
    'New member button is centered below the directory card on mobile',
    (tester) async {
      tester.view.physicalSize = const Size(375, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ConcilioApp(),
        ),
      );
      container.read(appRouterProvider).go('/integrantes');
      await tester.pumpAndSettle();
      final button = find.widgetWithText(FilledButton, 'Nuevo integrante');
      expect(tester.getCenter(button).dx, closeTo(187.5, 1));
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(tester.getBottomLeft(find.byType(Card).first).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Saved sessions render four dated charts with weighted participation',
    (tester) async {
      tester.view.physicalSize = const Size(1050, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final period = CouncilPeriod.official;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayProvider.overrideWithValue(CivilDate(2026, 12, 6)),
            youthAttendanceSummaryProvider((
              start: period.start,
              end: period.end,
            )).overrideWith(
              (ref) async => [
                for (final group in GroupId.values) ...[
                  AttendancePoint(
                    date: CivilDate(2026, 11, 28),
                    groupId: group,
                    present: 2,
                    invited: 2,
                  ),
                  AttendancePoint(
                    date: CivilDate(2026, 12, 5),
                    groupId: group,
                    present: 1,
                    invited: 2,
                  ),
                ],
              ],
            ),
          ],
          child: const ConcilioApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsNWidgets(5));
      expect(find.text('75.0% de participación'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Directory scrolls past 30 members and resets search', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
      overrides: [
        memberDirectoryProvider.overrideWith(
          (ref) async => [
            for (var i = 1; i <= 50; i++)
              MemberDirectoryEntry(
                member: Member(
                  id: '$i',
                  fullName: 'Pérez $i',
                  birthDate: CivilDate(2000, 1, 1),
                  active: true,
                ),
              ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ConcilioApp(),
      ),
    );
    container.read(appRouterProvider).go('/integrantes');
    await tester.pumpAndSettle();
    final list = find.byWidgetPredicate(
      (w) => w is ListView && w.semanticChildCount == 50,
    );
    expect(tester.getSize(list).height, greaterThan(700));
    final controller = tester.widget<ListView>(list).controller!;
    for (var i = 0; i < 3; i++) {
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(find.text('Pérez 50'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar por nombre'),
      'perez 32',
    );
    await tester.pumpAndSettle();
    expect(find.text('1 integrante'), findsOneWidget);
    await tester.tap(find.text('Limpiar filtros'));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(find.text('50 integrantes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Archived members stay out of directory and upcoming birthdays', (
    tester,
  ) async {
    final today = CivilDate.today();
    final container = ProviderContainer(
      overrides: [
        memberDirectoryProvider.overrideWith(
          (ref) async => [
            MemberDirectoryEntry(
              member: Member(
                id: 'active',
                fullName: 'Joven vigente',
                birthDate: CivilDate(2000, today.month, today.day),
                active: true,
              ),
            ),
            MemberDirectoryEntry(
              member: Member(
                id: 'archived',
                fullName: 'Joven archivado',
                birthDate: CivilDate(2000, today.month, today.day),
                active: false,
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ConcilioApp(),
      ),
    );
    container.read(appRouterProvider).go('/integrantes');
    await tester.pumpAndSettle();
    expect(find.text('Joven vigente'), findsNWidgets(2));
    expect(find.text('Joven archivado'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
