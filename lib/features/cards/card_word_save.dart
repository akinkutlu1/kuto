/// Kelime kartındaki örnek cümlede dokunulan kelimeyi, cümlesiyle birlikte
/// Cümle & Bağlam Defteri'ne "bağlam" olarak kaydetme penceresi.
library;

import 'package:flutter/material.dart';

import '../library/sentence_notebook_service.dart';

/// Alttan açılan pencere: kelime, varsa Türkçe karşılığı, cümle ve
/// "Bağlam Defterime kaydet" düğmesi.
Future<void> showSaveWordSheet(
  BuildContext context, {
  required String word,
  required String match,
  required String sentenceEn,
  required String sentenceTr,
  required String cardWord,
  required Color accent,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _SaveWordSheet(
      word: word,
      match: match,
      sentenceEn: sentenceEn,
      sentenceTr: sentenceTr,
      cardWord: cardWord,
      accent: accent,
      messenger: ScaffoldMessenger.maybeOf(context),
    ),
  );
}

class _SaveWordSheet extends StatefulWidget {
  final String word;
  final String match;
  final String sentenceEn;
  final String sentenceTr;
  final String cardWord;
  final Color accent;
  final ScaffoldMessengerState? messenger;
  const _SaveWordSheet({
    required this.word,
    required this.match,
    required this.sentenceEn,
    required this.sentenceTr,
    required this.cardWord,
    required this.accent,
    required this.messenger,
  });

  @override
  State<_SaveWordSheet> createState() => _SaveWordSheetState();
}

class _SaveWordSheetState extends State<_SaveWordSheet> {
  bool _busy = false;

  void _toast(String text) => widget.messenger?.showSnackBar(
    SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
  );

  Future<void> _save() async {
    setState(() => _busy = true);
    final service = SentenceNotebookService();
    final w = widget.word.toLowerCase();
    try {
      final data = await service.loadLocal();
      final exists = data.items.any(
        (e) =>
            e.kind == SentenceKind.context &&
            e.text == widget.sentenceEn &&
            e.keyword.toLowerCase() == w,
      );
      if (exists) {
        if (mounted) Navigator.of(context).pop();
        _toast('"${widget.word}" bu cümleyle zaten Bağlam Defterinde');
        return;
      }
      await service.addEntry(
        SentenceEntry.create(
          kind: SentenceKind.context,
          text: widget.sentenceEn,
          translation: widget.sentenceTr,
          keyword: widget.word,
          source: 'Kelime kartı: ${widget.cardWord}',
          note: widget.match.isEmpty ? '' : '${widget.word} = ${widget.match}',
        ),
      );
      if (mounted) Navigator.of(context).pop();
      _toast('"${widget.word}" Bağlam Defterine kaydedildi');
    } catch (e) {
      // Yerel kayıt yapıldı, yalnızca bulut başarısız.
      if (mounted) Navigator.of(context).pop();
      _toast('Kaydedildi, ancak buluta gönderilemedi');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = theme.hintColor;
    final a = widget.accent;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.word,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: a,
              ),
            ),
            if (widget.match.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'bu cümlede: ${widget.match}',
                  style: TextStyle(fontSize: 16, color: hint),
                ),
              ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: a.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.sentenceEn, style: const TextStyle(fontSize: 17)),
                  if (widget.sentenceTr.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.sentenceTr,
                      style: TextStyle(fontSize: 15, color: hint),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: a,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.bookmark_add_rounded),
              label: const Text(
                'Bağlam Defterime kaydet',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Cümle ve çevirisiyle kaydedilir; defterden testte bu kelime '
              'boşluk doldurma sorusu olarak çıkar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: hint),
            ),
          ],
        ),
      ),
    );
  }
}
