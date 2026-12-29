import 'dart:js_interop';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

@JS('birthdayAction')
external JSPromise<JSString> _action(JSString action, JSString key);
Future<String> _call(String action, [String key = '']) async =>
    (await _action(action.toJS, key.toJS).toDart).toDart;

Future<bool> syncReminders(
  SupabaseClient client,
  List<String> dates, {
  bool enable = false,
}) async {
  if (enable) {
    final response = await _call('permission');
    if (response != 'granted') throw StateError(response);
  }
  final key = enable ? await client.rpc<String>('clave_cumpleanos') : '';
  final result = await _call(enable ? 'subscribe' : 'status', key);
  if (result.isEmpty) return false;
  final subscription = jsonDecode(result) as Map<String, dynamic>;
  await client.rpc(
    'suscribir_cumpleanos',
    params: {'suscripcion': subscription},
  );
  return true;
}

Future<void> disableReminders(SupabaseClient client) async {
  final endpoint = await _call('disable');
  if (endpoint.isNotEmpty) {
    await client.rpc('cancelar_cumpleanos', params: {'destino': endpoint});
  }
}
