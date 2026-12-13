import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'verb_exam.dart';
import 'verb_quiz_page.dart';
import 'verbs_data.dart';
import 'verbs_logic.dart';
import 'verbs_progress_service.dart';
import '../../core/tts/english_tts.dart';

/// Düzensiz Fiiller
///
/// Mobil: üstte ilerleme kartı, arama, yatay filtre çipleri ve fiil kartları.
/// Web (>= 900 px): solda ilerleme + kalıp filtreleri paneli, sağda tablo.
class LearnVerbsPage extends StatefulWidget {
  const LearnVerbsPage({super.key});

  @override
  State<LearnVerbsPage> createState() => _LearnVerbsPageState();
}

class _LearnVerbsPageState extends State<LearnVerbsPage> {
  static const Color accent = Colors.teal;

  final _progress = VerbsProgressService();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _search = TextEditingController();

  Set<String> _known = {};
  String _query = '';
  VerbPattern? _pattern;
  bool _onlyUnknown = false;

  static Color patternColor(VerbPattern p) => switch (p) {
    VerbPattern.aaa => const Color(0xFF43A047),
    VerbPattern.abb => const Color(0xFF1E88E5),
    VerbPattern.aba => const Color(0xFFFB8C00),
    VerbPattern.abc => const Color(0xFF8E24AA),
  };

  @override
  void initState() {
    super.initState();
    _initTts();
    _load().then((_) async {
      try {
        if (await _progress.reconcile()) await _load();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    EnglishTts.instance.stop();
    _search.dispose();
    super.dispose();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.4);
    } catch (_) {}
  }

  Future<void> _speak(VerbData v) async {
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak('${v.baseForm}, ${v.pastSimple}, ${v.pastParticiple}', rate: 0.4);
    } catch (_) {}
  }

  Future<void> _load() async {
    final k = await _progress.loadKnown();
    if (mounted) setState(() => _known = k);
  }

