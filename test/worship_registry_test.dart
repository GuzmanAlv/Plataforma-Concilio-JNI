import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:concilio_jni_dreamrs/app/theme/app_theme.dart';
import 'package:concilio_jni_dreamrs/core/domain/civil_date.dart';
import 'package:concilio_jni_dreamrs/core/domain/money.dart';
import 'package:concilio_jni_dreamrs/features/groups/domain/group.dart';
import 'package:concilio_jni_dreamrs/features/members/domain/member.dart';
import 'package:concilio_jni_dreamrs/features/members/data/supabase_members_repository.dart';
import 'package:concilio_jni_dreamrs/features/members/application/members_providers.dart';
import 'package:concilio_jni_dreamrs/features/members/presentation/members_page.dart';
import 'package:concilio_jni_dreamrs/features/members/presentation/new_member_dialog.dart';
import 'package:concilio_jni_dreamrs/features/attendance/application/attendance_providers.dart';
import 'package:concilio_jni_dreamrs/features/attendance/domain/attendance_detail.dart';
import 'package:concilio_jni_dreamrs/features/attendance/domain/attendance_point.dart';
import 'package:concilio_jni_dreamrs/features/attendance/presentation/attendance_report.dart';
import 'package:concilio_jni_dreamrs/features/dashboard/domain/attendance_insights.dart';
import 'package:concilio_jni_dreamrs/features/treasury/domain/treasury.dart';
import 'package:concilio_jni_dreamrs/features/treasury/presentation/expense_status_switch.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));
  final date = CivilDate(2026, 11, 28);
  test(
    'Debt does not consume cash; paid expense does, including legacy rows',
    () {
      final cash = CashSettings(initialBalance: Money.parse('462.06'));
      Expense expense(ExpenseStatus status) => Expense(
        id: 'debt',
        date: date,
        amount: Money.parse('50'),
        concept: 'Devolución a Ana',
        status: status,
      );
      expect(
        cash
            .balance(offerings: [], expenses: [expense(ExpenseStatus.deuda)])
            .decimal,
        '462.06',
      );
      expect(
        cash
            .balance(offerings: [], expenses: [expense(ExpenseStatus.pagado)])
            .decimal,
        '412.06',
      );
      expect(
        Expense.fromJson({
          'id': 'old',
          'fecha': date.toString(),
          'monto': 16,
          'concepto': 'Movilidad',
        }).status,
        ExpenseStatus.pagado,
      );
    },
  );
  test('Other categories are excluded from all youth statistics', () {
    final groups = [
      GroupId.amarillo,
      GroupId.adultos,
      GroupId.ninos,
      GroupId.visitantes,
      GroupId.jovenes_adultos,
    ];
    final stats = AttendanceInsights(
      members: groups.map(
        (g) => Member(
          id: g.name,
          fullName: g.label,
          birthDate: CivilDate(2000, 1, 1),
          active: true,
        ),
      ),
      memberships: {
        for (final g in groups)
          g.name: GroupMembership(
            id: g.name,
            memberId: g.name,
            groupId: g,
            role: MemberRole.forGroup(g).first,
            startDate: date,
          ),
      },
      snapshots: groups.map(
        (g) => AttendanceSnapshot(memberId: g.name, date: date, present: true),
      ),
      points: groups.map(
        (g) => AttendancePoint(date: date, groupId: g, invited: 1, present: 1),
      ),
      start: date,
      end: date,
      today: date,
    );
    expect(stats.people.length, 1);
    expect(stats.present, 1);
    expect(stats.mostRegular.single.member.id, 'amarillo');
    expect(stats.mostActiveGroup!.group, GroupId.amarillo);
  });
  testWidgets('Payment switch works with touch and compact layout', (
    tester,
  ) async {
    var status = ExpenseStatus.deuda;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 150,
              child: ExpenseStatusSwitch(
                value: status,
                compact: true,
                onChanged: (v) => setState(() => status = v),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(status, ExpenseStatus.pagado);
    expect(find.text('Pagado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Editing assignment requires no modification date, including role changes',
    (tester) async {
      final entry = MemberDirectoryEntry(
        member: Member(
          id: 'a',
          fullName: 'Ana Pérez',
          birthDate: CivilDate(2000, 1, 1),
          active: true,
        ),
        membership: GroupMembership(
          id: 'm',
          memberId: 'a',
          groupId: GroupId.verde,
          role: MemberRole.integrante,
          startDate: date,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewMemberDialog(
              initialEntry: entry,
              onSave: (name, birth, group, category, role, start) async {},
            ),
          ),
        ),
      );
      expect(find.text('Fecha efectiva del cambio'), findsNothing);
      expect(find.text('Fecha de ingreso al grupo'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Saturday report keeps archived records and filters by category',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final records = [
        AttendanceDetail(
          id: 'a',
          date: date,
          group: GroupId.amarillo,
          memberId: 'a',
          name: 'Ana Joven',
          role: MemberRole.integrante,
          present: true,
        ),
        AttendanceDetail(
          id: 'b',
          date: date,
          group: GroupId.ninguno,
          memberId: 'b',
          name: 'Luis Adulto',
          role: null,
          category: MemberCategory.adultos,
          present: false,
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            attendanceDetailsProvider(
              date,
            ).overrideWith((ref) async => records),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                child: AttendanceReport(dates: [date]),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ana Joven'), findsOneWidget);
      expect(find.text('Luis Adulto'), findsOneWidget);
      await tester.tap(find.text('Todas las categorías'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adultos').last);
      await tester.pumpAndSettle();
      expect(find.text('Ana Joven'), findsNothing);
      expect(find.text('Luis Adulto'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Directory offers deletion confirmation without removing on cancel',
    (tester) async {
      final entry = MemberDirectoryEntry(
        member: Member(
          id: 'a',
          fullName: 'Ana Pérez',
          birthDate: CivilDate(2000, 1, 1),
          active: true,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memberDirectoryProvider.overrideWith((ref) async => [entry]),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: SingleChildScrollView(child: MembersPage()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Opciones del integrante'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar integrante'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          '¿Estás seguro de que quieres eliminar este integrante?',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Ana Pérez'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
