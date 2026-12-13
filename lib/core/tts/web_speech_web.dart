/// Web: tarayıcının konuşma motorunu doğrudan kullanır.
///
/// flutter_tts'in web sürümü tek bir ortak konuşma nesnesi tutar ve yalnızca
/// "durdu" durumundayken yeni okuma başlatır. Bir okumayı durdurduktan hemen
/// sonra gelen kelimede durum henüz güncellenmediği için yeni kelime sessizce
/// atlanıyordu (kart değişiyor, ses gelmiyor ya da geride kalıyordu). Burada
/// her okuma için yeni bir nesne oluşturulur ve önce kuyruk temizlenir.
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get webSpeechAvailable => true;

web.SpeechSynthesisVoice? _voice;

web.SpeechSynthesisVoice? _englishVoice() {
  if (_voice != null) return _voice;
  final voices = web.window.speechSynthesis.getVoices().toDart;
  web.SpeechSynthesisVoice? pick(bool Function(String) test) {
    for (final v in voices) {
      if (test(v.lang.replaceAll('_', '-').toLowerCase())) return v;
    }
    return null;
  }

  // Tarayıcı ses listesini geç yükleyebilir; bulunamazsa sonraki okumada
  // yeniden denenir, o arada dil kodu yeterli olur.
  return _voice =
      pick((l) => l == 'en-us') ??
      pick((l) => l.startsWith('en-us')) ??
      pick((l) => l.startsWith('en'));
}

void webSpeak(String text, {required double rate}) {
  final synth = web.window.speechSynthesis;
  synth.cancel();
  final u = web.SpeechSynthesisUtterance(text)
    ..lang = 'en-US'
    // flutter_tts web de oranı olduğu gibi veriyordu; ses hızı aynı kalsın.
    ..rate = rate;
  final v = _englishVoice();
  if (v != null) {
    u.voice = v;
    u.lang = v.lang;
  }
  synth.speak(u);
}

void webStop() => web.window.speechSynthesis.cancel();
