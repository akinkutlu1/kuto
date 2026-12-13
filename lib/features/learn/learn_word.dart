import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'learn_sequence_logic.dart';
import '../../core/services/sync_service.dart';
import '../cards/word_card.dart';
import '../library/word_notebook.dart';
import '../../core/tts/english_tts.dart';

/// Kelime Öğren: seviyenin kelimeleri sırayla, çevrilen kartlarla.
///
/// Kaldığı yerden devam eder (`{L}_word_index`), Kelime Kutum'daki
/// (`{L}_learned`) kelimeleri atlar. Kartı çevirdikten sonra "Öğrendim"
/// kelimeyi Kelime Kutum'a ekler, "Henüz değil" sıradakine geçer.
/// Mobil: kaydırarak gezinme. Web: sağ panel + klavye kısayolları.
class LearnWordPage extends StatefulWidget {
  final String level; // 'A1-A2' | 'B1-B2' | 'C1-C2'

  const LearnWordPage({super.key, required this.level});

  @override
  State<LearnWordPage> createState() => _LearnWordPageState();
}

class _LearnWordPageState extends State<LearnWordPage> {
  final FlutterTts _tts = FlutterTts();
  final FocusNode _focus = FocusNode();
  final TextEditingController _jumpCtrl = TextEditingController();

  String get _l => levelLetterOf(widget.level);
  Color get _color => kLevelColors[_l] ?? Colors.blue;

  Map<int, String> _words = {};
  LearnSequence _seq = LearnSequence(const []);
  Set<int> _known = {};
  Set<int> _favs = {};

  int? _index; // gösterilen kelime; null → seviyenin sonu
  bool _loading = true;
  bool _flipped = false;

  bool _enFirst = true;
  bool _autoSpeak = true;
  bool _includeKnown = false;

  int _sessionLearned = 0;
  int _sessionSeen = 0;

  Timer? _pushTimer;
  DateTime _lastLocalMove = DateTime.fromMillisecondsSinceEpoch(0);

  Set<int> get _skip => _includeKnown ? const {} : _known;

  @override
  void initState() {
    super.initState();
    _init();
    // Başka cihazdan gelen ilerlemeyi uygula (kendi hareketimizin hemen ardından gelen yankıyı yok say).
    SyncService().startRealtimeNotebookSync(
      onRemoteProgressUpdated: () async {
        if (DateTime.now().difference(_lastLocalMove).inSeconds < 5) return;
        final prefs = await SharedPreferences.getInstance();
        final idx = prefs.getInt(SyncService().prefKey('${_l}_word_index'));
        final known = readIntSetPref(prefs, '${_l}_learned');
        if (!mounted) return;
        setState(() {
          _known = known;
          if (idx != null && idx != _index && _seq.keys.contains(idx)) {
            _index = idx;
            _flipped = false;
          }
        });
      },
    );
  }

  @override
  void dispose() {
    if (_pushTimer?.isActive ?? false) {
      _pushTimer!.cancel();
      SyncService().pushNotebookAndProgress();
    }
    SyncService().stopRealtimeNotebookSync();
    EnglishTts.instance.stop();
    _focus.dispose();
    _jumpCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    _enFirst = prefs.getBool('learn_en_first') ?? true;
    _autoSpeak = prefs.getBool('learn_auto_speak') ?? true;
    _words = await loadLevelWords(_l);
    _seq = LearnSequence(_words.keys);
    _known = readIntSetPref(prefs, '${_l}_learned');
    _favs = readIntSetPref(prefs, '${_l}_favorites');
    final saved = prefs.getInt(SyncService().prefKey('${_l}_word_index')) ?? 1;
    if (!mounted) return;
    setState(() {
      _index = _seq.resume(saved, _skip);
      _loading = false;
    });
    _focus.requestFocus();
    _onCardShown();
  }

  // ── Yardımcılar ──────────────────────────────────────────────────────────

  String get _english => _index == null ? '' : (_words[_index] ?? '');
  bool get _isFav => _index != null && _favs.contains(_index);
  int get _knownCount => _known.intersection(_words.keys.toSet()).length;

  Future<void> _speak(String t) async {
    if (t.isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(t);
    } catch (_) {}
  }

  void _onCardShown() {
    if (_index != null && _autoSpeak && _enFirst) _speak(_english);
  }

