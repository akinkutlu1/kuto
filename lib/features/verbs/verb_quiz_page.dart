import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../review/review_service.dart';
import '../../core/services/srs_scheduler.dart';
import 'verbs_data.dart';
import 'verbs_logic.dart';
import 'verbs_progress_service.dart';
import '../../core/tts/english_tts.dart';

/// Düzensiz fiiller: üç hal testi.
///
/// Mod 1: Türkçe anlam verilir, üç hal yazılır.
/// Mod 2: 1. hal verilir, 2. ve 3. hal yazılır.
/// Mobil: alanlar alt alta. Web (>= 900 px): alanlar yan yana, sağda skor paneli.
/// Enter bir sonraki alana geçer; son alanda kontrol eder; cevaptan sonra sonraki soru.
/// Yanlış bilinen fiiller Günün Tekrarı'na eklenir.
class VerbQuizPage extends StatefulWidget {
  final VerbPattern? initialPattern;
  final bool initialOnlyUnknown;
  const VerbQuizPage({
    super.key,
    this.initialPattern,
    this.initialOnlyUnknown = false,
  });

  @override
  State<VerbQuizPage> createState() => _VerbQuizPageState();
}

enum _Phase { setup, playing, results }

enum _Mode { fromTurkish, fromBase }

class _VerbQuizPageState extends State<VerbQuizPage> {
  static const _accent = Colors.teal;
  static const _ok = Color(0xFF43A047);
  static const _bad = Color(0xFFE53935);

  final FlutterTts _tts = FlutterTts();
  final FocusNode _pageFocus = FocusNode();
  final List<TextEditingController> _ctrls = List.generate(
    3,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _nodes = List.generate(3, (_) => FocusNode());

  _Phase _phase = _Phase.setup;
  Set<String> _known = {};

  // Ayarlar
  late VerbPattern? _pattern = widget.initialPattern;
  late bool _onlyUnknown = widget.initialOnlyUnknown;
  _Mode _mode = _Mode.fromTurkish;
  int? _count = 10;

  // Oyun
  List<VerbData> _questions = [];
  int _idx = 0;
  bool _answered = false;
  List<bool> _fieldOk = const [];
  int _correct = 0;
  final List<VerbData> _wrong = [];
  final List<VerbData> _right = [];

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('en-US').catchError((_) => null);
    _tts.setSpeechRate(0.4).catchError((_) => null);
    VerbsProgressService().loadKnown().then((k) {
      if (mounted) setState(() => _known = k);
    });
  }

  @override
  void dispose() {
    EnglishTts.instance.stop();
    _pageFocus.dispose();
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    ReviewService().flush().catchError((_) {});
    super.dispose();
  }

