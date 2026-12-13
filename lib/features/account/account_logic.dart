/// Hesabım sayfasının saf mantığı: Kuto profil çıkartmaları, baş harfler ve
/// şifre doğrulama. Flutter/Firebase bağımsızdır; birim testlerle doğrulanır.
library;

import '../../core/mascot/kuto_look.dart';

/// Profil çıkartması: renkli zeminde farklı kılıkta Kuto.
class Sticker {
  final String id;
  final String name;
  final int colorA; // degrade başlangıcı (ARGB)
  final int colorB; // degrade bitişi (ARGB)
  final KutoLook look;
  const Sticker(this.id, this.name, this.colorA, this.colorB, this.look);
}

typedef _A = KutoAccessory;

/// Profil resmi olarak seçilebilen Kuto çıkartmaları.
const kStickers = <Sticker>[
  Sticker('kuto', 'Kuto', 0xFF9575CD, 0xFF3F51B5, KutoLook()),
  Sticker(
    'kuto_happy',
    'Neşeli',
    0xFFFFB74D,
    0xFFF4511E,
    KutoLook(mood: KutoMood.happy, decor: KutoDecor.sparkles),
  ),
  Sticker(
    'kuto_wink',
    'Göz Kırpan',
    0xFFF48FB1,
    0xFFAD1457,
    KutoLook(eyes: KutoEyes.wink, tilt: -0.08),
  ),
  Sticker(
    'kuto_wow',
    'Şaşkın',
    0xFF80CBC4,
    0xFF00897B,
    KutoLook(eyes: KutoEyes.surprised, beakOpen: true),
  ),
  Sticker(
    'kuto_love',
    'Sevimli',
    0xFFFFAB91,
    0xFFEC407A,
    KutoLook(mood: KutoMood.happy, decor: KutoDecor.hearts, tilt: 0.08),
  ),
  Sticker(
    'kuto_grad',
    'Mezun',
    0xFF90CAF9,
    0xFF1565C0,
    KutoLook(accessories: {_A.gradCap}),
  ),
  Sticker(
    'kuto_nerd',
    'Kitap Kurdu',
    0xFFCE93D8,
    0xFF6A1B9A,
    KutoLook(accessories: {_A.roundGlasses}),
  ),
  Sticker(
    'kuto_cool',
    'Havalı',
    0xFFFFD54F,
    0xFFFF6F00,
    KutoLook(accessories: {_A.sunglasses}, tilt: -0.06),
  ),
  Sticker(
    'kuto_king',
    'Kral',
    0xFFB39DDB,
    0xFF4527A0,
    KutoLook(accessories: {_A.crown}, decor: KutoDecor.sparkles),
  ),
  Sticker(
    'kuto_pirate',
    'Korsan',
    0xFF4DD0E1,
    0xFF00838F,
    KutoLook(accessories: {_A.bandana, _A.eyePatch}),
  ),
  Sticker(
    'kuto_party',
    'Parti',
    0xFFF06292,
    0xFF7B1FA2,
    KutoLook(
      mood: KutoMood.happy,
      accessories: {_A.partyHat},
      decor: KutoDecor.confetti,
    ),
  ),
  Sticker(
    'kuto_music',
    'Müzisyen',
    0xFFA5D6A7,
    0xFF2E7D32,
    KutoLook(
      eyes: KutoEyes.closed,
      accessories: {_A.headphones},
      decor: KutoDecor.notes,
      tilt: 0.1,
    ),
  ),
  Sticker(
    'kuto_winter',
    'Kışçı',
    0xFFB3E5FC,
    0xFF0277BD,
    KutoLook(accessories: {_A.beanie, _A.scarf}, decor: KutoDecor.snow),
  ),
  Sticker(
    'kuto_wizard',
    'Büyücü',
    0xFF7E57C2,
    0xFF1A237E,
    KutoLook(accessories: {_A.wizardHat}, decor: KutoDecor.sparkles),
  ),
  Sticker(
    'kuto_chef',
    'Şef',
    0xFFFFCCBC,
    0xFFE64A19,
    KutoLook(mood: KutoMood.happy, accessories: {_A.chefHat}),
  ),
  Sticker(
    'kuto_flower',
    'Baharcı',
    0xFFC5E1A5,
    0xFF558B2F,
    KutoLook(accessories: {_A.flower}, tilt: 0.06),
  ),
  Sticker(
    'kuto_ninja',
    'Ninja',
    0xFF90A4AE,
    0xFF263238,
    KutoLook(accessories: {_A.headband}),
  ),
  Sticker(
    'kuto_sleepy',
    'Uykucu',
    0xFF5C6BC0,
    0xFF1A237E,
    KutoLook(
      mood: KutoMood.sleep,
      accessories: {_A.nightcap},
      decor: KutoDecor.night,
      tilt: 0.1,
    ),
  ),
  Sticker(
    'kuto_star',
    'Şampiyon',
    0xFFFFE082,
    0xFFFFA000,
    KutoLook(
      mood: KutoMood.happy,
      accessories: {_A.medal},
      decor: KutoDecor.confetti,
    ),
  ),
  Sticker(
    'kuto_sad',
    'Hüzünlü',
    0xFFB0BEC5,
    0xFF546E7A,
    KutoLook(mood: KutoMood.sad, accessories: {_A.tear}),
  ),
];

/// Eski emoji çıkartmalarını seçmiş kullanıcılar benzer bir Kuto'ya geçer.
const _legacyStickers = {
  'fox': 'kuto_happy',
  'cat': 'kuto_wink',
  'panda': 'kuto_ninja',
  'owl': 'kuto_nerd',
  'frog': 'kuto_flower',
  'lion': 'kuto_king',
  'octopus': 'kuto_pirate',
  'rocket': 'kuto_cool',
  'books': 'kuto_grad',
  'star': 'kuto_star',
};

Sticker? stickerById(String? id) {
  if (id == null) return null;
  final key = _legacyStickers[id] ?? id;
  for (final s in kStickers) {
    if (s.id == key) return s;
  }
  return null;
}

/// "Akın Kutlu" → "AK", "ali" → "A"; isim yoksa e-postanın ilk harfi.
String initialsOf(String? name, String? email) {
  final n = (name ?? '').trim();
  if (n.isNotEmpty) {
    return n
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.substring(0, 1))
        .join()
        .toUpperCase();
  }
  final e = (email ?? '').trim();
  return e.isEmpty ? '?' : e[0].toUpperCase();
}

/// Şifre değiştirme formunun kontrolü; sorun yoksa null.
String? validateNewPassword({
  required String current,
  required String next,
  required String confirm,
}) {
  if (current.isEmpty) return 'Mevcut şifreni gir';
  if (next.length < 6) return 'Yeni şifre en az 6 karakter olmalı';
  if (next == current) return 'Yeni şifre eskisiyle aynı olamaz';
  if (next != confirm) return 'Yeni şifreler eşleşmiyor';
  return null;
}
