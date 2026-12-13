import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:shared_preferences/shared_preferences.dart';

import 'favorites_logic.dart';
import '../../core/services/sync_service.dart';
import '../cards/text_card.dart';
import '../cards/word_card.dart';
import '../library/word_notebook.dart';
import '../../core/tts/english_tts.dart';

const _accentA = Color(0xFFEC407A);
const _accentB = Color(0xFFFF7043);

/// Tüm seviyelerin favorilerini yükler.
Future<(List<FavItem>, Map<String, Set<int>>)> _loadFavorites() async {
  final prefs = await SharedPreferences.getInstance();
  final items = <FavItem>[];
  final sets = <String, Set<int>>{};
  for (final l in kLevels) {
    final words = await loadLevelWords(l);
    final favs = readIntSetPref(prefs, '${l}_favorites');
    sets[l] = favs;
    for (final i in favs) {
      final w = words[i];
      if (w != null) items.add(FavItem(l, i, w));
    }
  }
  return (items, sets);
}

Future<void> _setFavorite(String level, int index, bool fav) async {
  final prefs = await SharedPreferences.getInstance();
  final set = readIntSetPref(prefs, '${level}_favorites');
  fav ? set.add(index) : set.remove(index);
  await writeIntSetPref(prefs, '${level}_favorites', set);
  SyncService().scheduleLevelSync();
}

Future<void> _speak(String t) async {
  if (t.isEmpty) return;
  try {
    await EnglishTts.instance.stop();
    await EnglishTts.instance.speak(t);
  } catch (_) {}
}

// ═════════════════════════════════════════════════════════════════════════════
// Favori listesi
// ═════════════════════════════════════════════════════════════════════════════

/// Favorilerim: tüm seviyelerin favorileri ızgarada, seviye süzgeci ve arama ile.
/// Karta dokununca o kelimeden başlayarak kartlarla çalışma açılır.
/// Geniş ekranda (>= 900 px) solda özet paneli, mobilde tek sütun.
class FavoritesLevelSelector extends StatefulWidget {
  const FavoritesLevelSelector({super.key});

  @override
  State<FavoritesLevelSelector> createState() => _FavoritesLevelSelectorState();
}

class _FavoritesLevelSelectorState extends State<FavoritesLevelSelector> {
  List<FavItem> _all = [];
  bool _loading = true;
  String? _level; // null → tümü
  String _query = '';

