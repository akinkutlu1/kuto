import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../favorites/favorites.dart';
import 'notebook_quiz_page.dart';
import '../review/review_today_card.dart';
import 'sentence_notebook.dart';
import 'sentence_notebook_service.dart';
import '../../core/services/sync_service.dart';
import 'word_notebook.dart';

/// Kütüphanem: kullanıcının kendi topladığı her şeyin tek adresi.
/// Kelime Defterim, Cümle & Bağlam Defterim ve Favori Kelimeler burada.
///
/// Geniş ekran (>= 900 px): solda özet paneli, sağda büyük kartlar.
/// Mobil: üstte özet şeridi, altında tek sütun kartlar.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  int _words = 0;
  int _sentences = 0;
  int _contexts = 0;
  int _favorites = 0;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    final prefs = await SharedPreferences.getInstance();
    final sync = SyncService();
    int words = 0;
    try {
      final raw = prefs.getString(sync.prefKey('notebook_words')) ?? '[]';
      words = (json.decode(raw) as List).length;
    } catch (_) {}
    final favs = ['A', 'B', 'C']
        .map(
          (l) =>
              (prefs.getStringList(sync.prefKey('${l}_favorites')) ?? const [])
                  .length,
        )
        .fold<int>(0, (a, b) => a + b);
    final sc = await SentenceNotebookService().counts();
    if (!mounted) return;
    setState(() {
      _words = words;
      _sentences = sc.sentences;
      _contexts = sc.contexts;
      _favorites = favs;
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _loadCounts();
  }

  List<_LibraryItem> get _items => [
    _LibraryItem(
      title: 'Kelime Defterim',
      subtitle: 'Kendi eklediğin kelimeler ve anlamları',
      countLabel: '$_words kelime',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF1E88E5),
      onTap: () => _open(const WordNotebookPage()),
    ),
    _LibraryItem(
      title: 'Cümle & Bağlam Defterim',
      subtitle: 'Gördüğün cümleler ve kelimelerin geçtiği bağlamlar',
      countLabel: '$_sentences cümle · $_contexts bağlam',
      icon: Icons.format_quote_rounded,
      color: const Color(0xFF7E57C2),
      onTap: () => _open(const SentenceNotebookPage()),
    ),
    _LibraryItem(
      title: 'Defterimden Test',
      subtitle:
          'Kendi kelime ve cümlelerinden şıklı, yazmalı, boşluk doldurmalı test',
      countLabel: 'Kelime · Cümle · Bağlam',
      icon: Icons.quiz_rounded,
      color: const Color(0xFF3949AB),
      onTap: () => _open(const NotebookQuizPage()),
    ),
    _LibraryItem(
      title: 'Favori Kelimelerim',
      subtitle: 'Çalışırken favorilediğin seviye kelimeleri',
      countLabel: '$_favorites favori',
      icon: Icons.favorite_rounded,
      color: const Color(0xFFE53935),
      onTap: () => _open(const FavoritesLevelSelector()),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return wide ? _buildWide(context) : _buildMobile(context);
  }

  // ── Mobil ────────────────────────────────────────────────────────────────

  Widget _buildMobile(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kütüphanem'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: RefreshIndicator(
        onRefresh: _loadCounts,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _SummaryStrip(
              total: _words + _sentences + _contexts,
              words: _words,
              sentences: _sentences + _contexts,
            ),
            const SizedBox(height: 12),
            const ReviewTodayCard(),
            const SizedBox(height: 20),
            for (final it in items) ...[
              _LibraryCard(item: it, compact: true),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  // ── Web / geniş ekran ────────────────────────────────────────────────────

  Widget _buildWide(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final items = _items;
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: 320,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: dark
                      ? [const Color(0xFF311B92), const Color(0xFF1A0F4B)]
                      : [const Color(0xFF7E57C2), primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.local_library_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Kütüphanem',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Kendi topladığın kelimeler,\ncümleler ve bağlamlar tek yerde.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                  const Spacer(),
                  _HeroStat(value: _words, label: 'kelime'),
                  const SizedBox(height: 12),
                  _HeroStat(value: _sentences, label: 'cümle'),
                  const SizedBox(height: 12),
                  _HeroStat(value: _contexts, label: 'bağlam'),
                  const SizedBox(height: 12),
                  _HeroStat(value: _favorites, label: 'favori'),
                ],
              ),
            ),
          ),
          Expanded(
            child: Container(
              color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
              child: LayoutBuilder(
                builder: (context, c) {
                  final cols = c.maxWidth >= 1100 ? 2 : 1;
                  const pad = 32.0;
                  const gap = 16.0;
                  final cardW =
                      (c.maxWidth - pad * 2 - gap * (cols - 1)) / cols;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(pad),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const ReviewTodayCard(),
                        const SizedBox(height: gap),
                        Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final it in items)
                              SizedBox(
                                width: cardW,
                                child: _LibraryCard(item: it, compact: false),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryItem {
  final String title;
  final String subtitle;
  final String countLabel;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _LibraryItem({
    required this.title,
    required this.subtitle,
    required this.countLabel,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _LibraryCard extends StatefulWidget {
  final _LibraryItem item;
  final bool compact;
  const _LibraryCard({required this.item, required this.compact});

  @override
  State<_LibraryCard> createState() => _LibraryCardState();
}

class _LibraryCardState extends State<_LibraryCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final compact = widget.compact;
    final iconSize = compact ? 52.0 : 64.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: it.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.all(compact ? 16 : 24),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1A1A1A) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered
                  ? it.color.withOpacity(0.6)
                  : (dark ? Colors.white10 : Colors.black12),
              width: _hovered ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: _hovered
                    ? it.color.withOpacity(0.18)
                    : Colors.black.withOpacity(dark ? 0.25 : 0.05),
                blurRadius: _hovered ? 24 : 8,
                offset: Offset(0, _hovered ? 8 : 2),
              ),
            ],
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: iconSize,
                height: iconSize,
                decoration: BoxDecoration(
                  color: _hovered || compact
                      ? it.color
                      : it.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(compact ? 26 : 16),
                ),
                child: Icon(
                  it.icon,
                  color: _hovered || compact ? Colors.white : it.color,
                  size: compact ? 26 : 30,
                ),
              ),
              SizedBox(width: compact ? 14 : 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      it.title,
                      style: TextStyle(
                        fontSize: compact ? 17 : 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      it.subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: dark ? Colors.white60 : const Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: it.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        it.countLabel,
                        style: TextStyle(
                          color: it.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: _hovered
                    ? it.color
                    : (dark ? Colors.white38 : Colors.black26),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  final int total;
  final int words;
  final int sentences;
  const _SummaryStrip({
    required this.total,
    required this.words,
    required this.sentences,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7E57C2), Color(0xFF1E88E5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.local_library_rounded,
            color: Colors.white,
            size: 36,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$total kayıt',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '$words kelime · $sentences cümle/bağlam',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final int value;
  final String label;
  const _HeroStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        SizedBox(
          width: 64,
          child: Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          label,
          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14),
        ),
      ],
    );
  }
}
