import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _channel = MethodChannel('jni/birthdays');
Future<bool> syncReminders(
  SupabaseClient client,
  List<String> dates, {
  bool enable = false,
}) async {
  if (enable && await _channel.invokeMethod<bool>('enable') != true) {
    throw StateError(
      'Activa las notificaciones de Concilio JNI Dreamrs en Ajustes de Android.',
    );
  }
  final owner = client.auth.currentUser?.id;
  if (owner == null) return false;
  return await _channel.invokeMethod<bool>('sync', {
        'owner': owner,
        'dates': dates,
        'enable': enable,
      }) ??
      false;
}

Future<void> disableReminders(SupabaseClient client) async {
  await _channel.invokeMethod('disable');
}
