/// Aralıklı tekrar (spaced repetition) zamanlayıcısı.
///
/// Firebase'e bağımlı değildir; saf mantıktır ve birim testlerle doğrulanır.
/// Kutu (box) sistemi: her "Bildim" bir üst kutuya taşır, aralık uzar.
/// "Zorlandım" kutuyu korur ama aralığı kısaltır; "Bilmedim" başa döndürür.
library;

enum ReviewRating { again, hard, good }

class ReviewState {
  /// 0..SrsScheduler.intervalsDays.length-1
  final int box;

  /// Bir sonraki tekrar günü (yerel gece yarısı, ms).
  final int dueMs;
  final int reps;
  final int lapses;
  final int lastMs;

  const ReviewState({
    required this.box,
    required this.dueMs,
    this.reps = 0,
    this.lapses = 0,
    this.lastMs = 0,
  });

  Map<String, dynamic> toJson() => {
    'b': box,
    'd': dueMs,
    'r': reps,
    'l': lapses,
    't': lastMs,
  };

  factory ReviewState.fromJson(Map<String, dynamic> j) => ReviewState(
    box: (j['b'] as num?)?.toInt() ?? 0,
    dueMs: (j['d'] as num?)?.toInt() ?? 0,
    reps: (j['r'] as num?)?.toInt() ?? 0,
    lapses: (j['l'] as num?)?.toInt() ?? 0,
    lastMs: (j['t'] as num?)?.toInt() ?? 0,
  );
}

class SrsScheduler {
  /// Kutu başına gün cinsinden aralıklar.
  static const List<int> intervalsDays = [1, 3, 7, 14, 30, 60, 120];
  static int get maxBox => intervalsDays.length - 1;

  static DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Kayıt bugün tekrar edilmeli mi? Hiç görülmemiş kayıt (null) her zaman uygundur.
  static bool isDue(ReviewState? s, DateTime now) =>
      s == null || s.dueMs <= startOfDay(now).millisecondsSinceEpoch;

  /// Verilen puana göre kaç gün sonra tekrar edileceği.
  static int nextIntervalDays(ReviewState? s, ReviewRating r) {
    final box = s?.box ?? 0;
    switch (r) {
      case ReviewRating.again:
        return 1;
      case ReviewRating.hard:
        final half = intervalsDays[box] ~/ 2;
        return half < 1 ? 1 : half;
      case ReviewRating.good:
        // Yeni kayıt "Bildim" → 1. kutu (3 gün)
        final next = (s == null ? 1 : box + 1).clamp(0, maxBox);
        return intervalsDays[next];
    }
  }

  static ReviewState rate(ReviewState? s, ReviewRating r, DateTime now) {
    final box = s?.box ?? 0;
    final int newBox;
    switch (r) {
      case ReviewRating.again:
        newBox = 0;
        break;
      case ReviewRating.hard:
        newBox = box;
        break;
      case ReviewRating.good:
        newBox = (s == null ? 1 : box + 1).clamp(0, maxBox);
        break;
    }
    final days = nextIntervalDays(s, r);
    final due = startOfDay(now).add(Duration(days: days));
    return ReviewState(
      box: newBox,
      dueMs: due.millisecondsSinceEpoch,
      reps: (s?.reps ?? 0) + 1,
      lapses: (s?.lapses ?? 0) + (r == ReviewRating.again ? 1 : 0),
      lastMs: now.millisecondsSinceEpoch,
    );
  }

  /// Butonların altında gösterilen kısa etiket: "yarın", "3 gün", "2 hafta", "1 ay".
  static String intervalLabel(int days) {
    if (days <= 1) return 'yarın';
    if (days < 14) return '$days gün';
    if (days < 30) return '${days ~/ 7} hafta';
    if (days < 365) return '${(days / 30).round()} ay';
    return '${(days / 365).round()} yıl';
  }
}
