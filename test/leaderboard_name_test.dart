import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/game/leaderboard.dart';

void main() {
  test('e-posta herkese açık adda gösterilmez', () {
    expect(maskPublicName('akin.k@example.com'), 'ak***');
    expect(maskPublicName('a@b.co'), 'a***');
    expect(maskPublicName('Akın'), 'Akın');
    expect(maskPublicName('  '), 'Anonim');
    expect(publicNameOf(null, 'zeynep@example.com'), 'ze***');
    expect(publicNameOf('Zeynep', 'zeynep@example.com'), 'Zeynep');
  });
}
