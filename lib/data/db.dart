import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// قاعدة بيانات محلية على الجهاز فقط — لا تحتاج إنترنت إطلاقاً.
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final String dir = await getDatabasesPath();
    final String path = p.join(dir, 'dhakkirni.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (Database d) async {
        await d.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (Database d, int v) async {
        await d.execute('''
          CREATE TABLE categories(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color_index INTEGER NOT NULL DEFAULT 0,
            note TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL
          )''');

        await d.execute('''
          CREATE TABLE reminders(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            category_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            kind INTEGER NOT NULL DEFAULT 0,
            color_index INTEGER NOT NULL DEFAULT 0,
            goal_count INTEGER NOT NULL DEFAULT 0,
            remaining_count INTEGER NOT NULL DEFAULT 0,
            start_date TEXT NOT NULL,
            duration_days INTEGER NOT NULL DEFAULT 0,
            times TEXT NOT NULL DEFAULT '480',
            weekdays INTEGER NOT NULL DEFAULT 127,
            alarm INTEGER NOT NULL DEFAULT 1,
            notes TEXT NOT NULL DEFAULT '',
            active INTEGER NOT NULL DEFAULT 1,
            created_at INTEGER NOT NULL
          )''');

        await d.execute('''
          CREATE TABLE done_logs(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            reminder_id INTEGER NOT NULL,
            category_id INTEGER NOT NULL,
            scheduled_at INTEGER NOT NULL,
            done_at INTEGER NOT NULL,
            status INTEGER NOT NULL DEFAULT 0,
            kind INTEGER NOT NULL DEFAULT 0,
            color_index INTEGER NOT NULL DEFAULT 0,
            title TEXT NOT NULL DEFAULT ''
          )''');

        await d.execute(
          'CREATE UNIQUE INDEX idx_done_unique ON done_logs(reminder_id, scheduled_at)',
        );
        await d.execute(
          'CREATE INDEX idx_done_category ON done_logs(category_id, done_at)',
        );

        await d.execute('''
          CREATE TABLE snoozes(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            reminder_id INTEGER NOT NULL,
            category_id INTEGER NOT NULL,
            scheduled_at INTEGER NOT NULL,
            fire_at INTEGER NOT NULL
          )''');

        await d.execute(
          'CREATE TABLE settings(k TEXT PRIMARY KEY, v TEXT NOT NULL)',
        );
      },
    );
  }

  // ------------------------- القوائم -------------------------

  Future<List<ReminderCategory>> categories() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'categories',
      orderBy: 'created_at ASC',
    );
    return rows.map(ReminderCategory.fromMap).toList();
  }

  Future<int> insertCategory(ReminderCategory category) async {
    final Database d = await db;
    return d.insert('categories', category.toMap());
  }

  Future<void> updateCategory(ReminderCategory category) async {
    final Database d = await db;
    await d.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[category.id],
    );
  }

  Future<void> deleteCategory(int id) async {
    final Database d = await db;
    await d.delete('done_logs', where: 'category_id = ?', whereArgs: <Object?>[id]);
    await d.delete('snoozes', where: 'category_id = ?', whereArgs: <Object?>[id]);
    await d.delete('reminders', where: 'category_id = ?', whereArgs: <Object?>[id]);
    await d.delete('categories', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  // ------------------------- التذكيرات -------------------------

  Future<List<Reminder>> reminders() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'reminders',
      orderBy: 'created_at ASC',
    );
    return rows.map(Reminder.fromMap).toList();
  }

  Future<int> insertReminder(Reminder m) async {
    final Database d = await db;
    return d.insert('reminders', m.toMap());
  }

  Future<void> updateReminder(Reminder m) async {
    final Database d = await db;
    await d.update(
      'reminders',
      m.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[m.id],
    );
  }

  Future<void> setRemaining(int reminderId, int remaining) async {
    final Database d = await db;
    await d.update(
      'reminders',
      <String, Object?>{'remaining_count': remaining < 0 ? 0 : remaining},
      where: 'id = ?',
      whereArgs: <Object?>[reminderId],
    );
  }

  Future<void> deleteReminder(int id) async {
    final Database d = await db;
    await d.delete('snoozes', where: 'reminder_id = ?', whereArgs: <Object?>[id]);
    await d.delete('reminders', where: 'id = ?', whereArgs: <Object?>[id]);
    // ملاحظة: تبقى الإنجازات داخل الجرّة حتى بعد حذف التذكير.
  }

  // ------------------------- سجل الإنجاز -------------------------

  /// سجلات إنجاز قائمة معيّنة (الأحدث أولاً).
  Future<List<DoneLog>> logsForCategory(int categoryId, {int limit = 2000}) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'done_logs',
      where: 'category_id = ?',
      whereArgs: <Object?>[categoryId],
      orderBy: 'done_at DESC',
      limit: limit,
    );
    return rows.map(DoneLog.fromMap).toList();
  }

  /// سجلات الإنجاز ضمن فترة زمنية (لبناء قائمة اليوم).
  Future<List<DoneLog>> logsBetween(int fromMs, int toMs) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'done_logs',
      where: 'scheduled_at >= ? AND scheduled_at <= ?',
      whereArgs: <Object?>[fromMs, toMs],
    );
    return rows.map(DoneLog.fromMap).toList();
  }

  Future<void> upsertLog(DoneLog log) async {
    final Database d = await db;
    await d.insert(
      'done_logs',
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DoneLog?> findLog(int reminderId, int scheduledAt) async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query(
      'done_logs',
      where: 'reminder_id = ? AND scheduled_at = ?',
      whereArgs: <Object?>[reminderId, scheduledAt],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DoneLog.fromMap(rows.first);
  }

  Future<void> deleteLog(int reminderId, int scheduledAt) async {
    final Database d = await db;
    await d.delete(
      'done_logs',
      where: 'reminder_id = ? AND scheduled_at = ?',
      whereArgs: <Object?>[reminderId, scheduledAt],
    );
  }

  // ------------------------- التأجيل -------------------------

  Future<List<Snooze>> snoozes() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query('snoozes');
    return rows.map(Snooze.fromMap).toList();
  }

  Future<void> addSnooze(Snooze s) async {
    final Database d = await db;
    await d.insert('snoozes', s.toMap());
  }

  Future<void> clearSnoozeFor(int reminderId, int scheduledAt) async {
    final Database d = await db;
    await d.delete(
      'snoozes',
      where: 'reminder_id = ? AND scheduled_at = ?',
      whereArgs: <Object?>[reminderId, scheduledAt],
    );
  }

  Future<void> purgeOldSnoozes() async {
    final Database d = await db;
    await d.delete(
      'snoozes',
      where: 'fire_at < ?',
      whereArgs: <Object?>[DateTime.now().millisecondsSinceEpoch],
    );
  }

  // ------------------------- الإعدادات -------------------------

  Future<Map<String, String>> allSettings() async {
    final Database d = await db;
    final List<Map<String, Object?>> rows = await d.query('settings');
    return <String, String>{
      for (final Map<String, Object?> r in rows)
        (r['k'] as String): (r['v'] as String),
    };
  }

  Future<void> setSetting(String key, String value) async {
    final Database d = await db;
    await d.insert('settings', <String, Object?>{
      'k': key,
      'v': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
