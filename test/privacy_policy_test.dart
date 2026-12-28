import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhakkirni/screens/privacy_policy_screen.dart';
import 'package:dhakkirni/services/speech.dart';

void main() {
  test('Offline speech candidates are Arabic, explicit offline, and installed', () {
    final voices = <Map<String, Object?>>[
      {'name': 'network', 'locale': 'ar-IQ', 'network_required': true},
      {'name': 'unspecified', 'locale': 'ar-IQ'},
      {'name': 'not-installed', 'locale': 'ar-IQ', 'network_required': false, 'features': ['notInstalled']},
      {'name': 'english', 'locale': 'en-US', 'network_required': false},
      {'name': 'saudi-local', 'locale': 'ar-SA', 'network_required': false, 'features': <String>[]},
      {'name': 'iraqi-local', 'locale': 'ar_IQ', 'network_required': 'false', 'features': <String>[]},
      {'name': 'other-arabic', 'locale': 'ar-MA', 'network_required': false},
    ];
    expect(offlineArabicVoices(voices).map((v) => v['name']).toList(),
        <String?>['iraqi-local', 'saudi-local', 'other-arabic']);
    expect(offlineArabicVoices(null), isEmpty);
    expect(offlineArabicVoices(<Object?>[]), isEmpty);
    expect(offlineArabicVoices([{'name': 'unknown', 'locale': 'ar', 'network_required': null}]), isEmpty);
  });

  testWidgets('Bilingual local privacy policy is readable without network',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPolicyScreen()));
    expect(find.text('سياسة الخصوصية'), findsOneWidget);
    expect(find.text(privacyPolicyUrl), findsOneWidget);
    expect(find.textContaining('سياسة الخصوصية – ذكرني'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Privacy Policy – Dhakkirni'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Privacy Policy – Dhakkirni'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
