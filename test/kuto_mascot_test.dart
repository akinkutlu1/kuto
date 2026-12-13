import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/core/mascot/kuto_mascot.dart';
import 'package:learn_words/core/mascot/kuto_painter.dart';

void main() {
  test('boşta nefes alır ve 4 saniyede bir göz kırpar', () {
    expect(kutoPoseAt(KutoMood.idle, 1.0).blink, 0);
    expect(kutoPoseAt(KutoMood.idle, 3.09).blink, greaterThan(0.9));
    expect(kutoPoseAt(KutoMood.idle, 7.09).blink, greaterThan(0.9));
    for (var t = 0.0; t < 4; t += 0.1) {
      expect(kutoPoseAt(KutoMood.idle, t).bob.abs(), lessThanOrEqualTo(1.6));
    }
  });

  test('sevinçte zıplar, yere değerken ezilir', () {
    final top = kutoPoseAt(KutoMood.happy, 0.4); // zıplamanın tepesi
    final ground = kutoPoseAt(KutoMood.happy, 0.0);
    expect(top.bob, lessThan(-17));
    expect(top.wing, lessThan(-0.4));
    expect(ground.bob, closeTo(0, 0.01));
    expect(ground.squash, lessThan(1));
  });

  test('üzgün ve uykulu duruşlar', () {
    expect(kutoPoseAt(KutoMood.sad, 1).tilt, greaterThan(0.1));
    expect(kutoPoseAt(KutoMood.sleep, 1).mood, KutoMood.sleep);
  });

  testWidgets('maskot çizilir ve dokununca hata vermez', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: KutoMascot(size: 100))),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(KutoMascot));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel('Kuto, kuzgun maskot'), findsOneWidget);
  });
}
