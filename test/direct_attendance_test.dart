import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:concilio_jni_dreamrs/app/theme/app_theme.dart';
import 'package:concilio_jni_dreamrs/core/domain/civil_date.dart';
import 'package:concilio_jni_dreamrs/features/groups/domain/group.dart';
import 'package:concilio_jni_dreamrs/features/members/domain/member.dart';
import 'package:concilio_jni_dreamrs/features/members/data/supabase_members_repository.dart';
import 'package:concilio_jni_dreamrs/features/attendance/application/attendance_providers.dart';
import 'package:concilio_jni_dreamrs/features/attendance/application/attendance_sheet_provider.dart';
import 'package:concilio_jni_dreamrs/features/attendance/domain/attendance_detail.dart';
import 'package:concilio_jni_dreamrs/features/attendance/domain/attendance_search.dart';
import 'package:concilio_jni_dreamrs/features/attendance/data/supabase_attendance_repository.dart';
import 'package:concilio_jni_dreamrs/features/attendance/presentation/saturday_quick_attendance.dart';

MemberDirectoryEntry person(
  String id,
  String name,
  GroupId group, {
  bool active = true,
  CivilDate? deletedOn,
}) => MemberDirectoryEntry(
  member: Member(
    id: id,
    fullName: name,
    birthDate: CivilDate(2000, 1, 1),
    active: active,
    deletedOn: deletedOn,
  ),
  membership: GroupMembership(
    id: 'm-$id',
    memberId: id,
    groupId: group,
    role: MemberRole.forGroup(group).first,
    startDate: CivilDate(2026, 11, 1),
  ),
);

void main() {
  final date = CivilDate(2026, 12, 5);
  test(
    'Young adults have their own role and remain outside the four youth groups',
    () {
      expect(GroupId.parse('jovenes_adultos').groupName, 'Jóvenes Adultos');
      expect(GroupId.jovenes_adultos.isYouth, false);
      expect(MemberRole.forGroup(GroupId.jovenes_adultos), [
        MemberRole.joven_adulto,
      ]);
      expect(MemberRole.parse('joven_adulto').label, 'Joven adulto');
    },
  );
  test(
    'Search handles accents, multiple name tokens and historical eligibility',
    () {
      final roster = [
        person('a', 'José Luis Pérez', GroupId.jovenes_adultos),
        person('b', 'María Pérez', GroupId.verde),
        person(
          'c',
          'José eliminado',
          GroupId.rojo,
          active: false,
          deletedOn: CivilDate(2026, 12, 3),
        ),
      ];
      expect(
        searchAttendanceRoster(
          roster: roster,
          date: date,
          query: ' PEREZ jose ',
          recordedIds: {},
        ).map((e) => e.member.id),
        ['a'],
      );
      expect(
        searchAttendanceRoster(
          roster: roster,
          date: date,
          query: 'jose',
          recordedIds: {},
        ).length,
        1,
      );
      expect(
        searchAttendanceRoster(
          roster: roster,
          date: CivilDate(2026, 11, 28),
          query: 'jose',
          recordedIds: {},
        ).length,
        2,
      );
      expect(
        searchAttendanceRoster(
          roster: roster,
          date: date,
          query: 'jose',
          recordedIds: {'c'},
        ).length,
        2,
      );
      expect(attendanceSearchKey('NIÑO  MUÑOZ'), 'nino munoz');
    },
  );
  test(
    'Direct attendance sends only one person and the expected historical group',
    () async {
      final client = SupabaseClient(
        'https://test.supabase.co',
        'public',
        httpClient: MockClient((request) async {
          expect(request.url.path, '/rest/v1/rpc/guardar_asistencia_persona');
          expect(jsonDecode(request.body), {
            'p_fecha': '2026-12-05',
            'p_integrante_id': 'a',
            'p_grupo_id': 'jovenes_adultos',
            'p_presente': true,
          });
          return http.Response(
            'null',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      await SupabaseAttendanceRepository(client).savePerson(
        date: date,
        memberId: 'a',
        expectedGroup: GroupId.jovenes_adultos,
        present: true,
      );
    },
  );
  testWidgets(
    'Mobile search loads lazily, shows facts, and saves and corrects directly',
    (tester) async {
      tester.view.physicalSize = const Size(320, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final entry = person(
        'a',
        'José Luis Pérez de la Cruz',
        GroupId.jovenes_adultos,
      );
      var rosterReads = 0;
      var detailReads = 0;
      var saved = 0;
      var records = <AttendanceDetail>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            attendanceRosterProvider(date).overrideWith((ref) async {
              rosterReads++;
              return [entry, person('b', 'María Díaz', GroupId.verde)];
            }),
            attendanceDetailsProvider(date).overrideWith((ref) async {
              detailReads++;
              return records;
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SaturdayQuickAttendance(
                  date: date,
                  onSave: (person, present) async {
                    saved++;
                    expect(person.member.id, 'a');
                    records = [
                      AttendanceDetail(
                        id: 'mark',
                        date: date,
                        group: GroupId.jovenes_adultos,
                        memberId: 'a',
                        name: entry.member.fullName,
                        role: MemberRole.joven_adulto,
                        present: present,
                      ),
                    ];
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(rosterReads, 0);
      expect(detailReads, 0);
      await tester.enterText(find.byType(TextField), 'j');
      await tester.pumpAndSettle();
      expect(rosterReads, 0);
      await tester.enterText(find.byType(TextField), 'jose perez');
      await tester.pumpAndSettle();
      expect(find.text(entry.member.fullName), findsOneWidget);
      expect(find.text('Jóvenes Adultos'), findsOneWidget);
      expect(
        find.text(
          'Joven adulto · ${entry.member.ageOn(CivilDate.today())} años',
        ),
        findsOneWidget,
      );
      expect(find.text('María Díaz'), findsNothing);
      expect(rosterReads, 1);
      await tester.tap(find.text('Marcar presente'));
      await tester.pumpAndSettle();
      expect(saved, 1);
      expect(find.text('Presente · desmarcar'), findsOneWidget);
      await tester.tap(find.text('Presente · desmarcar'));
      await tester.pumpAndSettle();
      expect(saved, 2);
      expect(records.single.present, false);
      await tester.enterText(find.byType(TextField), 'José');
      await tester.pumpAndSettle();
      expect(rosterReads, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
