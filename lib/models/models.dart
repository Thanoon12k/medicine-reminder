import '../core/format.dart';

/// نوع التذكير — يحدد الأيقونة المرسومة في الواجهة وداخل الجرّة.
enum ReminderKind {
  task,
  call,
  study,
  shopping,
  event,
  home,
  work,
  payment,
  plant,
  car,
}

extension ReminderKindInfo on ReminderKind {
  String get label {
    switch (this) {
      case ReminderKind.task:
        return 'مهمة';
      case ReminderKind.call:
        return 'اتصال';
      case ReminderKind.study:
        return 'قراءة ودراسة';
      case ReminderKind.shopping:
        return 'تسوّق';
      case ReminderKind.event:
        return 'مناسبة';
      case ReminderKind.home:
        return 'البيت';
      case ReminderKind.work:
        return 'العمل';
      case ReminderKind.payment:
        return 'دفع فاتورة';
      case ReminderKind.plant:
        return 'سقي النباتات';
      case ReminderKind.car:
        return 'السيارة';
    }
  }
}

ReminderKind kindFromIndex(int i) =>
    ReminderKind.values[i.clamp(0, ReminderKind.values.length - 1)];

/// قائمة تذكيرات (مثلاً: البيت، العمل، الدراسة).
class ReminderCategory {
  ReminderCategory({
    this.id,
    required this.name,
    this.colorIndex = 0,
    this.note = '',
    int? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  final int? id;
  final String name;
  final int colorIndex;
  final String note;
  final int createdAt;

  ReminderCategory copyWith({
    int? id,
    String? name,
    int? colorIndex,
    String? note,
  }) => ReminderCategory(
    id: id ?? this.id,
    name: name ?? this.name,
    colorIndex: colorIndex ?? this.colorIndex,
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'name': name,
    'color_index': colorIndex,
    'note': note,
    'created_at': createdAt,
  };

  static ReminderCategory fromMap(Map<String, Object?> m) => ReminderCategory(
    id: m['id'] as int?,
    name: (m['name'] as String?) ?? '',
    colorIndex: (m['color_index'] as int?) ?? 0,
    note: (m['note'] as String?) ?? '',
    createdAt: (m['created_at'] as int?) ?? 0,
  );
}

/// التذكير وجدول تكراره.
class Reminder {
  Reminder({
    this.id,
    required this.categoryId,
    required this.name,
    this.kind = ReminderKind.task,
    this.colorIndex = 0,
    this.goalCount = 0,
    this.remainingCount = 0,
    String? startDate,
    this.durationDays = 0,
    this.times = const <int>[480],
    this.weekdaysMask = 127,
    this.alarmMode = true,
    this.notes = '',
    this.active = true,
    int? createdAt,
  }) : startDate = startDate ?? Fmt.storeDate(DateTime.now()),
       createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  final int? id;
  final int categoryId;
  final String name;
  final ReminderKind kind;
  final int colorIndex;

  /// الهدف: كم مرة تريد إنجاز هذا التذكير (صفر = بدون هدف).
  final int goalCount;

  /// عدد المرات المتبقية حتى يكتمل الهدف.
  final int remainingCount;

  /// تاريخ البدء بصيغة yyyy-MM-dd.
  final String startDate;

  /// مدة التذكير بالأيام، صفر = مستمر بدون نهاية.
  final int durationDays;

  /// أوقات التذكير بالدقائق من منتصف الليل.
  final List<int> times;

  /// أيام الأسبوع المفعّلة (بت لكل يوم، الاثنين = 1).
  final int weekdaysMask;

  /// منبه قوي بصوت مستمر أم إشعار هادئ.
  final bool alarmMode;

  final String notes;
  final bool active;
  final int createdAt;

  DateTime get start => Fmt.parseDate(startDate);

  DateTime? get endDate => durationDays > 0
      ? start.add(Duration(days: durationDays - 1))
      : null;

  bool get finished =>
      durationDays > 0 &&
      DateTime.now().isAfter(endDate!.add(const Duration(days: 1)));

  /// هل للتذكير هدف عددي؟
  bool get hasGoal => goalCount > 0;

  /// هل اكتمل الهدف؟
  bool get goalReached => hasGoal && remainingCount <= 0;

  /// عدد المرات المنجزة من الهدف.
  int get completedCount {
    final int t = goalCount - remainingCount;
    return t < 0 ? 0 : t;
  }

  /// عدد مرات التذكير في اليوم الواحد.
  int get timesPerDay => times.length;

  bool activeOnDay(DateTime day) {
    if (!active) return false;
    final DateTime d = Fmt.dateOnly(day);
    final DateTime s = Fmt.dateOnly(start);
    if (d.isBefore(s)) return false;
    if (durationDays > 0) {
      final DateTime e = Fmt.dateOnly(s.add(Duration(days: durationDays - 1)));
      if (d.isAfter(e)) return false;
    }
    final int bit = 1 << (d.weekday - 1);
    return (weekdaysMask & bit) != 0;
  }

  Reminder copyWith({
    int? id,
    int? categoryId,
    String? name,
    ReminderKind? kind,
    int? colorIndex,
    int? goalCount,
    int? remainingCount,
    String? startDate,
    int? durationDays,
    List<int>? times,
    int? weekdaysMask,
    bool? alarmMode,
    String? notes,
    bool? active,
  }) => Reminder(
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    colorIndex: colorIndex ?? this.colorIndex,
    goalCount: goalCount ?? this.goalCount,
    remainingCount: remainingCount ?? this.remainingCount,
    startDate: startDate ?? this.startDate,
    durationDays: durationDays ?? this.durationDays,
    times: times ?? this.times,
    weekdaysMask: weekdaysMask ?? this.weekdaysMask,
    alarmMode: alarmMode ?? this.alarmMode,
    notes: notes ?? this.notes,
    active: active ?? this.active,
    createdAt: createdAt,
  );

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'category_id': categoryId,
    'name': name,
    'kind': kind.index,
    'color_index': colorIndex,
    'goal_count': goalCount,
    'remaining_count': remainingCount,
    'start_date': startDate,
    'duration_days': durationDays,
    'times': times.join(','),
    'weekdays': weekdaysMask,
    'alarm': alarmMode ? 1 : 0,
    'notes': notes,
    'active': active ? 1 : 0,
    'created_at': createdAt,
  };

  static Reminder fromMap(Map<String, Object?> m) {
    final String rawTimes = (m['times'] as String?) ?? '';
    final List<int> times = rawTimes
        .split(',')
        .where((String e) => e.trim().isNotEmpty)
        .map((String e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    times.sort();
    return Reminder(
      id: m['id'] as int?,
      categoryId: (m['category_id'] as int?) ?? 0,
      name: (m['name'] as String?) ?? '',
      kind: kindFromIndex((m['kind'] as int?) ?? 0),
      colorIndex: (m['color_index'] as int?) ?? 0,
      goalCount: (m['goal_count'] as int?) ?? 0,
      remainingCount: ((m['remaining_count'] as num?) ?? 0).round(),
      startDate: (m['start_date'] as String?) ?? Fmt.storeDate(DateTime.now()),
      durationDays: (m['duration_days'] as int?) ?? 0,
      times: times.isEmpty ? <int>[480] : times,
      weekdaysMask: (m['weekdays'] as int?) ?? 127,
      alarmMode: ((m['alarm'] as int?) ?? 1) == 1,
      notes: (m['notes'] as String?) ?? '',
      active: ((m['active'] as int?) ?? 1) == 1,
      createdAt: (m['created_at'] as int?) ?? 0,
    );
  }
}

/// حالة التذكير المسجّلة.
class DoneStatus {
  static const int done = 0;
  static const int skipped = 1;
}

/// سجل إنجاز (تم أو تُخطّي).
class DoneLog {
  DoneLog({
    this.id,
    required this.reminderId,
    required this.categoryId,
    required this.scheduledAt,
    required this.doneAt,
    required this.status,
    required this.kind,
    required this.colorIndex,
    required this.title,
  });

  final int? id;
  final int reminderId;
  final int categoryId;
  final int scheduledAt;
  final int doneAt;
  final int status;
  final ReminderKind kind;
  final int colorIndex;
  final String title;

  DateTime get scheduledTime =>
      DateTime.fromMillisecondsSinceEpoch(scheduledAt);
  DateTime get doneTime => DateTime.fromMillisecondsSinceEpoch(doneAt);
  bool get isDone => status == DoneStatus.done;

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'reminder_id': reminderId,
    'category_id': categoryId,
    'scheduled_at': scheduledAt,
    'done_at': doneAt,
    'status': status,
    'kind': kind.index,
    'color_index': colorIndex,
    'title': title,
  };

  static DoneLog fromMap(Map<String, Object?> m) => DoneLog(
    id: m['id'] as int?,
    reminderId: (m['reminder_id'] as int?) ?? 0,
    categoryId: (m['category_id'] as int?) ?? 0,
    scheduledAt: (m['scheduled_at'] as int?) ?? 0,
    doneAt: (m['done_at'] as int?) ?? 0,
    status: (m['status'] as int?) ?? 0,
    kind: kindFromIndex((m['kind'] as int?) ?? 0),
    colorIndex: (m['color_index'] as int?) ?? 0,
    title: (m['title'] as String?) ?? '',
  );
}

/// موعد تذكير محسوب (غير مخزَّن).
class Occurrence {
  Occurrence({required this.reminder, required this.time, this.log});

  final Reminder reminder;
  final DateTime time;
  final DoneLog? log;

  bool get isDone => log != null && log!.status == DoneStatus.done;
  bool get isSkipped => log != null && log!.status == DoneStatus.skipped;
  bool get isPending => log == null;

  bool get isLate =>
      isPending && DateTime.now().isAfter(time.add(const Duration(minutes: 20)));

  int get key => time.millisecondsSinceEpoch;
}

/// مجموعة تذكيرات لنفس القائمة في نفس اللحظة — تنبيه واحد لها كلها.
///
/// بدون التجميع كان كل تذكير يُطلق منبهاً منفصلاً، فتتزاحم عدة شاشات
/// وأصوات، ويضيع تسجيل بقية التذكيرات عند الاستجابة لواحد منها.
class ReminderGroup {
  ReminderGroup({
    required this.categoryId,
    required this.time,
    required this.reminders,
  });

  final int categoryId;
  final DateTime time;
  final List<Reminder> reminders;

  /// يكفي أن يكون تذكير واحد منبهاً قوياً ليصير التنبيه قوياً.
  bool get alarmMode => reminders.any((Reminder m) => m.alarmMode);

  int get scheduledAt => time.millisecondsSinceEpoch;

  String get key => '${categoryId}_$scheduledAt';

  /// عناوين التذكيرات مفصولة بفواصل — تُستعمل في نص الإشعار والنطق.
  String get names => reminders.map((Reminder m) => m.name).join('، ');
}

/// تأجيل مسجَّل (يُعاد جدولته بعد إعادة تشغيل الهاتف).
class Snooze {
  Snooze({
    this.id,
    required this.reminderId,
    required this.categoryId,
    required this.scheduledAt,
    required this.fireAt,
  });

  final int? id;
  final int reminderId;
  final int categoryId;
  final int scheduledAt;
  final int fireAt;

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'reminder_id': reminderId,
    'category_id': categoryId,
    'scheduled_at': scheduledAt,
    'fire_at': fireAt,
  };

  static Snooze fromMap(Map<String, Object?> m) => Snooze(
    id: m['id'] as int?,
    reminderId: (m['reminder_id'] as int?) ?? 0,
    categoryId: (m['category_id'] as int?) ?? 0,
    scheduledAt: (m['scheduled_at'] as int?) ?? 0,
    fireAt: (m['fire_at'] as int?) ?? 0,
  );
}
