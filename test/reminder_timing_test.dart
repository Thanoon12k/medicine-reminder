import 'package:flutter_test/flutter_test.dart';
import 'package:dhakkirni/data/app_state.dart';
import 'package:dhakkirni/models/models.dart';
import 'package:dhakkirni/services/notifications.dart';

void main() {
  final state = AppState.instance;
  final now = DateTime(2026, 12, 16, 23, 59, 58);
  final midnight = DateTime(2026, 12, 17);
  setUp(() {
    state.reminders = [
      for (final id in [1, 2, 3])
        Reminder(id: id, categoryId: id == 3 ? 2 : 1,
            name: 'Test $id', startDate: '2026-12-16', times: [0]),
    ];
  });
  tearDown(() => state.reminders.clear());

  test('keep reminders two seconds away, grouped by list at midnight', () {
    final plan = state.upcomingGroups(from: now, daysAhead: 2);
    expect(plan, hasLength(2));
    expect(plan.every((g) => g.time == midnight), isTrue);
    expect(plan.singleWhere((g) => g.categoryId == 1).reminders, hasLength(2));
  });

  test('a recorded or deferred reminder does not schedule twice', () {
    final plan = state.upcomingGroups(from: now, daysAhead: 2,
        recorded: {'1_${midnight.millisecondsSinceEpoch}'});
    expect(plan.singleWhere((g) => g.categoryId == 1).reminders.single.id, 2);
  });

  test('distinguish deferred fire time from the original reminder after reboot', () {
    const p = AlarmPayload(reminderId: 1, categoryId: 2, scheduledAt: 1000,
        notificationId: 45, fireAt: 601000);
    final decoded = AlarmPayload.decode(p.encode())!;
    expect(decoded.fireAt, 601000);
    expect(decoded.scheduledAt, 1000);
    expect(AlarmPayload.decode('{"m":1,"p":2,"n":3,"t":1000}')!.fireAt, isNull);
  });
}
