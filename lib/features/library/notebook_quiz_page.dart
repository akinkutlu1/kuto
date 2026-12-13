import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notebook_quiz_logic.dart';
import '../review/review_service.dart';
import 'sentence_notebook_service.dart';
import '../../core/services/srs_scheduler.dart';
import '../../core/services/sync_service.dart';
import '../../core/tts/english_tts.dart';

/// Defterimden Test: Kelime Defteri ve Cümle & Bağlam Defteri'nden sorular.
///
/// Akış: ayarlar → sorular → sonuç.
/// Mobil: tek sütun, şıklar alt alta, alttaki butonla ilerleme.
/// Web (>= 900 px): ortada soru + 2x2 şık ızgarası, sağda skor paneli;
/// klavye: 1-4 şık seçer, Enter kontrol eder / sonraki soruya geçer.
class NotebookQuizPage extends StatefulWidget {
  const NotebookQuizPage({super.key});

  @override
  State<NotebookQuizPage> createState() => _NotebookQuizPageState();
}

enum _Phase { loading, setup, playing, results }

class _Mistake {
  final QuizQuestion q;
  final String given;
  const _Mistake(this.q, this.given);
}

class _NotebookQuizPageState extends State<NotebookQuizPage> {
  static const _accent = Color(0xFF3949AB);
  static const _ok = Color(0xFF43A047);
  static const _bad = Color(0xFFE53935);

  final FlutterTts _tts = FlutterTts();
  final FocusNode _pageFocus = FocusNode();
  final FocusNode _inputFocus = FocusNode();
  final TextEditingController _input = TextEditingController();

  _Phase _phase = _Phase.loading;

  // Kaynak
  List<QuizWord> _words = [];
  List<QuizSentence> _sentences = [];

  // Ayarlar
  Set<QuizType> _types = {};
  QuizDirection _direction = QuizDirection.trToEn;
  int? _count = 10;

