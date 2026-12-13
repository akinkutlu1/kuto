import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/cards/text_card.dart';
import 'package:learn_words/features/game/word_game_logic.dart';

void main() {
  test('kelime listesi ayrıştırılır (CRLF ve iki format)', () {
    final m = parseWordList(
      '1. about\r\n2. absurd\r\n\r\n3 take off\n x. bad\n',
    );
    expect(m, {1: 'about', 2: 'absurd', 3: 'take off'});
  });

  test('gerçek seviye kartlarında beklenen kelime sayısı', () {
    for (final (level, count) in [('A', 1151), ('B', 1153), ('C', 1160)]) {
      final m = parseTextCards(
        File('assets/cards/${level}_cards.txt').readAsStringSync(),
      );
      expect(m.length, count, reason: level);
      expect(m.values.where((c) => c.word.isEmpty), isEmpty, reason: level);
    }
  });

  test('deste havuz bitmeden aynı kelimeyi tekrar vermez', () {
    final deck = GameDeck(List.generate(50, (i) => i + 1), Random(7));
    final first = List.generate(50, (_) => deck.draw());
    expect(first.toSet().length, 50);
    // ikinci tur da tam ve art arda aynı kart yok
    final second = List.generate(50, (_) => deck.draw());
    expect(second.toSet().length, 50);
    expect(second.first, isNot(first.last));
  });

  test('tur: 5 farklı şık, doğru cevap içinde', () {
    final pool = List.generate(100, (i) => i + 1);
    for (var s = 0; s < 20; s++) {
      final r = makeRound(42, pool, Random(s));
      expect(r.options.length, 5);
      expect(r.options.toSet().length, 5);
      expect(r.options[r.correctIndex], 42);
    }
  });

  test('klasik modda 3 can, üçüncü yanlışta biter', () {
    final g = GameState(GameKind.classic);
    expect(g.lives, 3);
    g.wrong(1);
    g.wrong(2);
    expect(g.outOfLives, isFalse);
    g.wrong(3);
    expect(g.outOfLives, isTrue);
    expect(g.mistakes, [1, 2, 3]);
  });

  test('süre modunda can yok, yanlış oyunu bitirmez', () {
    final g = GameState(GameKind.timed);
    g.wrong(1);
    g.wrong(1);
    expect(g.outOfLives, isFalse);
    expect(g.mistakes, [1]); // aynı kelime bir kez listelenir
  });

  test(
    'seri: her 5 doğruda kutlama, yanlışta sıfırlanır, en iyi seri korunur',
    () {
      final g = GameState(GameKind.classic);
      final milestones = [for (var i = 0; i < 10; i++) g.correct()];
      expect(milestones.whereType<int>().toList(), [5, 10]);
      g.wrong(9);
      expect(g.streak, 0);
      expect(g.bestStreak, 10);
      expect(g.score, 10);
    },
  );

  test('makeRound aynı görünen şıkları eler', () {
    final pool = List.generate(20, (i) => i + 1);
    // Çift sayılar aynı metni paylaşıyor sayılsın.
    bool clash(int a, int b) => a.isEven && b.isEven;
    for (var s = 0; s < 50; s++) {
      final r = makeRound(2, pool, Random(s), clash: clash);
      expect(r.options.length, 5);
      expect(r.options[r.correctIndex], 2);
      expect(r.options.where((o) => o.isEven).length, 1);
    }
  });

  test('metin kartları oyun için yeterli ve doludur', () {
    for (final l in ['A', 'B', 'C']) {
      final cards = parseTextCards(
        File('assets/cards/${l}_cards.txt').readAsStringSync(),
      );
      expect(cards.length, greaterThanOrEqualTo(WordGameRules.optionCount));
      for (final c in cards.values) {
        expect(c.word, isNotEmpty, reason: '$l ${c.index}');
        expect(c.meanings, isNotEmpty, reason: '$l ${c.index}');
      }
    }
  });

  test('skor belgesinden mod başına en iyi skor alanları', () {
    final best = bestScoreFields({
      'name': 'ak***',
      'A1-A2': {'TR-ENG': 12, 'ENG-TR': 30},
      'A1-A2_timed': {'TR-ENG': 0},
      'B1-B2': {'ENG-TR': 7},
      'best_A1-A2': 5, // eski değer yeniden hesaplanır, kaynak sayılmaz
    });
    expect(best, {'best_A1-A2': 30, 'best_B1-B2': 7});
  });
}
