/// Metin tabanlı kelime kartları: `assets/cards/<seviye>_cards.txt` dosyasını
/// okur ve kartları renkli olarak çizer. Biçim için dosyanın başındaki
/// açıklamaya bakın. Kart bulunamazsa [MissingCard] gösterilir.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'card_word_save.dart';

/// Cümlede bir parça: düz, renkli, anahtar (koyu) ya da karşılıksız (italik).
class CardSpan {
  final String text;
  final String? color; // n o g b p c r
  final bool key;
  final bool plain; // karşılığı olmayan kelime
  const CardSpan(this.text, {this.color, this.key = false, this.plain = false});
}

class CardSentence {
  final int no;
  final List<CardSpan> en;
  final List<CardSpan> tr;
  const CardSentence(this.no, this.en, this.tr);
}

class TextCard {
  final int index;
  final String word;
  final String type;
  final String pron;
  final List<String> notes;
  final List<String> meanings;
  final List<CardSentence> sentences;
  const TextCard({
    required this.index,
    required this.word,
    required this.type,
    required this.pron,
    required this.notes,
    required this.meanings,
    required this.sentences,
  });
}

final _inline = RegExp(r'\*\*(.+?)\*\*|\{([a-z]):([^}]*)\}|_([^_]+)_');

List<CardSpan> parseCardLine(String s) {
  final out = <CardSpan>[];
  var last = 0;
  for (final m in _inline.allMatches(s)) {
    if (m.start > last) out.add(CardSpan(s.substring(last, m.start)));
    if (m.group(1) != null) {
      out.add(CardSpan(m.group(1)!, key: true));
    } else if (m.group(2) != null) {
      out.add(CardSpan(m.group(3)!, color: m.group(2)));
    } else {
      out.add(CardSpan(m.group(4)!, plain: true));
    }
    last = m.end;
  }
  if (last < s.length) out.add(CardSpan(s.substring(last)));
  return out;
}

final _header = RegExp(r'^#(\d+) (.*)$');
final _sentence = RegExp(r'^(\d+) (EN|TR): (.*)$');

Map<int, TextCard> parseTextCards(String src) {
  final cards = <int, TextCard>{};
  int? idx;
  late List<String> head;
  var meanings = <String>[];
  final en = <int, List<CardSpan>>{};
  final tr = <int, List<CardSpan>>{};

  void flush() {
    if (idx == null) return;
    final nos = {...en.keys, ...tr.keys}.toList()..sort();
    cards[idx!] = TextCard(
      index: idx!,
      word: head.isNotEmpty ? head[0] : '',
      type: head.length > 1 ? head[1] : '',
      pron: head.length > 2 ? head[2] : '',
      notes: head.length > 3 ? head.sublist(3) : const [],
      meanings: meanings,
      sentences: [
        for (final n in nos)
          CardSentence(n, en[n] ?? const [], tr[n] ?? const []),
      ],
    );
  }

  for (final raw in src.split('\n')) {
    final line = raw.trimRight();
    final h = _header.firstMatch(line);
    if (h != null) {
      flush();
      idx = int.parse(h.group(1)!);
      head = h.group(2)!.split('|').map((e) => e.trim()).toList();
      meanings = [];
      en.clear();
      tr.clear();
      continue;
    }
    if (idx == null) continue;
    if (line.startsWith('= ')) {
      meanings = line.substring(2).split('|').map((e) => e.trim()).toList();
      continue;
    }
    final m = _sentence.firstMatch(line);
    if (m != null) {
      final n = int.parse(m.group(1)!);
      (m.group(2) == 'EN' ? en : tr)[n] = parseCardLine(m.group(3)!);
    }
  }
  flush();
  return cards;
}

final Map<String, Future<Map<int, TextCard>>> _cardCache = {};
final Map<String, Map<int, TextCard>> _loadedCards = {};

/// Seviyenin metin kartları (yoksa boş). Aynı Future önbelleğe alınır.
Future<Map<int, TextCard>> loadTextCards(String level) =>
    _cardCache.putIfAbsent(level, () async {
      Map<int, TextCard> cards;
      try {
        cards = parseTextCards(
          await rootBundle.loadString('assets/cards/${level}_cards.txt'),
        );
      } catch (_) {
        cards = <int, TextCard>{};
      }
      return _loadedCards[level] = cards;
    });

