import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/verbs/verbs_data.dart';
import 'package:learn_words/features/verbs/verbs_logic.dart';

VerbData v(String a, String b, String c) =>
    VerbData(turkish: 'x', baseForm: a, pastSimple: b, pastParticiple: c);

void main() {
  test('kalıplar doğru sınıflanır', () {
    expect(VerbsLogic.patternOf(v('cut', 'cut', 'cut')), VerbPattern.aaa);
    expect(VerbsLogic.patternOf(v('buy', 'bought', 'bought')), VerbPattern.abb);
    expect(VerbsLogic.patternOf(v('run', 'ran', 'run')), VerbPattern.aba);
    expect(
      VerbsLogic.patternOf(v('write', 'wrote', 'written')),
      VerbPattern.abc,
    );
    expect(VerbsLogic.patternOf(v('beat', 'beat', 'beaten')), VerbPattern.abc);
  });

  test('tüm veri setinde her fiilin bir kalıbı ve benzersiz anahtarı var', () {
    final keys = VerbsDataset.verbs.map(VerbsLogic.keyOf).toSet();
    expect(keys.length, VerbsDataset.verbs.length);
    final counts = <VerbPattern, int>{};
    for (final verb in VerbsDataset.verbs) {
      counts.update(
        VerbsLogic.patternOf(verb),
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
    expect(counts.keys.toSet(), VerbPattern.values.toSet());
  });

  test('cevap kontrolü: büyük harf ve boşluk önemsiz', () {
    expect(VerbsLogic.checkForm('  Bought ', 'bought'), isTrue);
    expect(VerbsLogic.checkForm('buyed', 'bought'), isFalse);
    expect(VerbsLogic.checkForm('', 'cut'), isFalse);
  });

  test('İngiliz/Amerikan alternatifleri kabul edilir', () {
    expect(VerbsLogic.checkForm('learned', 'learnt'), isTrue);
    expect(VerbsLogic.checkForm('gotten', 'got'), isTrue);
    expect(VerbsLogic.display('learnt'), 'learnt (learned)');
    expect(VerbsLogic.display('bought'), 'bought');
  });

  test('arama Türkçe ve tüm hallerde çalışır', () {
    final verb = v('write', 'wrote', 'written');
    expect(VerbsLogic.matchesQuery(verb, 'WROTE'), isTrue);
    expect(VerbsLogic.matchesQuery(verb, 'x'), isTrue);
    expect(VerbsLogic.matchesQuery(verb, 'zzz'), isFalse);
  });
}
