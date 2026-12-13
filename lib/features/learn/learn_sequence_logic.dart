/// Kelime Öğren'in sıralı ilerlemesi: kelime listesindeki numaralar sırayla
/// gezilir, Kelime Kutum'daki (atlanacak) kelimeler geçilir.
/// Listede boşluk olabilir (ör. B seviyesinde silinmiş numaralar).
/// Flutter bağımsızdır; birim testlerle doğrulanır.
library;

class LearnSequence {
  final List<int> keys;

  LearnSequence(Iterable<int> indices)
    : keys = indices.toSet().toList()..sort();

  int get length => keys.length;
  bool get isEmpty => keys.isEmpty;

  /// [current]'ten sonraki, [skip] içinde olmayan ilk kelime; yoksa null.
  int? next(int current, Set<int> skip) {
    for (final k in keys) {
      if (k > current && !skip.contains(k)) return k;
    }
    return null;
  }

  /// [current]'ten önceki, [skip] içinde olmayan son kelime; yoksa null.
  int? prev(int current, Set<int> skip) {
    for (final k in keys.reversed) {
      if (k < current && !skip.contains(k)) return k;
    }
    return null;
  }

  /// Kaldığı yerden devam: kayıtlı kelime geçerliyse o, değilse sonraki
  /// açık kelime, o da yoksa baştan ilk açık kelime. Hepsi atlanacaksa null.
  int? resume(int saved, Set<int> skip) {
    if (keys.contains(saved) && !skip.contains(saved)) return saved;
    return next(saved, skip) ?? next(0, skip);
  }

  /// Numaraya git: tam eşleşme yoksa o numaradan sonraki ilk kelime, o da
  /// yoksa son kelime.
  int? nearest(int target) {
    if (keys.isEmpty) return null;
    for (final k in keys) {
      if (k >= target) return k;
    }
    return keys.last;
  }

  /// 1'den başlayan sıra (listede kaçıncı kelime).
  int positionOf(int index) {
    var n = 0;
    for (final k in keys) {
      if (k > index) break;
      n++;
    }
    return n;
  }
}
