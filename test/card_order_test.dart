import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/cards/card_order.dart';
import 'package:learn_words/features/cards/text_card.dart';
import 'package:learn_words/features/cards/word_card.dart' show levelWordsFromCards;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('A, B ve C: eski → yeni numara 1..760 arasında birebir', () {
    for (final l in ['A', 'B', 'C']) {
      final news = {for (var i = 1; i <= 760; i++) newCardIndex(l, i)};
      expect(news, {for (var i = 1; i <= 760; i++) i}, reason: l);
      expect(newCardIndex(l, 0), 0);
      expect(newCardIndex(l, 761), 761);
    }
    expect(newCardIndex('D', 5), 5); // bilinmeyen seviye aynen döner
  });

  test('yeni sıra alfabetik değil, kelimeler doğru numarada', () {
    final checks = {
      'A': {1: 'about', 683: 'train', 760: 'boss'},
      'B': {1: 'arrest', 181: 'exactly', 760: 'argument'},
      'C': {119: 'circumstance', 189: 'crutch', 760: 'wuss'},
    };
    for (final MapEntry(key: l, value: words) in checks.entries) {
      final cards = parseTextCards(
        File('assets/cards/${l}_cards.txt').readAsStringSync(),
      );
      words.forEach((old, w) {
        expect(cards[newCardIndex(l, old)]!.word, w, reason: '$l$old');
      });
      var fixed = 0;
      for (var i = 1; i <= 760; i++) {
        if (newCardIndex(l, i) == i) fixed++;
      }
      expect(fixed, 0, reason: l);
    }
  });

  test('B listesinde gizli 10 kelime yine yok, kalanlar kartlarla aynı', () {
    final cards = parseTextCards(
      File('assets/cards/B_cards.txt').readAsStringSync(),
    );
    final list = levelWordsFromCards('B', cards);
    for (var old = 181; old <= 190; old++) {
      expect(cards.containsKey(newCardIndex('B', old)), isTrue);
      expect(list.containsKey(newCardIndex('B', old)), isFalse);
    }
    expect(list.length, 1143);
  });

  test('cihazdaki A/B/C verisi bir kez çevrilir', () async {
    SharedPreferences.setMockInitialValues({
      'A_favorites': ['1', '683'],
      'u1_A_learned': ['760', 'x'],
      'u1_A_word_index': 683,
      'u1_B_favorites': ['760'],
      'B_word_index': 1,
      'u1_C_word_index': 5,
    });
    await migrateCardOrderLocal();
    await migrateCardOrderLocal(); // ikinci kez değiştirmemeli
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList('A_favorites'), remapIndexList('A', ['1', '683']));
    expect(p.getStringList('u1_A_learned'), ['${newCardIndex('A', 760)}']);
    expect(p.getInt('u1_A_word_index'), newCardIndex('A', 683));
    expect(p.getStringList('u1_B_favorites'), ['${newCardIndex('B', 760)}']);
    expect(p.getInt('B_word_index'), newCardIndex('B', 1));
    expect(p.getInt('u1_C_word_index'), newCardIndex('C', 5));
  });

  test('A ve B zaten çevrilmiş cihazda yalnızca C çevrilir', () async {
    SharedPreferences.setMockInitialValues({
      'a_order_version': 2,
      'b_order_version': 2,
      'A_word_index': 7,
      'B_word_index': 7,
      'C_word_index': 7,
    });
    await migrateCardOrderLocal();
    final p = await SharedPreferences.getInstance();
    expect(p.getInt('A_word_index'), 7);
    expect(p.getInt('B_word_index'), 7);
    expect(p.getInt('C_word_index'), newCardIndex('C', 7));
  });
}
