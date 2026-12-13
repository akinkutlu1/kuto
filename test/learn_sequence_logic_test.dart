import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/learn/learn_sequence_logic.dart';

void main() {
  // 1..10, 4 ve 7 listede yok (boşluklu liste)
  final seq = LearnSequence([1, 2, 3, 5, 6, 8, 9, 10]);

  test('sonraki: boşlukları ve atlananları geçer', () {
    expect(seq.next(3, {}), 5);
    expect(seq.next(3, {5, 6}), 8);
    expect(seq.next(10, {}), isNull);
  });

  test('önceki', () {
    expect(seq.prev(5, {}), 3);
    expect(seq.prev(5, {3, 2}), 1);
    expect(seq.prev(1, {}), isNull);
  });

  test('kaldığı yerden devam', () {
    expect(seq.resume(5, {}), 5);
    expect(seq.resume(4, {}), 5); // listede olmayan numara
    expect(seq.resume(5, {5}), 6); // öğrenilmiş → sonraki
    expect(seq.resume(10, {10}), 1); // sondaysa baştan
    expect(seq.resume(1, {1, 2, 3, 5, 6, 8, 9, 10}), isNull);
  });

  test('numaraya git', () {
    expect(seq.nearest(6), 6);
    expect(seq.nearest(7), 8);
    expect(seq.nearest(99), 10);
    expect(LearnSequence([]).nearest(3), isNull);
  });

  test('sıra numarası', () {
    expect(seq.positionOf(1), 1);
    expect(seq.positionOf(5), 4);
    expect(seq.positionOf(10), 8);
    expect(seq.length, 8);
  });
}
