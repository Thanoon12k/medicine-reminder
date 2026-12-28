import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/format.dart';
import '../models/models.dart';

/// معرّفات أزرار الإشعار.
class NotifAction {
  static const String done = 'done';
  static const String snooze = 'snooze';
}

/// بيانات الموعد المرفقة مع الإشعار.
class AlarmPayload {
  const AlarmPayload({
    required this.reminderId,
    required this.categoryId,
    required this.scheduledAt,
    required this.notificationId,
    this.fireAt,
  });

  final int reminderId;
  final int categoryId;
  final int scheduledAt;
  final int notificationId;
  final int? fireAt;

  String encode() => jsonEncode(<String, Object?>{
    'm': reminderId,
    'p': categoryId,
    't': scheduledAt,
    'n': notificationId,
    if (fireAt != null) 'fire': fireAt,
  });

  static AlarmPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? data = jsonDecode(raw);
      if (data is! Map) return null;
      return AlarmPayload(
        reminderId: (data['m'] as num?)?.toInt() ?? 0,
        categoryId: (data['p'] as num?)?.toInt() ?? 0,
        scheduledAt: (data['t'] as num?)?.toInt() ?? 0,
        fireAt: (data['fire'] as num?)?.toInt(),
        notificationId: (data['n'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// كل ما يخص التذكير: منبه بصوت مستمر أو إشعار هادئ — كله محلي بدون إنترنت.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  // ملاحظة: إعدادات القناة (الصوت، الأهمية، الاهتزاز) تُثبَّت عند أول إنشاء
  // ولا يمكن تغييرها بعدها، لذلك نرفع رقم النسخة عند كل تغيير.
  static const String alarmChannelId = 'dhakkirni_alarm_v1';
  static const String quietChannelId = 'dhakkirni_quiet_v1';

  static const String alarmChannelName = 'منبه التذكيرات';
  static const String alarmChannelDescription =
      'تنبيه قوي بصوت مستمر عند موعد التذكير';
  static const String quietChannelName = 'تذكير هادئ';
  static const String quietChannelDescription =
      'إشعار عادي بصوت قصير عند موعد التذكير';

  /// هل نجح تحميل نغمة المنبه المرفقة؟ إن فشلت نستعمل نغمة الجهاز الافتراضية
  /// بدل أن تتعطّل كل التنبيهات.
  static bool alarmSoundOk = true;

  /// نغمة المنبه المرفقة داخل التطبيق (res/raw/alarm_tone.wav).
  /// لا نعتمد على نغمة الإشعار الافتراضية لأنها قد تكون «بلا صوت» في الجهاز.
  static const RawResourceAndroidNotificationSound alarmSound =
      RawResourceAndroidNotificationSound('alarm_tone');

  /// أقصى عدد إشعارات مجدولة في وقت واحد (حد النظام ٥٠٠).
  static const int maxScheduled = 380;

  static const int rebootTestId = 999998;

  static Future<bool> _flushSchedule() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      return await const MethodChannel('dhakkirni/alarm')
              .invokeMethod<bool>('flushSchedule') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  // Do not recycle a visible alarm's ID on every refresh. Tapping an old
  // notification must never cancel a different upcoming reminder.
  static int _sequence = DateTime.now().microsecondsSinceEpoch % 2000000000;
  static int _newId(Set<int> reserved) {
    do {
      _sequence = (_sequence + 1) % 2000000000;
    } while (!reserved.add(1000000 + _sequence));
    return 1000000 + _sequence;
  }

  static bool _ready = false;

  /// Diagnostics shown in Settings. A successful "sound test" alone does not
  /// prove that Android accepted future alarms.
  static int lastScheduledCount = 0;
  static String? lastScheduleError;
  static DateTime? lastScheduleAt;
  static bool usingInexactFallback = false;


  /// هل نجحت تهيئة التنبيهات؟ إن كانت false يعمل التطبيق بدون تذكير.
  static bool get isReady => _ready;

  /// آخر خطأ حدث أثناء التهيئة (يُعرض في شاشة الإعدادات).
  static String? initError;

  /// اسم أيقونة الإشعار التي قبلها النظام فعلياً.
  static String? activeIcon;

  /// نجرّب أكثر من صيغة للأيقونة: بعض الأجهزة/الإصدارات لا تقبل بعضها،
  /// وفشل الأيقونة يجب ألّا يمنع التطبيق من العمل.
  static const List<String> _iconCandidates = <String>[
    'ic_notification',
    '@drawable/ic_notification',
    'ic_launcher',
    '@mipmap/ic_launcher',
  ];

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// تهيئة المنبهات والقنوات. لا ترمي استثناءً أبداً — تسجّل الخطأ وتكمل.
  static Future<void> init({
    required void Function(AlarmPayload payload, String? actionId) onResponse,
  }) async {
    if (_ready) return;

    void handle(NotificationResponse response) {
      final AlarmPayload? payload = AlarmPayload.decode(response.payload);
      if (payload != null) onResponse(payload, response.actionId);
    }

    Object? lastError;
    for (final String icon in _iconCandidates) {
      try {
        await _plugin.initialize(
          settings: InitializationSettings(
            android: AndroidInitializationSettings(icon),
          ),
          onDidReceiveNotificationResponse: handle,
        );
        activeIcon = icon;
        lastError = null;
        break;
      } catch (e) {
        lastError = e;
        debugPrint('تعذّر استعمال أيقونة الإشعار «$icon»: $e');
      }
    }

    if (lastError != null) {
      initError = '$lastError';
      debugPrint('فشلت تهيئة التنبيهات نهائياً: $lastError');
      return;
    }

    try {
      await _createChannels();
    } catch (e) {
      initError = '$e';
      debugPrint('تعذّر إنشاء قنوات الإشعارات: $e');
    }

    _ready = true;
  }

  static Future<void> _createChannels() async {
    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android == null) return;

    Future<void> createAlarmChannel({required bool withSound}) =>
        android.createNotificationChannel(
          AndroidNotificationChannel(
            alarmChannelId,
            alarmChannelName,
            description: alarmChannelDescription,
            importance: Importance.max,
            playSound: true,
            sound: withSound ? alarmSound : null,
            enableVibration: true,
            enableLights: true,
            vibrationPattern: Int64List.fromList(<int>[
              0,
              700,
              400,
              700,
              400,
              700,
            ]),
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );

    // إن لم تُحزَّم نغمة المنبه مع التطبيق لأي سبب، لا نُسقِط التنبيهات كلها —
    // نرجع إلى نغمة الجهاز الافتراضية.
    try {
      await createAlarmChannel(withSound: true);
      alarmSoundOk = true;
    } catch (e) {
      alarmSoundOk = false;
      initError = 'نغمة المنبه المرفقة غير متاحة، سيُستعمل صوت الجهاز. ($e)';
      debugPrint('تعذّر استعمال نغمة المنبه المرفقة: $e');
      await createAlarmChannel(withSound: false);
    }

    await android.createNotificationChannel(
      AndroidNotificationChannel(
        quietChannelId,
        quietChannelName,
        description: quietChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
  }

  /// طلب كل الأذونات اللازمة للمنبه.
  static Future<bool> requestPermissions() async {
    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android == null) return false;

    // Notification and exact-alarm permissions are independent on Android 13+.
    // Requesting exact alarms only when notifications are disabled loses alarms
    // silently on a fresh install or after the system revokes that permission.
    try {
      if (!await notificationsEnabled()) {
        await android.requestNotificationsPermission();
      }
    } catch (e) {
      debugPrint('تعذّر طلب صلاحية الإشعارات: $e');
    }
    try {
      if (!await exactAlarmsAllowed()) {
        await android.requestExactAlarmsPermission();
      }
    } catch (e) {
      debugPrint('تعذّر طلب صلاحية المنبه الدقيق: $e');
    }
    try {
      await android.requestFullScreenIntentPermission();
    } catch (e) {
      debugPrint('تعذّر طلب صلاحية شاشة المنبه: $e');
    }
    return await notificationsEnabled() && await exactAlarmsAllowed();
  }

  static Future<bool> notificationsEnabled() async {
    try {
      return (await _android?.areNotificationsEnabled()) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> exactAlarmsAllowed() async {
    try {
      return (await _android?.canScheduleExactNotifications()) ?? true;
    } catch (_) {
      return true;
    }
  }

  // ------------------------- تفاصيل الإشعار -------------------------

  static NotificationDetails _details({required bool alarm}) {
    final AndroidNotificationDetails android = alarm
        ? AndroidNotificationDetails(
            alarmChannelId,
            alarmChannelName,
            channelDescription: alarmChannelDescription,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            fullScreenIntent: true,
            ongoing: true,
            autoCancel: false,
            playSound: true,
            sound: alarmSoundOk ? alarmSound : null,
            enableVibration: true,
            visibility: NotificationVisibility.public,
            vibrationPattern: Int64List.fromList(<int>[
              0,
              700,
              400,
              700,
              400,
              700,
            ]),
            // FLAG_INSISTENT: يعيد الصوت باستمرار حتى يستجيب المستخدم.
            additionalFlags: Int32List.fromList(<int>[4]),
            // صمّام أمان: يتوقف الرنين تلقائياً بعد دقيقتين.
            timeoutAfter: 120000,
            actions: _actions,
          )
        : AndroidNotificationDetails(
            quietChannelId,
            quietChannelName,
            channelDescription: quietChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            playSound: true,
            enableVibration: true,
            autoCancel: true,
            visibility: NotificationVisibility.public,
            actions: _actions,
          );
    return NotificationDetails(android: android);
  }

  static const List<AndroidNotificationAction> _actions =
      <AndroidNotificationAction>[
        AndroidNotificationAction(
          NotifAction.done,
          'تم',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          NotifAction.snooze,
          'تأجيل',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ];

  static String _title(ReminderGroup g, String categoryName) {
    if (g.reminders.length == 1) {
      final String name = g.reminders.first.name;
      return categoryName.isEmpty ? 'تذكير: $name' : '$categoryName: $name';
    }
    return categoryName.isEmpty
        ? '${g.reminders.length} تذكيرات الآن'
        : '$categoryName: ${g.reminders.length} تذكيرات';
  }

  static String _body(ReminderGroup g, DateTime at) {
    if (g.reminders.length == 1) {
      final Reminder m = g.reminders.first;
      return '${m.kind.label} — الساعة ${Fmt.timeOf(at)}';
    }
    return '${g.names} — الساعة ${Fmt.timeOf(at)}';
  }

  // ------------------------- الجدولة -------------------------

  /// تحديث التنبيهات في مكانها مع إبقاء اختبار الإقلاع مستقلاً.
  ///
  /// [groups] مجموعة واحدة لكل (قائمة + وقت): كل تذكيرات القائمة المستحقّة في
  /// نفس اللحظة تُنبَّه بتنبيه واحد بدل تنبيه لكل تذكير.
  static Future<void> rescheduleAll({
    required List<ReminderGroup> groups,
    required Map<int, String> categoryNames,
    required List<Snooze> snoozes,
    required Map<int, Reminder> remindersById,
  }) async {
    if (!_ready) {
      lastScheduleError = initError ?? 'خدمة التنبيهات غير جاهزة';
      return;
    }

    lastScheduleError = null;
    lastScheduledCount = 0;
    final bool exactAllowed = await exactAlarmsAllowed();
    usingInexactFallback = !exactAllowed;
    if (!exactAllowed) {
      lastScheduleError =
          'صلاحية المنبهات الدقيقة غير مفعلة؛ التنبيهات البديلة قد تتأخر.';
    }

    final pending = await _plugin.pendingNotificationRequests();
    final reserved = pending.map((p) => p.id).toSet();
    final existing = <String, int>{};
    final stale = <int>{};
    for (final p in pending) {
      if (p.id == rebootTestId) continue;
      final payload = AlarmPayload.decode(p.payload);
      if (payload == null) continue;
      stale.add(p.id);
      final fire = payload.fireAt ?? payload.scheduledAt;
      existing['${payload.categoryId}:${payload.scheduledAt}:$fire'] = p.id;
    }

    final now = DateTime.now();
    final plan = <({ReminderGroup group, int key})>[
      for (final group in groups.take(maxScheduled))
        (group: group, key: group.scheduledAt),
    ];
    final deferred = <String, List<Snooze>>{};
    for (final s in snoozes) {
      final rem = remindersById[s.reminderId];
      if (rem == null || !rem.active || rem.categoryId != s.categoryId ||
          s.fireAt <= now.millisecondsSinceEpoch) continue;
      deferred.putIfAbsent('${s.categoryId}:${s.scheduledAt}:${s.fireAt}',
          () => <Snooze>[]).add(s);
    }
    final ordered = deferred.values.toList()
      ..sort((a, b) => a.first.fireAt.compareTo(b.first.fireAt));
    for (final list in ordered.take(40)) {
      final first = list.first;
      plan.add((
        group: ReminderGroup(
          categoryId: first.categoryId,
          time: DateTime.fromMillisecondsSinceEpoch(first.fireAt),
          reminders: list.map((s) => remindersById[s.reminderId]!).toList(),
        ),
        key: first.scheduledAt,
      ));
    }
    plan.sort((a, b) => a.group.time.compareTo(b.group.time));
    final ids = <int>[];
    for (final item in plan) {
      final g = item.group;
      final id = existing['${g.categoryId}:${item.key}:${g.scheduledAt}']
          ?? _newId(reserved);
      stale.remove(id);
      ids.add(id);
    }

    int failures = 0;
    // Free only obsolete entries. Retain all other OS alarms even if the
    // process stops during refresh, including those due in the next seconds.
    for (final id in stale) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {
        failures++;
      }
    }
    for (int i = 0; i < plan.length; i++) {
      final item = plan[i];
      final g = item.group;
      final scheduled = await _scheduleGroup(
        id: ids[i],
        group: g,
        categoryName: categoryNames[g.categoryId] ?? '',
        at: g.time,
        scheduledKey: item.key,
        exactAllowed: exactAllowed,
      );
      if (scheduled) {
        lastScheduledCount++;
      } else {
        failures++;
      }
    }
    final persisted = await _flushSchedule();
    lastScheduleAt = DateTime.now();

    if (failures > 0) {
      lastScheduleError =
          'فشلت جدولة $failures تنبيهات. افتح أذونات المنبه وافحص إعدادات البطارية.';
    } else if (!persisted) {
      lastScheduleError = 'تعذّر تأكيد حفظ التنبيهات بعد إعادة التشغيل.';
    } else if (!await notificationsEnabled()) {
      lastScheduleError = 'إشعارات ذكرني متوقفة. فعّلها من إعدادات الهاتف.';
    } else if (groups.length > maxScheduled || ordered.length > 40) {
      lastScheduleError =
          'عدد المواعيد أكبر من السعة ($maxScheduled). جُدولت أقرب المواعيد فقط.';
    }
    debugPrint(
      'Dhakkirni: scheduled=$lastScheduledCount, failures=$failures, '
      'exactAllowed=$exactAllowed',
    );
  }

  static Future<bool> _scheduleGroup({
    required int id,
    required ReminderGroup group,
    required String categoryName,
    required DateTime at,
    required int scheduledKey,
    required bool exactAllowed,
  }) async {
    final AlarmPayload payload = AlarmPayload(
      reminderId: group.reminders.length == 1
          ? (group.reminders.first.id ?? 0)
          : 0,
      categoryId: group.categoryId,
      scheduledAt: scheduledKey,
      notificationId: id,
      fireAt: at.millisecondsSinceEpoch,
    );

    // The wall time was constructed in the phone's local zone. Pass the
    // same instant as UTC to Android, without guessing a zone from an offset.
    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      title: _title(group, categoryName),
      body: _body(group, at),
      scheduledDate: tz.TZDateTime.from(
        at.isAfter(DateTime.now()) ? at : DateTime.now().add(const Duration(seconds: 1)),
        tz.UTC,
      ),
      notificationDetails: _details(alarm: group.alarmMode),
      androidScheduleMode: mode,
      payload: payload.encode(),
    );

    if (!exactAllowed) {
      try {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        return true;
      } catch (e) {
        debugPrint('تعذّرت جدولة التنبيه البديل $id: $e');
        return false;
      }
    }

    try {
      await schedule(
        group.alarmMode
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.exactAllowWhileIdle,
      );
      return true;
    } catch (e) {
      if (group.alarmMode) {
        try {
          await schedule(AndroidScheduleMode.exactAllowWhileIdle);
          return true;
        } catch (_) {
          // A restricted device may reject both exact modes.
        }
      }
      // The permission can be revoked between the check and scheduling.
      // Keep an inexact reminder rather than losing it entirely.
      debugPrint('فشلت الجدولة الدقيقة $id، تجربة بديلة: $e');
      try {
        await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        usingInexactFallback = true;
        lastScheduleError =
            'بعض المنبهات غير دقيقة بسبب قيود أو صلاحيات أندرويد.';
        return true;
      } catch (fallbackError) {
        debugPrint('فشلت جدولة التنبيه $id بالكامل: $fallbackError');
        return false;
      }
    }
  }

  /// Test the actual scheduler; unlike showTest(), this can be tested after
  /// rebooting the phone without opening the app again.
  static Future<bool> scheduleRebootTest() async {
    if (!_ready || !await notificationsEnabled() || !await exactAlarmsAllowed()) {
      return false;
    }
    try {
      await _plugin.zonedSchedule(
        id: rebootTestId,
        title: 'اختبار المنبه بعد إعادة التشغيل',
        body: 'إذا وصلك هذا التنبيه بعد إطفاء الهاتف وتشغيله، فالجدولة تعمل.',
        scheduledDate: tz.TZDateTime.from(
          DateTime.now().add(const Duration(minutes: 3)),
          tz.UTC,
        ),
        notificationDetails: _details(alarm: true),
        androidScheduleMode: AndroidScheduleMode.alarmClock,
      );
      if (!await _flushSchedule()) return false;
      return (await _plugin.pendingNotificationRequests())
          .any((p) => p.id == rebootTestId);
    } catch (e) {
      lastScheduleError = 'تعذّر جدولة اختبار إعادة التشغيل: $e';
      debugPrint(lastScheduleError);
      return false;
    }
  }

  /// إلغاء إشعار واحد (عند الضغط على «تم»).
  static Future<void> cancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('تعذّر إلغاء التنبيه: $e');
    }
  }

  static Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// تنبيه تجريبي فوري لاختبار الصوت (يختفي وحده بعد ١٥ ثانية).
  static Future<void> showTest({required bool alarm}) async {
    final AndroidNotificationDetails android = AndroidNotificationDetails(
      alarm ? alarmChannelId : quietChannelId,
      alarm ? alarmChannelName : quietChannelName,
      importance: alarm ? Importance.max : Importance.high,
      priority: alarm ? Priority.max : Priority.high,
      category: alarm
          ? AndroidNotificationCategory.alarm
          : AndroidNotificationCategory.reminder,
      audioAttributesUsage: alarm
          ? AudioAttributesUsage.alarm
          : AudioAttributesUsage.notification,
      playSound: true,
      sound: (alarm && alarmSoundOk) ? alarmSound : null,
      enableVibration: true,
      autoCancel: true,
      timeoutAfter: 15000,
      additionalFlags: alarm ? Int32List.fromList(<int>[4]) : null,
    );
    await _plugin.show(
      id: 999999,
      title: 'تجربة التنبيه',
      body: alarm
          ? 'هكذا سيرن المنبه عند موعد التذكير'
          : 'هكذا سيظهر التذكير الهادئ',
      notificationDetails: NotificationDetails(android: android),
      payload: '',
    );
  }

  /// هل فُتح التطبيق بسبب ضغط المستخدم على تنبيه؟
  static Future<(AlarmPayload?, String?)> launchPayload() async {
    try {
      final NotificationAppLaunchDetails? details = await _plugin
          .getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) {
        return (null, null);
      }
      final NotificationResponse? response = details.notificationResponse;
      return (AlarmPayload.decode(response?.payload), response?.actionId);
    } catch (_) {
      return (null, null);
    }
  }
}
