import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'review_service.dart';
import '../../core/services/srs_scheduler.dart';
import '../../core/tts/english_tts.dart';

/// Günün Tekrarı oturumu.
///
/// Mobil: üstte ilerleme, ortada dokununca dönen kart, altta 3 puan butonu.
/// Web (>= 900 px): ortada geniş kart, sağda oturum paneli; klavye kısayolları
/// (Boşluk/Enter = cevabı göster, 1/2/3 = Bilmedim/Zorlandım/Bildim).
class ReviewPage extends StatefulWidget {
  final ReviewFilter filter;
  const ReviewPage({super.key, this.filter = ReviewFilter.all});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  static const _again = Color(0xFFE53935);
  static const _hard = Color(0xFFFB8C00);
  static const _good = Color(0xFF43A047);

  final _service = ReviewService();
  final FlutterTts _tts = FlutterTts();
  final FocusNode _focus = FocusNode();

  late ReviewFilter _filter = widget.filter;
  List<ReviewItem> _queue = [];
  final Set<String> _requeued = {};
  int _pos = 0;
  int _initialCount = 0;
  bool _revealed = false;
  bool _loading = true;
  bool _busy = false;
  final Map<ReviewRating, int> _tally = {
    for (final r in ReviewRating.values) r: 0,
  };

  @override
  void initState() {
    super.initState();
    _initTts();
    _load();
  }

