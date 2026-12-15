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

  List<Patient> patients = <Patient>[];
  List<Medicine> medicines = <Medicine>[];

  /// سجل جرعات المريض الحالي (الأحدث أولاً).
  List<DoseLog> patientLogs = <DoseLog>[];

  final Map<String, DoseLog> _logIndex = <String, DoseLog>{};

  int? currentPatientId;
  bool loaded = false;

  // ------------------------- الإعدادات -------------------------
  int snoozeMinutes = 10;
  double textScale = 1.0;
  bool defaultAlarmMode = true;

  /// نطق اسم الدواء صوتياً عند المنبه (إن كانت العربية مثبّتة في الجهاز).
  bool voiceEnabled = true;

  /// مفتاح آخر جرعة أُضيفت — لتشغيل حركة سقوط الحبة داخل العلبة.
  String? lastDropKey;

  Patient? get currentPatient {
    if (patients.isEmpty) return null;
    for (final Patient p in patients) {
      if (p.id == currentPatientId) return p;
    }
    return patients.first;
  }

  List<Medicine> get currentMedicines {
    final int? pid = currentPatient?.id;
    if (pid == null) return <Medicine>[];
    return medicines.where((Medicine m) => m.patientId == pid).toList();
  }

  Map<int, String> get patientNames => <int, String>{
    for (final Patient p in patients)
      if (p.id != null) p.id!: p.name,
  };

  Map<int, Medicine> get medicinesById => <int, Medicine>{
    for (final Medicine m in medicines)
      if (m.id != null) m.id!: m,
  };

  Medicine? medicineById(int id) {
    for (final Medicine m in medicines) {
      if (m.id == id) return m;
    }
    return null;
  }

  Patient? patientById(int id) {
    for (final Patient p in patients) {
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
    voiceEnabled = (settings['voice_enabled'] ?? '1') == '1';
    currentPatientId = int.tryParse(settings['current_patient'] ?? '');

    patients = await _db.patients();
    medicines = await _db.medicines();
    if (currentPatientId == null && patients.isNotEmpty) {
      currentPatientId = patients.first.id;
    }
    await _loadLogs();
    await _db.purgeOldSnoozes();
    loaded = true;
    notifyListeners();
    await reschedule();
  }

  Future<void> _loadLogs() async {
    final int? pid = currentPatient?.id;
    _logIndex.clear();
    if (pid == null) {
      patientLogs = <DoseLog>[];
      return;
    }
    patientLogs = await _db.logsForPatient(pid);
    for (final DoseLog log in patientLogs) {
      _logIndex['${log.medicineId}_${log.scheduledAt}'] = log;
    }
  }

  Future<void> _refresh() async {
    patients = await _db.patients();
    medicines = await _db.medicines();
    await _loadLogs();
    notifyListeners();
  }

  // ------------------------- المرضى -------------------------

  Future<void> setCurrentPatient(int id) async {
    currentPatientId = id;
    await _db.setSetting('current_patient', '$id');
    await _loadLogs();
    notifyListeners();
  }

  Future<int> addPatient(String name, int colorIndex) async {
    final int id = await _db.insertPatient(
      Patient(name: name.trim(), colorIndex: colorIndex),
    );
    patients = await _db.patients();
    currentPatientId ??= id;
    await _db.setSetting('current_patient', '${currentPatientId ?? id}');
    notifyListeners();
    return id;
  }

  Future<void> updatePatient(Patient patient) async {
    await _db.updatePatient(patient);
    await _refresh();
    await reschedule();
  }

  Future<void> deletePatient(int id) async {
    await _db.deletePatient(id);
    patients = await _db.patients();
    medicines = await _db.medicines();
    if (currentPatientId == id) {
      currentPatientId = patients.isNotEmpty ? patients.first.id : null;
      await _db.setSetting('current_patient', '${currentPatientId ?? ''}');
    }
    await _loadLogs();
    notifyListeners();
    await reschedule();
  }

  // ------------------------- الأدوية -------------------------

  Future<void> saveMedicine(Medicine m) async {
    if (m.id == null) {
      await _db.insertMedicine(m);
    } else {
      await _db.updateMedicine(m);
    }
    await _refresh();
    await reschedule();
  }

  Future<void> deleteMedicine(int id) async {
    await _db.deleteMedicine(id);
    await _refresh();
    await reschedule();
  }

  /// إضافة كمية جديدة إلى مخزون الدواء (تعبئة).
  Future<void> refill(Medicine m, int units) async {
    final Medicine updated = m.copyWith(
      totalUnits: m.totalUnits + units,
      remainingUnits: m.remainingUnits + units,
    );
    await _db.updateMedicine(updated);
    await _refresh();
    await reschedule();
  }

  // ------------------------- المواعيد -------------------------

  DoseLog? logFor(int medicineId, DateTime scheduled) =>
      _logIndex['${medicineId}_${scheduled.millisecondsSinceEpoch}'];

  /// كل مواعيد يوم معيّن للمريض الحالي، مرتبة حسب الوقت.
  List<DoseOccurrence> occurrencesForDay(DateTime day, {int? patientId}) {
    final int? pid = patientId ?? currentPatient?.id;
    if (pid == null) return <DoseOccurrence>[];
    final List<DoseOccurrence> out = <DoseOccurrence>[];
    for (final Medicine m in medicines) {
      if (m.patientId != pid) continue;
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
          DoseOccurrence(
            medicine: m,
            time: t,
            log: m.id == null ? null : logFor(m.id!, t),
          ),
        );
      }
    }
    out.sort((DoseOccurrence a, DoseOccurrence b) => a.time.compareTo(b.time));
    return out;
  }

  /// مواعيد اليوم للمريض الحالي.
  List<DoseOccurrence> get todayOccurrences =>
      occurrencesForDay(DateTime.now());

  /// أقرب موعد قادم اليوم لم يُؤخذ بعد.
  DoseOccurrence? get nextDose {
    final DateTime now = DateTime.now();
    for (final DoseOccurrence o in todayOccurrences) {
      if (o.isPending && o.time.isAfter(now)) return o;
    }
    return null;
  }

  // ------------------------- التجميع -------------------------

  /// كل أدوية مريض معيّن المستحقّة في لحظة واحدة بالضبط.
  List<DoseOccurrence> occurrencesAt(int patientId, DateTime time) {
    final List<DoseOccurrence> out = <DoseOccurrence>[];
    for (final Medicine m in medicines) {
      if (m.patientId != patientId || m.id == null) continue;
      if (!m.activeOnDay(time)) continue;
      final int minutes = time.hour * 60 + time.minute;
      if (!m.times.contains(minutes)) continue;
      out.add(
        DoseOccurrence(medicine: m, time: time, log: logFor(m.id!, time)),
      );
    }
    out.sort(
      (DoseOccurrence a, DoseOccurrence b) =>
          a.medicine.name.compareTo(b.medicine.name),
    );
    return out;
  }

  /// مجموعات المواعيد القادمة: مجموعة واحدة لكل (مريض + وقت).
  List<DoseGroup> upcomingGroups({
    int daysAhead = 10,
    DateTime? from,
    Set<String> recorded = const <String>{},
  }) {
    final DateTime now = from ?? DateTime.now();
    final Map<String, DoseGroup> groups = <String, DoseGroup>{};

    for (int d = 0; d < daysAhead; d++) {
      final DateTime day = DateTime(now.year, now.month, now.day + d);
      for (final Medicine m in medicines) {
        if (m.id == null) continue;
        if (!m.activeOnDay(day)) continue;
        if (m.totalUnits > 0 && m.remainingUnits <= 0) continue;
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
          final String key = '${m.patientId}_${t.millisecondsSinceEpoch}';
          groups
              .putIfAbsent(
                key,
                () => DoseGroup(
                  patientId: m.patientId,
                  time: t,
                  medicines: <Medicine>[],
                ),
              )
              .medicines
              .add(m);
        }
      }
    }

    final List<DoseGroup> out = groups.values.toList();
    out.sort((DoseGroup a, DoseGroup b) => a.time.compareTo(b.time));
    return out;
  }

  /// مجموعة أخرى مستحقّة الآن لمريض مختلف (لعرضها بعد الانتهاء من الحالية).
  ({int patientId, DateTime time})? pendingGroupAfter({
    required int excludePatientId,
    required DateTime time,
  }) {
    for (final Patient p in patients) {
      if (p.id == null || p.id == excludePatientId) continue;
      final List<DoseOccurrence> list = occurrencesAt(p.id!, time);
      if (list.any((DoseOccurrence o) => o.isPending)) {
        return (patientId: p.id!, time: time);
      }
    }
    return null;
  }

  Future<void> takeGroup(List<DoseOccurrence> group) async {
    for (final DoseOccurrence o in group) {
      if (o.isPending) await takeDose(o.medicine, o.time);
    }
  }

  Future<void> skipGroup(List<DoseOccurrence> group) async {
    for (final DoseOccurrence o in group) {
      if (o.isPending) await skipDose(o.medicine, o.time);
    }
  }

  Future<void> snoozeGroup(List<DoseOccurrence> group, {int? minutes}) async {
    final fireAt = DateTime.now()
        .add(Duration(minutes: minutes ?? snoozeMinutes))
        .millisecondsSinceEpoch;
    for (final o in group) {
      if (!o.isPending || o.medicine.id == null) continue;
      await _saveSnooze(o.medicine, o.time, fireAt);
    }
    await reschedule();
    notifyListeners();
  }

  // ------------------------- تسجيل الجرعات -------------------------

  Future<void> takeDose(Medicine m, DateTime scheduled) async {
    if (m.id == null) return;
    final DoseLog log = DoseLog(
      medicineId: m.id!,
      patientId: m.patientId,
      scheduledAt: scheduled.millisecondsSinceEpoch,
      takenAt: DateTime.now().millisecondsSinceEpoch,
      status: DoseStatus.taken,
      amount: m.dose,
      form: m.form,
      colorIndex: m.colorIndex,
      medName: m.name,
    );
    await _db.upsertLog(log);
    if (m.totalUnits > 0) {
      final double left = m.remainingUnits - m.dose;
      await _db.setRemaining(m.id!, left < 0 ? 0 : left);
    }
    await _db.clearSnoozeFor(m.id!, scheduled.millisecondsSinceEpoch);
    lastDropKey = '${m.id}_${scheduled.millisecondsSinceEpoch}';
    await _refresh();
    await reschedule();
  }

  Future<void> skipDose(Medicine m, DateTime scheduled) async {
    if (m.id == null) return;
    await _db.upsertLog(
      DoseLog(
        medicineId: m.id!,
        patientId: m.patientId,
        scheduledAt: scheduled.millisecondsSinceEpoch,
        takenAt: DateTime.now().millisecondsSinceEpoch,
        status: DoseStatus.skipped,
        amount: m.dose,
        form: m.form,
        colorIndex: m.colorIndex,
        medName: m.name,
      ),
    );
    await _db.clearSnoozeFor(m.id!, scheduled.millisecondsSinceEpoch);
    await _refresh();
    await reschedule();
  }

  /// تراجع عن تسجيل جرعة.
  Future<void> undoDose(Medicine m, DateTime scheduled) async {
    if (m.id == null) return;
    final DoseLog? existing = logFor(m.id!, scheduled);
    await _db.deleteLog(m.id!, scheduled.millisecondsSinceEpoch);
    if (existing != null && existing.isTaken && m.totalUnits > 0) {
      await _db.setRemaining(m.id!, m.remainingUnits + existing.amount);
    }
    if (lastDropKey == '${m.id}_${scheduled.millisecondsSinceEpoch}') {
      lastDropKey = null;
    }
    await _refresh();
    await reschedule();
  }

  Future<void> snoozeDose(Medicine m, DateTime scheduled, {int? minutes}) async {
    if (m.id == null) return;
    await _saveSnooze(m, scheduled, DateTime.now()
        .add(Duration(minutes: minutes ?? snoozeMinutes))
        .millisecondsSinceEpoch);
    await reschedule();
    notifyListeners();
  }

  Future<void> _saveSnooze(Medicine m, DateTime scheduled, int fireAt) async {
    await _db.clearSnoozeFor(m.id!, scheduled.millisecondsSinceEpoch);
    await _db.addSnooze(
      Snooze(
        medicineId: m.id!,
        patientId: m.patientId,
        scheduledAt: scheduled.millisecondsSinceEpoch,
        fireAt: fireAt,
      ),
    );
  }

  // ------------------------- الإحصاءات -------------------------

  /// الجرعات المأخوذة (لعرضها داخل العلبة).
  List<DoseLog> takenLogs({DateTime? month}) {
    Iterable<DoseLog> list = patientLogs.where((DoseLog l) => l.isTaken);
    if (month != null) {
      list = list.where((DoseLog l) {
        final DateTime t = l.takenTime;
        return t.year == month.year && t.month == month.month;
      });
    }
    final List<DoseLog> out = list.toList();
    out.sort((DoseLog a, DoseLog b) => a.takenAt.compareTo(b.takenAt));
    return out;
  }

  /// عدد الأيام المتتالية التي أُخذت فيها كل الجرعات.
  int get streakDays {
    int streak = 0;
    DateTime day = Fmt.dateOnly(DateTime.now());
    for (int i = 0; i < 120; i++) {
      final List<DoseOccurrence> list = occurrencesForDay(day);
      if (list.isEmpty) {
        if (i == 0) {
          day = day.subtract(const Duration(days: 1));
          continue;
        }
        break;
      }
      final bool all = list.every((DoseOccurrence o) => o.isTaken);
      final bool anyFuture = list.any(
        (DoseOccurrence o) => o.time.isAfter(DateTime.now()),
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
              for (final l in logs) '${l.medicineId}_${l.scheduledAt}',
              for (final s in deferred) '${s.medicineId}_${s.scheduledAt}',
            },
          ),
          patientNames: patientNames,
          snoozes: deferred,
          medicinesById: medicinesById,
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

  Future<void> setVoiceEnabled(bool value) async {
    voiceEnabled = value;
    await _db.setSetting('voice_enabled', value ? '1' : '0');
    notifyListeners();
  }

  Future<void> setDefaultAlarmMode(bool value) async {
    defaultAlarmMode = value;
    await _db.setSetting('default_alarm', value ? '1' : '0');
    notifyListeners();
  }
}

final AppState appState = AppState.instance;
