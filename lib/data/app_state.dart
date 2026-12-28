import 'package:flutter/foundation.dart';

import '../core/format.dart';
import '../models/models.dart';
import '../services/notifications.dart';
import 'db.dart';

/// حالة التطبيق بالكامل — مصدر واحد للبيانات، محلي ١٠٠٪.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final AppDb _db = AppDb.instance;

  List<ReminderCategory> categories = <ReminderCategory>[];
  List<Reminder> reminders = <Reminder>[];

  /// سجل إنجاز القائمة الحالية (الأحدث أولاً).
  List<DoneLog> categoryLogs = <DoneLog>[];

  final Map<String, DoneLog> _logIndex = <String, DoneLog>{};

  int? currentCategoryId;
  bool loaded = false;

  // ------------------------- الإعدادات -------------------------
  int snoozeMinutes = 10;
  double textScale = 1.0;
  bool defaultAlarmMode = true;

  /// نطق عنوان التذكير صوتياً عند المنبه (إن كانت العربية مثبّتة في الجهاز).
  bool voiceEnabled = false;
  bool voicePrivacyConsent = false;

  /// مفتاح آخر إنجاز أُضيف — لتشغيل حركة سقوط النجمة داخل الجرّة.
  String? lastDropKey;

  ReminderCategory? get currentCategory {
    if (categories.isEmpty) return null;
    for (final ReminderCategory p in categories) {
      if (p.id == currentCategoryId) return p;
    }
    return categories.first;
  }

  List<Reminder> get currentReminders {
    final int? pid = currentCategory?.id;
    if (pid == null) return <Reminder>[];
    return reminders.where((Reminder m) => m.categoryId == pid).toList();
  }

  Map<int, String> get categoryNames => <int, String>{
    for (final ReminderCategory p in categories)
      if (p.id != null) p.id!: p.name,
  };

  Map<int, Reminder> get remindersById => <int, Reminder>{
    for (final Reminder m in reminders)
      if (m.id != null) m.id!: m,
  };

  Reminder? reminderById(int id) {
    for (final Reminder m in reminders) {
      if (m.id == id) return m;
    }
    return null;
  }

  ReminderCategory? categoryById(int id) {
    for (final ReminderCategory p in categories) {
      if (p.id == id) return p;
    }
    return null;
  }

  // ------------------------- التحميل -------------------------

  Future<void> load() async {
    final Map<String, String> settings = await _db.allSettings();
    snoozeMinutes = int.tryParse(settings['snooze_minutes'] ?? '10') ?? 10;
    textScale = double.tryParse(settings['text_scale'] ?? '1.0') ?? 1.0;
    defaultAlarmMode = (settings['default_alarm'] ?? '1') == '1';
    // Legacy voice settings are retained; spoken text requires new explicit consent.
    voicePrivacyConsent = settings['voice_privacy_consent'] == '1';
    voiceEnabled = voicePrivacyConsent && settings['voice_enabled'] == '1';
    currentCategoryId = int.tryParse(settings['current_category'] ?? '');

    categories = await _db.categories();
    reminders = await _db.reminders();
    if (currentCategoryId == null && categories.isNotEmpty) {
      currentCategoryId = categories.first.id;
    }
    await _loadLogs();
    await _db.purgeOldSnoozes();
    loaded = true;
    notifyListeners();
    await reschedule();
  }

  Future<void> _loadLogs() async {
    final int? pid = currentCategory?.id;
    _logIndex.clear();
    if (pid == null) {
      categoryLogs = <DoneLog>[];
      return;
    }
    categoryLogs = await _db.logsForCategory(pid);
    for (final DoneLog log in categoryLogs) {
      _logIndex['${log.reminderId}_${log.scheduledAt}'] = log;
    }
  }

  Future<void> _refresh() async {
    categories = await _db.categories();
    reminders = await _db.reminders();
    await _loadLogs();
    notifyListeners();
  }

  // ------------------------- القوائم -------------------------

  Future<void> setCurrentCategory(int id) async {
    currentCategoryId = id;
    await _db.setSetting('current_category', '$id');
    await _loadLogs();
    notifyListeners();
  }

  Future<int> addCategory(String name, int colorIndex) async {
    final int id = await _db.insertCategory(
      ReminderCategory(name: name.trim(), colorIndex: colorIndex),
    );
    categories = await _db.categories();
    currentCategoryId ??= id;
    await _db.setSetting('current_category', '${currentCategoryId ?? id}');
    notifyListeners();
    return id;
  }

  Future<void> updateCategory(ReminderCategory category) async {
    await _db.updateCategory(category);
    await _refresh();
    await reschedule();
  }

  Future<void> deleteCategory(int id) async {
    await _db.deleteCategory(id);
    categories = await _db.categories();
    reminders = await _db.reminders();
    if (currentCategoryId == id) {
      currentCategoryId = categories.isNotEmpty ? categories.first.id : null;
      await _db.setSetting('current_category', '${currentCategoryId ?? ''}');
    }
    await _loadLogs();
    notifyListeners();
    await reschedule();
  }

  // ------------------------- التذكيرات -------------------------

  Future<void> saveReminder(Reminder m) async {
    if (m.id == null) {
      await _db.insertReminder(m);
    } else {
      await _db.updateReminder(m);
    }
    await _refresh();
    await reschedule();
  }

  Future<void> deleteReminder(int id) async {
    await _db.deleteReminder(id);
    await _refresh();
    await reschedule();
  }

  /// زيادة الهدف بعدد مرات إضافية.
  Future<void> extendGoal(Reminder m, int units) async {
    final Reminder updated = m.copyWith(
      goalCount: m.goalCount + units,
      remainingCount: m.remainingCount + units,
    );
    await _db.updateReminder(updated);
    await _refresh();
    await reschedule();
  }

  // ------------------------- المواعيد -------------------------

  DoneLog? logFor(int reminderId, DateTime scheduled) =>
      _logIndex['${reminderId}_${scheduled.millisecondsSinceEpoch}'];

  /// كل مواعيد يوم معيّن للقائمة الحالية، مرتبة حسب الوقت.
  List<Occurrence> occurrencesForDay(DateTime day, {int? categoryId}) {
    final int? pid = categoryId ?? currentCategory?.id;
    if (pid == null) return <Occurrence>[];
    final List<Occurrence> out = <Occurrence>[];
    for (final Reminder m in reminders) {
      if (m.categoryId != pid) continue;
      if (!m.activeOnDay(day)) continue;
      for (final int minutes in m.times) {
        final DateTime t = DateTime(
          day.year,
          day.month,
          day.day,
          minutes ~/ 60,
          minutes % 60,
        );
        out.add(
          Occurrence(
            reminder: m,
            time: t,
            log: m.id == null ? null : logFor(m.id!, t),
          ),
        );
      }
    }
    out.sort((Occurrence a, Occurrence b) => a.time.compareTo(b.time));
    return out;
  }

  /// مواعيد اليوم للقائمة الحالية.
  List<Occurrence> get todayOccurrences =>
      occurrencesForDay(DateTime.now());

  /// أقرب موعد قادم اليوم لم يُنجز بعد.
  Occurrence? get nextOccurrence {
    final DateTime now = DateTime.now();
    for (final Occurrence o in todayOccurrences) {
      if (o.isPending && o.time.isAfter(now)) return o;
    }
    return null;
  }

  // ------------------------- التجميع -------------------------

  /// كل تذكيرات قائمة معيّنة المستحقّة في لحظة واحدة بالضبط.
  List<Occurrence> occurrencesAt(int categoryId, DateTime time) {
    final List<Occurrence> out = <Occurrence>[];
    for (final Reminder m in reminders) {
      if (m.categoryId != categoryId || m.id == null) continue;
      if (!m.activeOnDay(time)) continue;
      final int minutes = time.hour * 60 + time.minute;
      if (!m.times.contains(minutes)) continue;
      out.add(
        Occurrence(reminder: m, time: time, log: logFor(m.id!, time)),
      );
    }
    out.sort(
      (Occurrence a, Occurrence b) =>
          a.reminder.name.compareTo(b.reminder.name),
    );
    return out;
  }

  /// مجموعات المواعيد القادمة: مجموعة واحدة لكل (قائمة + وقت).
  List<ReminderGroup> upcomingGroups({
    int daysAhead = 10,
    DateTime? from,
    Set<String> recorded = const <String>{},
  }) {
    final DateTime now = from ?? DateTime.now();
    final Map<String, ReminderGroup> groups = <String, ReminderGroup>{};

    for (int d = 0; d < daysAhead; d++) {
      final DateTime day = DateTime(now.year, now.month, now.day + d);
      for (final Reminder m in reminders) {
        if (m.id == null) continue;
        if (!m.activeOnDay(day)) continue;
        if (m.goalCount > 0 && m.remainingCount <= 0) continue;
        for (final int minutes in m.times) {
          final DateTime t = DateTime(
            day.year,
            day.month,
            day.day,
            minutes ~/ 60,
            minutes % 60,
          );
          if (!t.isAfter(now)) continue;
          if (recorded.contains('${m.id}_${t.millisecondsSinceEpoch}')) continue;
          final String key = '${m.categoryId}_${t.millisecondsSinceEpoch}';
          groups
              .putIfAbsent(
                key,
                () => ReminderGroup(
                  categoryId: m.categoryId,
                  time: t,
                  reminders: <Reminder>[],
                ),
              )
              .reminders
              .add(m);
        }
      }
    }

    final List<ReminderGroup> out = groups.values.toList();
    out.sort((ReminderGroup a, ReminderGroup b) => a.time.compareTo(b.time));
    return out;
  }

  /// مجموعة أخرى مستحقّة الآن لقائمة مختلفة (لعرضها بعد الانتهاء من الحالية).
  ({int categoryId, DateTime time})? pendingGroupAfter({
    required int excludeCategoryId,
    required DateTime time,
  }) {
    for (final ReminderCategory p in categories) {
      if (p.id == null || p.id == excludeCategoryId) continue;
      final List<Occurrence> list = occurrencesAt(p.id!, time);
      if (list.any((Occurrence o) => o.isPending)) {
        return (categoryId: p.id!, time: time);
      }
    }
    return null;
  }

  Future<void> doneGroup(List<Occurrence> group) async {
    for (final Occurrence o in group) {
      if (o.isPending) await markDone(o.reminder, o.time);
    }
  }

  Future<void> skipGroup(List<Occurrence> group) async {
    for (final Occurrence o in group) {
      if (o.isPending) await skipOne(o.reminder, o.time);
    }
  }

  Future<void> snoozeGroup(List<Occurrence> group, {int? minutes}) async {
    final fireAt = DateTime.now()
        .add(Duration(minutes: minutes ?? snoozeMinutes))
        .millisecondsSinceEpoch;
    for (final o in group) {
      if (!o.isPending || o.reminder.id == null) continue;
      await _saveSnooze(o.reminder, o.time, fireAt);
    }
    await reschedule();
    notifyListeners();
  }

  // ------------------------- تسجيل الإنجاز -------------------------

  Future<void> markDone(Reminder m, DateTime scheduled) async {
    if (m.id == null) return;
    final DoneLog log = DoneLog(
      reminderId: m.id!,
      categoryId: m.categoryId,
      scheduledAt: scheduled.millisecondsSinceEpoch,
      doneAt: DateTime.now().millisecondsSinceEpoch,
      status: DoneStatus.done,
      kind: m.kind,
      colorIndex: m.colorIndex,
      title: m.name,
    );
    await _db.upsertLog(log);
    if (m.goalCount > 0) {
      final int left = m.remainingCount - 1;
      await _db.setRemaining(m.id!, left < 0 ? 0 : left);
    }
    await _db.clearSnoozeFor(m.id!, scheduled.millisecondsSinceEpoch);
    lastDropKey = '${m.id}_${scheduled.millisecondsSinceEpoch}';
    await _refresh();
    await reschedule();
  }

  Future<void> skipOne(Reminder m, DateTime scheduled) async {
    if (m.id == null) return;
    await _db.upsertLog(
      DoneLog(
        reminderId: m.id!,
        categoryId: m.categoryId,
        scheduledAt: scheduled.millisecondsSinceEpoch,
        doneAt: DateTime.now().millisecondsSinceEpoch,
        status: DoneStatus.skipped,
        kind: m.kind,
        colorIndex: m.colorIndex,
        title: m.name,
      ),
    );
    await _db.clearSnoozeFor(m.id!, scheduled.millisecondsSinceEpoch);
    await _refresh();
    await reschedule();
  }

  /// تراجع عن تسجيل إنجاز.
  Future<void> undoOne(Reminder m, DateTime scheduled) async {
    if (m.id == null) return;
    final DoneLog? existing = logFor(m.id!, scheduled);
    await _db.deleteLog(m.id!, scheduled.millisecondsSinceEpoch);
    if (existing != null && existing.isDone && m.goalCount > 0) {
      await _db.setRemaining(m.id!, m.remainingCount + 1);
    }
    if (lastDropKey == '${m.id}_${scheduled.millisecondsSinceEpoch}') {
      lastDropKey = null;
    }
    await _refresh();
    await reschedule();
  }

  Future<void> snoozeOne(Reminder m, DateTime scheduled, {int? minutes}) async {
    if (m.id == null) return;
    await _saveSnooze(m, scheduled, DateTime.now()
        .add(Duration(minutes: minutes ?? snoozeMinutes))
        .millisecondsSinceEpoch);
    await reschedule();
    notifyListeners();
  }

  Future<void> _saveSnooze(Reminder m, DateTime scheduled, int fireAt) async {
    await _db.clearSnoozeFor(m.id!, scheduled.millisecondsSinceEpoch);
    await _db.addSnooze(
      Snooze(
        reminderId: m.id!,
        categoryId: m.categoryId,
        scheduledAt: scheduled.millisecondsSinceEpoch,
        fireAt: fireAt,
      ),
    );
  }

  // ------------------------- الإحصاءات -------------------------

  /// التذكيرات المنجزة (لعرضها داخل الجرّة).
  List<DoneLog> doneLogs({DateTime? month}) {
    Iterable<DoneLog> list = categoryLogs.where((DoneLog l) => l.isDone);
    if (month != null) {
      list = list.where((DoneLog l) {
        final DateTime t = l.doneTime;
        return t.year == month.year && t.month == month.month;
      });
    }
    final List<DoneLog> out = list.toList();
    out.sort((DoneLog a, DoneLog b) => a.doneAt.compareTo(b.doneAt));
    return out;
  }

  /// عدد الأيام المتتالية التي أُنجزت فيها كل التذكيرات.
  int get streakDays {
    int streak = 0;
    DateTime day = Fmt.dateOnly(DateTime.now());
    for (int i = 0; i < 120; i++) {
      final List<Occurrence> list = occurrencesForDay(day);
      if (list.isEmpty) {
        if (i == 0) {
          day = day.subtract(const Duration(days: 1));
          continue;
        }
        break;
      }
      final bool all = list.every((Occurrence o) => o.isDone);
      final bool anyFuture = list.any(
        (Occurrence o) => o.time.isAfter(DateTime.now()),
      );
      if (all) {
        streak++;
      } else if (i == 0 && anyFuture) {
        // اليوم لم ينتهِ بعد — لا نكسر السلسلة.
      } else {
        break;
      }
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  // ------------------------- إعادة الجدولة -------------------------

  // Rebuilds must never overlap. Previously each resume or edit could cancel
  // alarms while another rebuild was still scheduling them.
  Future<void> _scheduleQueue = Future<void>.value();
  DateTime? _lastScheduleAttempt;
  Duration? _lastOffset;

  Future<void> reschedule({int daysAhead = 90, bool force = true}) {
    // Re-entering the app should not cancel/recreate hundreds of alarms.
    if (!force &&
        _lastScheduleAttempt != null &&
        NotificationService.lastScheduleError == null &&
        _lastOffset == DateTime.now().timeZoneOffset &&
        !DateTime.now().isBefore(_lastScheduleAttempt!) &&
        DateTime.now().difference(_lastScheduleAttempt!) <
            const Duration(minutes: 20)) {
      return _scheduleQueue;
    }

    final Future<void> next = _scheduleQueue.then((_) async {
      _lastScheduleAttempt = DateTime.now();
      _lastOffset = _lastScheduleAttempt!.timeZoneOffset;
      try {
        await _db.purgeOldSnoozes();
        final now = DateTime.now();
        final logs = await _db.logsBetween(
          now.millisecondsSinceEpoch,
          DateTime(now.year, now.month, now.day + daysAhead).millisecondsSinceEpoch,
        );
        final deferred = await _db.snoozes();
        await NotificationService.rescheduleAll(
          groups: upcomingGroups(
            daysAhead: daysAhead,
            from: now,
            recorded: {
              for (final l in logs) '${l.reminderId}_${l.scheduledAt}',
              for (final s in deferred) '${s.reminderId}_${s.scheduledAt}',
            },
          ),
          categoryNames: categoryNames,
          snoozes: deferred,
          remindersById: remindersById,
        );
      } catch (e) {
        NotificationService.lastScheduleError = 'تعذّرت إعادة الجدولة: $e';
        debugPrint('تعذّرت إعادة الجدولة: $e');
      }
    });
    _scheduleQueue = next;
    return next;
  }

  // ------------------------- تعديل الإعدادات -------------------------

  Future<void> setSnoozeMinutes(int value) async {
    snoozeMinutes = value;
    await _db.setSetting('snooze_minutes', '$value');
    notifyListeners();
  }

  Future<void> setTextScale(double value) async {
    textScale = value;
    await _db.setSetting('text_scale', '$value');
    notifyListeners();
  }

  /// تحديث الواجهة (يُستدعى عند عودة التطبيق للمقدمة).
  void refreshUi() => notifyListeners();

  Future<void> setVoiceEnabled(bool value, {bool consent = false}) async {
    if (value && !voicePrivacyConsent && !consent) return;
    if (value && consent) {
      await _db.setSetting('voice_privacy_consent', '1');
      voicePrivacyConsent = true;
    }
    if (!value) {
      await _db.setSetting('voice_privacy_consent', '0');
      voicePrivacyConsent = false;
    }
    await _db.setSetting('voice_enabled', value ? '1' : '0');
    voiceEnabled = value;
    notifyListeners();
  }

  Future<void> setDefaultAlarmMode(bool value) async {
    defaultAlarmMode = value;
    await _db.setSetting('default_alarm', value ? '1' : '0');
    notifyListeners();
  }
}

final AppState appState = AppState.instance;
