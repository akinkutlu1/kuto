import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'leaderboard.dart';
import '../../core/services/sync_service.dart';
import 'word_game_logic.dart';
import '../../core/tts/english_tts.dart';
import '../cards/text_card.dart';
import '../../core/mascot/kuto_mascot.dart';

/// Kelime Oyunu
///
/// Klasik: 3 can, her yanlış bir can götürür.
/// 60 saniye: süre bitene kadar; her yanlış 3 saniye götürür.
/// Kelimeler oturum boyunca tekrar etmez; her 5'li seride kutlama çıkar.
/// Oyun sonunda yanlış bilinen kelimeler listelenir, dinlenir, deftere eklenir.
/// Mobil: soru üstte, şıklar alt alta. Web (>= 800 px): soru solda, şıklar
/// sağda 2 sütun; 1–5 tuşları şık seçer.
class WordGamePage extends StatefulWidget {
  final String mode; // 'TR-ENG' | 'ENG-TR'
  final String level; // 'A1-A2' | 'B1-B2' | 'C1-C2'
  final GameKind kind;
  const WordGamePage({
    super.key,
    required this.mode,
    required this.level,
    this.kind = GameKind.classic,
  });

  @override
  State<WordGamePage> createState() => _WordGamePageState();
}

class _WordGamePageState extends State<WordGamePage> {
  final Random _rand = Random();
  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts = FlutterTts();
  final FocusNode _focus = FocusNode();

  late final String _letter = widget.level.split('-')[0][0];
  bool get _trToEn => widget.mode == 'TR-ENG';
  bool get _timed => widget.kind == GameKind.timed;

  Map<int, TextCard> _cards = {};
  Map<int, String> _words = {};
  List<int> _pool = [];
  GameDeck? _deck;
  GameRound? _round;
  late GameState _game;

  int? _selected;
  bool _over = false;
  bool _loading = true;
  int _highScore = 0;
  bool _newRecord = false;
  bool _muted = false;

  Timer? _timer;
  int _secondsLeft = WordGameRules.timedSeconds;
  int? _celebrate; // ekranda gösterilen seri sayısı

