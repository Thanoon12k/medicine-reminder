import 'package:flutter/material.dart';
import 'package:dhakkirni/models/models.dart';
import 'package:dhakkirni/services/notifications.dart';

/// Separate emulator entry point. Never compiled into the store app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Text('Dhakkirni reboot test'))));
  await NotificationService.init(onResponse: (_, _) {});
  if ((await NotificationService.launchPayload()).$1 != null) return;
  if (!await NotificationService.scheduleRebootTest()) {
    throw StateError(
      'Boot test unavailable: ready=${NotificationService.isReady}, '
      'notifications=${await NotificationService.notificationsEnabled()}, '
      'exact=${await NotificationService.exactAlarmsAllowed()}, '
      'error=${NotificationService.lastScheduleError}',
    );
  }
  final at = DateTime.now().add(const Duration(minutes: 2));
  final reminder = Reminder(id: 1, categoryId: 1, name: 'RebootTest');
  for (int i = 0; i < 2; i++) {
    await NotificationService.rescheduleAll(
      groups: [ReminderGroup(categoryId: 1, time: at, reminders: [reminder])],
      categoryNames: const {},
      snoozes: const [],
      remindersById: {1: reminder},
    );
    if (NotificationService.lastScheduledCount != 1 ||
        NotificationService.usingInexactFallback) {
      throw StateError('Exact reminder not scheduled');
    }
  }
  debugPrint('DHAKKIRNI_DUE=${at.millisecondsSinceEpoch ~/ 1000}');
}
