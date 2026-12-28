import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// The Android TTS plugin exposes the selected engine's declared voice metadata.
/// Never use a voice that is unknown, not installed, non-Arabic, or network-required.
List<Map<String, String>> offlineArabicVoices(dynamic raw) {
  if (raw is! List) return <Map<String, String>>[];
  const preferred = <String>['ar-IQ', 'ar-SA', 'ar-EG', 'ar-AE', 'ar-JO', 'ar'];
  final candidates = <Map<String, String>>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final name = item['name'];
    final locale = item['locale'];
    final network = item['network_required'];
    final features = item['features'];
    if (name is! String || name.isEmpty || locale is! String) continue;
    final normalized = locale.replaceAll('_', '-').toLowerCase();
    if (normalized != 'ar' && !normalized.startsWith('ar-')) continue;
    if (network != false && network != 'false') continue;
    if (features.toString().toLowerCase().contains('notinstalled')) continue;
    candidates.add(<String, String>{'name': name, 'locale': locale});
  }
  int rank(String locale) {
    final index = preferred.indexWhere(
      (code) => code.toLowerCase() == locale.replaceAll('_', '-').toLowerCase(),
    );
    return index < 0 ? preferred.length : index;
  }
  candidates.sort((a, b) => rank(a['locale']!).compareTo(rank(b['locale']!)));
  return candidates;
}

class Speech {
  Speech._();
  static final FlutterTts _tts = FlutterTts();
  static bool ready = false;
  static String? language;
  static String status = 'لم يُفحص بعد';
  static bool _initialised = false;

  /// Choose and explicitly activate an installed voice whose engine declares
  /// that no network connection is required. No cloud or default-voice fallback.
  static Future<bool> _selectOfflineVoice() async {
    for (final voice in offlineArabicVoices(await _tts.getVoices)) {
      try {
        if (await _tts.isLanguageInstalled(voice['locale']!) != true) continue;
        final selected = await _tts.setVoice(voice);
        if (selected != 1 && selected != true) continue;
        language = voice['locale'];
        return true;
      } catch (_) {
        // Try another declared local voice. Otherwise retain the alarm tone.
      }
    }
    return false;
  }

  static Future<void> init() async {
    if (_initialised) return;
    _initialised = true;
    try {
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      ready = await _selectOfflineVoice();
      status = ready
          ? 'النطق العربي المحلي جاهز ($language)'
          : 'لا يوجد صوت عربي محلي مثبّت ومؤكد.\nسيُستعمل صوت المنبه المرفق فقط.';
    } catch (e) {
      ready = false;
      status = 'محرك النطق المحلي غير متاح على هذا الجهاز.';
      debugPrint('تعذّرت تهيئة النطق: $e');
    }
  }

  static Future<void> recheck() async {
    _initialised = false;
    ready = false;
    language = null;
    await init();
  }

  static Future<void> say(String text) async {
    if (!ready) return;
    try {
      await _tts.stop();
      // Recheck engine metadata in case the user changed their installed voices.
      if (!await _selectOfflineVoice()) {
        ready = false;
        language = null;
        status = 'لا يوجد صوت عربي محلي مثبّت ومؤكد.';
        return;
      }
      await _tts.speak(text, focus: true);
    } catch (e) {
      ready = false;
      language = null;
      status = 'تعذّر تشغيل النطق المحلي.';
      debugPrint('تعذّر النطق: $e');
    }
  }

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