  @override
  void initState() {
    super.initState();
    _game = GameState(widget.kind);
    _init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _player.stop();
    _player.dispose();
    EnglishTts.instance.stop();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
    } catch (_) {}
    _cards = await loadTextCards(_letter);
    _words = {for (final e in _cards.entries) e.key: e.value.word};
    _pool = _cards.keys.toList()..sort();
    if (_pool.length < WordGameRules.optionCount) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    _highScore = prefs.getInt(_hsKey) ?? 0;
    _startBgm();
    if (!mounted) return;
    _restart();
  }

  String get _hsKey => _timed
      ? 'wg_highscore_timed_${widget.level}_${widget.mode}'
      : 'wg_highscore_${widget.level}_${widget.mode}';

  /// Firestore'da sıralama alanı: klasik için seviye, süre modu için "<seviye>_timed".
  String get _scoreField => _timed ? '${widget.level}_timed' : widget.level;

  void _restart() {
    _timer?.cancel();
    setState(() {
      _game = GameState(widget.kind);
      _deck = GameDeck(_pool, _rand);
      _over = false;
      _newRecord = false;
      _celebrate = null;
      _secondsLeft = WordGameRules.timedSeconds;
      _loading = false;
      _nextRound();
    });
    if (_timed) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _over) return;
        setState(() => _secondsLeft--);
        if (_secondsLeft <= 0) _endGame();
      });
    }
    _focus.requestFocus();
  }

  void _nextRound() {
    _round = makeRound(
      _deck!.draw(),
      _pool,
      _rand,
      clash: (a, b) => _faceText(a, !_trToEn) == _faceText(b, !_trToEn),
    );
    _selected = null;
  }

  // ── Metin yüzleri ────────────────────────────────────────────────────────

  /// Şıkların aynı görünüp görünmediğini karşılaştırmak için düz metin.
  String _faceText(int i, bool english) {
    final c = _cards[i];
    if (c == null) return '$i';
    return english ? c.word.toLowerCase() : c.meanings.join('|').toLowerCase();
  }

  Widget _face(int i, bool english, {double size = 20, TextAlign? align}) {
    final c = _cards[i];
    if (c == null) return const SizedBox.shrink();
    return _WordFace(card: c, english: english, size: size, align: align);
  }

  Widget get _questionFace => _face(_round!.answer, !_trToEn, size: 30);
  Widget _optionFace(int i) => _face(i, _trToEn, size: 19);

  // ── Ses ──────────────────────────────────────────────────────────────────

  Future<void> _startBgm() async {
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setSource(AssetSource('questions/game.mp3'));
      await _player.setVolume(_muted ? 0.0 : 1.0);
      await _player.resume();
    } catch (_) {}
  }

  Future<void> _toggleMute() async {
    setState(() => _muted = !_muted);
    try {
      await _player.setVolume(_muted ? 0.0 : 1.0);
    } catch (_) {}
  }

  Future<void> _speak(String text) async {
    if (text.isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(text);
    } catch (_) {}
  }

  // ── Oyun ─────────────────────────────────────────────────────────────────

  void _select(int i) {
    final round = _round;
    if (round == null || _selected != null || _over) return;
    final ok = i == round.correctIndex;
    int? milestone;
    setState(() {
      _selected = i;
      if (ok) {
        milestone = _game.correct();
        if (_game.score > _highScore) {
          _highScore = _game.score;
          _newRecord = true;
        }
      } else {
        _game.wrong(round.answer);
        if (_timed)
          _secondsLeft = max(
            0,
            _secondsLeft - WordGameRules.wrongPenaltySeconds,
          );
      }
    });
    if (milestone != null) {
      setState(() => _celebrate = milestone);
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted && _celebrate == milestone)
          setState(() => _celebrate = null);
      });
    }
    Future.delayed(Duration(milliseconds: ok ? 450 : 1000), () {
      if (!mounted || _over) return;
      if (_game.outOfLives || (_timed && _secondsLeft <= 0)) {
        _endGame();
      } else {
        setState(_nextRound);
      }
    });
  }

  Future<void> _endGame() async {
    if (_over) return;
    _timer?.cancel();
    setState(() => _over = true);
    if (!_newRecord) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_hsKey, _highScore);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final db = FirebaseFirestore.instance;
        final ref = db.collection('game_scores').doc(user.uid);
        // Rekor seyrek olduğundan 1 okuma + 1 yazma; en iyi skor düz alana
        // (best_<alan>) da yazılır ki sıralama sınırlı sorguyla okunabilsin.
        await db.runTransaction((tx) async {
          final data = Map<String, dynamic>.of(
            (await tx.get(ref)).data() ?? const {},
          );
          final modes = Map<String, dynamic>.of(
            (data[_scoreField] as Map?)?.cast<String, dynamic>() ?? const {},
          );
          final old = (modes[widget.mode] as num?)?.toInt() ?? 0;
          modes[widget.mode] = max(old, _highScore);
          data[_scoreField] = modes;
          tx.set(ref, {
            'name': publicNameOf(user.displayName, user.email),
            'updated_at': FieldValue.serverTimestamp(),
            _scoreField: {widget.mode: modes[widget.mode]},
            ...bestScoreFields({_scoreField: modes}),
          }, SetOptions(merge: true));
        });
      }
    } catch (_) {}
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || _over || _round == null)
      return KeyEventResult.ignored;
    const keys = [
      [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1],
      [LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2],
      [LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3],
      [LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4],
      [LogicalKeyboardKey.digit5, LogicalKeyboardKey.numpad5],
    ];
    for (var i = 0; i < keys.length && i < _round!.options.length; i++) {
      if (keys[i].contains(e.logicalKey)) {
        _select(i);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Color? _optionColor(int i) {
    if (_selected == null) return null;
    if (i == _round!.correctIndex) return Colors.green;
    if (i == _selected) return Colors.red;
    return null;
  }

  // ── Deftere ekleme ───────────────────────────────────────────────────────

  Future<void> _addToNotebook(int wordIndex) async {
    final english = _words[wordIndex] ?? '';
    final trCtrl = TextEditingController();
    final turkish = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('"$english" deftere eklensin'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: _face(
                    wordIndex,
                    false,
                    size: 16,
                    align: TextAlign.start,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: trCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Türkçe anlamı',
                  hintText: 'Yukarıdaki anlamlardan birini yaz',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (v) => Navigator.pop(ctx, v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, trCtrl.text),
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
    trCtrl.dispose();
    if (turkish == null || turkish.trim().isEmpty || english.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final key = SyncService().prefKey('notebook_words');
    final list = List<Map<String, dynamic>>.from(
      (json.decode(prefs.getString(key) ?? '[]') as List).map(
        (e) => Map<String, dynamic>.from(e as Map),
      ),
    );
    final exists = list.any(
      (w) =>
          (w['english'] ?? '').toString().trim().toLowerCase() ==
              english.toLowerCase() &&
          (w['turkish'] ?? '').toString().trim().toLowerCase() ==
              turkish.trim().toLowerCase(),
    );
    String msg = '"$english" Kelime Defteri\'ne eklendi';
    if (exists) {
      msg = 'Bu kelime zaten defterinde';
    } else {
      list.insert(0, {'turkish': turkish.trim(), 'english': english});
      await prefs.setString(key, json.encode(list));
      try {
        await SyncService().pushNotebookAndProgress();
      } catch (_) {
        msg = 'Cihaza eklendi, buluta gönderilemedi';
      }
    }
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isWeb = MediaQuery.sizeOf(context).width >= 800;
    final modeLabel = _timed ? '60 sn' : 'Klasik';
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Kelime Oyunu · ${widget.level} · ${_trToEn ? 'TR→EN' : 'EN→TR'} · $modeLabel',
          ),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            IconButton(
              tooltip: _muted ? 'Sesi aç' : 'Sesi kapat',
              icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
              onPressed: _toggleMute,
            ),
          ],
        ),
        body: _loading || _round == null
            ? const Center(child: CircularProgressIndicator())
            : (_over
                  ? _buildGameOver(isWeb)
                  : (isWeb
                        ? _buildWebLayout(context)
                        : _buildMobileLayout(context))),
      ),
    );
  }

  Widget _statusBar() => _ScoreBar(
    score: _game.score,
    highScore: _highScore,
    streak: _game.streak,
    lives: _timed ? null : _game.lives,
    secondsLeft: _timed ? _secondsLeft : null,
  );

  Widget _withCelebration(Widget child) => Stack(
    children: [
      child,
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: _celebrate == null ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: Center(
              child: AnimatedScale(
                scale: _celebrate == null ? 0.6 : 1,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF7043), Color(0xFFFFA726)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.orange.withOpacity(0.4),
                        blurRadius: 24,
                      ),
                    ],
                  ),
                  child: Text(
                    '🔥 ${_celebrate ?? ''}\'li seri!',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  // ── Mobil ────────────────────────────────────────────────────────────────

  Widget _buildMobileLayout(BuildContext context) {
    final r = _round!;
    return _withCelebration(
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _statusBar(),
          ),
          _QuestionBox(
            height: MediaQuery.sizeOf(context).height * 0.16,
            child: _questionFace,
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: r.options.length,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _OptionTile(
                  color: _optionColor(i),
                  onTap: _selected == null ? () => _select(i) : null,
                  child: _optionFace(r.options[i]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Web ──────────────────────────────────────────────────────────────────

  Widget _buildWebLayout(BuildContext context) {
    final r = _round!;
    return _withCelebration(
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: _statusBar(),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 5,
                    child: _QuestionBox(height: null, child: _questionFace),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 6,
                    child: _WebOptionGrid(
                      colorFn: _optionColor,
                      onTap: _selected == null ? _select : null,
                      children: [for (final o in r.options) _optionFace(o)],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'Klavye: 1–5 şık seçer',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Oyun sonu ────────────────────────────────────────────────────────────

  Widget _buildGameOver(bool wide) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mistakes = _game.mistakes;
    Widget stat(String label, String value, Color c) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: c,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
          ),
        ],
      ),
    );

    final header = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: dark ? Colors.white10 : Colors.black12),
      ),
      child: Column(
        children: [
          KutoMascot(
            size: 110,
            mood: _newRecord
                ? KutoMood.happy
                : _game.score == 0
                ? KutoMood.sad
                : KutoMood.idle,
          ),
          const SizedBox(height: 8),
          Text(
            _newRecord
                ? 'Yeni rekor!'
                : (_timed ? 'Süre doldu!' : 'Oyun bitti'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              stat('Skor', '${_game.score}', Colors.amber.shade700),
              stat(
                'Rekor',
                '$_highScore',
                Theme.of(context).colorScheme.secondary,
              ),
              stat('En iyi seri', '🔥${_game.bestStreak}', Colors.deepOrange),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: _restart,
                icon: const Icon(Icons.replay),
                label: const Text('Tekrar Oyna'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.tune),
                label: const Text('Ayarlar'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final mistakeTiles = [
      for (final idx in mistakes)
        _MistakeTile(
          en: _face(idx, true, size: 17, align: TextAlign.start),
          tr: _face(idx, false, size: 15, align: TextAlign.start),
          english: _words[idx] ?? '',
          onSpeak: () => _speak(_words[idx] ?? ''),
          onAdd: () => _addToNotebook(idx),
        ),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 900 : double.infinity),
        child: ListView(
          padding: EdgeInsets.all(wide ? 32 : 16),
          children: [
            header,
            if (mistakes.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Bilemediğin kelimeler (${mistakes.length})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Dinle ya da tek tuşla Kelime Defteri\'ne ekle.',
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 12),
              if (wide)
                LayoutBuilder(
                  builder: (context, c) {
                    final w = (c.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final t in mistakeTiles)
                          SizedBox(width: w, child: t),
                      ],
                    );
                  },
                )
              else
                for (final t in mistakeTiles)
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: t),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Paylaşılan widgetlar ──────────────────────────────────────────────────────

class _ScoreBar extends StatelessWidget {
  final int score;
  final int highScore;
  final int streak;
  final int? lives;
  final int? secondsLeft;
  const _ScoreBar({
    required this.score,
    required this.highScore,
    required this.streak,
    this.lives,
    this.secondsLeft,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final divider = Container(
      width: 1,
      height: 30,
      color: dark ? Colors.white12 : Colors.black12,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.08)
              : Colors.black.withOpacity(0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? 0.3 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _BadgeItem(
                icon: Icons.star_rounded,
                label: 'Skor',
                value: '$score',
                color: Colors.amber,
              ),
              divider,
              _BadgeItem(
                icon: Icons.emoji_events,
                label: 'Rekor',
                value: '$highScore',
                color: Theme.of(context).colorScheme.secondary,
              ),
              divider,
              _BadgeItem(
                icon: Icons.local_fire_department,
                label: 'Seri',
                value: '$streak',
                color: streak > 0 ? Colors.deepOrange : Colors.grey,
              ),
              divider,
              if (lives != null)
                Row(
                  children: [
                    for (var i = 0; i < WordGameRules.lives; i++)
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: Icon(
                          i < lives! ? Icons.favorite : Icons.favorite_border,
                          key: ValueKey('h$i-${i < lives!}'),
                          color: Colors.red,
                          size: 24,
                        ),
                      ),
                  ],
                )
              else
                _BadgeItem(
                  icon: Icons.timer,
                  label: 'Süre',
                  value: '${secondsLeft ?? 0} sn',
                  color: (secondsLeft ?? 0) <= 10 ? Colors.red : Colors.blue,
                ),
            ],
          ),
          if (secondsLeft != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: secondsLeft! / WordGameRules.timedSeconds,
                minHeight: 6,
                color: secondsLeft! <= 10 ? Colors.red : Colors.blue,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BadgeItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _BadgeItem({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Kartın oyundaki metin yüzü: İngilizcede kelime, türü ve okunuşu;
/// Türkçede numaralı anlamlar.
class _WordFace extends StatelessWidget {
  final TextCard card;
  final bool english;
  final double size;
  final TextAlign? align;
  const _WordFace({
    required this.card,
    required this.english,
    required this.size,
    this.align,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final hint = theme.hintColor;
    final key = cardKeyColor(dark);

    final len = english
        ? card.word.length + card.type.length + card.pron.length
        : card.meanings.join(' ').length + card.meanings.length * 4;
    final s =
        size *
        (len > 48
            ? 0.72
            : len > 30
            ? 0.84
            : 1);

    final spans = <InlineSpan>[];
    if (english) {
      spans.add(
        TextSpan(
          text: card.word,
          style: TextStyle(
            fontSize: s,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
      );
      if (card.type.isNotEmpty) {
        spans.add(
          TextSpan(
            text: '  ${card.type}',
            style: TextStyle(fontSize: s * 0.55, color: key),
          ),
        );
      }
      if (card.pron.isNotEmpty) {
        spans.add(
          TextSpan(
            text: '   /${card.pron}/',
            style: TextStyle(
              fontSize: s * 0.6,
              color: hint,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      }
    } else {
      final multi = card.meanings.length > 1;
      for (var i = 0; i < card.meanings.length; i++) {
        if (i > 0)
          spans.add(
            TextSpan(
              text: '   ',
              style: TextStyle(fontSize: s),
            ),
          );
        if (multi) {
          spans.add(
            TextSpan(
              text: '[${i + 1}]\u00A0',
              style: TextStyle(fontSize: s * 0.6, color: key),
            ),
          );
        }
        spans.add(
          TextSpan(
            text: card.meanings[i],
            style: TextStyle(
              fontSize: s,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        );
      }
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: align ?? TextAlign.center,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _QuestionBox extends StatelessWidget {
  final Widget child;
  final double? height;
  const _QuestionBox({required this.child, required this.height});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: height,
      width: double.infinity,
      margin: height != null
          ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: dark ? const Color(0xFF1E1E1E) : Colors.white,
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.08)
              : Colors.black.withOpacity(0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? 0.3 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _OptionTile extends StatelessWidget {
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  const _OptionTile({
    required this.child,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        color ??
        (dark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1));
    final bg = color == null
        ? (dark ? const Color(0xFF1E1E1E) : Colors.white)
        : color!.withOpacity(0.1);

    return MouseRegion(
      cursor: onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 68,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: color != null ? 2 : 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 6),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

class _WebOptionGrid extends StatelessWidget {
  final List<Widget> children;
  final Color? Function(int) colorFn;
  final void Function(int)? onTap;
  const _WebOptionGrid({
    required this.children,
    required this.colorFn,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.9,
      ),
      itemCount: children.length,
      itemBuilder: (_, i) => Stack(
        children: [
          Positioned.fill(
            child: _OptionTile(
              color: colorFn(i),
              onTap: onTap != null ? () => onTap!(i) : null,
              child: children[i],
            ),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${i + 1}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MistakeTile extends StatelessWidget {
  final Widget en;
  final Widget tr;
  final String english;
  final VoidCallback onSpeak;
  final VoidCallback onAdd;
  const _MistakeTile({
    required this.en,
    required this.tr,
    required this.english,
    required this.onSpeak,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.red.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          en,
          const SizedBox(height: 6),
          tr,
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (english.isNotEmpty)
                TextButton.icon(
                  onPressed: onSpeak,
                  icon: const Icon(Icons.volume_up, size: 18),
                  label: const Text('Dinle'),
                ),
              TextButton.icon(
                onPressed: english.isEmpty ? null : onAdd,
                icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                label: const Text('Deftere ekle'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