  /// Kaydırdıkça artan görünür kart sayısı (hepsini birden çizmemek için).
  static const _pageSize = 24;
  int _shown = _pageSize;
  List<FavItem>? _visibleCache;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final (items, _) = await _loadFavorites();
    if (!mounted) return;
    setState(() {
      _all = items;
      _loading = false;
      _visibleCache = null;
    });
  }

  List<FavItem> get _visible =>
      _visibleCache ??= filterFavorites(_all, level: _level, query: _query);

  /// Liste, arama ya da seviye değişince önbelleği ve sayfalamayı sıfırla.
  void _resetPaging() {
    _visibleCache = null;
    _shown = _pageSize;
  }

  /// Listenin sonuna yaklaşınca bir sonraki parti kartı göster.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis == Axis.vertical &&
        n.metrics.extentAfter < 600 &&
        _shown < _visible.length) {
      setState(() => _shown += _pageSize);
    }
    return false;
  }

  int _count(String l) => _all.where((f) => f.level == l).length;

  Future<void> _study({FavItem? start, bool shuffle = false}) async {
    final list = _visible;
    if (list.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FavoritesPage(
          level: _level == null ? 'ALL' : kLevelLabels[_level]!,
          initialKey: start?.key,
          shuffle: shuffle,
        ),
      ),
    );
    _reload();
  }

  Future<void> _remove(FavItem f) async {
    setState(() {
      _all.removeWhere((e) => e.key == f.key);
      _visibleCache = null;
    });
    await _setFavorite(f.level, f.index, false);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('"${f.english}" favorilerden çıkarıldı'),
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () async {
              await _setFavorite(f.level, f.index, true);
              _reload();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB);

    if (!wide) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: const Text('Favorilerim'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            IconButton(
              tooltip: 'Kelime Defteri',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WordNotebookPage()),
              ),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _reload,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        sliver: SliverList.list(
                          children: [
                            _summaryBanner(compact: true),
                            const SizedBox(height: 14),
                            _searchField(),
                            const SizedBox(height: 10),
                            _levelChips(),
                          ],
                        ),
                      ),
                      ..._gridSlivers(maxTile: 220),
                    ],
                  ),
                ),
              ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 320, child: _sidePanel()),
                Expanded(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(32, 32, 32, 8),
                          sliver: SliverList.list(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: _searchField()),
                                  const SizedBox(width: 16),
                                  _levelChips(),
                                ],
                              ),
                            ],
                          ),
                        ),
                        ..._gridSlivers(maxTile: 240, horizontal: 32),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  // ── Parçalar ─────────────────────────────────────────────────────────────

  Widget _summaryBanner({required bool compact}) {
    final total = _all.length;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_accentA, _accentB],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _accentA.withOpacity(0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.star_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$total favori kelime',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [for (final l in kLevels) '$l: ${_count(l)}'].join('  ·  '),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (total > 0)
            FilledButton.icon(
              onPressed: () => _study(),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _accentA,
              ),
              icon: const Icon(Icons.style_rounded, size: 18),
              label: Text(compact ? 'Çalış' : 'Kartlarla çalış'),
            ),
        ],
      ),
    );
  }

  Widget _searchField() => TextField(
    controller: _searchCtrl,
    onChanged: (v) => setState(() {
      _query = v;
      _resetPaging();
    }),
    decoration: InputDecoration(
      hintText: 'Kelime ya da numara ara',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _query.isEmpty
          ? null
          : IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _searchCtrl.clear();
                setState(() {
                  _query = '';
                  _resetPaging();
                });
              },
            ),
      filled: true,
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );

  Widget _levelChips() {
    Widget chip(String? l, String label, Color color) {
      final selected = _level == l;
      return ChoiceChip(
        selected: selected,
        label: Text(label),
        selectedColor: color.withOpacity(0.18),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: selected ? color : null,
        ),
        side: BorderSide(color: selected ? color : Colors.transparent),
        onSelected: (_) => setState(() {
          _level = l;
          _resetPaging();
        }),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(null, 'Tümü (${_all.length})', _accentA),
          for (final l in kLevels) ...[
            const SizedBox(width: 8),
            chip(l, '${kLevelLabels[l]} (${_count(l)})', kLevelColors[l]!),
          ],
        ],
      ),
    );
  }

  List<Widget> _gridSlivers({required double maxTile, double horizontal = 16}) {
    final list = _visible;
    final shown = _shown.clamp(0, list.length);
    if (list.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _EmptyState(filtered: _all.isNotEmpty),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 24),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: maxTile,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.82,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) => _FavTile(
              item: list[i],
              onTap: () => _study(start: list[i]),
              onRemove: () => _remove(list[i]),
            ),
            childCount: shown,
          ),
        ),
      ),
      if (shown < list.length)
        SliverToBoxAdapter(
          child: _LoadMoreTrigger(
            key: ValueKey(shown),
            onVisible: () {
              if (mounted && _shown < _visible.length) {
                setState(() => _shown += _pageSize);
              }
            },
          ),
        ),
    ];
  }

  Widget _sidePanel() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final total = _all.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: dark
              ? const [Color(0xFF880E4F), Color(0xFF3E1A0F)]
              : const [_accentA, _accentB],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (Navigator.canPop(context))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: IconButton(
                tooltip: 'Geri',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.15),
                ),
              ),
            ),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.star_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Favorilerim',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Çalışırken ⭐ ile işaretlediğin kelimeler burada. Karta dokun, o kelimeden başlayarak çalış.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            '$total',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 44,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            'favori kelime',
            style: TextStyle(color: Colors.white.withOpacity(0.85)),
          ),
          const SizedBox(height: 20),
          for (final l in kLevels)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      l,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : _count(l) / total,
                        minHeight: 7,
                        color: Colors.white,
                        backgroundColor: Colors.white.withOpacity(0.2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${_count(l)}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const Spacer(),
          if (total > 0) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _study(),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _accentA,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.style_rounded),
                label: const Text(
                  'Kartlarla çalış',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _study(shuffle: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.shuffle),
                label: const Text('Karışık çalış'),
              ),
            ),
            const SizedBox(height: 10),
          ],
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WordNotebookPage()),
              ),
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Kelime Defterim'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste sonundaki yükleniyor göstergesi. Ekrana (önbellek alanına) girip
/// çizildiğinde bir sonraki partiyi ister; ekran ilk partiyle dolmasa da
/// (kaydırma olmasa da) yükleme sürer.
class _LoadMoreTrigger extends StatefulWidget {
  final VoidCallback onVisible;
  const _LoadMoreTrigger({super.key, required this.onVisible});

  @override
  State<_LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<_LoadMoreTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onVisible());
  }

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: 32, top: 8),
    child: Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
    ),
  );
}

class _FavTile extends StatefulWidget {
  final FavItem item;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  const _FavTile({
    required this.item,
    required this.onTap,
    required this.onRemove,
  });

  @override
  State<_FavTile> createState() => _FavTileState();
}

