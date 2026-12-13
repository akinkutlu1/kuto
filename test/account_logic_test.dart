import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/account/account_logic.dart';

void main() {
  test('benzersiz Kuto çıkartmaları', () {
    expect(kStickers.length, greaterThanOrEqualTo(20));
    expect(kStickers.map((s) => s.id).toSet().length, kStickers.length);
    expect(kStickers.map((s) => s.name).toSet().length, kStickers.length);
    expect(stickerById('kuto_grad')?.name, 'Mezun');
    expect(stickerById('yok'), isNull);
    expect(stickerById(null), isNull);
  });

  test('eski emoji çıkartmaları Kuto\'ya çevrilir', () {
    for (final old in [
      'fox',
      'cat',
      'panda',
      'owl',
      'frog',
      'lion',
      'octopus',
      'rocket',
      'books',
      'star',
    ]) {
      final s = stickerById(old);
      expect(s, isNotNull, reason: old);
      expect(s!.id, startsWith('kuto'));
    }
  });

  test('baş harfler', () {
    expect(initialsOf('akın kutlu', null), 'AK');
    expect(initialsOf('  Ali  ', null), 'A');
    expect(initialsOf('Ayşe Nur Demir', null), 'AN');
    expect(initialsOf('', 'zeynep@x.com'), 'Z');
    expect(initialsOf(null, null), '?');
  });

  test('şifre doğrulama', () {
    expect(
      validateNewPassword(current: '', next: 'abcdef', confirm: 'abcdef'),
      isNotNull,
    );
    expect(
      validateNewPassword(current: 'eski12', next: 'abc', confirm: 'abc'),
      contains('6'),
    );
    expect(
      validateNewPassword(current: 'eski12', next: 'eski12', confirm: 'eski12'),
      contains('aynı'),
    );
    expect(
      validateNewPassword(
        current: 'eski12',
        next: 'yeni123',
        confirm: 'yeni124',
      ),
      contains('eşleşmiyor'),
    );
    expect(
      validateNewPassword(
        current: 'eski12',
        next: 'yeni123',
        confirm: 'yeni123',
      ),
      isNull,
    );
  });
}
