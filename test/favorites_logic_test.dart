import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/favorites/favorites_logic.dart';

void main() {
  const items = [
    FavItem('B', 5, 'bridge'),
    FavItem('A', 12, 'apple'),
    FavItem('A', 3, 'brown'),
    FavItem('C', 7, 'abridge'),
  ];

  test('seviye ve numaraya göre sıralı', () {
    expect(filterFavorites(items).map((f) => f.key), [
      'A:3',
      'A:12',
      'B:5',
      'C:7',
    ]);
  });

  test('seviye süzme', () {
    expect(filterFavorites(items, level: 'A').length, 2);
    expect(filterFavorites(items, level: 'C').single.english, 'abridge');
  });

  test('metin ve numara arama', () {
    expect(filterFavorites(items, query: 'BRID').map((f) => f.english), [
      'bridge',
      'abridge',
    ]);
    expect(filterFavorites(items, query: ' 12 ').single.english, 'apple');
    expect(filterFavorites(items, level: 'B', query: 'apple'), isEmpty);
  });
}