  Future<void> _speak(VerbData v) async {
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak('${v.baseForm}, ${v.pastSimple}, ${v.pastParticiple}', rate: 0.4);
    } catch (_) {}
  }

  List<VerbData> get _pool => VerbsDataset.verbs
      .where((v) => _pattern == null || VerbsLogic.patternOf(v) == _pattern)
      .where((v) => !_onlyUnknown || !_known.contains(VerbsLogic.keyOf(v)))
      .toList();

  /// Sorulacak hal indeksleri: 0=1. hal, 1=2. hal, 2=3. hal
  List<int> get _askedForms =>
      _mode == _Mode.fromTurkish ? const [0, 1, 2] : const [1, 2];

  String _formOf(VerbData v, int i) => switch (i) {
    0 => v.baseForm,
    1 => v.pastSimple,
    _ => v.pastParticiple,
  };

  // ── Akış ─────────────────────────────────────────────────────────────────

  void _start({List<VerbData>? retry}) {
    final qs = retry ?? (_pool..shuffle(Random()));
    final limited = (retry == null && _count != null && qs.length > _count!)
        ? qs.sublist(0, _count!)
        : qs;
    if (limited.isEmpty) return;
    setState(() {
      _questions = limited;
      _idx = 0;
      _correct = 0;
      _wrong.clear();
      _right.clear();
      _phase = _Phase.playing;
      _resetFields();
    });
    _focusFirst();
  }

  void _resetFields() {
    _answered = false;
    _fieldOk = const [];
    for (final c in _ctrls) {
      c.clear();
    }
  }

  void _focusFirst() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _phase == _Phase.playing) _nodes[0].requestFocus();
    });
  }

  VerbData get _v => _questions[_idx];

  void _check() {
    if (_answered) return;
    final forms = _askedForms;
    final oks = [
      for (var i = 0; i < forms.length; i++)
        VerbsLogic.checkForm(_ctrls[i].text, _formOf(_v, forms[i])),
    ];
    final allOk = oks.every((e) => e);
    setState(() {
      _answered = true;
      _fieldOk = oks;
      if (allOk) {
        _correct++;
        _right.add(_v);
      } else {
        _wrong.add(_v);
      }
    });
    if (!allOk) {
      ReviewService()
          .recordKey(
            VerbsLogic.keyOf(_v),
            ReviewRating.again,
            countAsNew: false,
          )
          .then((_) {}, onError: (_) {});
    }
    _speak(_v);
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
      _resetFields();
    });
    _focusFirst();
  }

  Future<void> _markRightAsKnown() async {
    final k = {..._known, ..._right.map(VerbsLogic.keyOf)};
    setState(() => _known = k);
    try {
      await VerbsProgressService().saveKnown(k);
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_right.length} fiil "biliyorum" olarak işaretlendi'),
        ),
      );
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (_phase != _Phase.playing || e is! KeyDownEvent)
      return KeyEventResult.ignored;
    if (_answered &&
        (e.logicalKey == LogicalKeyboardKey.enter ||
            e.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      _next();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Focus(
      focusNode: _pageFocus,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _phase == _Phase.playing
                ? 'Soru ${_idx + 1} / ${_questions.length}'
                : 'Üç Hal Testi',
          ),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          actions: [
            if (_phase == _Phase.playing)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '✔ $_correct  ✘ ${_wrong.length}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
        body: switch (_phase) {
          _Phase.setup => _setup(wide),
          _Phase.playing => wide ? _playWide() : _playMobile(),
          _Phase.results => _results(wide),
        },
      ),
    );
  }

  // ── Ayarlar ──────────────────────────────────────────────────────────────

  Widget _setup(bool wide) {
    final pool = _pool;
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Soru tipi', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        SegmentedButton<_Mode>(
          segments: const [
            ButtonSegment(
              value: _Mode.fromTurkish,
              label: Text('Türkçe → 3 hal'),
            ),
            ButtonSegment(
              value: _Mode.fromBase,
              label: Text('1. hal → 2. ve 3.'),
            ),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 20),
        const Text(
          'Hangi fiiller?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Tümü'),
              selected: _pattern == null,
              onSelected: (_) => setState(() => _pattern = null),
            ),
            for (final p in VerbPattern.values)
              ChoiceChip(
                label: Text(p.label),
                selected: _pattern == p,
                onSelected: (_) => setState(() => _pattern = p),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sadece bilmediklerim'),
          value: _onlyUnknown,
          onChanged: (v) => setState(() => _onlyUnknown = v),
        ),
        const SizedBox(height: 8),
        const Text(
          'Soru sayısı',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final c in const [10, 20, null])
              ChoiceChip(
                label: Text(c == null ? 'Tümü (${pool.length})' : '$c'),
                selected: _count == c,
                onSelected: (_) => setState(() => _count = c),
              ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: pool.isEmpty ? null : () => _start(),
          icon: const Icon(Icons.play_arrow),
          label: Text(pool.isEmpty ? 'Bu seçimde fiil yok' : 'Teste Başla'),
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 560 : double.infinity),
        child: ListView(
          shrinkWrap: wide,
          padding: EdgeInsets.all(wide ? 32 : 16),
          children: [wide ? _panel(controls) : controls],
        ),
      ),
    );
  }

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

  // ── Soru ─────────────────────────────────────────────────────────────────

  Widget _prompt({required bool large}) {
    final v = _v;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fromTr = _mode == _Mode.fromTurkish;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1C1C) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _accent.withOpacity(0.35), width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            fromTr ? 'Bu fiilin üç hali?' : '2. ve 3. hali?',
            style: const TextStyle(color: _accent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Text(
            fromTr ? v.turkish : v.baseForm,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: large ? 38 : 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (!fromTr) ...[
            const SizedBox(height: 6),
            Text(
              v.turkish,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
          ],
        ],
      ),
    );
  }

  Widget _field(int i, {required bool last}) {
    final formIdx = _askedForms[i];
    final ok = _answered ? _fieldOk[i] : null;
    final color = ok == null ? null : (ok ? _ok : _bad);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _ctrls[i],
          focusNode: _nodes[i],
          enabled: !_answered,
          autocorrect: false,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: (_) => last ? _check() : _nodes[i + 1].requestFocus(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            labelText: '${formIdx + 1}. hal',
            filled: true,
            fillColor: color?.withOpacity(0.1) ?? Theme.of(context).cardColor,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: color ?? Theme.of(context).dividerColor,
                width: 2,
              ),
            ),
            suffixIcon: ok == null
                ? null
                : Icon(ok ? Icons.check_circle : Icons.cancel, color: color),
          ),
        ),
        if (ok == false)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'Doğrusu: ${VerbsLogic.display(_formOf(_v, formIdx))}',
              style: const TextStyle(color: _bad, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _actionButton({bool showKey = false}) {
    if (!_answered) {
      return FilledButton(
        onPressed: _check,
        style: FilledButton.styleFrom(
          backgroundColor: _accent,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        child: const Text('Kontrol Et'),
      );
    }
    final allOk = _fieldOk.every((e) => e);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: (allOk ? _ok : _bad).withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                allOk ? Icons.check_circle : Icons.info_outline,
                color: allOk ? _ok : _bad,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  allOk
                      ? 'Doğru! ${_v.baseForm} · ${_v.pastSimple} · ${_v.pastParticiple}'
                      : '${_v.baseForm} · ${_v.pastSimple} · ${_v.pastParticiple}  —  yarın tekrar sorulacak',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up),
                onPressed: () => _speak(_v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _next,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: Text(
            '${_idx + 1 >= _questions.length ? 'Sonuçları Gör' : 'Sonraki'}${showKey ? '  (Enter)' : ''}',
          ),
        ),
      ],
    );
  }

  Widget _playMobile() {
    final n = _askedForms.length;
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
                _prompt(large: false),
                const SizedBox(height: 16),
                for (var i = 0; i < n; i++) ...[
                  _field(i, last: i == n - 1),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _actionButton(),
          ),
        ],
      ),
    );
  }

  Widget _playWide() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final n = _askedForms.length;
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
                      _prompt(large: true),
                      const SizedBox(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < n; i++) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(child: _field(i, last: i == n - 1)),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      _actionButton(showKey: true),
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
              const SizedBox(height: 20),
              Text(
                'Kalıp: ${VerbsLogic.patternOf(_v).label}',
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
              const Text('Enter  sonraki alan / kontrol / sonraki soru'),
            ],
          ),
        ),
      ],
    );
  }

  // ── Sonuç ────────────────────────────────────────────────────────────────

  Widget _results(bool wide) {
    final total = _questions.length;
    final pct = total == 0 ? 0 : (_correct * 100 / total).round();
    final color = pct >= 80 ? _ok : (pct >= 50 ? Colors.orange : _bad);
    final newKnown = _right
        .where((v) => !_known.contains(VerbsLogic.keyOf(v)))
        .length;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 640 : double.infinity),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: SizedBox(
                width: 130,
                height: 130,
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
                          fontSize: 32,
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
              '$total fiilden $_correct tanesini tam bildin',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            if (_wrong.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Yanlışların yarın Günün Tekrarı\'nda karşına çıkacak.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 20),
              const Text(
                'Yanlışların',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(height: 8),
              for (final v in _wrong)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${v.baseForm} · ${v.pastSimple} · ${v.pastParticiple}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(v.turkish),
                    trailing: IconButton(
                      icon: const Icon(Icons.volume_up),
                      onPressed: () => _speak(v),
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
                if (_wrong.isNotEmpty)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _bad),
                    onPressed: () => _start(retry: List.of(_wrong)..shuffle()),
                    icon: const Icon(Icons.replay),
                    label: const Text('Yanlışları Tekrar Et'),
                  ),
                if (newKnown > 0)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _ok),
                    onPressed: _markRightAsKnown,
                    icon: const Icon(Icons.check),
                    label: Text('Doğruları "biliyorum" yap ($newKnown)'),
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
