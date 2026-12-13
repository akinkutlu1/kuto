/// Favoriler listesinin saf mantığı: süzme, arama ve sıralama.
/// Flutter/Firebase bağımsızdır; birim testlerle doğrulanır.
library;

class FavItem {
  final String level; // 'A' | 'B' | 'C'
  final int index;
  final String english;
  const FavItem(this.level, this.index, this.english);

  String get key => '$level:$index';
}

/// [level] null ise tüm seviyeler. [query] İngilizce kelimede geçen metin
/// ya da tam kelime numarası olabilir. Sonuç seviye, sonra numara sırasında.
List<FavItem> filterFavorites(
  Iterable<FavItem> items, {
  String? level,
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  final n = int.tryParse(q);
  final out =
      items.where((f) {
        if (level != null && f.level != level) return false;
        if (q.isEmpty) return true;
        if (n != null) return f.index == n;
        return f.english.toLowerCase().contains(q);
      }).toList()..sort((a, b) {
        final c = a.level.compareTo(b.level);
        return c != 0 ? c : a.index.compareTo(b.index);
      });
  return out;
}
