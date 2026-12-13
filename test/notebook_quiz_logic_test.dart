import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/library/notebook_quiz_logic.dart';

QuizWord w(String en, String tr) => QuizWord(en: en, tr: tr, srsKey: 'w:$en');

void main() {
  final words = [
    w('apple', 'elma'),
    w('run', 'koşmak'),
    w('house', 'ev'),
    w('book', 'kitap'),
    w('water', 'su'),
  ];
  final sentences = [
    const QuizSentence(
      text: "I'm not gonna sugarcoat it.",
      keyword: 'sugarcoat',
      srsKey: 's:1',
      translation: 'Lafı dolandırmayacağım.',
    ),
    const QuizSentence(
      text: 'Better late than never.',
      keyword: 'late',
      srsKey: 's:2',
    ),
    const QuizSentence(text: 'No keyword here.', keyword: '', srsKey: 's:3'),
    const QuizSentence(
      text: 'Keyword missing.',
      keyword: 'absent',
      srsKey: 's:4',
    ),
  ];

  group('cevap kontrolü', () {
    test('büyük/küçük harf ve noktalama önemsiz', () {
      expect(QuizBuilder.check('  Apple! ', 'apple').correct, isTrue);
    });
    test('çoklu anlamlardan biri yeterli', () {
      expect(QuizBuilder.check('koşu', 'koşmak, koşu').correct, isTrue);
      expect(QuizBuilder.check('jog', 'run / jog').correct, isTrue);
    });
    test('"to" öneki olsa da olmasa da kabul', () {
      expect(QuizBuilder.check('run', 'to run').correct, isTrue);
      expect(QuizBuilder.check('to run', 'run').correct, isTrue);
    });
    test('uzun kelimede tek harf hatası yazım hatası olarak kabul', () {
      final r = QuizBuilder.check('sugarcoot', 'sugarcoat');
      expect(r.correct, isTrue);
      expect(r.typo, isTrue);
    });
    test('kısa kelimede harf hatası kabul edilmez', () {
      expect(QuizBuilder.check('ap', 'su').correct, isFalse);
      expect(QuizBuilder.check('evv', 'ev').correct, isFalse);
    });
    test('boş cevap yanlış', () {
      expect(QuizBuilder.check('  ', 'ev').correct, isFalse);
    });
  });

  group('boşluk doldurma', () {
    test('ilk geçen yeri boşlukla değiştirir, gerçek yazımı döndürür', () {
      final b = QuizBuilder.blankOut('Late is LATE.', 'late')!;
      expect(b.text, '${QuizBuilder.blank} is LATE.');
      expect(b.answer, 'Late');
    });
    test('anahtar kelime yoksa veya metinde geçmiyorsa kullanılamaz', () {
      expect(QuizBuilder.isClozeUsable(sentences[2]), isFalse);
      expect(QuizBuilder.isClozeUsable(sentences[3]), isFalse);
      expect(QuizBuilder.isClozeUsable(sentences[0]), isTrue);
    });
  });

  group('soru üretimi', () {
    test('şıklı sorularda 4 farklı şık ve doğru cevap içinde', () {
      final qs = QuizBuilder.build(
        words: words,
        sentences: const [],
        types: {QuizType.wordChoice},
        random: Random(1),
      );
      expect(qs.length, words.length);
      for (final q in qs) {
        expect(q.options.length, 4);
        expect(q.options.toSet().length, 4);
        expect(q.options, contains(q.answer));
      }
    });

    test('TR→EN yönünde soru Türkçe, cevap İngilizce', () {
      final qs = QuizBuilder.build(
        words: [words.first],
        sentences: const [],
        types: {QuizType.wordTyping},
        direction: QuizDirection.trToEn,
      );
      expect(qs.single.prompt, 'elma');
      expect(qs.single.answer, 'apple');
      expect(qs.single.promptIsEnglish, isFalse);
    });

    test('yetersiz kelimede şıklı istenirse yazarak sorulur', () {
      final qs = QuizBuilder.build(
        words: words.take(2).toList(),
        sentences: const [],
        types: {QuizType.wordChoice, QuizType.wordTyping},
        random: Random(3),
      );
      expect(qs.length, 2);
      expect(qs.every((q) => q.type == QuizType.wordTyping), isTrue);
    });

    test('yalnızca şıklı istenip yeterli kelime yoksa soru üretilmez', () {
      final qs = QuizBuilder.build(
        words: words.take(3).toList(),
        sentences: const [],
        types: {QuizType.wordChoice},
      );
      expect(qs, isEmpty);
    });

    test(
      'boşluk doldurma sadece uygun cümlelerden; az anahtar kelimede yazarak',
      () {
        final qs = QuizBuilder.build(
          words: const [],
          sentences: sentences,
          types: {QuizType.cloze},
        );
        expect(qs.length, 2);
        expect(qs.every((q) => q.prompt.contains(QuizBuilder.blank)), isTrue);
        expect(qs.every((q) => !q.isChoice), isTrue);
        final sugar = qs.firstWhere((q) => q.srsKey == 's:1');
        expect(sugar.hint, contains('Lafı dolandırmayacağım.'));
      },
    );

    test('soru sayısı sınırı uygulanır', () {
      final qs = QuizBuilder.build(
        words: words,
        sentences: sentences,
        types: QuizType.values.toSet(),
        count: 3,
      );
      expect(qs.length, 3);
    });
  });
}
