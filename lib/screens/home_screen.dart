import 'dart:async';

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/jar.dart';
import '../widgets/token_art.dart';
import 'jar_screen.dart';
import 'reminder_detail_screen.dart';
import 'reminder_form_screen.dart';
import 'lists_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // تحديث دوري لعرض «فات الموعد» والوقت المتبقي.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (BuildContext context, Widget? _) {
        final ReminderCategory? category = appState.currentCategory;
        if (category == null) {
          return const ListsScreen(firstRun: true);
        }
        final List<Occurrence> today = appState.todayOccurrences;
        final List<DoneLog> taken = appState.doneLogs();
        final List<Reminder> items = appState.currentReminders;

        return AppBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'الإعدادات',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
              ),
              title: _CategoryChip(category: category),
              actions: <Widget>[
                IconButton(
                  icon: const Icon(Icons.calendar_month_outlined),
                  tooltip: 'جرّة الإنجاز والسجل',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => const JarScreen()),
                  ),
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ReminderFormScreen(categoryId: category.id!),
                ),
              ),
              icon: const Icon(Icons.add, size: 30),
              label: const Text(
                'إضافة تذكير',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                children: <Widget>[
                  _NextBanner(occurrences: today),
                  const SizedBox(height: 16),
                  _JarCard(taken: taken),
                  const SizedBox(height: 22),
                  SectionTitle(
                    'تذكيرات اليوم',
                    action: Text(
                      Fmt.relativeDay(DateTime.now()),
                      style: const TextStyle(
                        fontSize: 17,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (items.isEmpty)
                    const _EmptyReminders()
                  else if (today.isEmpty)
                    const SoftCard(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          'لا توجد تذكيرات مجدولة اليوم.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 19, color: AppColors.muted),
                        ),
                      ),
                    )
                  else
                    ...today.map(
                      (Occurrence o) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: OccurrenceCard(occurrence: o),
                      ),
                    ),
                  if (items.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 14),
                    SectionTitle('كل التذكيرات (${Fmt.n(items.length)})'),
                    ...items.map(
                      (Reminder m) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ReminderRow(reminder: m),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category});
  final ReminderCategory category;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const ListsScreen()),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircleAvatar(
              radius: 18,
              backgroundColor: categoryColorAt(category.colorIndex),
              child: Text(
                category.name.isEmpty ? '؟' : category.name.substring(0, 1),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                category.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Icon(Icons.expand_more, size: 26),
          ],
        ),
      ),
    );
  }
}

class _NextBanner extends StatelessWidget {
  const _NextBanner({required this.occurrences});
  final List<Occurrence> occurrences;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final List<Occurrence> late_ = occurrences
        .where((Occurrence o) => o.isLate)
        .toList();
    Occurrence? next;
    for (final Occurrence o in occurrences) {
      if (o.isPending && o.time.isAfter(now)) {
        next = o;
        break;
      }
    }

