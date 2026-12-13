import 'package:flutter/material.dart';

import 'review_page.dart';
import 'review_service.dart';
import '../../core/mascot/kuto_mascot.dart';

/// "Günün Tekrarı" kartı: bugün kaç tekrar/yeni kart olduğunu gösterir,
/// dokununca tekrar oturumunu açar. Öğren ekranında ve Kütüphanem'de kullanılır.
class ReviewTodayCard extends StatefulWidget {
  const ReviewTodayCard({super.key});

  @override
  State<ReviewTodayCard> createState() => _ReviewTodayCardState();
}

class _ReviewTodayCardState extends State<ReviewTodayCard> {
  ({int due, int fresh, int total})? _counts;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _refresh(syncFirst: true);
  }

  Future<void> _refresh({bool syncFirst = false}) async {
    await _loadCounts();
    if (syncFirst) {
      try {
        await ReviewService().reconcile();
        await _loadCounts();
      } catch (_) {}
    }
  }

  Future<void> _loadCounts() async {
    final c = await ReviewService().todayCounts();
    if (mounted) setState(() => _counts = c);
  }

  Future<void> _open() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ReviewPage()),
    );
    _loadCounts();
  }

  @override
  Widget build(BuildContext context) {
    final c = _counts;
    final pending = c == null ? 0 : c.due + c.fresh;
    final empty = c != null && c.total == 0;
    final finished = c != null && !empty && pending == 0;

    final String title;
    final String subtitle;
    if (c == null) {
      title = 'Günün Tekrarı';
      subtitle = 'Yükleniyor...';
    } else if (empty) {
      title = 'Günün Tekrarı';
      subtitle =
          'Defterlerine kelime veya cümle ekle, tekrarlar burada başlasın';
    } else if (finished) {
      title = 'Bugünkü tekrarlar bitti 🎉';
      subtitle = 'Yarın yeni kartlar seni bekliyor';
    } else {
      title = 'Bugün $pending tekrarın var';
      final parts = <String>[
        if (c.due > 0) '${c.due} tekrar',
        if (c.fresh > 0) '${c.fresh} yeni kart',
      ];
      subtitle = '${parts.join(' · ')} · defterlerinden ve fiillerden';
    }

    final colors = finished || empty
        ? const [Color(0xFF26A69A), Color(0xFF00897B)]
        : const [Color(0xFFFF7043), Color(0xFFE53935)];

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _open,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: colors.last.withOpacity(_hovered ? 0.35 : 0.2),
                blurRadius: _hovered ? 24 : 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                // Kuto: tekrar varsa bekler, bittiyse sevinir, defter boşsa uyur.
                child: KutoMascot(
                  size: 60,
                  interactive: false,
                  mood: finished
                      ? KutoMood.happy
                      : empty
                      ? KutoMood.sleep
                      : KutoMood.idle,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (pending > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Başla',
                    style: TextStyle(
                      color: colors.last,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                const Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.white,
                  size: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