class _FavTileState extends State<_FavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.item;
    final c = kLevelColors[f.level]!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1A1A1A) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _hover ? c.withOpacity(0.6) : c.withOpacity(0.2),
              width: _hover ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: _hover
                    ? c.withOpacity(0.2)
                    : Colors.black.withOpacity(dark ? 0.25 : 0.05),
                blurRadius: _hover ? 18 : 8,
                offset: Offset(0, _hover ? 8 : 2),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      kLevelLabels[f.level]!,
                      style: TextStyle(
                        color: c,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '#${f.index}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Favoriden çıkar',
                    onPressed: widget.onRemove,
                    icon: const Icon(Icons.star_rounded, color: Colors.amber),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        f.english,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: c,
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _speak(f.english),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.volume_up_rounded,
                          size: 18,
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FutureBuilder<Map<int, TextCard>>(
                    future: loadTextCards(f.level),
                    initialData: loadedTextCards(f.level),
                    builder: (context, snap) {
                      if (!snap.hasData) return const SizedBox.shrink();
                      final card = snap.data![f.index];
                      if (card != null)
                        return _FavTextPreview(card: card, level: f.level);
                      return const MissingCard();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Favori kartındaki kısa metin önizlemesi: okunuş, Türkçe anlamlar ve
/// renkli ilk örnek cümle (İngilizce + Türkçe).
class _FavTextPreview extends StatelessWidget {
  final TextCard card;
  final String level;
  const _FavTextPreview({required this.card, required this.level});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final hint = theme.hintColor;

    TextSpan spanOf(CardSpan s, Color base) => cardMarkSpan(
      s,
      dark: dark,
      base: base,
      accent: cardAccent(level, dark),
    );

    final first = card.sentences.isEmpty ? null : card.sentences.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (card.pron.isNotEmpty)
          Text(
            card.pron,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: hint),
          ),
        if (card.meanings.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            card.meanings.join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ink,
              height: 1.25,
            ),
          ),
        ],
        if (first != null) ...[
          const SizedBox(height: 8),
          Flexible(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: ink.withOpacity(0.04),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        children: [for (final p in first.en) spanOf(p, ink)],
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, height: 1.35),
                    ),
                  ),
                  if (first.tr.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          children: [for (final p in first.tr) spanOf(p, hint)],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, height: 1.3),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool filtered;
  const _EmptyState({required this.filtered});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: _accentA.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                filtered
                    ? Icons.search_off_rounded
                    : Icons.star_outline_rounded,
                size: 46,
                color: _accentA,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              filtered ? 'Eşleşen favori yok' : 'Henüz favorin yok',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              filtered
                  ? 'Aramayı ya da seviye seçimini değiştir.'
                  : 'Kelime Öğren ya da Random Öğren\'de kartın üstündeki ⭐ ile favori ekleyebilirsin.',
              textAlign: TextAlign.center,
              style: TextStyle(color: hint),
            ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Favorilerle kart çalışması
// ═════════════════════════════════════════════════════════════════════════════

/// Favorilerle çevrilen kart çalışması.
///
/// [level]: 'A1-A2' | 'B1-B2' | 'C1-C2' | 'ALL'. [initialKey] ('A:12') verilirse
/// o kelimeden başlar. [shuffle] ise sıra karıştırılır.
/// Mobil: kaydırarak gezinme. Web: sağda favori listesi + klavye kısayolları.
class FavoritesPage extends StatefulWidget {
  final String level;
  final String? initialKey;
  final bool shuffle;
  const FavoritesPage({
    super.key,
    required this.level,
    this.initialKey,
    this.shuffle = false,
  });

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  final FocusNode _focus = FocusNode();
  List<FavItem> _items = [];
  final Set<String> _removed = {};
  int _pos = 0;
  bool _flipped = false;
  bool _loading = true;
  bool _enFirst = true;

