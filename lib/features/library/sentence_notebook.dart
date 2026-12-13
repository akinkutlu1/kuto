import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'sentence_notebook_service.dart';
import '../../core/tts/english_tts.dart';
import '../../core/mascot/kuto_mascot.dart';

/// Cümle & Bağlam Defterim
///
/// Geniş ekranda (web/masaüstü, >= 900 px) iki sütunlu düzen: solda sabit
/// ekleme/düzenleme formu, sağda kart ızgarası.
/// Dar ekranda (mobil) tek sütun liste + alttan açılan form (FAB).
class SentenceNotebookPage extends StatefulWidget {
  const SentenceNotebookPage({super.key});

  @override
  State<SentenceNotebookPage> createState() => _SentenceNotebookPageState();
}

enum _Filter { all, sentence, context }

class _SentenceNotebookPageState extends State<SentenceNotebookPage> {
  static const double _wideBreakpoint = 900;
  static const Color _accent = Color(0xFF7E57C2);

  final _service = SentenceNotebookService();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _searchController = TextEditingController();

  List<SentenceEntry> _items = [];
  List<SentenceEntry> _trash = [];
  bool _loading = true;
  bool _showTrash = false;
  _Filter _filter = _Filter.all;
  String _query = '';

  /// Web düzeninde soldaki formda düzenlenen kayıt.
  SentenceEntry? _editingOnWeb;
  int _webFormKey = 0;

