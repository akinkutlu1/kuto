/// Defterimden Test: soru üretimi ve cevap kontrolü.
///
/// Firebase'e bağımlı değildir; saf mantıktır ve birim testlerle doğrulanır.
library;

import 'dart:math';

enum QuizType { wordChoice, wordTyping, cloze }

enum QuizDirection { trToEn, enToTr }

extension QuizTypeX on QuizType {
  String get label => switch (this) {
    QuizType.wordChoice => 'Kelime · şıklı',
    QuizType.wordTyping => 'Kelime · yazarak',
    QuizType.cloze => 'Cümlede boşluk doldurma',
  };
}

class QuizWord {
  final String en;
  final String tr;
  final String srsKey;
  const QuizWord({required this.en, required this.tr, required this.srsKey});
}

class QuizSentence {
  final String text;
  final String translation;
  final String keyword;
  final String source;
  final String srsKey;
  const QuizSentence({
    required this.text,
    required this.keyword,
    required this.srsKey,
    this.translation = '',
    this.source = '',
  });
}

class QuizQuestion {
  final QuizType type;

  /// Büyük gösterilen soru metni (cloze'da boşluklu cümle).
  final String prompt;

  /// Yardımcı satır (cloze'da Türkçe çeviri, kaynak).
  final String hint;

  /// Doğru cevap (kanonik yazım).
  final String answer;

  /// Boşsa yazarak cevaplanır.
  final List<String> options;

  /// Seslendirilecek İngilizce metin.
  final String speakText;

  /// Soru metni İngilizce mi (o zaman soru gösterilirken de seslendirilebilir).
  final bool promptIsEnglish;
  final String srsKey;

  const QuizQuestion({
    required this.type,
    required this.prompt,
    required this.answer,
    required this.speakText,
    required this.promptIsEnglish,
    required this.srsKey,
    this.hint = '',
    this.options = const [],
  });

  bool get isChoice => options.isNotEmpty;
}

class AnswerCheck {
  final bool correct;

  /// Doğru sayıldı ama küçük bir yazım hatası vardı.
  final bool typo;
  const AnswerCheck(this.correct, {this.typo = false});
}

class QuizBuilder {
  static const String blank = '_____';

  // ── Cevap kontrolü ───────────────────────────────────────────────────────

  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r'''[.,!?;:"()\[\]…]'''), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// "koşmak, koşu" / "run; jog" gibi çoklu anlamları ayrı ayrı kabul eder.
  /// İngilizce fiillerde baştaki "to " olmadan da kabul edilir.
  static Set<String> alternatives(String answer) {
    final out = <String>{};
    for (final part in answer.split(RegExp(r'[,/;]'))) {
      final n = normalize(part);
      if (n.isEmpty) continue;
      out.add(n);
      if (n.startsWith('to ') && n.length > 3) out.add(n.substring(3));
    }
    final whole = normalize(answer);
    if (whole.isNotEmpty) out.add(whole);
    return out;
  }

  static AnswerCheck check(String input, String answer) {
    var n = normalize(input);
    if (n.isEmpty) return const AnswerCheck(false);
    final alts = alternatives(answer);
    if (alts.contains(n)) return const AnswerCheck(true);
    if (n.startsWith('to ') && alts.contains(n.substring(3)))
      return const AnswerCheck(true);
    for (final a in alts) {
      if (a.length >= 5 && levenshtein(n, a) <= 1)
        return const AnswerCheck(true, typo: true);
    }
    return const AnswerCheck(false);
  }

  static int levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  // ── Boşluk doldurma ──────────────────────────────────────────────────────

  /// Anahtar kelimenin metindeki ilk geçtiği yeri boşlukla değiştirir.
  /// Bulunamazsa null döner. Dönen `answer`, metindeki gerçek yazımdır.
  static ({String text, String answer})? blankOut(String text, String keyword) {
    final k = keyword.trim();
    if (k.isEmpty) return null;
    final m = RegExp(RegExp.escape(k), caseSensitive: false).firstMatch(text);
    if (m == null) return null;
    return (
      text: text.replaceRange(m.start, m.end, blank),
      answer: text.substring(m.start, m.end),
    );
  }

  static bool isClozeUsable(QuizSentence s) =>
      blankOut(s.text, s.keyword) != null;

  // ── Soru üretimi ─────────────────────────────────────────────────────────

  static List<String> _distractors(
    String answer,
    Iterable<String> pool,
    Random rng,
  ) {
    final a = normalize(answer);
    final seen = <String>{a};
    final list = <String>[];
    for (final p in pool) {
      final n = normalize(p);
      if (n.isEmpty || !seen.add(n)) continue;
      list.add(p.trim());
    }
    list.shuffle(rng);
    return list.take(3).toList();
  }

  /// [count] null ise uygun olan her kayıttan bir soru üretir.
  static List<QuizQuestion> build({
    required List<QuizWord> words,
    required List<QuizSentence> sentences,
    required Set<QuizType> types,
    QuizDirection direction = QuizDirection.trToEn,
    int? count,
    Random? random,
  }) {
    final rng = random ?? Random();
    final toEn = direction == QuizDirection.trToEn;
    final questions = <QuizQuestion>[];

    // Kelime soruları
    final wantChoice = types.contains(QuizType.wordChoice);
    final wantTyping = types.contains(QuizType.wordTyping);
    final validWords = words
        .where((w) => w.en.trim().isNotEmpty && w.tr.trim().isNotEmpty)
        .toList();
    if (wantChoice || wantTyping) {
      final answerPool = validWords.map((w) => toEn ? w.en : w.tr).toList();
      for (final w in validWords) {
        final prompt = toEn ? w.tr : w.en;
        final answer = toEn ? w.en : w.tr;
        var useChoice = wantChoice && (!wantTyping || rng.nextBool());
        List<String> options = const [];
        if (useChoice) {
          final d = _distractors(answer, answerPool, rng);
          if (d.length == 3) {
            options = [answer.trim(), ...d]..shuffle(rng);
          } else if (!wantTyping) {
            continue; // şıklı istendi ama yeterli farklı kelime yok
          } else {
            useChoice = false;
          }
        }
        questions.add(
          QuizQuestion(
            type: useChoice ? QuizType.wordChoice : QuizType.wordTyping,
            prompt: prompt.trim(),
            answer: answer.trim(),
            options: options,
            speakText: w.en.trim(),
            promptIsEnglish: !toEn,
            srsKey: w.srsKey,
          ),
        );
      }
    }

    // Boşluk doldurma
    if (types.contains(QuizType.cloze)) {
      final usable = sentences
          .map((s) => (s: s, b: blankOut(s.text, s.keyword)))
          .where((e) => e.b != null)
          .toList();
      final keywordPool = usable.map((e) => e.b!.answer).toList();
      for (final e in usable) {
        final d = _distractors(e.b!.answer, keywordPool, rng);
        final hintParts = [
          if (e.s.translation.trim().isNotEmpty) e.s.translation.trim(),
          if (e.s.source.trim().isNotEmpty) '📍 ${e.s.source.trim()}',
        ];
        questions.add(
          QuizQuestion(
            type: QuizType.cloze,
            prompt: e.b!.text,
            hint: hintParts.join('\n'),
            answer: e.b!.answer,
            options: d.length == 3
                ? ([e.b!.answer, ...d]..shuffle(rng))
                : const [],
            speakText: e.s.text,
            promptIsEnglish: true,
            srsKey: e.s.srsKey,
          ),
        );
      }
    }

    questions.shuffle(rng);
    if (count != null && questions.length > count) {
      return questions.sublist(0, count);
    }
    return questions;
  }
}
