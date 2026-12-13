import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'random_deck_logic.dart';
import '../../core/services/sync_service.dart';
import '../cards/word_card.dart';
import '../game/word_game_setting.dart';
import '../../core/tts/english_tts.dart';

// ═════════════════════════════════════════════════════════════════════════════
// Random Öğren ana ekranı (alt menü sekmesi)
// ═════════════════════════════════════════════════════════════════════════════

/// Seviye kartları (Kelime Kutum ve görülen ilerlemesiyle) + "Karışık" deste.
/// Geniş ekranda (>= 900 px) solda tanıtım paneli, sağda kartlar; mobilde tek sütun.
class RandomHomeScreen extends StatefulWidget {
  const RandomHomeScreen({super.key});

  @override
  State<RandomHomeScreen> createState() => _RandomHomeScreenState();
}

class _LevelStats {
  final int total, known, seen;
  const _LevelStats(this.total, this.known, this.seen);
}

class _RandomHomeScreenState extends State<RandomHomeScreen> {
  Map<String, _LevelStats> _stats = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final out = <String, _LevelStats>{};
    for (final l in kLevels) {
      final words = await loadLevelWords(l);
      final keys = words.keys.toSet();
      final known = readIntSetPref(
        prefs,
        '${l}_learned',
      ).intersection(keys).length;
      final seen = readIntSetPref(
        prefs,
        'random_seen_$l',
      ).intersection(keys).length;
      out[l] = _LevelStats(words.length, known, seen);
    }
    if (mounted) setState(() => _stats = out);
  }

  Future<void> _open(String level) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RandomLearnPage(level: level)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final cards = [
      _MixCard(stats: _stats, onTap: () => _open('MIX')),
      for (final l in kLevels)
        _LevelCard(
          level: l,
          stats: _stats[l],
          onTap: () => _open(kLevelLabels[l]!),
        ),
      _GameShortcut(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WordGameSettingPage()),
        ),
      ),
    ];

    if (!wide) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Random Öğren'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => cards[i],
          ),
        ),
      );
    }

    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 320,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: dark
                    ? const [Color(0xFF4A148C), Color(0xFF1A0F4B)]
                    : const [Color(0xFF8E24AA), Color(0xFF3949AB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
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
                    Icons.style_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Random Öğren',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Karışık kelime kartlarını çevir,\nbildiklerini Kelime Kutum\'a at,\nzorlandıklarını sonra tekrar gör.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 15,
                    height: 1.6,
                  ),
                ),
                const Spacer(),
                for (final l in kLevels)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _HeroProgress(level: l, stats: _stats[l]),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
              child: ListView.separated(
                padding: const EdgeInsets.all(32),
                itemCount: cards.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (_, i) => cards[i],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HoverCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final Gradient? gradient;
  const _HoverCard({
    required this.child,
    required this.onTap,
    required this.color,
    this.gradient,
  });

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _h = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _h = true),
      onExit: (_) => setState(() => _h = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: widget.gradient == null
                ? (dark ? const Color(0xFF1A1A1A) : Colors.white)
                : null,
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _h
                  ? widget.color.withOpacity(0.6)
                  : (dark ? Colors.white10 : Colors.black12),
              width: _h ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: _h
                    ? widget.color.withOpacity(0.2)
                    : Colors.black.withOpacity(dark ? 0.25 : 0.05),
                blurRadius: _h ? 22 : 8,
                offset: Offset(0, _h ? 8 : 2),
              ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _MixCard extends StatelessWidget {
  final Map<String, _LevelStats> stats;
  final VoidCallback onTap;
  const _MixCard({required this.stats, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final total = stats.values.fold<int>(0, (a, s) => a + s.total);
    final known = stats.values.fold<int>(0, (a, s) => a + s.known);
    return _HoverCard(
      onTap: onTap,
      color: Colors.deepPurple,
      gradient: const LinearGradient(
        colors: [Color(0xFF8E24AA), Color(0xFF3949AB)],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.shuffle_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Karışık Deste',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  total == 0
                      ? 'Tüm seviyelerden rastgele kartlar'
                      : 'Tüm seviyeler · $known / $total Kelime Kutum\'da',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Başla',
              style: TextStyle(
                color: Color(0xFF5E35B1),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  final String level;
  final _LevelStats? stats;
  final VoidCallback onTap;
  const _LevelCard({
    required this.level,
    required this.stats,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = kLevelColors[level]!;
    final s = stats;
    final hint = Theme.of(context).hintColor;
    return _HoverCard(
      onTap: onTap,
      color: c,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              level,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${kLevelLabels[level]} · ${kLevelNames[level]}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (s == null)
                  const LinearProgressIndicator(minHeight: 6)
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      children: [
                        LinearProgressIndicator(
                          value: s.total == 0 ? 0 : s.seen / s.total,
                          minHeight: 8,
                          color: c.withOpacity(0.35),
                          backgroundColor: c.withOpacity(0.1),
                        ),
                        LinearProgressIndicator(
                          value: s.total == 0 ? 0 : s.known / s.total,
                          minHeight: 8,
                          color: c,
                          backgroundColor: Colors.transparent,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${s.known} Kelime Kutum\'da · ${s.seen} görüldü · ${s.total} kelime',
                    style: TextStyle(fontSize: 12, color: hint),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.arrow_forward_ios, size: 16, color: c),
        ],
      ),
    );
  }
}

class _GameShortcut extends StatelessWidget {
  final VoidCallback onTap;
  const _GameShortcut({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return _HoverCard(
      onTap: onTap,
      color: Colors.blue,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.sports_esports,
              color: Colors.blue,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kelime Oyunu',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'Klasik ya da 60 saniye, sıralamaya gir',
                  style: TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.blue),
        ],
      ),
    );
  }
}

class _HeroProgress extends StatelessWidget {
  final String level;
  final _LevelStats? stats;
  const _HeroProgress({required this.level, required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${kLevelLabels[level]}  ${s == null ? '' : '${s.known}/${s.total}'}',
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: s == null || s.total == 0 ? 0 : s.known / s.total,
            minHeight: 6,
            color: Colors.white,
            backgroundColor: Colors.white.withOpacity(0.2),
          ),
        ),
      ],
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Kart ekranı
// ═════════════════════════════════════════════════════════════════════════════

/// Random Öğren kartları.
///
/// [level]: 'A1-A2' | 'B1-B2' | 'C1-C2' | 'MIX' (tüm seviyeler).
/// Kart "Kartı çevir" düğmesiyle çevrilir. Çevirdikten sonra "Biliyorum" kelimeyi Kelime
/// Kutum'a ekler, "Sonra tekrar" birkaç kart sonra yeniden gösterir.
/// Mobil: sola kaydır = sonraki, sağa kaydır = önceki.
/// Web: Boşluk çevir, ←/→ gezin, 1 sonra tekrar, 2 biliyorum, F favori, S dinle.
class RandomLearnPage extends StatefulWidget {
  final String level;
  const RandomLearnPage({super.key, required this.level});

  @override
  State<RandomLearnPage> createState() => _RandomLearnPageState();
}

class _RandomLearnPageState extends State<RandomLearnPage> {
  final FlutterTts _tts = FlutterTts();
  final FocusNode _focus = FocusNode();

  bool get _mix => widget.level == 'MIX';
  List<String> get _activeLevels =>
      _mix ? kLevels : [widget.level.split('-')[0][0]];

  final Map<String, Map<int, String>> _words = {};
  final Map<String, Set<int>> _known = {};
  final Map<String, Set<int>> _favs = {};
  final Map<String, Set<int>> _seen = {};

  RandomDeck? _deck;
  bool _loading = true;
  bool _flipped = false;

  // Ayarlar
  bool _enFirst = true;
  bool _autoSpeak = true;
  bool _includeKnown = false;

  // Oturum
  int _sessionSeen = 0;
  int _sessionKnown = 0;
  int _sessionLater = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    EnglishTts.instance.stop();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    _enFirst = prefs.getBool('random_en_first') ?? true;
    _autoSpeak = prefs.getBool('random_auto_speak') ?? true;
    for (final l in _activeLevels) {
      _words[l] = await loadLevelWords(l);
      _known[l] = readIntSetPref(prefs, '${l}_learned');
      _favs[l] = readIntSetPref(prefs, '${l}_favorites');
      _seen[l] = readIntSetPref(prefs, 'random_seen_$l');
    }
    if (!mounted) return;
    _buildDeck();
    setState(() => _loading = false);
    _focus.requestFocus();
    _onCardShown();
  }

  void _buildDeck() {
    final pool = <String>[];
    final known = <String>{};
    final seen = <String>{};
    for (final l in _activeLevels) {
      for (final i in _words[l]!.keys) {
        final k = WordRef(l, i).key;
        pool.add(k);
        if (_known[l]!.contains(i)) known.add(k);
        if (_seen[l]!.contains(i)) seen.add(k);
      }
    }
    _deck = RandomDeck(
      pool: pool,
      known: known,
      seen: seen,
      includeKnown: _includeKnown,
      random: Random(),
    );
    _flipped = false;
  }

  WordRef? get _current {
    final k = _deck?.current;
    return k == null ? null : WordRef.parse(k);
  }

  String _english(WordRef w) => _words[w.level]?[w.index] ?? '';
  bool _isKnown(WordRef w) => _known[w.level]!.contains(w.index);
  bool _isFav(WordRef w) => _favs[w.level]!.contains(w.index);

  int get _totalWords => _activeLevels.fold(0, (a, l) => a + _words[l]!.length);
  int get _totalKnown => _activeLevels.fold(
    0,
    (a, l) => a + _known[l]!.intersection(_words[l]!.keys.toSet()).length,
  );

  // ── Eylemler ─────────────────────────────────────────────────────────────

  Future<void> _speak(String t) async {
    if (t.isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(t);
    } catch (_) {}
  }

  void _onCardShown() {
    final w = _current;
    if (w == null) return;
    if (_autoSpeak && _enFirst) _speak(_english(w));
  }

  void _flip() {
    if (_current == null) return;
    setState(() => _flipped = !_flipped);
    if (_flipped && _autoSpeak && !_enFirst) _speak(_english(_current!));
  }

  Future<void> _markSeen(WordRef w) async {
    if (_seen[w.level]!.add(w.index)) {
      final prefs = await SharedPreferences.getInstance();
      await writeIntSetPref(prefs, 'random_seen_${w.level}', _seen[w.level]!);
    }
  }

  void _next() {
    final w = _current;
    if (w == null) return;
    _markSeen(w);
    setState(() {
      _deck!.next();
      _flipped = false;
      _sessionSeen++;
    });
    _onCardShown();
  }

  void _back() {
    if (!(_deck?.canGoBack ?? false)) return;
    setState(() {
      _deck!.back();
      _flipped = false;
    });
    _onCardShown();
  }

  void _later() {
    final w = _current;
    if (w == null || !_flipped) return;
    _markSeen(w);
    setState(() {
      _deck!.later();
      _flipped = false;
      _sessionLater++;
    });
    _onCardShown();
  }

  Future<void> _know() async {
    final w = _current;
    if (w == null || !_flipped) return;
    final wasKnown = _isKnown(w);
    _known[w.level]!.add(w.index);
    _deck!.removeUpcoming(w.key);
    if (!wasKnown) _sessionKnown++;
    _next();
    final prefs = await SharedPreferences.getInstance();
    await writeIntSetPref(prefs, '${w.level}_learned', _known[w.level]!);
    SyncService().scheduleLevelSync();
    if (!mounted || wasKnown) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('"${_english(w)}" Kelime Kutum\'a eklendi'),
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () async {
              _known[w.level]!.remove(w.index);
              setState(() => _sessionKnown = max(0, _sessionKnown - 1));
              await writeIntSetPref(
                prefs,
                '${w.level}_learned',
                _known[w.level]!,
              );
              SyncService().scheduleLevelSync();
            },
          ),
        ),
      );
  }

  Future<void> _toggleFav() async {
    final w = _current;
    if (w == null) return;
    setState(() {
      if (!_favs[w.level]!.remove(w.index)) _favs[w.level]!.add(w.index);
    });
    final prefs = await SharedPreferences.getInstance();
    await writeIntSetPref(prefs, '${w.level}_favorites', _favs[w.level]!);
    SyncService().scheduleLevelSync();
  }

  Future<void> _setPref(String key, bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, v);
  }

  void _setEnFirst(bool v) {
    setState(() {
      _enFirst = v;
      _flipped = false;
    });
    _setPref('random_en_first', v);
  }

  void _setAutoSpeak(bool v) {
    setState(() => _autoSpeak = v);
    _setPref('random_auto_speak', v);
  }

  void _setIncludeKnown(bool v) {
    setState(() {
      _includeKnown = v;
      _buildDeck();
    });
  }

  void _reshuffle() {
    setState(() {
      _buildDeck();
      _sessionSeen = 0;
      _sessionKnown = 0;
      _sessionLater = 0;
    });
    _onCardShown();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || _current == null) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      _flip();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _next();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _back();
    } else if (k == LogicalKeyboardKey.digit1 ||
        k == LogicalKeyboardKey.numpad1) {
      _later();
    } else if (k == LogicalKeyboardKey.digit2 ||
        k == LogicalKeyboardKey.numpad2) {
      _know();
    } else if (k == LogicalKeyboardKey.keyF) {
      _toggleFav();
    } else if (k == LogicalKeyboardKey.keyS) {
      _speak(_english(_current!));
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ── Build ────────────────────────────────────────────────────────────────

  String get _title => _mix ? 'Karışık Deste' : '${widget.level} Random Öğren';

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final w = _current;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            if (w != null)
              IconButton(
                tooltip: _isFav(w) ? 'Favorilerden çıkar' : 'Favorilere ekle',
                icon: Icon(
                  _isFav(w) ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: _isFav(w) ? Colors.amber : null,
                ),
                onPressed: _toggleFav,
              ),
            if (!wide)
              IconButton(
                tooltip: 'Ayarlar',
                icon: const Icon(Icons.tune),
                onPressed: _openSettingsSheet,
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_deck!.isEmpty || w == null
                  ? _buildFinished()
                  : (wide ? _buildWide(w) : _buildMobile(w))),
      ),
    );
  }

  Widget _card(WordRef w, {required bool large}) => WordFlipCard(
    level: w.level,
    index: w.index,
    english: _english(w),
    enFirst: _enFirst,
    flipped: _flipped,
    known: _isKnown(w),
    large: large,
    onFlip: _flip,
    backFlipButton: true,
    onSpeak: () => _speak(_english(w)),
  );

  Widget _actions({required bool showKeys}) {
    String k(String key) => showKeys ? '  ($key)' : '';
    if (!_flipped) {
      return Row(
        children: [
          IconButton.outlined(
            tooltip: 'Önceki',
            onPressed: _deck!.canGoBack ? _back : null,
            icon: const Icon(Icons.arrow_back),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: _flip,
              icon: const Icon(Icons.flip),
              label: Text('Kartı Çevir${k('Boşluk')}'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.outlined(
            tooltip: 'Atla',
            onPressed: _next,
            icon: const Icon(Icons.arrow_forward),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _later,
            icon: const Icon(Icons.replay),
            label: Text('Sonra tekrar${k('1')}'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.orange,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            onPressed: _know,
            icon: const Icon(Icons.check_circle),
            label: Text('Biliyorum${k('2')}'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.green,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sessionStrip() {
    final d = _deck!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${d.position + 1} / ${d.length}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            const Icon(Icons.check_circle, size: 14, color: Colors.green),
            const SizedBox(width: 4),
            Text('$_sessionKnown'),
            const SizedBox(width: 12),
            const Icon(Icons.replay, size: 14, color: Colors.orange),
            const SizedBox(width: 4),
            Text('$_sessionLater'),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: d.length == 0 ? 0 : d.position / d.length,
            minHeight: 5,
          ),
        ),
      ],
    );
  }

  // ── Mobil ────────────────────────────────────────────────────────────────

  Widget _buildMobile(WordRef w) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: [
            _sessionStrip(),
            const SizedBox(height: 14),
            Expanded(
              child: GestureDetector(
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -250) _next();
                  if (v > 250) _back();
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0.08, 0),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(w.key),
                    child: _card(w, large: false),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kaydır: ← sonraki · → önceki',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(height: 10),
            _actions(showKeys: false),
          ],
        ),
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void wrap(VoidCallback f) {
            f();
            setSheet(() {});
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _settingsControls(wrap),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _settingsControls(void Function(VoidCallback) wrap) => [
    const Text('Kartın ön yüzü', style: TextStyle(fontWeight: FontWeight.w700)),
    const SizedBox(height: 8),
    SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: true, label: Text('İngilizce')),
        ButtonSegment(value: false, label: Text('Türkçe')),
      ],
      selected: {_enFirst},
      onSelectionChanged: (s) => wrap(() => _setEnFirst(s.first)),
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Otomatik seslendir'),
      value: _autoSpeak,
      onChanged: (v) => wrap(() => _setAutoSpeak(v)),
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Bildiklerimi de göster'),
      subtitle: const Text('Kelime Kutum\'dakiler de destede olsun'),
      value: _includeKnown,
      onChanged: (v) => wrap(() => _setIncludeKnown(v)),
    ),
  ];

  // ── Web ──────────────────────────────────────────────────────────────────

  Widget _buildWide(WordRef w) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    final total = _totalWords;
    final known = _totalKnown;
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
                      _sessionStrip(),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 400,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: KeyedSubtree(
                            key: ValueKey(w.key),
                            child: _card(w, large: true),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _actions(showKeys: true),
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
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Kelime Kutum',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                '$known / $total',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : known / total,
                  minHeight: 8,
                  color: Colors.green,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Bu oturumda $_sessionSeen kart, $_sessionKnown yeni öğrenilen',
                style: TextStyle(color: hint, fontSize: 12),
              ),
              const Divider(height: 36),
              ..._settingsControls((f) => f()),
              const Divider(height: 36),
              Text(
                'Kısayollar',
                style: TextStyle(fontWeight: FontWeight.w700, color: hint),
              ),
              const SizedBox(height: 8),
              for (final (key, label) in const [
                ('Boşluk', 'Kartı çevir'),
                ('← →', 'Önceki / sonraki'),
                ('1', 'Sonra tekrar'),
                ('2', 'Biliyorum'),
                ('F', 'Favori'),
                ('S', 'Dinle'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 52),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          key,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(label, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Deste bitti ──────────────────────────────────────────────────────────

  Widget _buildFinished() {
    final empty = _deck?.isEmpty ?? true;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                empty ? Icons.emoji_events : Icons.celebration,
                size: 72,
                color: Colors.amber,
              ),
              const SizedBox(height: 16),
              Text(
                empty
                    ? 'Bu destedeki tüm kelimeleri biliyorsun!'
                    : 'Desteyi bitirdin!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                empty
                    ? 'Hepsi Kelime Kutum\'da. İstersen bildiklerinle de tekrar yapabilirsin.'
                    : '$_sessionSeen kart gördün, $_sessionKnown tanesini Kelime Kutum\'a ekledin.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  if (empty)
                    FilledButton.icon(
                      onPressed: () => _setIncludeKnown(true),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Bildiklerimle tekrar et'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _reshuffle,
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Yeniden karıştır'),
                    ),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kapat'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