  Future<void> _toggleKnown(VerbData v) async {
    final key = VerbsLogic.keyOf(v);
    setState(() {
      if (!_known.remove(key)) _known.add(key);
    });
    try {
      await _progress.saveKnown(_known);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cihaza kaydedildi, buluta gönderilemedi: $e'),
          ),
        );
      }
    }
  }

  bool _isKnown(VerbData v) => _known.contains(VerbsLogic.keyOf(v));

  List<VerbData> get _visible => VerbsDataset.verbs
      .where((v) => _pattern == null || VerbsLogic.patternOf(v) == _pattern)
      .where((v) => !_onlyUnknown || !_isKnown(v))
      .where((v) => VerbsLogic.matchesQuery(v, _query))
      .toList();

  int _countOf(VerbPattern p) =>
      VerbsDataset.verbs.where((v) => VerbsLogic.patternOf(v) == p).length;
  int get _knownCount => VerbsDataset.verbs.where(_isKnown).length;

  Future<void> _openQuiz() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VerbQuizPage(
          initialPattern: _pattern,
          initialOnlyUnknown: _onlyUnknown,
        ),
      ),
    );
    _load();
  }

  void _openRecordMode() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const VerbExamPage()),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Düzensiz Fiiller'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            tooltip: 'Rekor modu (tek hal)',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: _openRecordMode,
          ),
          IconButton(
            tooltip: 'Üç hal testi',
            icon: const Icon(Icons.assignment_turned_in),
            onPressed: _openQuiz,
          ),
        ],
      ),
      body: wide ? _buildWide(context) : _buildMobile(context),
    );
  }

  // ── Mobil ────────────────────────────────────────────────────────────────

  Widget _buildMobile(BuildContext context) {
    final list = _visible;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(child: _progressCard(compact: true)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          sliver: SliverToBoxAdapter(child: _searchField()),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip(
                  'Tümü (${VerbsDataset.verbs.length})',
                  _pattern == null,
                  () => setState(() => _pattern = null),
                ),
                for (final p in VerbPattern.values)
                  _chip(
                    '${p.label} (${_countOf(p)})',
                    _pattern == p,
                    () => setState(() => _pattern = p),
                    color: patternColor(p),
                  ),
                FilterChip(
                  label: const Text('Bilmediklerim'),
                  selected: _onlyUnknown,
                  onSelected: (v) => setState(() => _onlyUnknown = v),
                ),
              ],
            ),
          ),
        ),
        if (list.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: _empty())
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverList.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _VerbCard(
                verb: list[i],
                known: _isKnown(list[i]),
                color: patternColor(VerbsLogic.patternOf(list[i])),
                onSpeak: () => _speak(list[i]),
                onToggleKnown: () => _toggleKnown(list[i]),
              ),
            ),
          ),
      ],
    );
  }

  // ── Web ──────────────────────────────────────────────────────────────────

  Widget _buildWide(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final list = _visible;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: 320,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF161616) : Colors.white,
            border: Border(
              right: BorderSide(color: dark ? Colors.white10 : Colors.black12),
            ),
          ),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _progressCard(compact: false),
              const SizedBox(height: 24),
              Text(
                'Kalıplar',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 8),
              _patternTile(null),
              for (final p in VerbPattern.values) _patternTile(p),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sadece bilmediklerim'),
                value: _onlyUnknown,
                onChanged: (v) => setState(() => _onlyUnknown = v),
              ),
              const Divider(height: 32),
              OutlinedButton.icon(
                onPressed: _openRecordMode,
                icon: const Icon(Icons.emoji_events_outlined),
                label: const Text('Rekor modu (tek hal)'),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 24, 32, 12),
                  child: Row(
                    children: [
                      Expanded(child: _searchField()),
                      const SizedBox(width: 16),
                      Text(
                        '${list.length} fiil',
                        style: TextStyle(color: Theme.of(context).hintColor),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: list.isEmpty
                      ? _empty()
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                          child: _VerbTable(
                            verbs: list,
                            isKnown: _isKnown,
                            colorOf: (v) =>
                                patternColor(VerbsLogic.patternOf(v)),
                            onSpeak: _speak,
                            onToggleKnown: _toggleKnown,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _patternTile(VerbPattern? p) {
    final selected = _pattern == p;
    final color = p == null ? accent : patternColor(p);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? color.withOpacity(0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _pattern = p),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p?.label ?? 'Tümü',
                        style: TextStyle(
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (p != null)
                        Text(
                          p.example,
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).hintColor,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '${p == null ? VerbsDataset.verbs.length : _countOf(p)}',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Ortak ────────────────────────────────────────────────────────────────

  Widget _progressCard({required bool compact}) {
    final total = VerbsDataset.verbs.length;
    final known = _knownCount;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF00897B), Color(0xFF26A69A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$known / $total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'fiili biliyorsun',
                      style: TextStyle(color: Colors.white.withOpacity(0.9)),
                    ),
                  ],
                ),
              ),
              if (compact)
                FilledButton.icon(
                  onPressed: _openQuiz,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: accent,
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Test'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : known / total,
              minHeight: 8,
              color: Colors.white,
              backgroundColor: Colors.white.withOpacity(0.25),
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _openQuiz,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Üç Hal Testine Başla'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _searchField() => TextField(
    controller: _search,
    onChanged: (v) => setState(() => _query = v),
    decoration: InputDecoration(
      hintText: 'Fiil ara (Türkçe ya da İngilizce)...',
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _query.isEmpty
          ? null
          : IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() {
                _search.clear();
                _query = '';
              }),
            ),
      isDense: true,
      filled: true,
      fillColor: Theme.of(context).cardColor,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );

  Widget _chip(
    String label,
    bool selected,
    VoidCallback onTap, {
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: color?.withOpacity(0.2),
      onSelected: (_) => onTap(),
    ),
  );

  Widget _empty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _onlyUnknown ? Icons.celebration : Icons.search_off,
            size: 56,
            color: Colors.grey,
          ),
          const SizedBox(height: 12),
          Text(
            _onlyUnknown && _query.isEmpty
                ? 'Bu gruptaki tüm fiilleri biliyorsun!'
                : 'Uygun fiil bulunamadı',
            style: const TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ],
      ),
    ),
  );
}

// ── Üç hal gösterimi: kökten farklı olan haller renkli ────────────────────────

class _Forms extends StatelessWidget {
  final VerbData verb;
  final Color color;
  final double fontSize;
  const _Forms({required this.verb, required this.color, this.fontSize = 17});

  @override
  Widget build(BuildContext context) {
    final base = verb.baseForm.toLowerCase();
    Widget form(String label, String f, bool isBase) {
      final differs = !isBase && f.toLowerCase() != base;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, color: Theme.of(context).hintColor),
          ),
          Text(
            VerbsLogic.display(f),
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: differs ? color : null,
            ),
          ),
        ],
      );
    }

    final items = [
      form('1. hal', verb.baseForm, true),
      form('2. hal', verb.pastSimple, false),
      form('3. hal', verb.pastParticiple, false),
    ];
    return Row(children: [for (final it in items) Expanded(child: it)]);
  }
}

