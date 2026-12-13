import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/cards/text_card.dart';

void main() {
  test('satır içi işaretler ayrıştırılır', () {
    final s = parseCardLine('{n:Biz} **savaş** _the_ {c:da}.');
    expect(s.map((e) => e.text).toList(), ['Biz', ' ', 'savaş', ' ', 'the', ' ', 'da', '.']);
    expect(s[0].color, 'n');
    expect(s[2].key, isTrue);
    expect(s[4].plain, isTrue);
  });

  void expectComplete(Map<int, TextCard> cards, [int count = 760]) {
    expect(cards.length, count);
    for (final c in cards.values) {
      expect(c.sentences, isNotEmpty, reason: '#${c.index}');
      for (final s in c.sentences) {
        expect(s.en, isNotEmpty, reason: '#${c.index}');
        expect(s.tr, isNotEmpty, reason: '#${c.index}');
      }
    }
  }

  test('A kart dosyasının 1151 kartı eksiksiz okunur', () {
    final cards = parseTextCards(File('assets/cards/A_cards.txt').readAsStringSync());
    expectComplete(cards, 1151);
    expect(cards[761]!.word, 'apple');
    expect(cards[810]!.word, 'climb');
    expect(cards[811]!.word, 'salt');
    expect(cards[1151]!.word, 'website');
    final t = cards[169]!;
    expect(t.word, 'train');
    expect(t.pron, 'treyn');
    expect(t.meanings.length, 3);
    expect(t.sentences.length, 3);
  });

  test('B kart dosyasının 1153 kartı eksiksiz okunur', () {
    final cards = parseTextCards(File('assets/cards/B_cards.txt').readAsStringSync());
    expectComplete(cards, 1153);
    expect(cards[761]!.word, 'ambition');
    expect(cards[789]!.word, 'tradition');
    expect(cards[790]!.word, 'abroad');
    expect(cards[1153]!.word, 'zone');
    final t = cards[742]!;
    expect(t.word, 'argument');
    expect(t.pron, 'argyımınt');
  });

  test('C kart dosyasının 1160 kartı eksiksiz okunur', () {
    final cards = parseTextCards(File('assets/cards/C_cards.txt').readAsStringSync());
    expectComplete(cards, 1160);
    expect(cards[761]!.word, 'abate');
    expect(cards[1160]!.word, 'procrastinate');
    final t = cards[123]!;
    expect(t.word, 'wuss');
    expect(t.pron, 'was');
  });
}