  @override
  void initState() {
    super.initState();
    _initTts();
    _load().then((_) => _reconcile(silent: true));
    _service.startRealtime(() {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _service.stopRealtime();
    _searchController.dispose();
    EnglishTts.instance.stop();
    super.dispose();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.setVolume(1.0);
    } catch (_) {}
  }

  Future<void> _speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(text);
    } catch (_) {}
  }

  Future<void> _load() async {
    final data = await _service.loadLocal();
    if (!mounted) return;
    setState(() {
      _items = data.items;
      _trash = data.trash;
      _loading = false;
    });
  }

  Future<void> _reconcile({bool silent = false}) async {
    try {
      final pulled = await _service.reconcile();
      if (pulled) await _load();
      if (!silent) _toast('Senkronizasyon tamamlandı');
    } catch (e) {
      if (!silent) _toast('Senkronizasyon başarısız: $e');
    }
  }

  Future<void> _persist() async {
    try {
      await _service.save(_items, _trash);
    } catch (e) {
      _toast('Cihaza kaydedildi, buluta gönderilemedi: $e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  // ── Kayıt işlemleri ──────────────────────────────────────────────────────

  Future<void> _upsert(SentenceEntry entry) async {
    final i = _items.indexWhere((e) => e.id == entry.id);
    setState(() {
      if (i >= 0) {
        _items[i] = entry;
      } else {
        _items.insert(0, entry);
      }
    });
    _toast(i >= 0 ? 'Kayıt güncellendi' : '${entry.kind.label} eklendi');
    await _persist();
  }

  Future<void> _delete(SentenceEntry entry) async {
    setState(() {
      _items.removeWhere((e) => e.id == entry.id);
      _trash.insert(0, entry.copyWith(deletedAt: DateTime.now()));
      if (_editingOnWeb?.id == entry.id) _resetWebForm();
    });
    await _persist();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Çöp kutusuna taşındı'),
        action: SnackBarAction(label: 'Geri al', onPressed: () => _restore(entry.id)),
      ));
  }

  Future<void> _restore(String id) async {
    final i = _trash.indexWhere((e) => e.id == id);
    if (i < 0) return;
    setState(() {
      final e = _trash.removeAt(i);
      _items.insert(0, e.copyWith(clearDeletedAt: true));
    });
    await _persist();
  }

  Future<void> _deleteForever(SentenceEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kalıcı olarak silinsin mi?'),
        content: const Text('Bu kayıt geri alınamayacak şekilde silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _trash.removeWhere((e) => e.id == entry.id));
    await _persist();
  }

  void _copy(SentenceEntry e) {
    final buf = StringBuffer(e.text);
    if (e.translation.isNotEmpty) buf.write('\n${e.translation}');
    Clipboard.setData(ClipboardData(text: buf.toString()));
    _toast('Panoya kopyalandı');
  }

  void _resetWebForm() {
    _editingOnWeb = null;
    _webFormKey++;
  }

  // ── Filtreleme ───────────────────────────────────────────────────────────

  List<SentenceEntry> get _visible {
    Iterable<SentenceEntry> list = _items;
    if (_filter == _Filter.sentence) list = list.where((e) => e.kind == SentenceKind.sentence);
    if (_filter == _Filter.context) list = list.where((e) => e.kind == SentenceKind.context);
    if (_query.trim().isNotEmpty) list = list.where((e) => e.matches(_query.trim()));
    return list.toList();
  }

  int get _sentenceCount => _items.where((e) => e.kind == SentenceKind.sentence).length;
  int get _contextCount => _items.length - _sentenceCount;

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    return Scaffold(
      appBar: AppBar(
        title: Text(_showTrash ? 'Çöp Kutusu' : 'Cümle & Bağlam Defterim'),
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: _showTrash ? 'Kayıtlar' : 'Çöp Kutusu',
            icon: Badge(
              isLabelVisible: !_showTrash && _trash.isNotEmpty,
              label: Text('${_trash.length}'),
              child: Icon(_showTrash ? Icons.list_alt : Icons.delete_outline),
            ),
            onPressed: () => setState(() => _showTrash = !_showTrash),
          ),
          IconButton(
            tooltip: 'Bulut ile senkronize et',
            icon: const Icon(Icons.sync),
            onPressed: () => _reconcile(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: (!wide && !_showTrash)
          ? FloatingActionButton.extended(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              onPressed: () => _openMobileEditor(),
              icon: const Icon(Icons.add),
              label: const Text('Ekle'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : (_showTrash
              ? _buildTrash(wide)
              : (wide ? _buildWideLayout(context) : _buildMobileLayout(context))),
    );
  }

  // ── Mobil düzen ──────────────────────────────────────────────────────────

  Widget _buildMobileLayout(BuildContext context) {
    final visible = _visible;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: _searchField(context),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: _filterChips(),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? _emptyState()
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _EntryCard(
                    entry: visible[i],
                    highlight: _query,
                    onSpeak: () => _speak(visible[i].text),
                    onEdit: () => _openMobileEditor(existing: visible[i]),
                    onCopy: () => _copy(visible[i]),
                    onDelete: () => _delete(visible[i]),
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _openMobileEditor({SentenceEntry? existing}) async {
    final result = await showModalBottomSheet<SentenceEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: _EntryForm(
            initial: existing,
            onSubmit: (e) => Navigator.pop(ctx, e),
            onCancel: () => Navigator.pop(ctx),
          ),
        ),
      ),
    );
    if (result != null) await _upsert(result);
  }

  // ── Web / geniş ekran düzeni ─────────────────────────────────────────────

  Widget _buildWideLayout(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final visible = _visible;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sol panel: form + istatistik
        Container(
          width: 400,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF161616) : Colors.white,
            border: Border(
              right: BorderSide(color: dark ? Colors.white10 : Colors.black12),
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _StatPill(label: 'Cümle', value: _sentenceCount, color: _accent),
                    const SizedBox(width: 10),
                    _StatPill(label: 'Bağlam', value: _contextCount, color: Colors.teal),
                  ],
                ),
                const SizedBox(height: 24),
                _EntryForm(
                  key: ValueKey('web-form-$_webFormKey'),
                  initial: _editingOnWeb,
                  onSubmit: (e) async {
                    // Yeni kayıtta form açık kalır (kaynak alanı korunur);
                    // düzenleme bittiyse form sıfırlanır.
                    if (_editingOnWeb != null) setState(_resetWebForm);
                    await _upsert(e);
                  },
                  onCancel: _editingOnWeb == null ? null : () => setState(_resetWebForm),
                ),
              ],
            ),
          ),
        ),
        // Sağ panel: arama + kartlar
        Expanded(
          child: Container(
            color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 24, 32, 8),
                  child: Row(
                    children: [
                      Expanded(child: _searchField(context)),
                      const SizedBox(width: 16),
                      ..._filterChips(),
                    ],
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? _emptyState()
                      : LayoutBuilder(builder: (context, c) {
                          const gap = 16.0;
                          const pad = 32.0;
                          final usable = c.maxWidth - pad * 2;
                          final cols = (usable / 380).floor().clamp(1, 4);
                          final cardW = (usable - gap * (cols - 1)) / cols;
                          return Scrollbar(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(pad, 8, pad, 32),
                              child: Wrap(
                                spacing: gap,
                                runSpacing: gap,
                                children: [
                                  for (final e in visible)
                                    SizedBox(
                                      width: cardW,
                                      child: _EntryCard(
                                        entry: e,
                                        highlight: _query,
                                        selected: _editingOnWeb?.id == e.id,
                                        onSpeak: () => _speak(e.text),
                                        onEdit: () => setState(() {
                                          _editingOnWeb = e;
                                          _webFormKey++;
                                        }),
                                        onCopy: () => _copy(e),
                                        onDelete: () => _delete(e),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Ortak parçalar ───────────────────────────────────────────────────────

  Widget _searchField(BuildContext context) {
    return TextField(
      controller: _searchController,
      onChanged: (v) => setState(() => _query = v),
      decoration: InputDecoration(
        hintText: 'Cümle, kelime, kaynak veya not ara...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => setState(() {
                  _searchController.clear();
                  _query = '';
                }),
              ),
        filled: true,
        fillColor: Theme.of(context).cardColor,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  List<Widget> _filterChips() {
    Widget chip(_Filter f, String label) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: _filter == f,
            onSelected: (_) => setState(() => _filter = f),
          ),
        );
    return [
      chip(_Filter.all, 'Tümü (${_items.length})'),
      chip(_Filter.sentence, 'Cümleler ($_sentenceCount)'),
      chip(_Filter.context, 'Bağlamlar ($_contextCount)'),
    ];
  }

  Widget _emptyState() {
    final searching = _query.trim().isNotEmpty || _filter != _Filter.all;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            searching
                ? const Icon(Icons.search_off, size: 64, color: Colors.grey)
                : const KutoMascot(size: 110),
            const SizedBox(height: 16),
            Text(
              searching ? 'Uygun kayıt bulunamadı' : 'Henüz cümle veya bağlam eklenmemiş',
              style: const TextStyle(fontSize: 18, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            if (!searching) ...[
              const SizedBox(height: 8),
              const Text(
                'Dizide, kitapta ya da haberde gördüğün cümleleri buraya kaydet.\n'
                'Bir kelimeyi hangi bağlamda gördüğünü de not edebilirsin.',
                style: TextStyle(color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrash(bool wide) {
    if (_trash.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('Çöp kutusu boş', style: TextStyle(fontSize: 18, color: Colors.grey)),
            SizedBox(height: 8),
            Text('Silinen kayıtlar 15 gün sonra otomatik temizlenir',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 820 : double.infinity),
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _trash.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final e = _trash[i];
            return Card(
              child: ListTile(
                title: Text(e.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: e.translation.isEmpty
                    ? null
                    : Text(e.translation, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Geri al',
                      icon: const Icon(Icons.restore),
                      onPressed: () => _restore(e.id),
                    ),
                    IconButton(
                      tooltip: 'Kalıcı sil',
                      icon: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
                      onPressed: () => _deleteForever(e),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Başka ekranlardan (örn. Cümle Çevir) önceden doldurulmuş "Yeni Kayıt"
/// formunu alttan açar; kullanıcı kaydederse deftere ekler.
/// Kayıt eklendiyse `true` döner.
Future<bool> showAddToSentenceNotebookSheet(
  BuildContext context, {
  String text = '',
  String translation = '',
  String source = '',
  SentenceKind kind = SentenceKind.sentence,
}) async {
  final prefill = SentenceEntry.create(
    kind: kind,
    text: text,
    translation: translation,
    source: source,
  );
  final wide = MediaQuery.sizeOf(context).width >= 900;
  final result = await showModalBottomSheet<SentenceEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: wide ? const BoxConstraints(maxWidth: 560) : null,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: _EntryForm(
          initial: prefill,
          prefillOnly: true,
          onSubmit: (e) => Navigator.pop(ctx, e),
          onCancel: () => Navigator.pop(ctx),
        ),
      ),
    ),
  );
  if (result == null) return false;
  String msg = 'Cümle & Bağlam Defterine eklendi';
  try {
    await SentenceNotebookService().addEntry(result);
  } catch (e) {
    msg = 'Cihaza kaydedildi, buluta gönderilemedi: $e';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        action: SnackBarAction(
          label: 'Deftere git',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SentenceNotebookPage()),
          ),
        ),
      ));
  }
  return true;
}

// ── Kayıt formu (mobilde bottom sheet, webde sol panel) ─────────────────────

class _EntryForm extends StatefulWidget {
  final SentenceEntry? initial;
  final void Function(SentenceEntry) onSubmit;
  final VoidCallback? onCancel;

  /// true ise `initial` yalnızca alanları doldurmak için kullanılır; yeni kayıt oluşturulur.
  final bool prefillOnly;

  const _EntryForm({
    super.key,
    this.initial,
    required this.onSubmit,
    this.onCancel,
    this.prefillOnly = false,
  });

  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  final _formKey = GlobalKey<FormState>();
  late SentenceKind _kind;
  late final TextEditingController _text;
  late final TextEditingController _translation;
  late final TextEditingController _keyword;
  late final TextEditingController _source;
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _kind = e?.kind ?? SentenceKind.sentence;
    _text = TextEditingController(text: e?.text ?? '');
    _translation = TextEditingController(text: e?.translation ?? '');
    _keyword = TextEditingController(text: e?.keyword ?? '');
    _source = TextEditingController(text: e?.source ?? '');
    _note = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _text.dispose();
    _translation.dispose();
    _keyword.dispose();
    _source.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final base = widget.prefillOnly ? null : widget.initial;
    final entry = base == null
        ? SentenceEntry.create(
            kind: _kind,
            text: _text.text.trim(),
            translation: _translation.text.trim(),
            keyword: _keyword.text.trim(),
            source: _source.text.trim(),
            note: _note.text.trim(),
          )
        : base.copyWith(
            kind: _kind,
            text: _text.text.trim(),
            translation: _translation.text.trim(),
            keyword: _keyword.text.trim(),
            source: _source.text.trim(),
            note: _note.text.trim(),
          );
    widget.onSubmit(entry);
    if (base == null) {
      // Webde form açık kalır; yeni kayıt için temizle
      _text.clear();
      _translation.clear();
      _keyword.clear();
      _note.clear();
      // Kaynak bilinçli olarak korunur: aynı diziden/kitaptan art arda ekleme kolaylığı
    }
  }

  InputDecoration _dec(String label, String hint, IconData icon) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Theme.of(context).cardColor,
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null && !widget.prefillOnly;
    final isContext = _kind == SentenceKind.context;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            editing ? 'Kaydı Düzenle' : 'Yeni Kayıt',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          SegmentedButton<SentenceKind>(
            segments: const [
              ButtonSegment(
                value: SentenceKind.sentence,
                icon: Icon(Icons.format_quote),
                label: Text('Cümle'),
              ),
              ButtonSegment(
                value: SentenceKind.context,
                icon: Icon(Icons.travel_explore),
                label: Text('Bağlam'),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 6),
          Text(
            isContext
                ? 'Bir kelimeyi/ifadeyi gördüğün çevreyi (paragraf, diyalog) kaydet.'
                : 'Beğendiğin ya da öğrenmek istediğin bir cümleyi kaydet.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _text,
            minLines: isContext ? 3 : 2,
            maxLines: isContext ? 8 : 4,
            textInputAction: TextInputAction.newline,
            decoration: _dec(
              isContext ? 'Bağlam (İngilizce)' : 'Cümle (İngilizce)',
              isContext
                  ? 'Örn: "I\'m not gonna sugarcoat it, the results were bad."'
                  : 'Örn: "Better late than never."',
              Icons.short_text,
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Bu alan gerekli' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _translation,
            minLines: 1,
            maxLines: 4,
            decoration: _dec('Türkçe anlamı', 'İsteğe bağlı', Icons.translate),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _keyword,
            decoration: _dec(
              isContext ? 'Odak kelime / ifade' : 'Öne çıkan kelime',
              'Metinde vurgulanır, örn: sugarcoat',
              Icons.highlight,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _source,
            decoration: _dec('Nerede gördün?', 'Dizi, kitap, haber, şarkı...', Icons.place_outlined),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _note,
            minLines: 1,
            maxLines: 3,
            decoration: _dec('Not', 'İsteğe bağlı', Icons.sticky_note_2_outlined),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (widget.onCancel != null) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onCancel,
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                    child: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: Icon(editing ? Icons.save : Icons.add),
                  label: Text(editing ? 'Kaydet' : 'Deftere Ekle'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF7E57C2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Kayıt kartı ─────────────────────────────────────────────────────────────

class _EntryCard extends StatelessWidget {
  final SentenceEntry entry;
  final String highlight;
  final bool selected;
  final VoidCallback onSpeak;
  final VoidCallback onEdit;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  const _EntryCard({
    required this.entry,
    required this.highlight,
    required this.onSpeak,
    required this.onEdit,
    required this.onCopy,
    required this.onDelete,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final isContext = entry.kind == SentenceKind.context;
    final color = isContext ? Colors.teal : const Color(0xFF7E57C2);
    final muted = dark ? Colors.white60 : const Color(0xFF6B7280);

    return Material(
      color: dark ? const Color(0xFF1C1C1C) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEdit,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : (dark ? Colors.white10 : Colors.black12),
              width: selected ? 2 : 1,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(isContext ? Icons.travel_explore : Icons.format_quote, size: 13, color: color),
                        const SizedBox(width: 4),
                        Text(entry.kind.label,
                            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  if (entry.keyword.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        entry.keyword,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(_date(entry.createdAt), style: TextStyle(color: muted, fontSize: 11)),
                  const SizedBox(width: 8),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text.rich(
                  TextSpan(
                    children: _highlightSpans(
                      entry.text,
                      [entry.keyword, highlight],
                      TextStyle(
                        fontSize: 16,
                        height: 1.45,
                        fontStyle: isContext ? FontStyle.normal : FontStyle.italic,
                        color: dark ? Colors.white : const Color(0xFF111827),
                      ),
                      color,
                    ),
                  ),
                ),
              ),
              if (entry.translation.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(entry.translation, style: TextStyle(color: muted, fontSize: 14, height: 1.4)),
                ),
              ],
              if (entry.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(dark ? 0.12 : 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(entry.note, style: const TextStyle(fontSize: 13)),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  if (entry.source.isNotEmpty)
                    Expanded(
                      child: Row(
                        children: [
                          Icon(Icons.place_outlined, size: 14, color: muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(entry.source,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: muted, fontSize: 12)),
                          ),
                        ],
                      ),
                    )
                  else
                    const Spacer(),
                  _iconBtn(Icons.volume_up, 'Dinle', onSpeak, color),
                  _iconBtn(Icons.copy, 'Kopyala', onCopy, muted),
                  _iconBtn(Icons.edit_outlined, 'Düzenle', onEdit, muted),
                  _iconBtn(Icons.delete_outline, 'Sil', onDelete, theme.colorScheme.error),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconBtn(IconData icon, String tip, VoidCallback onTap, Color color) => IconButton(
        tooltip: tip,
        icon: Icon(icon, size: 19, color: color),
        visualDensity: VisualDensity.compact,
        onPressed: onTap,
      );

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  /// Metindeki anahtar kelime ve arama terimlerini vurgular (büyük/küçük harf duyarsız).
  static List<TextSpan> _highlightSpans(
      String text, List<String> terms, TextStyle base, Color color) {
    final cleaned = terms.map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
    if (cleaned.isEmpty) return [TextSpan(text: text, style: base)];
    final pattern = RegExp(cleaned.map(RegExp.escape).join('|'), caseSensitive: false);
    final spans = <TextSpan>[];
    var last = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start == m.end) continue;
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start), style: base));
      spans.add(TextSpan(
        text: text.substring(m.start, m.end),
        style: base.copyWith(
          fontWeight: FontWeight.w700,
          color: color,
          backgroundColor: color.withOpacity(0.12),
        ),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last), style: base));
    return spans;
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatPill({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
      ),
    );
  }
}