class _VerbCard extends StatelessWidget {
  final VerbData verb;
  final bool known;
  final Color color;
  final VoidCallback onSpeak;
  final VoidCallback onToggleKnown;

  const _VerbCard({
    required this.verb,
    required this.known,
    required this.color,
    required this.onSpeak,
    required this.onToggleKnown,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Opacity(
      opacity: known ? 0.6 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1C1C1C) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    verb.turkish,
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).hintColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _Forms(verb: verb, color: color, fontSize: 16),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Dinle',
              icon: Icon(Icons.volume_up, color: color),
              onPressed: onSpeak,
            ),
            IconButton(
              tooltip: known ? 'Biliyorum işaretini kaldır' : 'Biliyorum',
              icon: Icon(
                known ? Icons.check_circle : Icons.radio_button_unchecked,
                color: known ? Colors.green : Theme.of(context).hintColor,
              ),
              onPressed: onToggleKnown,
            ),
          ],
        ),
      ),
    );
  }
}

class _VerbTable extends StatelessWidget {
  final List<VerbData> verbs;
  final bool Function(VerbData) isKnown;
  final Color Function(VerbData) colorOf;
  final void Function(VerbData) onSpeak;
  final void Function(VerbData) onToggleKnown;

  const _VerbTable({
    required this.verbs,
    required this.isKnown,
    required this.colorOf,
    required this.onSpeak,
    required this.onToggleKnown,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hint = Theme.of(context).hintColor;
    Widget header(String t, int flex) => Expanded(
      flex: flex,
      child: Text(
        t,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: hint,
          fontSize: 12,
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: dark ? Colors.white10 : Colors.black12),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
            child: Row(
              children: [
                header('TÜRKÇE', 4),
                header('1. HAL', 3),
                header('2. HAL', 3),
                header('3. HAL', 3),
                header('KALIP', 3),
                const SizedBox(width: 96),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: verbs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => _VerbRow(
                verb: verbs[i],
                known: isKnown(verbs[i]),
                color: colorOf(verbs[i]),
                onSpeak: () => onSpeak(verbs[i]),
                onToggleKnown: () => onToggleKnown(verbs[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerbRow extends StatefulWidget {
  final VerbData verb;
  final bool known;
  final Color color;
  final VoidCallback onSpeak;
  final VoidCallback onToggleKnown;

  const _VerbRow({
    required this.verb,
    required this.known,
    required this.color,
    required this.onSpeak,
    required this.onToggleKnown,
  });

  @override
  State<_VerbRow> createState() => _VerbRowState();
}

class _VerbRowState extends State<_VerbRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.verb;
    final base = v.baseForm.toLowerCase();
    TextStyle formStyle(String f, bool isBase) => TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: !isBase && f.toLowerCase() != base ? widget.color : null,
    );
    final pattern = VerbsLogic.patternOf(v);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Container(
        color: _hover ? widget.color.withOpacity(0.06) : null,
        padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
        child: Opacity(
          opacity: widget.known ? 0.55 : 1,
          child: Row(
            children: [
              Expanded(flex: 4, child: Text(v.turkish)),
              Expanded(
                flex: 3,
                child: Text(v.baseForm, style: formStyle(v.baseForm, true)),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  VerbsLogic.display(v.pastSimple),
                  style: formStyle(v.pastSimple, false),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  VerbsLogic.display(v.pastParticiple),
                  style: formStyle(v.pastParticiple, false),
                ),
              ),
              Expanded(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: widget.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      pattern.label,
                      style: TextStyle(
                        color: widget.color,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 96,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Dinle',
                      icon: Icon(
                        Icons.volume_up,
                        color: widget.color,
                        size: 20,
                      ),
                      onPressed: widget.onSpeak,
                    ),
                    IconButton(
                      tooltip: widget.known
                          ? 'Biliyorum işaretini kaldır'
                          : 'Biliyorum',
                      icon: Icon(
                        widget.known
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: widget.known
                            ? Colors.green
                            : Theme.of(context).hintColor,
                        size: 20,
                      ),
                      onPressed: widget.onToggleKnown,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