  // Oyun
  List<QuizQuestion> _questions = [];
  int _idx = 0;
  bool _answered = false;
  String? _picked;
  AnswerCheck? _check;
  int _correct = 0;
  final List<_Mistake> _mistakes = [];

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadSources();
  }

  @override
  void dispose() {
    EnglishTts.instance.stop();
    _input.dispose();
    _pageFocus.dispose();
    _inputFocus.dispose();
    ReviewService().flush().catchError((_) {});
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

  // ── Kaynakları yükle ─────────────────────────────────────────────────────

  Future<void> _loadSources() async {
    final prefs = await SharedPreferences.getInstance();
    final words = <QuizWord>[];
    final seen = <String>{};
    try {
      final raw =
          prefs.getString(SyncService().prefKey('notebook_words')) ?? '[]';
      for (final m in (json.decode(raw) as List).whereType<Map>()) {
        final en = m['english']?.toString().trim() ?? '';
        final tr = m['turkish']?.toString().trim() ?? '';
        if (en.isEmpty || tr.isEmpty) continue;
        final key = ReviewService.wordKey(en, tr);
        if (!seen.add(key)) continue;
        words.add(QuizWord(en: en, tr: tr, srsKey: key));
      }
    } catch (_) {}

    final nb = await SentenceNotebookService().loadLocal();
    final sentences = nb.items
        .map(
          (e) => QuizSentence(
            text: e.text,
            translation: e.translation,
            keyword: e.keyword,
            source: e.source,
            srsKey: ReviewService.sentenceKey(e.id),
          ),
        )
        .toList();

    if (!mounted) return;
    setState(() {
      _words = words;
      _sentences = sentences;
      _types = {
        if (_choiceAvailable) QuizType.wordChoice,
        if (!_choiceAvailable && words.isNotEmpty) QuizType.wordTyping,
        if (_clozeCount > 0) QuizType.cloze,
      };
      _phase = _Phase.setup;
    });
  }

  int get _clozeCount => _sentences.where(QuizBuilder.isClozeUsable).length;
  bool get _choiceAvailable =>
      _words
          .map(
            (w) => QuizBuilder.normalize(
              _direction == QuizDirection.trToEn ? w.en : w.tr,
            ),
          )
          .toSet()
          .length >=
      4;

  bool _typeAvailable(QuizType t) => switch (t) {
    QuizType.wordChoice => _choiceAvailable,
    QuizType.wordTyping => _words.isNotEmpty,
    QuizType.cloze => _clozeCount > 0,
  };

  int get _poolSize =>
      ((_types.contains(QuizType.wordChoice) && _choiceAvailable) ||
              _types.contains(QuizType.wordTyping)
          ? _words.length
          : 0) +
      (_types.contains(QuizType.cloze) ? _clozeCount : 0);

  // ── Oyun akışı ───────────────────────────────────────────────────────────

  void _start({List<QuizQuestion>? retry}) {
    final qs =
        retry ??
        QuizBuilder.build(
          words: _words,
          sentences: _sentences,
          types: _types,
          direction: _direction,
          count: _count,
        );
    if (qs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bu ayarlarla soru üretilemedi. Başka bir soru türü seç.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _questions = qs;
      _idx = 0;
      _correct = 0;
      _mistakes.clear();
      _phase = _Phase.playing;
      _resetAnswer();
    });
    _focusForQuestion();
  }

  void _resetAnswer() {
    _answered = false;
    _picked = null;
    _check = null;
    _input.clear();
  }

  QuizQuestion get _q => _questions[_idx];

  void _focusForQuestion() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _phase != _Phase.playing) return;
      if (_q.isChoice) {
        _pageFocus.requestFocus();
      } else {
        _inputFocus.requestFocus();
      }
    });
  }

  void _submit(String given) {
    if (_answered) return;
    final q = _q;
    final AnswerCheck res = q.isChoice
        ? AnswerCheck(
            QuizBuilder.normalize(given) == QuizBuilder.normalize(q.answer),
          )
        : QuizBuilder.check(given, q.answer);
    setState(() {
      _answered = true;
      _picked = given;
      _check = res;
      if (res.correct) {
        _correct++;
      } else {
        _mistakes.add(_Mistake(q, given.trim()));
      }
    });
    if (!res.correct) {
      // Yanlış bilinen kayıt Günün Tekrarı'nda yarın tekrar çıksın
      ReviewService()
          .recordKey(q.srsKey, ReviewRating.again, countAsNew: false)
          .then((_) {}, onError: (_) {});
    }
    // Cevap İngilizceyse (TR→EN veya cümle) doğru telaffuzu dinlet
    if (!q.promptIsEnglish || q.type == QuizType.cloze) _speak(q.speakText);
    _pageFocus.requestFocus();
  }

  void _next() {
    if (!_answered) return;
    if (_idx + 1 >= _questions.length) {
      setState(() => _phase = _Phase.results);
      ReviewService().flush().catchError((_) {});
      return;
    }
    setState(() {
      _idx++;
      _resetAnswer();
    });
    _focusForQuestion();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (_phase != _Phase.playing || e is! KeyDownEvent)
      return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (_answered) {
        _next();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (!_answered && _q.isChoice) {
      const digits = [
        [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1],
        [LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2],
        [LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3],
        [LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4],
      ];
      for (var i = 0; i < digits.length && i < _q.options.length; i++) {
        if (digits[i].contains(k)) {
          _submit(_q.options[i]);
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Focus(
      focusNode: _pageFocus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _phase == _Phase.playing
                ? 'Soru ${_idx + 1} / ${_questions.length}'
                : 'Defterimden Test',
          ),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            if (_phase == _Phase.playing)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '✔ $_correct  ✘ ${_mistakes.length}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
        body: switch (_phase) {
          _Phase.loading => const Center(child: CircularProgressIndicator()),
          _Phase.setup => wide ? _setupWide(context) : _setupMobile(context),
          _Phase.playing => wide ? _playWide(context) : _playMobile(context),
          _Phase.results => _results(context, wide),
        },
      ),
    );
  }

  // ── Ayarlar ──────────────────────────────────────────────────────────────

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    ),
  );

  List<Widget> _settingsControls() {
    final hasWords =
        _types.contains(QuizType.wordChoice) ||
        _types.contains(QuizType.wordTyping);
    return [
      _label('Soru türleri'),
      for (final t in QuizType.values)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _types.contains(t),
          onChanged: _typeAvailable(t)
              ? (v) =>
                    setState(() => v == true ? _types.add(t) : _types.remove(t))
              : null,
          title: Text(t.label),
          subtitle: Text(_typeHelp(t), style: const TextStyle(fontSize: 12)),
        ),
      if (hasWords) ...[
        const SizedBox(height: 12),
        _label('Kelime yönü'),
        SegmentedButton<QuizDirection>(
          segments: const [
            ButtonSegment(value: QuizDirection.trToEn, label: Text('TR → EN')),
            ButtonSegment(value: QuizDirection.enToTr, label: Text('EN → TR')),
          ],
          selected: {_direction},
          onSelectionChanged: (s) => setState(() {
            _direction = s.first;
            if (!_choiceAvailable) _types.remove(QuizType.wordChoice);
          }),
        ),
      ],
      const SizedBox(height: 20),
      _label('Soru sayısı'),
      Wrap(
        spacing: 8,
        children: [
          for (final c in const [10, 20, null])
            ChoiceChip(
              label: Text(c == null ? 'Tümü ($_poolSize)' : '$c'),
              selected: _count == c,
              onSelected: (_) => setState(() => _count = c),
            ),
        ],
      ),
    ];
  }

  String _typeHelp(QuizType t) => switch (t) {
    QuizType.wordChoice =>
      _choiceAvailable
          ? '4 şıktan doğruyu seç · ${_words.length} kelime'
          : 'En az 4 farklı kelime gerekli (şu an ${_words.length})',
    QuizType.wordTyping =>
      _words.isEmpty
          ? 'Kelime Defteri boş'
          : 'Cevabı kendin yaz · küçük yazım hataları tolere edilir',
    QuizType.cloze =>
      _clozeCount > 0
          ? 'Odak kelimesi olan $_clozeCount cümle/bağlam'
          : 'Cümle Defteri\'nde "odak kelime" girilmiş kayıt yok',
  };

  Widget _startButton() => FilledButton.icon(
    onPressed: _types.isEmpty || _poolSize == 0 ? null : () => _start(),
    icon: const Icon(Icons.play_arrow),
    label: const Text('Teste Başla'),
    style: FilledButton.styleFrom(
      backgroundColor: _accent,
      padding: const EdgeInsets.symmetric(vertical: 16),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  );

  Widget _emptyNotice() => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.quiz_outlined, size: 64, color: Colors.grey),
        const SizedBox(height: 16),
        const Text(
          'Test için malzeme yok',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Kelime Defteri\'ne kelime ya da Cümle & Bağlam Defteri\'ne "odak kelime"li kayıt ekleyince burada test çözebilirsin.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).hintColor),
        ),
      ],
    ),
  );

  bool get _noMaterial => _words.isEmpty && _clozeCount == 0;

  Widget _setupMobile(BuildContext context) {
    if (_noMaterial) return Center(child: _emptyNotice());
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _summaryBanner(),
                const SizedBox(height: 16),
                ..._settingsControls(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(width: double.infinity, child: _startButton()),
          ),
        ],
      ),
    );
  }

  Widget _setupWide(BuildContext context) {
    if (_noMaterial) return Center(child: _emptyNotice());
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: _panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Test Ayarları',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ..._settingsControls(),
                      const SizedBox(height: 28),
                      _startButton(),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 4,
                child: _panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _summaryBanner(),
                      const SizedBox(height: 20),
                      const Text(
                        'Nasıl çalışır?',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      _bullet('Sorular kendi defterlerinden rastgele seçilir.'),
                      _bullet(
                        'Cümlelerde "odak kelime" boşluk olarak sorulur.',
                      ),
                      _bullet(
                        'Yanlış yaptıkların yarın Günün Tekrarı\'nda karşına çıkar.',
                      ),
                      _bullet(
                        'Klavye: 1–4 şık seçer, Enter sonraki soruya geçer.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bullet(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('•  '),
        Expanded(
          child: Text(t, style: TextStyle(color: Theme.of(context).hintColor)),
        ),
      ],
    ),
  );

  Widget _panel(Widget child) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: dark ? Colors.white10 : Colors.black12),
      ),
      child: child,
    );
  }

  Widget _summaryBanner() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF3949AB), Color(0xFF7E57C2)],
      ),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(Icons.quiz, color: Colors.white, size: 36),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Defterindeki malzeme',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${_words.length} kelime · $_clozeCount boşluk doldurmaya uygun cümle',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  // ── Soru ekranı ──────────────────────────────────────────────────────────

  Widget _questionCard({required bool large}) {
    final q = _q;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isCloze = q.type == QuizType.cloze;
    final size = isCloze ? (large ? 24.0 : 20.0) : (large ? 38.0 : 30.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1C) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _accent.withOpacity(0.3), width: 1.5),
      ),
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
                  color: _accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isCloze
                      ? 'Boşluğu doldur'
                      : (_q.promptIsEnglish
                            ? 'Türkçesi ne?'
                            : 'İngilizcesi ne?'),
                  style: const TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const Spacer(),
              if (q.promptIsEnglish && !isCloze)
                IconButton(
                  tooltip: 'Dinle',
                  icon: const Icon(Icons.volume_up, color: _accent),
                  onPressed: () => _speak(q.speakText),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            q.prompt,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          if (q.hint.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              q.hint,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
          ],
        ],
      ),
    );
  }

  Widget _option(int i, String text, {required bool showKey}) {
    final q = _q;
    final isAnswer =
        QuizBuilder.normalize(text) == QuizBuilder.normalize(q.answer);
    final isPicked = _picked == text;
    Color? bg;
    Color border = Theme.of(context).dividerColor;
    if (_answered && isAnswer) {
      bg = _ok.withOpacity(0.15);
      border = _ok;
    } else if (_answered && isPicked) {
      bg = _bad.withOpacity(0.15);
      border = _bad;
    }
    return Material(
      color: bg ?? Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _answered ? null : () => _submit(text),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: border,
              width: _answered && (isAnswer || isPicked) ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              if (showKey)
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_answered && isAnswer)
                const Icon(Icons.check_circle, color: _ok),
              if (_answered && isPicked && !isAnswer)
                const Icon(Icons.cancel, color: _bad),
            ],
          ),
        ),
      ),
    );
  }

  Widget _typingArea() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _input,
          focusNode: _inputFocus,
          enabled: !_answered,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => _submit(v),
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            hintText: 'Cevabını yaz',
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            suffixIcon: _answered
                ? Icon(
                    _check!.correct ? Icons.check_circle : Icons.cancel,
                    color: _check!.correct ? _ok : _bad,
                  )
                : null,
          ),
        ),
        if (!_answered) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                onPressed: () => _input.text = _q.answer.substring(0, 1),
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: const Text('İlk harf'),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _submit(''),
                child: const Text('Bilmiyorum'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _submit(_input.text),
                style: FilledButton.styleFrom(backgroundColor: _accent),
                child: const Text('Kontrol Et'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _feedback() {
    final c = _check!;
    final q = _q;
    final color = c.correct ? _ok : _bad;
    final String title = c.correct
        ? (c.typo ? 'Doğru (küçük yazım hatası)' : 'Doğru!')
        : 'Yanlış';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            c.correct ? Icons.check_circle : Icons.info_outline,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
                if (!c.correct || c.typo) Text('Doğru cevap: ${q.answer}'),
                if (!c.correct)
                  const Text(
                    'Yarın Günün Tekrarı\'nda tekrar sorulacak',
                    style: TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Dinle',
            icon: Icon(Icons.volume_up, color: color),
            onPressed: () => _speak(q.speakText),
          ),
        ],
      ),
    );
  }

  Widget _nextButton({bool showKey = false}) => FilledButton(
    onPressed: _next,
    style: FilledButton.styleFrom(
      backgroundColor: _accent,
      padding: const EdgeInsets.symmetric(vertical: 16),
    ),
    child: Text(
      _idx + 1 >= _questions.length
          ? 'Sonuçları Gör${showKey ? '  (Enter)' : ''}'
          : 'Sonraki${showKey ? '  (Enter)' : ''}',
    ),
  );

  Widget _playMobile(BuildContext context) {
    final q = _q;
    return SafeArea(
      child: Column(
        children: [
          LinearProgressIndicator(
            value: (_idx + (_answered ? 1 : 0)) / _questions.length,
            minHeight: 4,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _questionCard(large: false),
                const SizedBox(height: 16),
                if (q.isChoice)
                  for (var i = 0; i < q.options.length; i++) ...[
                    _option(i, q.options[i], showKey: false),
                    const SizedBox(height: 10),
                  ]
                else
                  _typingArea(),
                if (_answered) ...[const SizedBox(height: 12), _feedback()],
              ],
            ),
          ),
          if (_answered)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(width: double.infinity, child: _nextButton()),
            ),
        ],
      ),
    );
  }

  Widget _playWide(BuildContext context) {
    final q = _q;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Container(
            color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _questionCard(large: true),
                      const SizedBox(height: 20),
                      if (q.isChoice)
                        LayoutBuilder(
                          builder: (context, c) {
                            final w = (c.maxWidth - 12) / 2;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                for (var i = 0; i < q.options.length; i++)
                                  SizedBox(
                                    width: w,
                                    child: _option(
                                      i,
                                      q.options[i],
                                      showKey: true,
                                    ),
                                  ),
                              ],
                            );
                          },
                        )
                      else
                        _typingArea(),
                      if (_answered) ...[
                        const SizedBox(height: 16),
                        _feedback(),
                        const SizedBox(height: 16),
                        _nextButton(showKey: true),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: 280,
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
                'Skor',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                '$_correct / ${_idx + (_answered ? 1 : 0)}',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_idx + (_answered ? 1 : 0)) / _questions.length,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_questions.length} sorudan ${_idx + 1}. soru',
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 20),
              Text(
                'Tür: ${q.type.label}',
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              const Spacer(),
              Text(
                'Kısayollar',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 6),
              const Text('1–4  şık seç'),
              const Text('Enter  kontrol et / sonraki'),
            ],
          ),
        ),
      ],
    );
  }

  // ── Sonuç ────────────────────────────────────────────────────────────────

  Widget _results(BuildContext context, bool wide) {
    final total = _questions.length;
    final pct = total == 0 ? 0 : (_correct * 100 / total).round();
    final color = pct >= 80 ? _ok : (pct >= 50 ? Colors.orange : _bad);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 680 : double.infinity),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: SizedBox(
                width: 140,
                height: 140,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: total == 0 ? 0 : _correct / total,
                      strokeWidth: 12,
                      color: color,
                      backgroundColor: color.withOpacity(0.15),
                    ),
                    Center(
                      child: Text(
                        '%$pct',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '$total sorudan $_correct doğru',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _mistakes.isEmpty
                  ? 'Hepsi doğru, harika! 🎉'
                  : 'Yanlışların yarın Günün Tekrarı\'nda karşına çıkacak.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
            if (_mistakes.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'Yanlışların',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 8),
              for (final m in _mistakes)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(m.q.prompt),
                    subtitle: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Doğru: ${m.q.answer}',
                            style: const TextStyle(
                              color: _ok,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (m.given.isNotEmpty)
                            TextSpan(
                              text: '   ·   Senin: ${m.given}',
                              style: const TextStyle(color: _bad),
                            ),
                        ],
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.volume_up),
                      onPressed: () => _speak(m.q.speakText),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                if (_mistakes.isNotEmpty)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _bad),
                    onPressed: () => _start(
                      retry: _mistakes.map((m) => m.q).toList()..shuffle(),
                    ),
                    icon: const Icon(Icons.replay),
                    label: const Text('Yanlışları Tekrar Et'),
                  ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _accent),
                  onPressed: () => setState(() => _phase = _Phase.setup),
                  icon: const Icon(Icons.tune),
                  label: const Text('Yeni Test'),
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
    );
  }
}
