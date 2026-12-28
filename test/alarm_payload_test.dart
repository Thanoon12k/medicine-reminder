import 'package:flutter_test/flutter_test.dart';
import 'package:dhakkirni/services/notifications.dart';

void main() {
  test('alarm payload survives serialization for reboot-restored notification', () {
    const AlarmPayload input = AlarmPayload(
      reminderId: 42,
      categoryId: 7,
      scheduledAt: 1791928800000,
      notificationId: 101,
    );
    final AlarmPayload? output = AlarmPayload.decode(input.encode());
    expect(output, isNotNull);
    expect(output!.reminderId, input.reminderId);
    expect(output.categoryId, input.categoryId);
    expect(output.scheduledAt, input.scheduledAt);
    expect(output.notificationId, input.notificationId);
    expect(AlarmPayload.decode('{invalid'), isNull);
  });
}
