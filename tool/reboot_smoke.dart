import 'package:flutter/material.dart';
import 'package:medicine_reminder_app/models/models.dart';
import 'package:medicine_reminder_app/services/notifications.dart';

/// Separate emulator entry point. Never compiled into the store app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Text('Dawai reboot test'))));
  await NotificationService.init(onResponse: (_, _) {});
  if ((await NotificationService.launchPayload()).$1 != null) return;
  if (!await NotificationService.scheduleRebootTest()) {
    throw StateError('Exact alarms, notifications or boot test unavailable');
  }
  final at = DateTime.now().add(const Duration(minutes: 2));
  final medicine = Medicine(id: 1, patientId: 1, name: 'RebootTest');
  for (int i = 0; i < 2; i++) {
    await NotificationService.rescheduleAll(
      groups: [DoseGroup(patientId: 1, time: at, medicines: [medicine])],
      patientNames: const {},
      snoozes: const [],
      medicinesById: {1: medicine},
    );
    if (NotificationService.lastScheduledCount != 1 ||
        NotificationService.usingInexactFallback) {
      throw StateError('Exact dose not scheduled');
    }
  }
  debugPrint('DAWAI_DUE=${at.millisecondsSinceEpoch ~/ 1000}');
}
