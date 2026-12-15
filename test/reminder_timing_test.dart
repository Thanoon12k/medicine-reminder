import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_reminder_app/data/app_state.dart';
import 'package:medicine_reminder_app/models/models.dart';
import 'package:medicine_reminder_app/services/notifications.dart';

void main() {
  final state = AppState.instance;
  final now = DateTime(2026, 12, 16, 23, 59, 58);
  final midnight = DateTime(2026, 12, 17);
  setUp(() {
    state.medicines = [
      for (final id in [1, 2, 3])
        Medicine(id: id, patientId: id == 3 ? 2 : 1,
            name: 'Test $id', startDate: '2026-12-16', times: [0]),
    ];
  });
  tearDown(() => state.medicines.clear());

  test('keep doses two seconds away, grouped by patient at midnight', () {
    final plan = state.upcomingGroups(from: now, daysAhead: 2);
    expect(plan, hasLength(2));
    expect(plan.every((g) => g.time == midnight), isTrue);
    expect(plan.singleWhere((g) => g.patientId == 1).medicines, hasLength(2));
  });

  test('a recorded or deferred dose does not schedule twice', () {
    final plan = state.upcomingGroups(from: now, daysAhead: 2,
        recorded: {'1_${midnight.millisecondsSinceEpoch}'});
    expect(plan.singleWhere((g) => g.patientId == 1).medicines.single.id, 2);
  });

  test('distinguish deferred fire time from the original dose after reboot', () {
    const p = AlarmPayload(medicineId: 1, patientId: 2, scheduledAt: 1000,
        notificationId: 45, fireAt: 601000);
    final decoded = AlarmPayload.decode(p.encode())!;
    expect(decoded.fireAt, 601000);
    expect(decoded.scheduledAt, 1000);
    expect(AlarmPayload.decode('{"m":1,"p":2,"n":3,"t":1000}')!.fireAt, isNull);
  });
}
