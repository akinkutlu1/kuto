/// Uygulamanın tek İngilizce seslendiricisi.
///
/// Sorun: sayfalar dili yalnızca açılışta bir kez `setLanguage('en-US')` ile
/// ayarlıyordu. Android'de konuşma motoru o anda henüz hazır olmadığında bu
/// ayar sessizce yok sayılıyor ve telefon varsayılan dilinde (Türkçe) okuyordu.
/// Çözüm: her okumadan hemen önce dili ayarla ve bir kez İngilizce bir ses seç.
library;

import 'package:flutter_tts/flutter_tts.dart';

import 'web_speech.dart' if (dart.library.js_interop) 'web_speech_web.dart';

class EnglishTts {
  EnglishTts._();
  static final EnglishTts instance = EnglishTts._();

  final FlutterTts _tts = FlutterTts();
  String? _language; // seçilen İngilizce dil kodu
  Map<String, String>? _voice; // seçilen İngilizce ses (varsa)
  bool _resolved = false;
  int _attempts = 0;

  /// Cihazda bulunan İngilizce dili ve sesi belirler. Tarayıcılar ses listesini
  /// sayfa açıldıktan sonra yüklediği için liste boşsa sonraki okumalarda
  /// (en fazla 5 kez) yeniden dener.
  Future<void> _resolve() async {
    if (_resolved) return;
    _attempts++;
    _language = null;
    for (final lang in const ['en-US', 'en-GB', 'en']) {
      try {
        final ok = await _tts.isLanguageAvailable(lang);
        if (ok == true) {
          _language = lang;
          break;
        }
      } catch (_) {}
    }
    _language ??= 'en-US';
    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        Map<String, String>? pick(bool Function(String) test) {
          for (final v in voices) {
            if (v is! Map) continue;
            final locale = '${v['locale'] ?? ''}'
                .replaceAll('_', '-')
                .toLowerCase();
            final name = '${v['name'] ?? ''}';
            if (name.isNotEmpty && test(locale))
              return {'name': name, 'locale': '${v['locale']}'};
          }
          return null;
        }

        final want = _language!.toLowerCase();
        _voice =
            pick((l) => l == want) ??
            pick((l) => l.startsWith('en-us')) ??
            pick((l) => l.startsWith('en'));
      }
    } catch (_) {}
    _resolved = _voice != null || _attempts >= 5;
  }

  /// [text]'i İngilizce okur. [rate]: 0.0–1.0 (fiil üç hâli için biraz yavaş).
  Future<void> speak(String text, {double rate = 0.45}) async {
    final t = text.trim();
    if (t.isEmpty) return;
    if (webSpeechAvailable) {
      try {
        webSpeak(t, rate: rate);
      } catch (_) {}
      return;
    }
    try {
      await _resolve();
      await _tts.stop();
      await _tts.setLanguage(_language!);
      if (_voice != null) {
        try {
          await _tts.setVoice(_voice!);
        } catch (_) {}
      }
      await _tts.setSpeechRate(rate);
      await _tts.speak(t);
    } catch (_) {}
  }

  Future<void> stop() async {
    if (webSpeechAvailable) {
      try {
        webStop();
      } catch (_) {}
      return;
    }
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
