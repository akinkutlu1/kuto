import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/core/services/srs_scheduler.dart';

void main() {
  final now = DateTime(2026, 12, 10, 15, 30);
  final today = DateTime(2026, 12, 10);
  int daysUntil(ReviewState s) =>
      DateTime.fromMillisecondsSinceEpoch(s.dueMs).difference(today).inDays;

  group('SrsScheduler', () {
    test('yeni kart her zaman vadesi gelmiş sayılır', () {
      expect(SrsScheduler.isDue(null, now), isTrue);
    });

    test('yeni kart: Bildim → 3 gün, Zorlandım → 1 gün, Bilmedim → 1 gün', () {
      expect(daysUntil(SrsScheduler.rate(null, ReviewRating.good, now)), 3);
      expect(daysUntil(SrsScheduler.rate(null, ReviewRating.hard, now)), 1);
      expect(daysUntil(SrsScheduler.rate(null, ReviewRating.again, now)), 1);
    });

    test('art arda Bildim aralığı büyütür ve son kutuda durur', () {
      ReviewState? s;
      final seen = <int>[];
      for (var i = 0; i < 10; i++) {
        s = SrsScheduler.rate(s, ReviewRating.good, now);
        seen.add(daysUntil(s));
      }
      expect(seen.take(6).toList(), [3, 7, 14, 30, 60, 120]);
      expect(seen.last, 120);
      expect(s!.box, SrsScheduler.maxBox);
      expect(s.reps, 10);
    });

    test('Bilmedim kutuyu sıfırlar ve hata sayısını artırır', () {
      var s = SrsScheduler.rate(null, ReviewRating.good, now);
      s = SrsScheduler.rate(s, ReviewRating.good, now); // kutu 2
      s = SrsScheduler.rate(s, ReviewRating.again, now);
      expect(s.box, 0);
      expect(s.lapses, 1);
      expect(daysUntil(s), 1);
    });

    test('Zorlandım kutuyu korur, aralığı yarıya indirir', () {
      var s = SrsScheduler.rate(null, ReviewRating.good, now);
      s = SrsScheduler.rate(s, ReviewRating.good, now); // kutu 2 (7 gün)
      final h = SrsScheduler.rate(s, ReviewRating.hard, now);
      expect(h.box, 2);
      expect(daysUntil(h), 3);
    });

    test('vade gün bazlıdır: yarın gece yarısından itibaren görünür', () {
      final s = SrsScheduler.rate(null, ReviewRating.again, now);
      expect(SrsScheduler.isDue(s, now), isFalse);
      expect(SrsScheduler.isDue(s, DateTime(2026, 12, 11, 0, 5)), isTrue);
    });

    test('JSON gidiş-dönüş', () {
      final s = SrsScheduler.rate(null, ReviewRating.good, now);
      final back = ReviewState.fromJson(s.toJson());
      expect(back.box, s.box);
      expect(back.dueMs, s.dueMs);
      expect(back.reps, s.reps);
    });

    test('etiketler', () {
      expect(SrsScheduler.intervalLabel(1), 'yarın');
      expect(SrsScheduler.intervalLabel(3), '3 gün');
      expect(SrsScheduler.intervalLabel(14), '2 hafta');
      expect(SrsScheduler.intervalLabel(60), '2 ay');
    });
  });
}
