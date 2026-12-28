import 'package:flutter_test/flutter_test.dart';
import 'package:dhakkirni/core/format.dart';
import 'package:dhakkirni/models/models.dart';

void main() {
  group('تنسيق الأرقام والأوقات', () {
    test('الأرقام بالصيغة الإنجليزية', () {
      expect(Fmt.n(2026), '2026');
      expect(Fmt.n(2.0), '2');
      expect(Fmt.n(1.5), '1.5');
    });

    test('تنسيق الوقت', () {
      expect(Fmt.time(8 * 60 + 30), '8:30 صباحاً');
      expect(Fmt.time(20 * 60), '8:00 ليلاً');
      expect(Fmt.time(0), '12:00 ليلاً');
    });

    test('تخزين وقراءة التاريخ', () {
      final DateTime d = DateTime(2026, 8, 20);
      expect(Fmt.storeDate(d), '2026-08-20');
      expect(Fmt.parseDate('2026-08-20'), d);
    });
  });

  group('جدول التذكير', () {
    test('أيام الأسبوع والمدة', () {
      final Reminder m = Reminder(
        categoryId: 1,
        name: 'تذكير',
        startDate: '2026-08-17', // الاثنين
        durationDays: 3,
        times: <int>[480, 1200],
        weekdaysMask: 127,
      );
      expect(m.activeOnDay(DateTime(2026, 8, 17)), isTrue);
      expect(m.activeOnDay(DateTime(2026, 8, 19)), isTrue);
      expect(m.activeOnDay(DateTime(2026, 8, 20)), isFalse); // بعد انتهاء المدة
      expect(m.activeOnDay(DateTime(2026, 8, 16)), isFalse); // قبل البداية
    });

    test('أيام محددة فقط', () {
      final Reminder m = Reminder(
        categoryId: 1,
        name: 'تذكير',
        startDate: '2026-08-01',
        weekdaysMask: 1, // الاثنين فقط
      );
      expect(m.activeOnDay(DateTime(2026, 8, 17)), isTrue); // اثنين
      expect(m.activeOnDay(DateTime(2026, 8, 18)), isFalse); // ثلاثاء
    });

    test('حساب التقدّم نحو الهدف', () {
      final Reminder m = Reminder(
        categoryId: 1,
        name: 'قراءة',
        times: <int>[480, 1200],
        goalCount: 40,
        remainingCount: 20,
      );
      expect(m.completedCount, 20);
      expect(m.hasGoal, isTrue);
      expect(m.goalReached, isFalse);
      expect(m.copyWith(remainingCount: 0).goalReached, isTrue);
      expect(Reminder(categoryId: 1, name: 'بدون هدف').hasGoal, isFalse);
    });
  });
}
