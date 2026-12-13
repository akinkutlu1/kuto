/// Kelime Öğren ve Random Öğren ekranlarının ortak parçaları:
/// seviye sabitleri, kelime listesi yükleme, tercih yardımcıları
/// ve dokununca çevrilen kelime kartı.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/sync_service.dart';
import 'card_order.dart' show hiddenCardIndices;
import 'text_card.dart';

const kLevels = ['A', 'B', 'C'];
const kLevelLabels = {'A': 'A1-A2', 'B': 'B1-B2', 'C': 'C1-C2'};
const kLevelNames = {'A': 'Başlangıç', 'B': 'Orta', 'C': 'İleri'};
const kLevelColors = {'A': Colors.green, 'B': Colors.orange, 'C': Colors.red};

/// 'B1-B2' → 'B'
String levelLetterOf(String level) => level.split('-')[0][0];

final Map<String, Map<int, String>> _wordCache = {};

/// Kartlardan seviyenin kelime listesi (numara → kelime); gizli kartlar
/// ([hiddenCardIndices]) ve kelimesi boş kartlar alınmaz.
Map<int, String> levelWordsFromCards(
  String level,
  Map<int, TextCard> cards,
) {
  final hidden = hiddenCardIndices(level);
  return {
    for (final e in cards.entries)
      if (e.value.word.isNotEmpty && !hidden.contains(e.key))
        e.key: e.value.word,
  };
}

/// Seviyenin İngilizce kelime listesi (numara → kelime); metin kartlarından
/// (`assets/cards/<seviye>_cards.txt`) türetilir ve önbelleğe alınır.
Future<Map<int, String>> loadLevelWords(String level) async {
  final cached = _wordCache[level];
  if (cached != null) return cached;
  final m = levelWordsFromCards(level, await loadTextCards(level));
  if (m.isNotEmpty) _wordCache[level] = m;
  return m;
}

Set<int> readIntSetPref(SharedPreferences p, String key) =>
    (p.getStringList(SyncService().prefKey(key)) ?? const [])
        .map((e) => int.tryParse(e) ?? 0)
        .where((e) => e > 0)
        .toSet();

Future<void> writeIntSetPref(SharedPreferences p, String key, Set<int> v) =>
    p.setStringList(
      SyncService().prefKey(key),
      (v.toList()..sort()).map((e) => '$e').toList(),
    );

/// [onFlip] çağrılınca 3B dönüşle çevrilen kelime kartı (dokununca dönmez).
/// Ön yüz: [enFirst] ise kartın İngilizce yüzü, değilse Türkçe yüzü.
/// Arka yüz: kelime, anlamlar ve örnek cümlelerin tamamı.
class WordFlipCard extends StatelessWidget {
  final String level;
  final int index;
  final String english;
  final bool enFirst;
  final bool flipped;
  final bool known;
  final bool large;
  final String? badge;

  /// Örnek cümledeki kelimeye dokununca kaydetme penceresi açılsın mı?
  final bool wordTap;

  /// Kartın içinde çevirme düğmesi gösterilsin mi? Öğrenme ekranlarının
  /// kartın altında kendi "Kartı Çevir" düğmesi olduğundan varsayılan kapalı.
  final bool flipButton;

  /// Yalnızca arka yüzde "Ön yüze dön" düğmesi (ekranın altında geri
  /// çevirme düğmesi olmayan Kelime Öğren / Random için).
  final bool backFlipButton;
  final VoidCallback onFlip;
  final VoidCallback onSpeak;

