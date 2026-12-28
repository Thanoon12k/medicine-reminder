import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/token_art.dart';

class ReminderFormScreen extends StatefulWidget {
  const ReminderFormScreen({super.key, required this.categoryId, this.existing});

  final int categoryId;
  final Reminder? existing;

  @override
  State<ReminderFormScreen> createState() => _ReminderFormScreenState();
}

class _ReminderFormScreenState extends State<ReminderFormScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _notes = TextEditingController(
    text: widget.existing?.notes ?? '',
  );

  late ReminderKind _kind = widget.existing?.kind ?? ReminderKind.task;
  late int _colorIndex =
      widget.existing?.colorIndex ??
      (appState.currentReminders.length % kTokenColors.length);
  late int _goalCount = widget.existing?.goalCount ?? 0;
  late DateTime _start = widget.existing?.start ?? DateTime.now();
  late int _durationDays = widget.existing?.durationDays ?? 0;
  late final List<int> _times = List<int>.from(
    widget.existing?.times ?? <int>[480],
  );
  late int _weekdays = widget.existing?.weekdaysMask ?? 127;
  late bool _alarm = widget.existing?.alarmMode ?? appState.defaultAlarmMode;

  static const List<int> _durations = <int>[0, 3, 5, 7, 10, 14, 30, 90];

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _isEdit => widget.existing != null;

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.isEmpty) {
      _snack('اكتب عنوان التذكير أولاً');
      return;
    }
    if (_times.isEmpty) {
      _snack('أضف وقتاً واحداً على الأقل');
      return;
    }
    if (_weekdays == 0) {
      _snack('اختر يوماً واحداً على الأقل من أيام الأسبوع');
      return;
    }

    final List<int> times = List<int>.from(_times)..sort();

    int remaining;
    if (_isEdit) {
      final int oldTotal = widget.existing!.goalCount;
      final int oldRemaining = widget.existing!.remainingCount;
      remaining = _goalCount == oldTotal
          ? oldRemaining
          : (oldRemaining + (_goalCount - oldTotal));
      if (remaining < 0) remaining = 0;
      if (remaining > _goalCount) remaining = _goalCount;
    } else {
      remaining = _goalCount;
    }

    final Reminder reminder = Reminder(
      id: widget.existing?.id,
      categoryId: widget.categoryId,
      name: name,
      kind: _kind,
      colorIndex: _colorIndex,
      goalCount: _goalCount,
      remainingCount: remaining,
      startDate: Fmt.storeDate(_start),
      durationDays: _durationDays,
      times: times,
      weekdaysMask: _weekdays,
      alarmMode: _alarm,
      notes: _notes.text.trim(),
      active: widget.existing?.active ?? true,
      createdAt: widget.existing?.createdAt,
    );

    await appState.saveReminder(reminder);
    if (mounted) Navigator.pop(context);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(_isEdit ? 'تعديل التذكير' : 'تذكير جديد')),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: <Widget>[
              _preview(),
              const SizedBox(height: 18),

              const SectionTitle('عنوان التذكير'),
              TextField(
                controller: _name,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(
                  hintText: 'مثال: الاتصال بأبي',
                  prefixIcon: Icon(Icons.edit_outlined),
                ),
              ),

              const SectionTitle('نوع التذكير'),
              _kindPicker(),

              const SectionTitle('اللون'),
              _colorPicker(),

              const SectionTitle('أوقات التذكير'),
              _timesEditor(),

              const SectionTitle('أيام الأسبوع'),
              _weekdayPicker(),

              const SectionTitle('مدة التذكير'),
              _durationPicker(),

              const SectionTitle('الهدف (اختياري)'),
              SoftCard(
                child: Column(
                  children: <Widget>[
                    const Text(
                      'كم مرة تريد إنجاز هذا التذكير؟ سيظهر شريط التقدّم وتمتلئ خانة كلما ضغطت «تم».',
                      style: TextStyle(fontSize: 16, color: AppColors.muted),
                    ),
                    const SizedBox(height: 12),
                    NumberStepper(
                      value: _goalCount,
                      min: 0,
                      max: 500,
                      step: 1,
                      suffix: _goalCount == 0 ? 'بدون هدف' : 'مرة',
                      onChanged: (num v) =>
                          setState(() => _goalCount = v.toInt()),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: <int>[10, 20, 30, 60]
                          .map(
                            (int v) => ActionChip(
                              label: Text(
                                Fmt.n(v),
                                style: const TextStyle(fontSize: 17),
                              ),
                              onPressed: () => setState(() => _goalCount = v),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),

              const SectionTitle('نوع التنبيه'),
              _alarmPicker(),

              const SectionTitle('ملاحظات (اختياري)'),
              TextField(
                controller: _notes,
                maxLines: 3,
                style: const TextStyle(fontSize: 18),
                decoration: const InputDecoration(
                  hintText: 'مثال: لا تنسَ قائمة المشتريات',
                ),
              ),

              const SizedBox(height: 26),
              BigButton(
                label: 'حفظ التذكير',
                icon: Icons.save_outlined,
                onPressed: _save,
              ),
              if (_isEdit) ...<Widget>[
                const SizedBox(height: 12),
                BigButton(
                  label: 'حذف التذكير',
                  icon: Icons.delete_outline,
                  color: AppColors.redSoft,
                  textColor: AppColors.red,
                  height: 60,
                  onPressed: () async {
                    final bool ok = await confirmAr(
                      context,
                      title: 'حذف التذكير',
                      message:
                          'سيُحذف «${widget.existing!.name}» من التذكيرات. '
                          'ستبقى الشارات التي جمعتها داخل جرّة الإنجاز.',
                      yes: 'حذف',
                      danger: true,
                    );
                    if (!ok || !mounted) return;
                    final NavigatorState nav = Navigator.of(context);
                    await appState.deleteReminder(widget.existing!.id!);
                    if (!mounted) return;
                    nav.pop(); // نغلق نموذج التعديل
                    nav.pop(); // ثم شاشة تفاصيل التذكير المحذوف
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
      child: Row(
        children: <Widget>[
          KindIcon(kind: _kind, colorIndex: _colorIndex, size: 74),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _name.text.trim().isEmpty ? 'تذكير جديد' : _name.text.trim(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_kind.label} • ${Fmt.n(_times.length)} مرة باليوم',
                  style: const TextStyle(fontSize: 16, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kindPicker() {
    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: ReminderKind.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (BuildContext context, int i) {
          final ReminderKind f = ReminderKind.values[i];
          return SizedBox(
            width: 108,
            child: ChoiceCard(
              selected: _kind == f,
              padding: const EdgeInsets.symmetric(vertical: 10),
              onTap: () => setState(() => _kind = f),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  KindIcon(kind: f, colorIndex: _colorIndex, size: 52),
                  const SizedBox(height: 6),
                  Text(
                    f.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _colorPicker() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List<Widget>.generate(kTokenColors.length, (int i) {
        final bool sel = i == _colorIndex;
        return GestureDetector(
          onTap: () => setState(() => _colorIndex = i),
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.white,
              border: Border.all(
                color: sel ? AppColors.primary : AppColors.line,
                width: sel ? 3 : 1.6,
              ),
            ),
            padding: const EdgeInsets.all(4),
            child: KindIcon(kind: _kind, colorIndex: i, size: 40),
          ),
        );
      }),
    );
  }

  Widget _timesEditor() {
    final List<int> sorted = List<int>.from(_times)..sort();
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ...sorted.map(
            (int t) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.alarm,
                    color: AppColors.primary,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final int? picked = await pickTimeAr(context, t);
                        if (picked == null) return;
                        setState(() {
                          _times.remove(t);
                          if (!_times.contains(picked)) _times.add(picked);
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          Fmt.time(t),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    iconSize: 28,
                    color: AppColors.red,
                    onPressed: _times.length <= 1
                        ? null
                        : () => setState(() => _times.remove(t)),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () async {
              final int suggestion = sorted.isEmpty
                  ? 480
                  : ((sorted.last + 360) % (24 * 60));
              final int? picked = await pickTimeAr(context, suggestion);
              if (picked == null) return;
              if (_times.contains(picked)) {
                _snack('هذا الوقت مضاف من قبل');
                return;
              }
              setState(() => _times.add(picked));
            },
            icon: const Icon(Icons.add_alarm, size: 26),
            label: const Text('إضافة وقت'),
          ),
        ],
      ),
    );
  }

  Widget _weekdayPicker() {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List<Widget>.generate(7, (int i) {
              final int weekday = i + 1;
              final bool on = (_weekdays & (1 << i)) != 0;
              return GestureDetector(
                onTap: () => setState(() => _weekdays ^= (1 << i)),
                child: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? AppColors.primary : const Color(0xFFF1F4FD),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    Fmt.weekdayShort[weekday],
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: on ? Colors.white : AppColors.muted,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() => _weekdays = 127),
            child: const Text('كل أيام الأسبوع'),
          ),
        ],
      ),
    );
  }

  Widget _durationPicker() {
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.event, color: AppColors.primary, size: 26),
              const SizedBox(width: 12),
              const Text('يبدأ من', style: TextStyle(fontSize: 18)),
              const Spacer(),
              TextButton(
                onPressed: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: _start,
                    firstDate: DateTime.now().subtract(
                      const Duration(days: 365),
                    ),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
                    locale: const Locale('ar'),
                  );
                  if (picked != null) setState(() => _start = picked);
                },
                child: Text(
                  Fmt.date(_start),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('المدة', style: TextStyle(fontSize: 18)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _durations.map((int d) {
              final bool sel = _durationDays == d;
              return ChoiceCard(
                selected: sel,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                onTap: () => setState(() => _durationDays = d),
                child: Text(
                  d == 0 ? 'مستمر' : '${Fmt.n(d)} يوم',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );
            }).toList(),
          ),
          if (_durationDays > 0) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'ينتهي في ${Fmt.date(_start.add(Duration(days: _durationDays - 1)))}',
              style: const TextStyle(fontSize: 16, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _alarmPicker() {
    return Row(
      children: <Widget>[
        Expanded(
          child: ChoiceCard(
            selected: _alarm,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            onTap: () => setState(() => _alarm = true),
            child: const Column(
              children: <Widget>[
                Icon(Icons.notifications_active, size: 34, color: AppColors.red),
                SizedBox(height: 8),
                Text(
                  'منبه قوي',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'صوت مستمر وشاشة كاملة',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ChoiceCard(
            selected: !_alarm,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            onTap: () => setState(() => _alarm = false),
            child: const Column(
              children: <Widget>[
                Icon(
                  Icons.notifications_none,
                  size: 34,
                  color: AppColors.primary,
                ),
                SizedBox(height: 8),
                Text(
                  'إشعار هادئ',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'صوت قصير مرة واحدة',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