  String? get _levelFilter =>
      widget.level == 'ALL' ? null : levelLetterOf(widget.level);
  FavItem? get _current => _items.isEmpty ? null : _items[_pos];

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _enFirst = prefs.getBool('random_en_first') ?? true;
    final (all, _) = await _loadFavorites();
    var items = filterFavorites(all, level: _levelFilter);
    if (widget.shuffle) items.shuffle(Random());
    final start = widget.initialKey == null
        ? 0
        : items.indexWhere((f) => f.key == widget.initialKey);
    if (!mounted) return;
    setState(() {
      _items = items;
      _pos = max(0, start);
      _loading = false;
    });
    _focus.requestFocus();
  }

  void _go(int delta) {
    if (_items.isEmpty) return;
    setState(() {
      _pos = (_pos + delta) % _items.length;
      if (_pos < 0) _pos += _items.length;
      _flipped = false;
    });
  }

  void _jumpTo(int i) => setState(() {
    _pos = i;
    _flipped = false;
  });

  void _flip() {
    if (_current != null) setState(() => _flipped = !_flipped);
  }

  void _shuffle() {
    setState(() {
      _items.shuffle(Random());
      _pos = 0;
      _flipped = false;
    });
  }

  Future<void> _toggleFav() async {
    final f = _current;
    if (f == null) return;
    final nowFav = _removed.contains(f.key);
    setState(() => nowFav ? _removed.remove(f.key) : _removed.add(f.key));
    await _setFavorite(f.level, f.index, nowFav);
    if (!mounted || nowFav) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('"${f.english}" favorilerden çıkarıldı'),
        ),
      );
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || _current == null) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      _flip();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _go(1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
    } else if (k == LogicalKeyboardKey.keyF) {
      _toggleFav();
    } else if (k == LogicalKeyboardKey.keyS) {
      _speak(_current!.english);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final f = _current;
    final isFav = f != null && !_removed.contains(f.key);
    final title = widget.level == 'ALL'
        ? 'Favori Kartlarım'
        : '${widget.level} Favoriler';
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            if (_items.length > 1)
              IconButton(
                tooltip: 'Karıştır',
                icon: const Icon(Icons.shuffle),
                onPressed: _shuffle,
              ),
            IconButton(
              tooltip: _enFirst ? 'Ön yüz: İngilizce' : 'Ön yüz: Türkçe',
              icon: Text(
                _enFirst ? 'EN' : 'TR',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              onPressed: () => setState(() {
                _enFirst = !_enFirst;
                _flipped = false;
              }),
            ),
            if (f != null)
              IconButton(
                tooltip: isFav ? 'Favoriden çıkar' : 'Favorilere geri ekle',
                icon: Icon(
                  isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFav ? Colors.amber : null,
                ),
                onPressed: _toggleFav,
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : (f == null
                  ? const _EmptyState(filtered: false)
                  : (wide ? _wide(f) : _mobile(f))),
      ),
    );
  }

  Widget _card(FavItem f, {required bool large}) => WordFlipCard(
    level: f.level,
    index: f.index,
    english: f.english,
    enFirst: _enFirst,
    flipped: _flipped,
    known: false,
    large: large,
    badge: '#${f.index}',
    onFlip: _flip,
    onSpeak: () => _speak(f.english),
  );

  Widget _progress() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Text(
            '${_pos + 1} / ${_items.length}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
          const SizedBox(width: 4),
          Text('${_items.length - _removed.length} favori'),
        ],
      ),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: (_pos + 1) / _items.length,
          minHeight: 5,
          color: _accentA,
          backgroundColor: _accentA.withOpacity(0.12),
        ),
      ),
    ],
  );

  Widget _nav({required bool showKeys}) => Row(
    children: [
      IconButton.outlined(
        tooltip: 'Önceki',
        onPressed: () => _go(-1),
        icon: const Icon(Icons.arrow_back),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: FilledButton.icon(
          onPressed: _flip,
          icon: const Icon(Icons.flip),
          label: Text(
            '${_flipped ? 'Ön yüze dön' : 'Kartı Çevir'}${showKeys ? '  (Boşluk)' : ''}',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _accentA,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
        ),
      ),
      const SizedBox(width: 10),
      IconButton.outlined(
        tooltip: 'Sonraki',
        onPressed: () => _go(1),
        icon: const Icon(Icons.arrow_forward),
      ),
    ],
  );

  Widget _mobile(FavItem f) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          _progress(),
          const SizedBox(height: 14),
          Expanded(
            child: GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -250) _go(1);
                if (v > 250) _go(-1);
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(f.key),
                  child: _card(f, large: false),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Kaydır: ← sonraki · → önceki',
            style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 10),
          _nav(showKeys: false),
        ],
      ),
    ),
  );

  Widget _wide(FavItem f) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _progress(),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 400,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: KeyedSubtree(
                            key: ValueKey(f.key),
                            child: _card(f, large: true),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _nav(showKeys: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: 300,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF161616) : Colors.white,
            border: Border(
              left: BorderSide(color: dark ? Colors.white10 : Colors.black12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'Favori listesi',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final it = _items[i];
                    final c = kLevelColors[it.level]!;
                    final removed = _removed.contains(it.key);
                    return ListTile(
                      dense: true,
                      selected: i == _pos,
                      selectedTileColor: _accentA.withOpacity(0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () => _jumpTo(i),
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: c,
                        child: Text(
                          it.level,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      title: Text(
                        it.english,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: removed
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      trailing: Text(
                        '#${it.index}',
                        style: TextStyle(color: Theme.of(context).hintColor),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              const Padding(
                padding: EdgeInsets.all(20),
                child: ShortcutList(
                  items: [
                    ('Boşluk', 'Kartı çevir'),
                    ('← →', 'Önceki / sonraki'),
                    ('F', 'Favoriden çıkar / geri ekle'),
                    ('S', 'Dinle'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
