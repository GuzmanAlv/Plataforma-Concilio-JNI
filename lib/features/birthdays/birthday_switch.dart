import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/supabase/supabase_providers.dart';
import '../members/application/members_providers.dart';
import 'reminders.dart';

class BirthdaySwitch extends ConsumerStatefulWidget {
  const BirthdaySwitch({super.key});
  @override
  ConsumerState<BirthdaySwitch> createState() => _BirthdaySwitchState();
}

class _BirthdaySwitchState extends ConsumerState<BirthdaySwitch> {
  bool enabled = false, busy = true;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _change(null);
    });
  }

  Future<void> _change(bool? value) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (value == false) {
        await disableReminders(client);
        enabled = false;
      } else {
        final entries = ref.read(memberDirectoryProvider).asData?.value;
        if (entries == null) {
          throw StateError('Actualiza el directorio e inténtalo de nuevo.');
        }
        final dates = {
          for (final e in entries)
            if (e.member.active)
              '${e.member.birthDate.month}-${e.member.birthDate.day}',
        };
        enabled = await syncReminders(
          client,
          dates.toList(),
          enable: value == true,
        );
      }
    } catch (e) {
      error = e is StateError
          ? e.message
          : 'No se pudo sincronizar el aviso. Revisa los permisos y la conexión.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(supabaseClientProvider) == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Avisarme un día antes'),
          subtitle: const Text(
            'Todo el directorio · 9 a. m. de Perú · Solo en este dispositivo',
          ),
          value: enabled,
          onChanged: busy ? null : _change,
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const Divider(),
      ],
    );
  }
}