    if (late_.isNotEmpty) {
      final Occurrence o = late_.first;
      return SoftCard(
        color: AppColors.redSoft,
        borderColor: AppColors.red.withValues(alpha: 0.35),
        child: Row(
          children: <Widget>[
            const Icon(Icons.alarm_on, color: AppColors.red, size: 34),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    late_.length == 1
                        ? 'فات موعد تذكير'
                        : 'فات موعد ${Fmt.n(late_.length)} تذكيرات',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.red,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${o.reminder.name} — ${Fmt.timeOf(o.time)}',
                    style: const TextStyle(fontSize: 17, color: AppColors.ink),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (next == null) {
      final bool allDone =
          occurrences.isNotEmpty &&
          occurrences.every((Occurrence o) => !o.isPending);
      return SoftCard(
        color: allDone ? AppColors.greenSoft : Colors.white,
        borderColor: allDone
            ? AppColors.green.withValues(alpha: 0.35)
            : AppColors.line,
        child: Row(
          children: <Widget>[
            Icon(
              allDone ? Icons.verified_rounded : Icons.wb_sunny_outlined,
              color: allDone ? AppColors.green : AppColors.amber,
              size: 34,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                allDone
                    ? 'أحسنت! أنجزت كل تذكيرات اليوم'
                    : 'لا توجد تذكيرات قادمة اليوم',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: allDone ? AppColors.green : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final Duration diff = next.time.difference(now);
    final int hours = diff.inHours;
    final int mins = diff.inMinutes % 60;
    final String remaining = hours > 0
        ? 'بعد ${Fmt.n(hours)} ساعة و${Fmt.n(mins)} دقيقة'
        : 'بعد ${Fmt.n(diff.inMinutes)} دقيقة';

    return SoftCard(
      child: Row(
        children: <Widget>[
          KindIcon(
            kind: next.reminder.kind,
            colorIndex: next.reminder.colorIndex,
            size: 54,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'التذكير القادم',
                  style: TextStyle(fontSize: 16, color: AppColors.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  '${next.reminder.name} — ${Fmt.timeOf(next.time)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  remaining,
                  style: const TextStyle(
                    fontSize: 17,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JarCard extends StatelessWidget {
  const _JarCard({required this.taken});
  final List<DoneLog> taken;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final int thisMonth = taken
        .where(
          (DoneLog l) =>
              l.doneTime.year == now.year && l.doneTime.month == now.month,
        )
        .length;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const JarScreen()),
      ),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 260,
            child: JarView(
              tokens: taken
                  .map((DoneLog l) => JarToken(l.kind, l.colorIndex))
                  .toList(),
              dropSignal: appState.lastDropKey,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _JarStat(value: Fmt.n(taken.length), label: 'كل الإنجازات'),
              Container(width: 1.5, height: 34, color: AppColors.line),
              _JarStat(value: Fmt.n(thisMonth), label: 'هذا الشهر'),
              Container(width: 1.5, height: 34, color: AppColors.line),
              _JarStat(
                value: Fmt.n(appState.streakDays),
                label: 'أيام متتالية',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _JarStat extends StatelessWidget {
  const _JarStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 15, color: AppColors.muted),
        ),
      ],
    );
  }
}

/// بطاقة موعد واحد مع زر «تم».
class OccurrenceCard extends StatelessWidget {
  const OccurrenceCard({super.key, required this.occurrence});

  final Occurrence occurrence;

  @override
  Widget build(BuildContext context) {
    final Reminder m = occurrence.reminder;
    final bool taken = occurrence.isDone;
    final bool skipped = occurrence.isSkipped;
    final bool late_ = occurrence.isLate;

    return SoftCard(
      color: taken
          ? AppColors.greenSoft
          : (late_ ? AppColors.redSoft : Colors.white),
      borderColor: taken
          ? AppColors.green.withValues(alpha: 0.35)
          : (late_ ? AppColors.red.withValues(alpha: 0.35) : AppColors.line),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ReminderDetailScreen(reminderId: m.id!),
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Opacity(
                opacity: taken || skipped ? 0.45 : 1,
                child: KindIcon(
                  kind: m.kind,
                  colorIndex: m.colorIndex,
                  size: 56,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      m.name,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        decoration: skipped ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${m.kind.label} • ${Fmt.timeOf(occurrence.time)}',
                      style: const TextStyle(
                        fontSize: 17,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (taken)
                const Icon(
                  Icons.check_circle,
                  color: AppColors.green,
                  size: 40,
                )
              else if (skipped)
                const Icon(Icons.cancel, color: AppColors.muted, size: 36),
            ],
          ),
          if (!taken && !skipped) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: BigButton(
                    label: 'تم',
                    icon: Icons.check_rounded,
                    height: 60,
                    color: AppColors.green,
                    onPressed: () async {
                      await appState.markDone(m, occurrence.time);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('أحسنت! نزلت شارة «${m.name}» إلى الجرّة'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 60,
                  width: 64,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(64, 60),
                    ),
                    onPressed: () => appState.skipOne(m, occurrence.time),
                    child: const Icon(Icons.close, size: 28),
                  ),
                ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => appState.undoOne(m, occurrence.time),
                icon: const Icon(Icons.undo, size: 22),
                label: const Text('تراجع'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.reminder});
  final Reminder reminder;

  @override
  Widget build(BuildContext context) {
    final bool goalReached = reminder.goalReached;
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ReminderDetailScreen(reminderId: reminder.id!),
        ),
      ),
      child: Row(
        children: <Widget>[
          KindIcon(
            kind: reminder.kind,
            colorIndex: reminder.colorIndex,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  reminder.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  reminder.times.map((int t) => Fmt.time(t)).join('  •  '),
                  style: const TextStyle(fontSize: 15, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (reminder.goalCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: goalReached ? AppColors.greenSoft : const Color(0xFFEFF2FD),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${Fmt.n(reminder.completedCount)}/${Fmt.n(reminder.goalCount)}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: goalReached ? AppColors.green : AppColors.primary,
                ),
              ),
            ),
          const Icon(Icons.chevron_left, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _EmptyReminders extends StatelessWidget {
  const _EmptyReminders();

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.edit_note_rounded,
            size: 60,
            color: AppColors.primary,
          ),
          const SizedBox(height: 14),
          const Text(
            'لم تُضف أي تذكير بعد',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'اضغط «إضافة تذكير» في الأسفل لتسجيل أول تذكير وأوقاته.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