  @override
  void dispose() {
    EnglishTts.instance.stop();
    _focus.dispose();
    // Oturum kapanırken puanları buluta gönder (sessizce)
    _service.flush().catchError((_) {});
    super.dispose();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
    } catch (_) {}
  }

  Future<void> _speak(String t) async {
    if (t.trim().isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(t);
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final q = await _service.buildQueue(filter: _filter);
    if (!mounted) return;
    setState(() {
      _queue = q;
      _initialCount = q.length;
      _pos = 0;
      _revealed = false;
      _requeued.clear();
      for (final r in ReviewRating.values) {
        _tally[r] = 0;
      }
      _loading = false;
    });
    _focus.requestFocus();
  }

  ReviewItem? get _current => _pos < _queue.length ? _queue[_pos] : null;
  bool get _done => !_loading && _current == null;

  Future<void> _rate(ReviewRating r) async {
    final item = _current;
    if (item == null || !_revealed || _busy) return;
    _busy = true;
    await _service.record(item, r);
    if (!mounted) return;
    setState(() {
      _tally[r] = _tally[r]! + 1;
      // "Bilmedim" denen kart oturumun sonunda bir kez daha sorulur
      if (r == ReviewRating.again && _requeued.add(item.key)) {
        _queue.add(item);
      }
      _pos++;
      _revealed = false;
      _busy = false;
    });
    if (_done) _service.flush().catchError((_) {});
  }

  void _reveal() {
    if (_current == null) return;
    setState(() => _revealed = true);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter) {
      if (!_revealed) {
        _reveal();
        return KeyEventResult.handled;
      }
    }
    if (_revealed) {
      if (k == LogicalKeyboardKey.digit1 || k == LogicalKeyboardKey.numpad1) {
        _rate(ReviewRating.again);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.digit2 || k == LogicalKeyboardKey.numpad2) {
        _rate(ReviewRating.hard);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.digit3 || k == LogicalKeyboardKey.numpad3) {
        _rate(ReviewRating.good);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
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
          title: const Text('Günün Tekrarı'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            PopupMenuButton<ReviewFilter>(
              tooltip: 'Neyi tekrar edeyim?',
              icon: const Icon(Icons.filter_list),
              initialValue: _filter,
              onSelected: (f) {
                _filter = f;
                _load();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: ReviewFilter.all, child: Text('Hepsi')),
                PopupMenuItem(
                  value: ReviewFilter.words,
                  child: Text('Kelimeler ve fiiller'),
                ),
                PopupMenuItem(
                  value: ReviewFilter.sentences,
                  child: Text('Sadece cümle & bağlam'),
                ),
              ],
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_done
                  ? _buildDone(context)
                  : (wide ? _buildWide(context) : _buildMobile(context))),
      ),
    );
  }

  double get _progress => _queue.isEmpty ? 0 : _pos / _queue.length;

  Widget _buildMobile(BuildContext context) {
    final item = _current!;
    return SafeArea(
      child: Column(
        children: [
          LinearProgressIndicator(value: _progress, minHeight: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                Text(
                  '${_pos + 1} / ${_queue.length}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                _miniTally(),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _Flashcard(
                item: item,
                revealed: _revealed,
                onReveal: _reveal,
                onSpeak: () => _speak(item.speakText),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: _revealed
                ? _ratingRow(item, compact: true)
                : SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _reveal,
                      icon: const Icon(Icons.visibility),
                      label: const Text('Cevabı Göster'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildWide(BuildContext context) {
    final item = _current!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 380,
                        child: _Flashcard(
                          item: item,
                          revealed: _revealed,
                          onReveal: _reveal,
                          onSpeak: () => _speak(item.speakText),
                          large: true,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 72,
                        child: _revealed
                            ? _ratingRow(item, compact: false)
                            : FilledButton.icon(
                                onPressed: _reveal,
                                icon: const Icon(Icons.visibility),
                                label: const Text('Cevabı Göster   (Boşluk)'),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: 300,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF161616) : Colors.white,
            border: Border(
              left: BorderSide(color: dark ? Colors.white10 : Colors.black12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Oturum',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Text(
                '${_pos + 1} / ${_queue.length}',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: _progress, minHeight: 8),
              ),
              const SizedBox(height: 24),
              _tallyRow('Bilmedim', _tally[ReviewRating.again]!, _again),
              _tallyRow('Zorlandım', _tally[ReviewRating.hard]!, _hard),
              _tallyRow('Bildim', _tally[ReviewRating.good]!, _good),
              const Spacer(),
              Text(
                'Kısayollar',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 8),
              _shortcut('Boşluk', 'Cevabı göster'),
              _shortcut('1', 'Bilmedim'),
              _shortcut('2', 'Zorlandım'),
              _shortcut('3', 'Bildim'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ratingRow(ReviewItem item, {required bool compact}) {
    Widget btn(ReviewRating r, String label, Color c, String key) {
      final days = SrsScheduler.nextIntervalDays(item.state, r);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton(
            onPressed: () => _rate(r),
            style: FilledButton.styleFrom(
              backgroundColor: c,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: compact ? 12 : 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  compact ? label : '$label  ($key)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  SrsScheduler.intervalLabel(days),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withOpacity(0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        btn(ReviewRating.again, 'Bilmedim', _again, '1'),
        btn(ReviewRating.hard, 'Zorlandım', _hard, '2'),
        btn(ReviewRating.good, 'Bildim', _good, '3'),
      ],
    );
  }

  Widget _miniTally() => Row(
    children: [
      for (final e in [
        (ReviewRating.again, _again),
        (ReviewRating.hard, _hard),
        (ReviewRating.good, _good),
      ]) ...[
        Icon(Icons.circle, size: 10, color: e.$2),
        const SizedBox(width: 3),
        Text('${_tally[e.$1]}'),
        const SizedBox(width: 10),
      ],
    ],
  );

  Widget _tallyRow(String label, int v, Color c) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(Icons.circle, size: 12, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
        Text('$v', style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _shortcut(String key, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            key,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );

  Widget _buildDone(BuildContext context) {
    final nothing = _initialCount == 0;
    final total = _tally.values.fold<int>(0, (a, b) => a + b);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                nothing ? Icons.inbox_outlined : Icons.emoji_events,
                size: 72,
                color: nothing ? Colors.grey : Colors.amber,
              ),
              const SizedBox(height: 16),
              Text(
                nothing
                    ? 'Bugün tekrar edilecek kart yok'
                    : 'Bugünlük bu kadar!',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                nothing
                    ? 'Kelime Defteri veya Cümle & Bağlam Defteri\'ne kayıt ekledikçe burada tekrar kartları çıkar. '
                          'Günde en fazla ${ReviewService.dailyNewLimit} yeni kart gelir.'
                    : '$total kart tekrar ettin. Bildiğin kartlar daha seyrek, zorlandıkların daha sık karşına çıkacak.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              if (!nothing) ...[
                const SizedBox(height: 20),
                _tallyRow('Bilmedim', _tally[ReviewRating.again]!, _again),
                _tallyRow('Zorlandım', _tally[ReviewRating.hard]!, _hard),
                _tallyRow('Bildim', _tally[ReviewRating.good]!, _good),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Kapat'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Kart ────────────────────────────────────────────────────────────────────

class _Flashcard extends StatelessWidget {
  final ReviewItem item;
  final bool revealed;
  final VoidCallback onReveal;
  final VoidCallback onSpeak;
  final bool large;

  const _Flashcard({
    required this.item,
    required this.revealed,
    required this.onReveal,
    required this.onSpeak,
    this.large = false,
  });

  Color get _kindColor => switch (item.kind) {
    ReviewItemKind.word => const Color(0xFF1E88E5),
    ReviewItemKind.sentence => const Color(0xFF7E57C2),
    ReviewItemKind.context => Colors.teal,
    ReviewItemKind.verb => const Color(0xFF00897B),
  };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = _kindColor;
    final isWord =
        item.kind == ReviewItemKind.word || item.kind == ReviewItemKind.verb;
    final frontSize = isWord ? (large ? 40.0 : 34.0) : (large ? 22.0 : 19.0);
    final muted = dark ? Colors.white60 : const Color(0xFF6B7280);

    return GestureDetector(
      onTap: revealed ? null : onReveal,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1C1C1C) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withOpacity(0.35), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: c.withOpacity(0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.kindLabel,
                    style: TextStyle(
                      color: c,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (item.isNew) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Yeni',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: 'Dinle',
                  icon: Icon(Icons.volume_up, color: c),
                  onPressed: onSpeak,
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: _spans(
                            item.front,
                            item.keyword,
                            frontSize,
                            c,
                            dark,
                          ),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: revealed
                            ? Column(
                                key: const ValueKey('back'),
                                children: [
                                  Divider(color: c.withOpacity(0.25)),
                                  const SizedBox(height: 12),
                                  Text(
                                    item.back.isEmpty
                                        ? '(Türkçe anlam eklenmemiş)'
                                        : item.back,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: isWord
                                          ? (large ? 28 : 24)
                                          : (large ? 18 : 16),
                                      fontWeight: FontWeight.w600,
                                      color: item.back.isEmpty ? muted : null,
                                    ),
                                  ),
                                  if (item.note.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                      item.note,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                  if (item.source.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      '📍 ${item.source}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            : Text(
                                'Anlamını hatırlamaya çalış, sonra dokun',
                                key: const ValueKey('hint'),
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<TextSpan> _spans(
    String text,
    String keyword,
    double size,
    Color c,
    bool dark,
  ) {
    final base = TextStyle(
      fontSize: size,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: dark ? Colors.white : const Color(0xFF111827),
    );
    final k = keyword.trim();
    if (k.isEmpty) return [TextSpan(text: text, style: base)];
    final re = RegExp(RegExp.escape(k), caseSensitive: false);
    final out = <TextSpan>[];
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last)
        out.add(TextSpan(text: text.substring(last, m.start), style: base));
      out.add(
        TextSpan(
          text: text.substring(m.start, m.end),
          style: base.copyWith(
            color: c,
            backgroundColor: c.withOpacity(0.12),
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      last = m.end;
    }
    if (last < text.length)
      out.add(TextSpan(text: text.substring(last), style: base));
    return out;
  }
}