/// Daha önce yüklendiyse kartlar hemen (ilk karede boşluk olmasın diye).
Map<int, TextCard>? loadedTextCards(String level) => _loadedCards[level];

/// Renk kodlarının tonları (eşleşen kelimelerin alt çizgi/işaretleyici rengi);
/// açık ve koyu temaya göre okunaklı.
Color cardInkColor(String code, bool dark) {
  const light = {
    'n': Color(0xFF3949AB),
    'o': Color(0xFFEF6C00),
    'g': Color(0xFF2E7D32),
    'b': Color(0xFF8D5524),
    'p': Color(0xFFAD1457),
    'c': Color(0xFF0288D1),
    'r': Color(0xFFD32F2F),
  };
  const night = {
    'n': Color(0xFF9FA8FF),
    'o': Color(0xFFFFB74D),
    'g': Color(0xFF81C784),
    'b': Color(0xFFD7A77A),
    'p': Color(0xFFF48FB1),
    'c': Color(0xFF4FC3F7),
    'r': Color(0xFFFF8A80),
  };
  return (dark ? night : light)[code] ?? (dark ? Colors.white : Colors.black);
}

Color cardKeyColor(bool dark) =>
    dark ? const Color(0xFFFF6B6B) : const Color(0xFF9B1C1C);

/// Seviyeye göre kartın iki renkli geçişi (başlık bandı, rozetler).
List<Color> cardGradient(String? level) => switch (level) {
  'A' => const [Color(0xFF0F9D58), Color(0xFF00796B)],
  'B' => const [Color(0xFFF57C00), Color(0xFFE53935)],
  'C' => const [Color(0xFFD81B60), Color(0xFF6A1B9A)],
  _ => const [Color(0xFF3F51B5), Color(0xFF7B1FA2)],
};

/// Cümle parçasının stili: anahtar kelime vurgu renginde kalın,
/// eşleşen kelimeler kendi renginde, karşılıksız kelimeler soluk.
TextSpan cardMarkSpan(
  CardSpan s, {
  required bool dark,
  required Color base,
  required Color accent,
}) {
  if (s.key) {
    return TextSpan(
      text: s.text,
      style: TextStyle(color: accent, fontWeight: FontWeight.w800),
    );
  }
  if (s.plain) {
    return TextSpan(
      text: s.text,
      style: TextStyle(color: base.withOpacity(0.55)),
    );
  }
  if (s.color != null) {
    return TextSpan(
      text: s.text,
      style: TextStyle(
        color: cardInkColor(s.color!, dark),
        fontWeight: FontWeight.w500,
      ),
    );
  }
  return TextSpan(
    text: s.text,
    style: TextStyle(color: base),
  );
}

/// Vurgu rengi: koyu temada biraz açılır.
Color cardAccent(String? level, bool dark) {
  final c = cardGradient(level).first;
  return dark ? Color.lerp(c, Colors.white, 0.3)! : c;
}

/// Cümle baloncuklarının sırayla aldığı yumuşak renkler.
const _sentenceTints = [
  Color(0xFF2196F3),
  Color(0xFFFF9800),
  Color(0xFF9C27B0),
  Color(0xFF009688),
];

/// Renkli başlık bandı: büyük beyaz kelime, altında "tür · okunuş".
Widget _wordBand(TextCard card, List<Color> g, double scale, {Widget? extra}) {
  final info = [
    card.type,
    ...card.notes,
  ].where((e) => e.isNotEmpty).join(' · ');
  return Container(
    padding: EdgeInsets.fromLTRB(
      18 * scale,
      14 * scale,
      18 * scale,
      16 * scale,
    ),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: g,
      ),
      borderRadius: BorderRadius.circular(18 * scale),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          card.word,
          style: TextStyle(
            fontSize: 36 * scale,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.1,
          ),
        ),
        if (info.isNotEmpty || card.pron.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: 6 * scale),
            child: Text(
              [
                if (info.isNotEmpty) info,
                if (card.pron.isNotEmpty) 'okunuş: ${card.pron}',
              ].join('   ·   '),
              style: TextStyle(
                fontSize: 16 * scale,
                color: Colors.white.withOpacity(0.85),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        if (extra != null) extra,
      ],
    ),
  );
}

