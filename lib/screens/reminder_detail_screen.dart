import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/progress_strip.dart';
import '../widgets/common.dart';
import '../widgets/jar.dart';
import '../widgets/token_art.dart';
import 'home_screen.dart';
import 'reminder_form_screen.dart';

class ReminderDetailScreen extends StatelessWidget {
  const ReminderDetailScreen({super.key, required this.reminderId});

  final int reminderId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (BuildContext context, Widget? _) {
        final Reminder? m = appState.reminderById(reminderId);
        if (m == null) {
          return const AppBackground(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(child: Text('حُذف هذا التذكير')),
            ),
          );
        }

        final List<DoneLog> logs = appState.categoryLogs
            .where((DoneLog l) => l.reminderId == reminderId && l.isDone)
            .toList()
          ..sort((DoneLog a, DoneLog b) => a.doneAt.compareTo(b.doneAt));

        final List<Occurrence> today = appState.todayOccurrences
            .where((Occurrence o) => o.reminder.id == reminderId)
            .toList();

        return AppBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Text(m.name, overflow: TextOverflow.ellipsis),
              actions: <Widget>[
                IconButton(
                  iconSize: 28,
                  tooltip: 'تعديل',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ReminderFormScreen(
                        categoryId: m.categoryId,
                        existing: m,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: <Widget>[
                  _Header(reminder: m),
                  const SizedBox(height: 18),

                  const SectionTitle('التقدّم نحو الهدف'),
                  ProgressStrip(
                    kind: m.kind,
                    colorIndex: m.colorIndex,
                    total: m.goalCount,
                    remaining: m.remainingCount,
                  ),
                  if (m.goalCount > 0) ...<Widget>[
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _Stat(
                            value: Fmt.n(m.remainingCount),
                            label: 'المتبقي',
                            color: AppColors.primary,
                          ),
                        ),
                        Expanded(
                          child: _Stat(
                            value: Fmt.n(m.completedCount),
                            label: 'المنجز',
                            color: AppColors.green,
                          ),
                        ),
                        Expanded(
                          child: _Stat(
                            value: Fmt.n(m.goalCount),
                            label: 'الهدف',
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _extendDialog(context, m),
                      icon: const Icon(Icons.flag_outlined, size: 26),
                      label: const Text('زيادة الهدف'),
                    ),
                  ],

                  const SectionTitle('مواعيد اليوم'),
                  if (today.isEmpty)
                    const SoftCard(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'لا يوجد موعد لهذا التذكير اليوم.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 18, color: AppColors.muted),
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

                  const SectionTitle('ما أنجزته من هذا التذكير'),
                  SoftCard(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    child: Column(
                      children: <Widget>[
                        SizedBox(
                          height: 230,
                          child: JarView(
                            tokens: logs
                                .map(
                                  (DoneLog l) =>
                                      JarToken(l.kind, l.colorIndex),
                                )
                                .toList(),
                            dropSignal: appState.lastDropKey,
                            emptyText:
                                'لم تُنجز هذا التذكير بعد.\nكل إنجاز ينزل هنا كشارة.',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'مجموع مرات الإنجاز: ${Fmt.n(logs.length)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SectionTitle('التفاصيل'),
                  SoftCard(
                    child: Column(
                      children: <Widget>[
                        _DetailRow(
                          icon: Icons.schedule,
                          label: 'الأوقات',
                          value: m.times
                              .map((int t) => Fmt.time(t))
                              .join('  •  '),
                        ),
                        _DetailRow(
                          icon: m.kind.icon,
                          label: 'النوع',
                          value: m.kind.label,
                        ),
                        _DetailRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'البداية',
                          value: Fmt.date(m.start),
                        ),
                        _DetailRow(
                          icon: Icons.event_available_outlined,
                          label: 'المدة',
                          value: m.durationDays == 0
                              ? 'مستمر'
                              : '${Fmt.n(m.durationDays)} يوم — ينتهي ${Fmt.date(m.endDate!)}',
                        ),
                        _DetailRow(
                          icon: Icons.view_week_outlined,
                          label: 'الأيام',
                          value: _weekdaysText(m.weekdaysMask),
                        ),
                        _DetailRow(
                          icon: m.alarmMode
                              ? Icons.notifications_active
                              : Icons.notifications_none,
                          label: 'التنبيه',
                          value: m.alarmMode
                              ? 'منبه قوي بصوت مستمر'
                              : 'إشعار هادئ',
                        ),
                        if (m.notes.isNotEmpty)
                          _DetailRow(
                            icon: Icons.sticky_note_2_outlined,
                            label: 'ملاحظات',
                            value: m.notes,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _weekdaysText(int mask) {
  if (mask == 127) return 'كل الأيام';
  final List<String> names = <String>[];
  for (int i = 0; i < 7; i++) {
    if ((mask & (1 << i)) != 0) names.add(Fmt.weekdayNames[i + 1]);
  }
  return names.isEmpty ? '—' : names.join('، ');
}

Future<void> _extendDialog(BuildContext context, Reminder m) async {
  int amount = 10;
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setState) => AlertDialog(
        title: const Text('زيادة الهدف'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'الهدف الحالي: ${Fmt.n(m.goalCount)} مرة (المتبقي ${Fmt.n(m.remainingCount)})',
              style: const TextStyle(fontSize: 18, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            NumberStepper(
              value: amount,
              min: 1,
              max: 500,
              step: 1,
              suffix: 'مرة',
              onChanged: (num v) => setState(() => amount = v.toInt()),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: <int>[10, 20, 30, 60]
                  .map(
                    (int v) => ActionChip(
                      label: Text(Fmt.n(v), style: const TextStyle(fontSize: 17)),
                      onPressed: () => setState(() => amount = v),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 52)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إضافة'),
          ),
        ],
      ),
    ),
  );
  if (ok == true) await appState.extendGoal(m, amount);
}

class _Header extends StatelessWidget {
  const _Header({required this.reminder});
  final Reminder reminder;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      child: Row(
        children: <Widget>[
          KindIcon(
            kind: reminder.kind,
            colorIndex: reminder.colorIndex,
            size: 82,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  reminder.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${reminder.kind.label} • ${Fmt.n(reminder.times.length)} مرة باليوم',
                  style: const TextStyle(fontSize: 17, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: color,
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 24, color: AppColors.primary),
          const SizedBox(width: 12),
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: const TextStyle(fontSize: 17, color: AppColors.muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