  Future<void> _saveIndex() async {
    final idx = _index;
    if (idx == null) return;
    _lastLocalMove = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SyncService().prefKey('${_l}_word_index'), idx);
    // Hızlı gezinmede her kartta buluta yazmamak için kısa gecikmeli gönder.
    _pushTimer?.cancel();
    _pushTimer = Timer(
      const Duration(seconds: 2),
      () => SyncService().pushNotebookAndProgress(),
    );
  }

  void _goTo(int? idx) {
    setState(() {
      _index = idx;
      _flipped = false;
    });
    _saveIndex();
    _onCardShown();
  }

  // ── Eylemler ─────────────────────────────────────────────────────────────

  void _flip() {
    if (_index == null) return;
    setState(() => _flipped = !_flipped);
    if (_flipped && _autoSpeak && !_enFirst) _speak(_english);
  }

  void _next() {
    final cur = _index;
    if (cur == null) return;
    _sessionSeen++;
    _goTo(_seq.next(cur, _skip));
  }

  void _back() {
    final cur = _index;
    final p = cur == null ? _seq.prev(1 << 30, _skip) : _seq.prev(cur, _skip);
    if (p != null) _goTo(p);
  }

  void _notYet() {
    if (_flipped) _next();
  }

  Future<void> _learned() async {
    final idx = _index;
    if (idx == null || !_flipped) return;
    final wasKnown = _known.contains(idx);
    final word = _english;
    _known.add(idx);
    if (!wasKnown) _sessionLearned++;
    _next();
    final prefs = await SharedPreferences.getInstance();
    await writeIntSetPref(prefs, '${_l}_learned', _known);
    SyncService().scheduleLevelSync();
    if (!mounted || wasKnown) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('"$word" Kelime Kutum\'a eklendi'),
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () async {
              setState(() {
                _known.remove(idx);
                _sessionLearned = (_sessionLearned - 1).clamp(0, 1 << 30);
              });
              await writeIntSetPref(prefs, '${_l}_learned', _known);
              SyncService().scheduleLevelSync();
            },
          ),
        ),
      );
  }

  Future<void> _toggleFav() async {
    final idx = _index;
    if (idx == null) return;
    setState(() {
      if (!_favs.remove(idx)) _favs.add(idx);
    });
    final prefs = await SharedPreferences.getInstance();
    await writeIntSetPref(prefs, '${_l}_favorites', _favs);
    SyncService().scheduleLevelSync();
  }

  void _jump([String? raw]) {
    final n = int.tryParse((raw ?? _jumpCtrl.text).trim());
    final max = _seq.isEmpty ? 0 : _seq.keys.last;
    if (n == null || n < 1 || n > max) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('1 ile $max arasında bir numara gir'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    _jumpCtrl.clear();
    FocusScope.of(context).unfocus();
    _goTo(_seq.nearest(n));
    _focus.requestFocus();
  }

  void _restartRemaining() {
    final first = _seq.next(0, _skip);
    if (first != null) _goTo(first);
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
    _setPref('learn_en_first', v);
  }

  void _setAutoSpeak(bool v) {
    setState(() => _autoSpeak = v);
    _setPref('learn_auto_speak', v);
  }

  void _setIncludeKnown(bool v) => setState(() => _includeKnown = v);

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      _flip();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _next();
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _back();
    } else if (k == LogicalKeyboardKey.digit1 ||
        k == LogicalKeyboardKey.numpad1) {
      _notYet();
    } else if (k == LogicalKeyboardKey.digit2 ||
        k == LogicalKeyboardKey.numpad2) {
      _learned();
    } else if (k == LogicalKeyboardKey.keyF) {
      _toggleFav();
    } else if (k == LogicalKeyboardKey.keyS) {
      _speak(_english);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${widget.level} Kelime Öğren'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            if (_index != null)
              IconButton(
                tooltip: _isFav ? 'Favorilerden çıkar' : 'Favorilere ekle',
                icon: Icon(
                  _isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: _isFav ? Colors.amber : null,
                ),
                onPressed: _toggleFav,
              ),
            IconButton(
              tooltip: 'Kelime Defteri',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WordNotebookPage()),
              ),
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
            : (_index == null
                  ? _buildEnd()
                  : (wide ? _buildWide(_index!) : _buildMobile(_index!))),
      ),
    );
  }

  Widget _card(int idx, {required bool large}) => WordFlipCard(
    level: _l,
    index: idx,
    english: _english,
    enFirst: _enFirst,
    flipped: _flipped,
    known: _known.contains(idx),
    large: large,
    badge: '#$idx',
    onFlip: _flip,
    backFlipButton: true,
    onSpeak: () => _speak(_english),
  );

  /// İki katmanlı ilerleme: açık renk = sıradaki konum, koyu = Kelime Kutum.
  Widget _progress(int idx) {
    final total = _seq.length;
    final pos = _seq.positionOf(idx);
    final c = _color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Kelime $pos / $total',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            const Icon(
              Icons.inventory_2_outlined,
              size: 14,
              color: Colors.green,
            ),
            const SizedBox(width: 4),
            Text('$_knownCount Kutum\'da'),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              LinearProgressIndicator(
                value: total == 0 ? 0 : pos / total,
                minHeight: 7,
                color: c.withOpacity(0.35),
                backgroundColor: c.withOpacity(0.1),
              ),
              LinearProgressIndicator(
                value: total == 0 ? 0 : _knownCount / total,
                minHeight: 7,
                color: Colors.green,
                backgroundColor: Colors.transparent,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actions({required bool showKeys}) {
    String k(String key) => showKeys ? '  ($key)' : '';
    final canBack = _index != null && _seq.prev(_index!, _skip) != null;
    if (!_flipped) {
      return Row(
        children: [
          IconButton.outlined(
            tooltip: 'Önceki',
            onPressed: canBack ? _back : null,
            icon: const Icon(Icons.arrow_back),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: _flip,
              icon: const Icon(Icons.flip),
              label: Text('Kartı Çevir${k('Boşluk')}'),
              style: FilledButton.styleFrom(
                backgroundColor: _color,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.outlined(
            tooltip: 'Sonraki',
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
            onPressed: _notYet,
            icon: const Icon(Icons.replay),
            label: Text('Henüz değil${k('1')}'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.orange,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            onPressed: _learned,
            icon: const Icon(Icons.check_circle),
            label: Text('Öğrendim${k('2')}'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.green,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _jumpField() => Row(
    children: [
      Expanded(
        child: TextField(
          controller: _jumpCtrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            isDense: true,
            labelText: 'Kelime numarasına git',
            hintText: '1 - ${_seq.isEmpty ? 0 : _seq.keys.last}',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onSubmitted: _jump,
        ),
      ),
      const SizedBox(width: 8),
      FilledButton.tonal(onPressed: _jump, child: const Text('Git')),
    ],
  );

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
      title: const Text('Bildiklerimi atlama'),
      subtitle: const Text('Kelime Kutum\'dakiler de sırada gelsin'),
      value: _includeKnown,
      onChanged: (v) => wrap(() => _setIncludeKnown(v)),
    ),
  ];

  // ── Mobil ────────────────────────────────────────────────────────────────

  Widget _buildMobile(int idx) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          children: [
            _progress(idx),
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
                    key: ValueKey(idx),
                    child: _card(idx, large: false),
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
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void wrap(VoidCallback f) {
            f();
            setSheet(() {});
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _jumpCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: 'Kelime numarasına git',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onSubmitted: (v) {
                            Navigator.pop(ctx);
                            _jump(v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _jump();
                        },
                        child: const Text('Git'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ..._settingsControls(wrap),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Web ──────────────────────────────────────────────────────────────────

  Widget _buildWide(int idx) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    final total = _seq.length;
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
                      _progress(idx),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 400,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: KeyedSubtree(
                            key: ValueKey(idx),
                            child: _card(idx, large: true),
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
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _l,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${widget.level} · ${kLevelNames[_l] ?? ''}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Kelime Kutum',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                '$_knownCount / $total',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : _knownCount / total,
                  minHeight: 8,
                  color: Colors.green,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Bu oturumda $_sessionSeen kart, $_sessionLearned yeni öğrenilen',
                style: TextStyle(color: hint, fontSize: 12),
              ),
              const Divider(height: 36),
              _jumpField(),
              const SizedBox(height: 16),
              ..._settingsControls((f) => f()),
              const Divider(height: 36),
              const ShortcutList(
                items: [
                  ('Boşluk', 'Kartı çevir'),
                  ('← →', 'Önceki / sonraki'),
                  ('1', 'Henüz değil'),
                  ('2', 'Öğrendim'),
                  ('F', 'Favori'),
                  ('S', 'Dinle'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Seviye sonu ──────────────────────────────────────────────────────────

  Widget _buildEnd() {
    final total = _seq.length;
    final remaining = total - _knownCount;
    final done = remaining <= 0;
    final nextLetter = switch (_l) {
      'A' => 'B',
      'B' => 'C',
      _ => null,
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                done ? Icons.emoji_events : Icons.flag_rounded,
                size: 72,
                color: done ? Colors.amber : _color,
              ),
              const SizedBox(height: 16),
              Text(
                done
                    ? '${widget.level} seviyesi tamamlandı!'
                    : 'Seviyenin sonuna geldin',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                done
                    ? 'Bu seviyedeki $total kelimenin hepsi Kelime Kutum\'da. 🎉'
                    : '$_knownCount kelime Kelime Kutum\'da, $remaining kelime daha öğrenilmeyi bekliyor.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  if (!done)
                    FilledButton.icon(
                      onPressed: _restartRemaining,
                      icon: const Icon(Icons.replay),
                      label: Text('Kalan $remaining kelimeye dön'),
                    ),
                  if (done)
                    OutlinedButton.icon(
                      onPressed: () {
                        _setIncludeKnown(true);
                        _goTo(_seq.next(0, const {}));
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Baştan tekrar et'),
                    ),
                  if (nextLetter != null)
                    FilledButton.icon(
                      onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              LearnWordPage(level: kLevelLabels[nextLetter]!),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_upward),
                      label: Text('${kLevelLabels[nextLetter]} seviyesine geç'),
                      style: FilledButton.styleFrom(
                        backgroundColor: kLevelColors[nextLetter],
                      ),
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