/// Türkçe anlamlar, virgülle ayrılmış.
Widget _meaningText(TextCard card, Color color, double scale) => Text(
  card.meanings.join(', '),
  style: TextStyle(
    fontSize: (card.meanings.length > 2 ? 22 : 26) * scale,
    fontWeight: FontWeight.w800,
    color: color,
    height: 1.25,
  ),
);

/// Türkçe yüzün renkli anlam bandı.
Widget _meaningBand(TextCard card, List<Color> g, double scale) => Container(
  padding: EdgeInsets.fromLTRB(18 * scale, 16 * scale, 18 * scale, 16 * scale),
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: g,
    ),
    borderRadius: BorderRadius.circular(18 * scale),
  ),
  child: _meaningText(card, Colors.white, scale),
);

final _wordRe = RegExp(r"[A-Za-z][A-Za-z'’]*(?:-[A-Za-z]+)*");

String _plainOf(List<CardSpan> parts) => parts.map((e) => e.text).join().trim();

/// Dokunulan İngilizce parçanın Türkçe cümledeki karşılığı (aynı renk ya da
/// anahtar kelime); bulunamazsa boş.
String _matchOf(CardSpan p, CardSentence s) {
  final hits = s.tr.where(
    (t) => p.key ? t.key : (p.color != null && t.color == p.color),
  );
  return hits.map((e) => e.text.trim()).where((e) => e.isNotEmpty).join(' ');
}

/// Örnek cümle: sırayla renklenen yumuşak zeminli kutu;
/// istenirse İngilizcenin altında Türkçesi. [wordTap] açıksa İngilizce
/// cümledeki kelimeye dokununca kaydetme penceresi açılır.
class _Sentence extends StatefulWidget {
  final CardSentence sentence;
  final int order;
  final bool showEn;
  final bool showTr;
  final Color accent;
  final double scale;
  final String cardWord;
  final bool wordTap;
  const _Sentence({
    required this.sentence,
    required this.order,
    required this.showEn,
    required this.showTr,
    required this.accent,
    required this.scale,
    required this.cardWord,
    required this.wordTap,
  });

  @override
  State<_Sentence> createState() => _SentenceState();
}

class _SentenceState extends State<_Sentence> {
  final List<TapGestureRecognizer> _taps = [];

  /// Pencere açıkken vurgulanan kelime: (parça sırası, kelime başlangıcı).
  (int, int)? _selected;

  void _clearTaps() {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clearTaps();
    super.dispose();
  }

  Future<void> _onTap(int part, int start, String word) async {
    final s = widget.sentence;
    setState(() => _selected = (part, start));
    await showSaveWordSheet(
      context,
      word: word,
      match: _matchOf(s.en[part], s),
      sentenceEn: _plainOf(s.en),
      sentenceTr: _plainOf(s.tr),
      cardWord: widget.cardWord,
      accent: widget.accent,
    );
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final hint = theme.hintColor;
    final scale = widget.scale;
    final accent = widget.accent;
    final s = widget.sentence;
    final tint = _sentenceTints[widget.order % _sentenceTints.length];

    Widget line(List<CardSpan> parts, Color base, double size) => Text.rich(
      TextSpan(
        children: [
          for (final p in parts)
            cardMarkSpan(p, dark: dark, base: base, accent: accent),
        ],
      ),
      style: TextStyle(fontSize: size * scale, height: 1.45),
    );

    // Kelimeleri ayrı ayrı dokunulabilir yapan İngilizce satır.
    Widget tapLine(List<CardSpan> parts, Color base, double size) {
      _clearTaps();
      final children = <InlineSpan>[];
      for (var i = 0; i < parts.length; i++) {
        final p = parts[i];
        final style = cardMarkSpan(
          p,
          dark: dark,
          base: base,
          accent: accent,
        ).style;
        var last = 0;
        for (final m in _wordRe.allMatches(p.text)) {
          if (m.start > last) {
            children.add(
              TextSpan(text: p.text.substring(last, m.start), style: style),
            );
          }
          final word = m.group(0)!;
          final tap = TapGestureRecognizer()
            ..onTap = () => _onTap(i, m.start, word);
          _taps.add(tap);
          final selected = _selected == (i, m.start);
          children.add(
            TextSpan(
              text: word,
              style: selected
                  ? style?.copyWith(backgroundColor: accent.withOpacity(0.25))
                  : style,
              recognizer: tap,
              mouseCursor: SystemMouseCursors.click,
            ),
          );
          last = m.end;
        }
        if (last < p.text.length) {
          children.add(TextSpan(text: p.text.substring(last), style: style));
        }
      }
      return Text.rich(
        TextSpan(children: children),
        style: TextStyle(fontSize: size * scale, height: 1.45),
      );
    }

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: 12 * scale),
      padding: EdgeInsets.fromLTRB(
        16 * scale,
        12 * scale,
        16 * scale,
        12 * scale,
      ),
      decoration: BoxDecoration(
        color: tint.withOpacity(dark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(16 * scale),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showEn)
            widget.wordTap ? tapLine(s.en, ink, 20) : line(s.en, ink, 20),
          if (widget.showTr && s.tr.isNotEmpty) ...[
            if (widget.showEn) SizedBox(height: 4 * scale),
            line(s.tr, widget.showEn ? hint : ink, widget.showEn ? 17 : 20),
          ],
        ],
      ),
    );
  }
}

