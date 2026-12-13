import 'package:flutter/services.dart' show rootBundle;

/// Cümle Çevir bölümündeki bir cümlenin İngilizce ve Türkçe hali.
class SentencePair {
  final String en;
  final String tr;
  const SentencePair(this.en, this.tr);
}

/// `<no> | <İngilizce> | <Türkçe>` satırlarını ayrıştırır.
/// `#` ile başlayan satırlar ve boş satırlar atlanır.
Map<int, SentencePair> parseSentenceLines(String raw) {
  final result = <int, SentencePair>{};
  for (final line in raw.split('\n')) {
    final t = line.trim();
    if (t.isEmpty || t.startsWith('#')) continue;
    final parts = t.split('|');
    if (parts.length < 3) continue;
    final no = int.tryParse(parts[0].trim());
    if (no == null) continue;
    final en = parts[1].trim();
    final tr = parts.sublist(2).join('|').trim();
    if (en.isEmpty || tr.isEmpty) continue;
    result[no] = SentencePair(en, tr);
  }
  return result;
}

Map<int, SentencePair>? _cache;

/// `assets/cards/sentences.txt` dosyasını bir kez yükler.
/// Dosya yoksa boş harita döner.
Future<Map<int, SentencePair>> loadSentenceTexts() async {
  if (_cache != null) return _cache!;
  try {
    final raw = await rootBundle.loadString('assets/cards/sentences.txt');
    _cache = parseSentenceLines(raw);
  } catch (_) {
    _cache = {};
  }
  return _cache!;
}

/// Konunun kendisiyle değil, önceki konuları pekiştirmek için konmuş
/// tekrar cümlelerinin numara aralıkları (başlangıç ve bitiş dahil).
const List<List<int>> reviewSentenceRanges = [
  [181, 216],
  [441, 452],
  [581, 600],
  [641, 660],
  [866, 880],
  [1001, 1020],
  [1181, 1220],
  [1281, 1300],
  [1401, 1420],
  [1461, 1480],
  [1561, 1580],
  [1781, 1800],
  [2081, 2100],
  [2261, 2280],
  [2401, 2420],
  [2561, 2580],
  [2681, 2700],
  [2861, 2880],
  [3021, 3040],
  [3221, 3240],
  [3381, 3400],
  [3521, 3536],
];

/// Cümle bir tekrar cümlesi mi?
bool isReviewSentence(int no) {
  for (final r in reviewSentenceRanges) {
    if (no >= r[0] && no <= r[1]) return true;
  }
  return false;
}

/// Konuların (1-85) ilk cümle numaraları.
const List<int> topicStartSentences = [
  1, 41, 81, 101, 121, 141, 221, 261, 301, 361,
  401, 461, 481, 501, 541, 561, 601, 661, 701, 761,
  781, 821, 881, 941, 981, 1041, 1061, 1101, 1221, 1241,
  1301, 1321, 1361, 1421, 1481, 1521, 1541, 1581, 1621, 1661,
  1681, 1701, 1741, 1761, 1801, 1861, 1901, 1921, 1981, 2001,
  2021, 2041, 2101, 2141, 2181, 2221, 2241, 2281, 2301, 2361,
  2381, 2421, 2481, 2501, 2521, 2581, 2641, 2701, 2721, 2781,
  2881, 2901, 2921, 2941, 3041, 3081, 3161, 3181, 3241, 3321,
  3341, 3361, 3401, 3441, 3481,
];

/// Asıl cümlelerin son numarası; bundan sonrakiler ek cümlelerdir.
const int baseSentenceCount = 3540;

/// Her konuya eklenen cümle sayısı.
const int extraSentencesPerTopic = 50;

/// Toplam cümle sayısı (asıl + ek).
const int totalSentenceCount =
    baseSentenceCount + 85 * extraSentencesPerTopic;

/// Konunun ek cümlelerinin ilk numarası (konu 1'den başlar).
int extraStartForTopic(int topic) =>
    baseSentenceCount + (topic - 1) * extraSentencesPerTopic + 1;

/// Ek cümle mi (3541 ve sonrası)?
bool isExtraSentence(int no) => no > baseSentenceCount;

List<int>? _order;
Map<int, int>? _positions;

/// Cümlelerin gezinme sırası: her konunun asıl cümleleri,
/// ardından o konunun ek cümleleri, sonra sıradaki konu.
List<int> sentenceOrder() {
  if (_order != null) return _order!;
  final order = <int>[];
  for (var t = 1; t <= topicStartSentences.length; t++) {
    final start = topicStartSentences[t - 1];
    final end = t < topicStartSentences.length
        ? topicStartSentences[t] - 1
        : baseSentenceCount;
    for (var n = start; n <= end; n++) {
      order.add(n);
    }
    final extra = extraStartForTopic(t);
    for (var n = extra; n < extra + extraSentencesPerTopic; n++) {
      order.add(n);
    }
  }
  _order = order;
  _positions = {for (var i = 0; i < order.length; i++) order[i]: i};
  return order;
}

/// Cümlenin sıradaki konumu (0'dan başlar); geçersizse -1.
int sentencePosition(int no) {
  sentenceOrder();
  return _positions![no] ?? -1;
}
