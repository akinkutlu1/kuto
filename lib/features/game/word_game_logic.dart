/// Kelime Oyunu kuralları: deste, tur üretimi, can/süre ve seri takibi.
///
/// Firebase'e ve Flutter arayüzüne bağımlı değildir; birim testlerle doğrulanır.
library;

import 'dart:math';

enum GameKind { classic, timed }

class WordGameRules {
  static const int lives = 3;
  static const int timedSeconds = 60;
  static const int wrongPenaltySeconds = 3;
  static const int optionCount = 5;
  static const int streakStep = 5;
}

/// `game_scores` belgesindeki her seviye alanı (mod → skor haritası) için en
/// yüksek skor: `{'best_<alan>': skor}`. Liderlik tablosu bu düz alanlara göre
/// sıralı ve sınırlı sorgu yapar (tüm koleksiyonu okumadan).
Map<String, int> bestScoreFields(Map<String, dynamic> data) {
  final out = <String, int>{};
  for (final e in data.entries) {
    if (e.key.startsWith('best_') || e.value is! Map) continue;
    var best = 0;
    for (final v in (e.value as Map).values) {
      final n = v is num ? v.toInt() : 0;
      if (n > best) best = n;
    }
    if (best > 0) out['best_${e.key}'] = best;
  }
  return out;
}

/// "1. about" / "1 about" satırlarından {1: about} haritası.
Map<int, String> parseWordList(String content) {
  final map = <int, String>{};
  for (final raw in content.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final dot = line.indexOf('.');
    int idx;
    String word;
    if (dot > 0) {
      idx = int.tryParse(line.substring(0, dot).trim()) ?? -1;
      word = line.substring(dot + 1).trim();
    } else {
      final parts = line.split(RegExp(r'\s+'));
      idx = int.tryParse(parts.first) ?? -1;
      word = parts.skip(1).join(' ').trim();
    }
    if (idx > 0 && word.isNotEmpty) map[idx] = word;
  }
  return map;
}

/// Desteden kart çeker; havuz bitene kadar aynı kelime tekrar gelmez.
class GameDeck {
  final List<int> _pool;
  final Random _rng;
  final List<int> _queue = [];
  int? _last;

  GameDeck(Iterable<int> pool, [Random? rng])
    : _pool = pool.toSet().toList(),
      _rng = rng ?? Random() {
    if (_pool.isEmpty) throw ArgumentError('Boş deste');
  }

  int draw() {
    if (_queue.isEmpty) {
      _queue.addAll(_pool..shuffle(_rng));
      // Yeni turun ilk kartı bir önceki turun son kartıyla aynı olmasın
      if (_queue.length > 1 && _queue.first == _last) {
        _queue.add(_queue.removeAt(0));
      }
    }
    return _last = _queue.removeAt(0);
  }
}

class GameRound {
  final int answer;
  final List<int> options;
  const GameRound(this.answer, this.options);
  int get correctIndex => options.indexOf(answer);
}

GameRound makeRound(
  int answer,
  List<int> pool,
  Random rng, {
  int optionCount = WordGameRules.optionCount,
  bool Function(int a, int b)? clash,
}) {
  final others = pool.where((i) => i != answer).toSet().toList()..shuffle(rng);
  // Aynı görünen (ör. aynı anlamdaki) şıklar soruyu belirsizleştirmesin.
  final picked = <int>[answer];
  for (final o in others) {
    if (picked.length >= optionCount) break;
    if (clash != null && picked.any((p) => clash(p, o))) continue;
    picked.add(o);
  }
  final options = picked..shuffle(rng);
  return GameRound(answer, options);
}

/// Bir oyunun skoru, canı ve serisi.
class GameState {
  final GameKind kind;
  int score = 0;
  int lives;
  int streak = 0;
  int bestStreak = 0;
  final List<int> mistakes = [];

  GameState(this.kind)
    : lives = kind == GameKind.classic ? WordGameRules.lives : 0;

  /// Doğru cevap. Seri 5'in katına ulaştıysa o sayıyı döndürür (kutlama için).
  int? correct() {
    score++;
    streak++;
    if (streak > bestStreak) bestStreak = streak;
    return streak % WordGameRules.streakStep == 0 ? streak : null;
  }

  void wrong(int wordIndex) {
    streak = 0;
    if (!mistakes.contains(wordIndex)) mistakes.add(wordIndex);
    if (kind == GameKind.classic && lives > 0) lives--;
  }

  bool get outOfLives => kind == GameKind.classic && lives <= 0;
}
