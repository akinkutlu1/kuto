/// A, B ve C seviyesi kartları alfabetik sıradan sabit bir karışık sıraya
/// taşındı (sürüm 2, tool/shuffle_cards.py). Eski numaralarla kaydedilmiş
/// kullanıcı verisi (favoriler, Kelime Kutum, kaldığı yer) her seviye için bir
/// kez yeni numaralara çevrilir: cihazda [migrateCardOrderLocal], bulutta
/// `SyncService` içinde `a_order` / `b_order` / `c_order` alanlarıyla.
library;

import 'package:shared_preferences/shared_preferences.dart';

part 'card_order_a.dart';
part 'card_order_b.dart';
part 'card_order_c.dart';

/// Buluttaki kullanıcı dokümanında ve cihazda tutulan sürüm.
const int cardOrderVersion = 2;

/// Seviye → (eski numara - 1 → yeni numara).
const Map<String, List<int>> _newOfOld = {
  'A': _aNewOfOld,
  'B': _bNewOfOld,
  'C': _cNewOfOld,
};

/// Sırası karıştırılmış seviyeler.
Iterable<String> get shuffledLevels => _newOfOld.keys;

/// Buluttaki sürüm alanı: `a_order`, `b_order`, `c_order`.
String cardOrderField(String level) => '${level.toLowerCase()}_order';

String _localFlag(String level) => '${level.toLowerCase()}_order_version';

/// Eski numara → yeni numara. Seviye karıştırılmamışsa ya da numara aralık
/// dışıysa olduğu gibi döner.
int newCardIndex(String level, int old) {
  final t = _newOfOld[level];
  return t != null && old >= 1 && old <= t.length ? t[old - 1] : old;
}

/// Kelime listesinde gösterilmeyen kartlar (yeni numaralarla): B seviyesinde
/// eski 181–190 numaralı 10 kart kasıtlı olarak listeye alınmaz.
Set<int> hiddenCardIndices(String level) => level == 'B'
    ? {for (var old = 181; old <= 190; old++) newCardIndex('B', old)}
    : const {};

/// Sayı listesini (favoriler / öğrenilenler) yeni numaralara çevirir.
List<String> remapIndexList(String level, Iterable<Object?> values) {
  final out = <int>{};
  for (final v in values) {
    final n = v is num ? v.toInt() : int.tryParse('$v');
    if (n != null && n > 0) out.add(newCardIndex(level, n));
  }
  return (out.toList()..sort()).map((e) => '$e').toList();
}

/// Cihazdaki seviye anahtarlarını (oturumsuz ve her kullanıcıya ait olanlar)
/// her seviye için bir kez yeni numaralara çevirir. Uygulama açılırken, veri
/// okunmadan önce çağrılmalı.
Future<void> migrateCardOrderLocal() async {
  final prefs = await SharedPreferences.getInstance();
  for (final level in shuffledLevels) {
    final flag = _localFlag(level);
    if ((prefs.getInt(flag) ?? 0) >= cardOrderVersion) continue;
    bool owns(String key, String base) =>
        key == '${level}_$base' || key.endsWith('_${level}_$base');
    for (final key in prefs.getKeys().toList()) {
      if (owns(key, 'favorites') || owns(key, 'learned')) {
        final v = prefs.getStringList(key);
        if (v != null) await prefs.setStringList(key, remapIndexList(level, v));
      } else if (owns(key, 'word_index')) {
        final v = prefs.get(key);
        if (v is int) await prefs.setInt(key, newCardIndex(level, v));
      }
    }
    await prefs.setInt(flag, cardOrderVersion);
  }
}
