/// Düzensiz fiiller: kalıp grupları ve cevap kontrolü.
///
/// Firebase'e bağımlı değildir; saf mantıktır ve birim testlerle doğrulanır.
library;

import 'verbs_data.dart';

/// Üç halin birbirine benzerliğine göre kalıp.
enum VerbPattern { aaa, abb, aba, abc }

extension VerbPatternX on VerbPattern {
  String get label => switch (this) {
    VerbPattern.aaa => 'Üçü aynı',
    VerbPattern.abb => '2. ve 3. aynı',
    VerbPattern.aba => '1. ve 3. aynı',
    VerbPattern.abc => 'Hepsi farklı',
  };

  String get example => switch (this) {
    VerbPattern.aaa => 'cut · cut · cut',
    VerbPattern.abb => 'buy · bought · bought',
    VerbPattern.aba => 'run · ran · run',
    VerbPattern.abc => 'write · wrote · written',
  };
}

class VerbsLogic {
  static String keyOf(VerbData v) => 'v:${v.baseForm.toLowerCase()}';

  static VerbPattern patternOf(VerbData v) {
    final a = v.baseForm.toLowerCase();
    final b = v.pastSimple.toLowerCase();
    final c = v.pastParticiple.toLowerCase();
    if (a == b && b == c) return VerbPattern.aaa;
    if (b == c) return VerbPattern.abb;
    if (a == c) return VerbPattern.aba;
    return VerbPattern.abc; // beat · beat · beaten gibi karışıklar da burada
  }

  /// İngiliz/Amerikan yazımı farkları: ikisi de doğru kabul edilir.
  static const Map<String, List<String>> _alternatives = {
    'learnt': ['learned'],
    'burnt': ['burned'],
    'got': ['gotten'],
    'lit': ['lighted'],
    'hung': ['hanged'],
  };

  static String _norm(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Verilen cevap beklenen hal için doğru mu?
  static bool checkForm(String input, String expected) {
    final n = _norm(input);
    if (n.isEmpty) return false;
    final e = _norm(expected);
    if (n == e) return true;
    return (_alternatives[e] ?? const []).contains(n);
  }

  /// Ekranda gösterim: "learnt (learned)".
  static String display(String form) {
    final alts = _alternatives[form.toLowerCase()];
    return alts == null ? form : '$form (${alts.join(', ')})';
  }

  static bool matchesQuery(VerbData v, String query) {
    final q = _norm(query);
    if (q.isEmpty) return true;
    return v.baseForm.toLowerCase().contains(q) ||
        v.pastSimple.toLowerCase().contains(q) ||
        v.pastParticiple.toLowerCase().contains(q) ||
        v.turkish.toLowerCase().contains(q);
  }
}
