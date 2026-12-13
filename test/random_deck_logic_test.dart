import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/learn/random_deck_logic.dart';

List<String> keys(int n) => [for (var i = 1; i <= n; i++) 'A:$i'];

List<String> drain(RandomDeck d) {
  final out = <String>[];
  while (!d.finished) {
    out.add(d.current!);
    d.next();
  }
  return out;
}

void main() {
  test('WordRef anahtar gidiş-dönüş', () {
    final r = WordRef.parse('B:123');
    expect(r, const WordRef('B', 123));
    expect(r.key, 'B:123');
  });

  test('tekrar yok, bilinenler dışarıda', () {
    final d = RandomDeck(
      pool: keys(30),
      known: {'A:1', 'A:2'},
      random: Random(1),
    );
    final all = drain(d);
    expect(all.length, 28);
    expect(all.toSet().length, 28);
    expect(all, isNot(contains('A:1')));
  });

  test('includeKnown ile bilinenler de gelir', () {
    final d = RandomDeck(pool: keys(10), known: {'A:1'}, includeKnown: true);
    expect(drain(d).length, 10);
  });

  test('görülmemişler önce gelir', () {
    final seen = {for (var i = 1; i <= 20; i++) 'A:$i'};
    final d = RandomDeck(pool: keys(25), seen: seen, random: Random(3));
    final first5 = drain(d).take(5).toSet();
    expect(first5, {'A:21', 'A:22', 'A:23', 'A:24', 'A:25'});
  });

  test('geri gitme', () {
    final d = RandomDeck(pool: keys(5), random: Random(2));
    final a = d.current;
    d.next();
    expect(d.canGoBack, isTrue);
    d.back();
    expect(d.current, a);
    expect(d.canGoBack, isFalse);
  });

  test(
    'sonra tekrar: kart birkaç kart sonra yeniden çıkar, toplam değişmez',
    () {
      final d = RandomDeck(pool: keys(10), random: Random(4));
      final c = d.current!;
      d.later(gap: 3);
      final rest = drain(d);
      expect(rest.length, 10);
      expect(rest.indexOf(c), 3);
    },
  );

  test('sona yakın sonra tekrar: en sona eklenir', () {
    final d = RandomDeck(pool: keys(3), random: Random(5));
    d.next();
    d.next();
    final c = d.current!;
    d.later(gap: 5);
    expect(d.current, c); // tek kart kaldıysa yine o
  });

  test('bilinen işaretlenen kart ileride çıkmaz', () {
    final d = RandomDeck(pool: keys(6), random: Random(6));
    final c = d.current!;
    d.later(gap: 2);
    d.removeUpcoming(c);
    expect(drain(d), isNot(contains(c)));
  });
}
