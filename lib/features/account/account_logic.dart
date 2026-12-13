/// Hesabım sayfasının saf mantığı: profil çıkartmaları, baş harfler ve
/// şifre doğrulama. Flutter/Firebase bağımsızdır; birim testlerle doğrulanır.
library;

class Sticker {
  final String id;
  final String emoji;
  final String name;
  final int colorA; // degrade başlangıcı (ARGB)
  final int colorB; // degrade bitişi (ARGB)
  const Sticker(this.id, this.emoji, this.name, this.colorA, this.colorB);
}

/// Profil resmi olarak seçilebilen 10 çıkartma.
const kStickers = <Sticker>[
  Sticker('fox', '🦊', 'Tilki', 0xFFFFB74D, 0xFFF4511E),
  Sticker('cat', '🐱', 'Kedi', 0xFFFFE082, 0xFFFFA000),
  Sticker('panda', '🐼', 'Panda', 0xFFB0BEC5, 0xFF455A64),
  Sticker('owl', '🦉', 'Baykuş', 0xFFBCAAA4, 0xFF6D4C41),
  Sticker('frog', '🐸', 'Kurbağa', 0xFFAED581, 0xFF388E3C),
  Sticker('lion', '🦁', 'Aslan', 0xFFFFD54F, 0xFFE65100),
  Sticker('octopus', '🐙', 'Ahtapot', 0xFFF48FB1, 0xFFAD1457),
  Sticker('rocket', '🚀', 'Roket', 0xFF90CAF9, 0xFF283593),
  Sticker('books', '📚', 'Kitap Kurdu', 0xFFCE93D8, 0xFF6A1B9A),
  Sticker('star', '🌟', 'Yıldız', 0xFFFFF176, 0xFFFBC02D),
];

Sticker? stickerById(String? id) {
  if (id == null) return null;
  for (final s in kStickers) {
    if (s.id == id) return s;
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
