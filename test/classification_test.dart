import 'dart:convert';
import 'package:concilio_jni_dreamrs/core/domain/civil_date.dart';
import 'package:concilio_jni_dreamrs/features/groups/domain/group.dart';
import 'package:concilio_jni_dreamrs/features/members/domain/member.dart';
import 'package:concilio_jni_dreamrs/features/members/data/supabase_members_repository.dart';
import 'package:concilio_jni_dreamrs/features/members/presentation/new_member_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'Current groups include all four colors and None independently of categories',
    () {
      expect(GroupId.current, [
        GroupId.amarillo,
        GroupId.rojo,
        GroupId.celeste,
        GroupId.verde,
        GroupId.ninguno,
      ]);
      expect(MemberCategory.values.length, 6);
      expect(MemberRole.selectable, [
        MemberRole.integrante,
        MemberRole.lider,
        MemberRole.concilio,
      ]);
      expect(
        GroupId.ninguno.attendanceStorageIds,
        containsAll([
          'ninguno',
          'adultos',
          'ninos',
          'visitantes',
          'jovenes_adultos',
        ]),
      );
    },
  );

  test('Legacy categories normalize to None without losing source history', () {
    final membership = GroupMembership.fromJson({
      'id': 'm',
      'integrante_id': 'p',
      'grupo_id': 'adultos',
      'rol': 'adulto',
      'fecha_inicio': '2026-11-01',
    });
    expect(membership.groupId, GroupId.ninguno);
    expect(membership.category, MemberCategory.adultos);
    expect(membership.role, isNull);
    expect(membership.toJson()['grupo_id'], 'adultos');
    expect(membership.toJson()['rol'], 'adulto');
  });

  test(
    'New member RPC stores independent category and null role for None',
    () async {
      final payloads = <Map<String, dynamic>>[];
      final client = SupabaseClient(
        'https://test.supabase.co',
        'public',
        httpClient: MockClient((request) async {
          expect(request.url.path, '/rest/v1/rpc/crear_integrante_v2');
          payloads.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(
            '"id"',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final repo = SupabaseMembersRepository(client);
      await repo.create(
        fullName: 'Ana Pérez',
        birthDate: CivilDate(2010, 1, 1),
        groupId: GroupId.ninguno,
        category: MemberCategory.adolescentes,
        role: MemberRole.lider,
      );
      await repo.create(
        fullName: 'Luis Pérez',
        birthDate: CivilDate(1980, 1, 1),
        groupId: GroupId.verde,
        category: MemberCategory.adultos,
        role: MemberRole.concilio,
      );
      expect(payloads[0]['p_rol'], isNull);
      expect(payloads[0]['p_categoria'], 'adolescentes');
      expect(payloads[1]['p_grupo_id'], 'verde');
      expect(payloads[1]['p_categoria'], 'adultos');
      expect(payloads[1]['p_rol'], 'concilio');
    },
  );

  for (final width in [375.0, 1100.0]) {
    testWidgets('Role appears only for color groups at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewMemberDialog(onSave: (_, _, _, _, _, _) async {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rol'), findsNothing);
      await tester.ensureVisible(find.text('Ninguno'));
      await tester.tap(find.text('Ninguno'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grupo Verde').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Rol'));
      expect(find.text('Rol'), findsOneWidget);
      await tester.tap(find.text('Integrante'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Concilio').last);
      await tester.pumpAndSettle();
      expect(find.text('Concilio'), findsOneWidget);
      await tester.ensureVisible(find.text('Grupo Verde'));
      await tester.tap(find.text('Grupo Verde'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ninguno').last);
      await tester.pumpAndSettle();
      expect(find.text('Rol'), findsNothing);
      expect(find.text('Concilio'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