/// Bir kartın tek yüzü: İngilizce ([english] true) ya da Türkçe.
/// Üstte renkli bantta kelime (ya da anlamlar), altında örnek cümleler.
class TextCardSide extends StatelessWidget {
  final TextCard card;
  final bool english;
  final double scale;
  final String? level;
  final bool wordTap;
  const TextCardSide({
    super.key,
    required this.card,
    required this.english,
    this.scale = 1,
    this.level,
    this.wordTap = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final g = cardGradient(level);
    final accent = cardAccent(level, dark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        english ? _wordBand(card, g, scale) : _meaningBand(card, g, scale),
        for (var i = 0; i < card.sentences.length; i++)
          _Sentence(
            sentence: card.sentences[i],
            order: i,
            showEn: english,
            showTr: !english,
            accent: accent,
            scale: scale,
            cardWord: card.word,
            wordTap: wordTap,
          ),
      ],
    );
  }
}

/// Kartın tamamı (çevrilmiş arka yüz): bantta kelime ve anlamlar, ardından
/// her İngilizce cümle ve hemen altında Türkçesi.
class TextCardFull extends StatelessWidget {
  final TextCard card;
  final double scale;
  final String? level;
  final bool wordTap;
  const TextCardFull({
    super.key,
    required this.card,
    this.scale = 1,
    this.level,
    this.wordTap = true,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final g = cardGradient(level);
    final accent = cardAccent(level, dark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _wordBand(
          card,
          g,
          scale,
          extra: card.meanings.isEmpty
              ? null
              : Padding(
                  padding: EdgeInsets.only(top: 12 * scale),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12 * scale,
                      vertical: 8 * scale,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12 * scale),
                    ),
                    child: _meaningText(
                      card,
                      Color.lerp(g.first, Colors.black, 0.2)!,
                      scale * 0.85,
                    ),
                  ),
                ),
        ),
        for (var i = 0; i < card.sentences.length; i++)
          _Sentence(
            sentence: card.sentences[i],
            order: i,
            showEn: true,
            showTr: true,
            accent: accent,
            scale: scale,
            cardWord: card.word,
            wordTap: wordTap,
          ),
      ],
    );
  }
}

/// Kart bulunamadığında gösterilen sade yer tutucu.
class MissingCard extends StatelessWidget {
  const MissingCard({super.key});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.style_outlined, color: hint, size: 40),
          const SizedBox(height: 8),
          Text('Kart bulunamadı', style: TextStyle(color: hint)),
        ],
      ),
    );
  }
}

/// Seviye/numara için metin kartı yüzü; kart yoksa [fallback]
/// (varsayılan: [MissingCard]) gösterilir.
/// Uzun içerik kaydırılabilir, kısa içerik dikeyde ortalanır.
class LevelCardSide extends StatelessWidget {
  final String level;
  final int index;
  final bool english;
  final Widget fallback;
  final double scale;
  final bool wordTap;
  const LevelCardSide({
    super.key,
    required this.level,
    required this.index,
    required this.english,
    this.fallback = const MissingCard(),
    this.scale = 1,
    this.wordTap = true,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<int, TextCard>>(
      future: loadTextCards(level),
      initialData: loadedTextCards(level),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final card = snap.data![index];
        if (card == null) return fallback;
        return LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: c.maxHeight.isFinite ? c.maxHeight : 0,
              ),
              child: Center(
                child: TextCardSide(
                  card: card,
                  english: english,
                  scale: scale,
                  level: level,
                  wordTap: wordTap,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
