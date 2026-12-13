/// Random Öğren destesi: görülmemiş kelimeler önce, tekrar yok, geri gidilebilir.
///
/// Kart anahtarı "A:12" biçimindedir (seviye harfi + kelime numarası), böylece
/// karışık (tüm seviyeler) deste de aynı mantıkla çalışır.
/// Flutter/Firebase bağımsızdır; birim testlerle doğrulanır.
library;

import 'dart:math';

class WordRef {
  final String level; // 'A' | 'B' | 'C'
  final int index;
  const WordRef(this.level, this.index);

  String get key => '$level:$index';

  static WordRef parse(String key) {
    final p = key.split(':');
    return WordRef(p[0], int.parse(p[1]));
  }

  @override
  bool operator ==(Object other) =>
      other is WordRef && other.level == level && other.index == index;

  @override
  int get hashCode => Object.hash(level, index);
}

class RandomDeck {
  final List<String> _order;
  int _pos = 0;

  /// [pool]: tüm kartlar. [known]: bilinenler (includeKnown false ise dışarıda kalır).
  /// [seen]: daha önce görülenler; görülmeyenlerden sonra gelir.
  RandomDeck({
    required Iterable<String> pool,
    Set<String> known = const {},
    Set<String> seen = const {},
    bool includeKnown = false,
    Random? random,
  }) : _order = _build(pool, known, seen, includeKnown, random ?? Random());

  static List<String> _build(
    Iterable<String> pool,
    Set<String> known,
    Set<String> seen,
    bool includeKnown,
    Random rng,
  ) {
    final candidates = pool.toSet().where(
      (k) => includeKnown || !known.contains(k),
    );
    final fresh = candidates.where((k) => !seen.contains(k)).toList()
      ..shuffle(rng);
    final old = candidates.where((k) => seen.contains(k)).toList()
      ..shuffle(rng);
    return [...fresh, ...old];
  }

  int get length => _order.length;
  int get position => _pos;
  bool get isEmpty => _order.isEmpty;
  bool get finished => _pos >= _order.length;
  bool get canGoBack => _pos > 0;
  String? get current => finished ? null : _order[_pos];

  void next() {
    if (!finished) _pos++;
  }

  void back() {
    if (_pos > 0) _pos--;
  }

  /// "Sonra tekrar göster": mevcut kartı [gap] kart sonrasına taşır ve ilerler.
  void later({int gap = 5}) {
    if (finished) return;
    final card = _order.removeAt(_pos);
    final at = min(_pos + gap, _order.length);
    _order.insert(at, card);
  }

  /// Bilinen olarak işaretlenen kartı ileride tekrar çıkmaması için sonraki konumlardan çıkarır.
  void removeUpcoming(String key) {
    for (var i = _order.length - 1; i > _pos; i--) {
      if (_order[i] == key) _order.removeAt(i);
    }
  }
}
