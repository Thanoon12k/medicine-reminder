import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const privacyPolicyUrl =
    'https://thanoon12k.github.io/medicine-reminder/privacy-policy.html';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _privacyChannel = MethodChannel('dhakkirni/privacy');

  Future<void> _open(BuildContext context) async {
    var opened = false;
    try {
      opened = await _privacyChannel.invokeMethod<bool>('openPolicy') ?? false;
    } on PlatformException {
      opened = false;
    } on MissingPluginException {
      opened = false;
    }
    if (!opened && context.mounted) {
      await Clipboard.setData(const ClipboardData(text: privacyPolicyUrl));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم نسخ رابط السياسة')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('سياسة الخصوصية')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          FilledButton.icon(
            onPressed: () => _open(context),
            icon: const Icon(Icons.open_in_new),
            label: const Text('فتح سياسة الخصوصية في المتصفح'),
          ),
          const SizedBox(height: 12),
          const SelectableText(privacyPolicyUrl, textDirection: TextDirection.ltr),
          const SizedBox(height: 18),
          const Directionality(
            textDirection: TextDirection.rtl,
            child: SelectableText(_ar, style: TextStyle(fontSize: 17, height: 1.6)),
          ),
          const Divider(height: 40),
          const Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(_en, style: TextStyle(fontSize: 16, height: 1.6)),
          ),
        ],
      ),
    ),
  );

  static const _ar = '''
سياسة الخصوصية – ذكرني
آخر تحديث: 28 ديسمبر 2026

ذكرني تطبيق تذكيرات ومهام يومية. الحزمة com.thahabi.dhakkirni.

البيانات: يخزّن التطبيق التذكيرات والملاحظات والقوائم والمواعيد وسجل الإنجاز والإعدادات في قاعدة محلية على الجهاز. لا يستلم المطوّر هذه البيانات ولا يبيعها أو يرسلها إلى خادم. لا يوجد تسجيل دخول أو إعلانات أو تتبع أو إذن إنترنت خاص بالتطبيق.

الأذونات: الإشعارات والمنبهات الدقيقة وملء الشاشة والاهتزاز وإيقاظ الجهاز واستقبال اكتمال الإقلاع، لكي تعمل التذكيرات.

النطق اختياري: بعد موافقتك، يمرّر التطبيق اسم القائمة وعنوان التذكير إلى محرك تحويل النص إلى كلام المثبّت في جهازك، ويحاول اختيار صوت عربي محلي مثبت يعلن المحرك أنه لا يحتاج إلى اتصال. لخدمة الجهاز ممارسات خصوصية مستقلة. يمكنك إيقاف النطق من الإعدادات دون التأثير في نغمة المنبه المرفقة.

الاحتفاظ والحذف: احذف التذكيرات أو القوائم داخل التطبيق، أو امسح مساحة التخزين أو ألغِ تثبيته لحذف قاعدة البيانات المحلية. قد يحتفظ أندرويد بنسخة احتياطية أو يستعيد البيانات بحسب إعدادات جهازك وحسابك، بشكل مستقل عن المطوّر.

الأطفال: لا يجمع المطوّر معلومات شخصية من أي شخص، بمن فيهم الأطفال.

التواصل: ذنون يونس محمد – engthanoon1@gmail.com. تُنشر السياسة المحدثة في الرابط أعلاه.
''';

  static const _en = '''
Privacy Policy – Dhakkirni
Last updated: 28 December 2026

Dhakkirni is a daily reminder and task app (com.thahabi.dhakkirni).

Data: reminders, notes, lists, scheduled times, completion history and settings are held in a local database on your device. The developer does not receive or sell this data, or send it to a developer server. No account, advertisements, tracking or app Internet permission.

Permissions: notifications, precise alarms, full-screen alerts, vibration, wake lock and boot completion are used for reminders.

Optional speech: with your consent, the app passes the list name and reminder title to your installed device text-to-speech engine, selecting an installed Arabic voice that the engine declares does not require a network connection. Device services have independent privacy practices. Turn speech off in Settings without affecting the bundled alarm tone.

Retention and deletion: delete reminders or lists, clear app storage or uninstall to remove the local database. Android may retain or restore backups through your device/account settings independently of the developer.

Children: the developer does not collect personal information from anyone, including children.

Contact: Thanoon Younus Mohammed – engthanoon1@gmail.com. Updated policy versions are published at the link above.
''';
}
