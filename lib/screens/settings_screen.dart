import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../services/alarm_audio.dart';
import '../services/notifications.dart';
import '../services/speech.dart';
import '../widgets/common.dart';
import 'lists_screen.dart';
import 'privacy_policy_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notifsOn = true;
  bool _exactOn = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final bool n = await NotificationService.notificationsEnabled();
    final bool e = await NotificationService.exactAlarmsAllowed();
    if (!mounted) return;
    setState(() {
      _notifsOn = n;
      _exactOn = e;
    });
  }

  Future<void> _changeVoice(bool enabled) async {
    if (!enabled) {
      await appState.setVoiceEnabled(false);
      await Speech.stop();
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تفعيل النطق المحلي؟'),
        content: const Text(
          'إذا وافقت، سيمرر ذكرني اسم القائمة وعنوان التذكير إلى محرك تحويل النص إلى كلام في جهازك لقراءتهما. '
          'يختار التطبيق الصوت العربي المحلي المثبّت والذي لا يتطلب اتصالاً بحسب معلومات المحرك. '
          'يمكنك إيقاف النطق في أي وقت. تبقى نغمة المنبه العادية تعمل حتى دون النطق.',
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('أوافق وأفعّل')),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await appState.setVoiceEnabled(true, consent: true);
      await Speech.recheck();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (BuildContext context, Widget? _) => AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('الإعدادات')),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: <Widget>[
                if (!_notifsOn || !_exactOn)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SoftCard(
                      color: AppColors.amberSoft,
                      borderColor: AppColors.amber.withValues(alpha: 0.4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Row(
                            children: <Widget>[
                              Icon(
                                Icons.warning_amber_rounded,
                                color: AppColors.amber,
                                size: 30,
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'التنبيهات غير مفعّلة بالكامل',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'بدون هذه الأذونات قد لا يرن المنبه في وقته.',
                            style: TextStyle(
                              fontSize: 17,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          BigButton(
                            label: 'تفعيل الأذونات',
                            icon: Icons.lock_open,
                            height: 60,
                            color: AppColors.amber,
                            onPressed: () async {
                              await NotificationService.requestPermissions();
                              await appState.reschedule();
                              await _check();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                // Make schedule failures visible rather than reporting a
                // successful audio test while every future alarm was rejected.
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'حالة المواعيد المجدولة',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'عدد التنبيهات المجدولة: ${NotificationService.lastScheduledCount}',
                      ),
                      if (NotificationService.lastScheduleError != null) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          NotificationService.lastScheduleError!,
                          style: const TextStyle(color: AppColors.red),
                        ),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final bool success =
                              await NotificationService.scheduleRebootTest();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                success
                                    ? 'تم ضبط اختبار بعد 3 دقائق. أعد تشغيل الهاتف ولا تفتح التطبيق.'
                                    : 'فشل ضبط الاختبار؛ تحقق من الصلاحيات.',
                              ),
                            ),
                          );
                          await _check();
                        },
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('اختبار المنبه بعد إعادة التشغيل'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                const SectionTitle('التنبيه'),
                SoftCard(
                  child: Column(
                    children: <Widget>[
                      _SwitchRow(
                        icon: Icons.notifications_active_outlined,
                        title: 'المنبه القوي افتراضياً',
                        subtitle: 'صوت مستمر وشاشة كاملة عند إضافة تذكير جديد',
                        value: appState.defaultAlarmMode,
                        onChanged: appState.setDefaultAlarmMode,
                      ),
                      const Divider(height: 26),
                      const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          'مدة التأجيل',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <int>[5, 10, 15, 30].map((int v) {
                          final bool sel = appState.snoozeMinutes == v;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: ChoiceCard(
                                selected: sel,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                onTap: () => appState.setSnoozeMinutes(v),
                                child: Center(
                                  child: Text(
                                    Fmt.n(v),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                // نشغّل النغمة فعلياً كما ستُسمع عند الموعد،
                                // ثم نوقفها بعد ست ثوانٍ.
                                await AlarmAudio.start();
                                await NotificationService.showTest(alarm: true);
                                await Future<void>.delayed(
                                  const Duration(seconds: 6),
                                );
                                await AlarmAudio.stop();
                              },
                              icon: const Icon(Icons.volume_up, size: 24),
                              label: const Text(
                                'تجربة المنبه',
                                style: TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  NotificationService.showTest(alarm: false),
                              icon: const Icon(
                                Icons.notifications_none,
                                size: 24,
                              ),
                              label: const Text(
                                'تجربة الإشعار',
                                style: TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SectionTitle('النطق الصوتي'),
                SoftCard(
                  child: Column(
                    children: <Widget>[
                      _SwitchRow(
                        icon: Icons.record_voice_over_outlined,
                        title: 'نطق عنوان التذكير',
                        subtitle: 'اختياري: يُقرأ اسم القائمة وعنوان التذكير بمحرك النطق المحلي في جهازك',
                        value: appState.voiceEnabled,
                        onChanged: _changeVoice,
                      ),
                      const Divider(height: 26),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Speech.ready
                                ? Icons.check_circle
                                : Icons.info_outline,
                            size: 26,
                            color: Speech.ready
                                ? AppColors.green
                                : AppColors.amber,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              Speech.status,
                              style: const TextStyle(
                                fontSize: 16,
                                color: AppColors.muted,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: appState.voiceEnabled
                                  ? () => Speech.say('تذكير، الاتصال بأبي')
                                  : null,
                              icon: const Icon(Icons.campaign_outlined, size: 24),
                              label: const Text(
                                'تجربة النطق',
                                style: TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await Speech.recheck();
                                if (context.mounted) setState(() {});
                              },
                              icon: const Icon(Icons.refresh, size: 24),
                              label: const Text(
                                'إعادة الفحص',
                                style: TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!Speech.ready) ...<Widget>[
                        const SizedBox(height: 12),
                        const Text(
                          'لتفعيل النطق: إعدادات الهاتف ← اللغات والإدخال ← '
                          'إخراج النص المنطوق ← ثبّت اللغة العربية.\n'
                          'بدونه يبقى صوت المنبه المسجّل داخل التطبيق يعمل كالمعتاد.',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.muted,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SectionTitle('العرض'),
                SoftCard(
                  child: Column(
                    children: <Widget>[
                      const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          'حجم الخط',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          for (final MapEntry<String, double> item
                              in const <String, double>{
                                'عادي': 1.0,
                                'كبير': 1.15,
                                'أكبر': 1.3,
                              }.entries)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: ChoiceCard(
                                  selected:
                                      (appState.textScale - item.value).abs() <
                                      0.01,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  onTap: () =>
                                      appState.setTextScale(item.value),
                                  child: Center(
                                    child: Text(
                                      item.key,
                                      style: TextStyle(
                                        fontSize: 17 * item.value,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SectionTitle('القوائم'),
                SoftCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const ListsScreen(),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.list_alt_rounded,
                        size: 30,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'إدارة القوائم (${Fmt.n(appState.categories.length)})',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_left, color: AppColors.muted),
                    ],
                  ),
                ),

                const SectionTitle('عن التطبيق'),
                SoftCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
                  ),
                  child: const Row(
                    children: <Widget>[
                      Icon(Icons.privacy_tip_outlined, size: 30, color: AppColors.primary),
                      SizedBox(width: 14),
                      Expanded(child: Text('سياسة الخصوصية | Privacy Policy', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                      Icon(Icons.chevron_left, color: AppColors.muted),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const SoftCard(
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 30,
                        color: AppColors.green,
                      ),
                      SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'التذكيرات تعمل بدون إنترنت.\n'
                          'البيانات محفوظة محلياً، وقد تستخدم خدمات الجهاز للنطق والنسخ الاحتياطي وفق إعداداتك.',
                          style: TextStyle(fontSize: 17, height: 1.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 28, color: AppColors.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