  const WordFlipCard({
    super.key,
    required this.level,
    required this.index,
    required this.english,
    required this.enFirst,
    required this.flipped,
    required this.known,
    required this.onFlip,
    required this.onSpeak,
    this.large = false,
    this.badge,
    this.wordTap = true,
    this.flipButton = false,
    this.backFlipButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = cardAccent(level, dark);
    final bg = Color.lerp(
      dark ? const Color(0xFF1C1C1E) : Colors.white,
      c,
      dark ? 0.10 : 0.06,
    )!;
    final hint = Theme.of(context).hintColor;

    Widget pill(String text, Color color, {IconData? icon}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );

    Widget face(Widget child) => Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.withOpacity(0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: c.withOpacity(dark ? 0.25 : 0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 14),
      child: child,
    );

    Widget topRow() => Row(
      children: [
        pill(kLevelLabels[level] ?? level, c),
        if (badge != null) ...[const SizedBox(width: 6), pill(badge!, hint)],
        if (known) ...[
          const SizedBox(width: 6),
          pill('Kelime Kutum\'da', Colors.green, icon: Icons.check_rounded),
        ],
        const Spacer(),
        IconButton.filled(
          tooltip: 'Dinle',
          style: IconButton.styleFrom(backgroundColor: c),
          icon: const Icon(Icons.volume_up_rounded, color: Colors.white),
          onPressed: onSpeak,
        ),
      ],
    );

    Widget flipBtn(String label) => SizedBox(
      width: double.infinity,
      child: FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          backgroundColor: c.withOpacity(dark ? 0.22 : 0.14),
          foregroundColor: c,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: onFlip,
        icon: const Icon(Icons.flip_rounded),
        label: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );

    final frontFace = face(
      Column(
        children: [
          topRow(),
          Expanded(
            child: LevelCardSide(
              level: level,
              index: index,
              english: enFirst,
              scale: large ? 1.2 : 1.08,
              wordTap: wordTap,
            ),
          ),
          if (flipButton) ...[
            const SizedBox(height: 10),
            flipBtn('Kartı çevir'),
          ],
        ],
      ),
    );

    // Metin kartı varsa arka yüz: kelime, anlamlar ve cümlelerin
    // İngilizcesi ile altında Türkçesi.
    Widget textBack(TextCard card) => face(
      Column(
        children: [
          topRow(),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: TextCardFull(
                card: card,
                level: level,
                scale: large ? 1.1 : 1.0,
                wordTap: wordTap,
              ),
            ),
          ),
          if (flipButton || backFlipButton) ...[
            const SizedBox(height: 10),
            flipBtn('Ön yüze dön'),
          ],
        ],
      ),
    );

    // Metin kartı bulunamazsa arka yüz: yalnızca İngilizce kelime.
    final plainBack = face(
      Column(
        children: [
          topRow(),
          Expanded(
            child: english.isEmpty
                ? const MissingCard()
                : Center(
                    child: Text(
                      english,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: large ? 34 : 28,
                        fontWeight: FontWeight.w900,
                        color: c,
                      ),
                    ),
                  ),
          ),
          if (flipButton || backFlipButton) ...[
            const SizedBox(height: 10),
            flipBtn('Ön yüze dön'),
          ],
        ],
      ),
    );

    final backFace = FutureBuilder<Map<int, TextCard>>(
      future: loadTextCards(level),
      initialData: loadedTextCards(level),
      builder: (context, snap) {
        final card = snap.data?[index];
        return card != null ? textBack(card) : plainBack;
      },
    );

    // Kart dokununca dönmez (cümledeki kelimeler dokunulabilir); çevirmek
    // için ekranın "Kartı Çevir" düğmesi, Boşluk ya da [flipButton] kullanılır.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: flipped ? pi : 0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOut,
      builder: (context, angle, _) {
        final showBack = angle > pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle),
          child: showBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(pi),
                  child: backFace,
                )
              : frontFace,
        );
      },
    );
  }
}

/// Web kısayol listesi satırları.
class ShortcutList extends StatelessWidget {
  final List<(String, String)> items;
  const ShortcutList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kısayollar',
          style: TextStyle(fontWeight: FontWeight.w700, color: hint),
        ),
        const SizedBox(height: 8),
        for (final (key, label) in items)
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
                    border: Border.all(color: Theme.of(context).dividerColor),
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
    );
  }
}
