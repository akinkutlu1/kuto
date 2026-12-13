import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/account/account_logic.dart';

void main() {
  test('10 benzersiz çıkartma', () {
    expect(kStickers.length, 10);
    expect(kStickers.map((s) => s.id).toSet().length, 10);
    expect(stickerById('cat')?.emoji, '🐱');
    expect(stickerById('yok'), isNull);
    expect(stickerById(null), isNull);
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
