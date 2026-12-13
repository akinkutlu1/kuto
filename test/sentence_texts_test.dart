import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/translate/sentence_texts.dart';

void main() {
  test('satırlar ayrıştırılır, yorum ve bozuk satırlar atlanır', () {
    final m = parseSentenceLines('# başlık\n1 | Is he John? | O John mu?\nbozuk satır\n2 | A | \n');
    expect(m.length, 1);
    expect(m[1]!.en, 'Is he John?');
    expect(m[1]!.tr, 'O John mu?');
  });

  test('cümle dosyası sıralı, tekrarsız ve boşluksuz', () {
    final raw = File('assets/cards/sentences.txt').readAsStringSync();
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
    final m = parseSentenceLines(raw);
    // Her satır geçerli olmalı (bozuk satır olmamalı).
    expect(m.length, lines.length);
    // 1'den başlayıp aralıksız devam etmeli.
    final keys = m.keys.toList();
    expect(keys, List.generate(keys.length, (i) => i + 1));
    // Asıl cümleler + her konuya eklenen ek cümleler.
    expect(keys.length, totalSentenceCount);
  });
}
