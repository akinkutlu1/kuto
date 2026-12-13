import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../core/services/sync_service.dart';
import '../../core/tts/english_tts.dart';
import '../cards/text_card.dart';
import '../cards/word_card.dart' show loadLevelWords;
import '../../core/mascot/kuto_mascot.dart';

class MyWordsPage extends StatefulWidget {
  final String levelLetter; // 'A', 'B', or 'C'

  const MyWordsPage({super.key, required this.levelLetter});

  @override
  State<MyWordsPage> createState() => _MyWordsPageState();
}

class _MyWordsPageState extends State<MyWordsPage> {
  List<int> learned = [];
  int cursor = 0; // index in learned list
  final FlutterTts _tts = FlutterTts();
  Map<int, String> _englishWords = {};

  String get _titleSuffix {
    switch (widget.levelLetter) {
      case 'A':
        return 'A seviye Öğrendiklerim';
      case 'B':
        return 'B seviye Öğrendiklerim';
      case 'C':
        return 'C seviye Öğrendiklerim';
      default:
        return 'Öğrendiklerim';
    }
  }

  String get _currentEnglishWord {
    if (learned.isEmpty) return '';
    final idx = learned[cursor];
    return _englishWords[idx] ?? '';
  }

  @override
  void initState() {
    super.initState();
    _loadLearned();
    _initTts();
    _loadLevelWords();
  }

  Future<void> _loadLearned() async {
    final prefs = await SharedPreferences.getInstance();
    final list =
        prefs.getStringList(
          SyncService().prefKey('${widget.levelLetter}_learned'),
        ) ??
        [];
    setState(() {
      learned =
          list.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0).toList()
            ..sort();
      if (cursor >= learned.length) cursor = 0;
    });
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
    } catch (_) {}
  }

  Future<void> _loadLevelWords() async {
    final map = await loadLevelWords(widget.levelLetter);
    if (!mounted) return;
    setState(() => _englishWords = map);
  }

  Future<void> _speakEnglish() async {
    final text = _currentEnglishWord;
    if (text.isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(text);
    } catch (_) {}
  }

  @override
  void dispose() {
    EnglishTts.instance.stop();
    super.dispose();
  }

  void _next() {
    if (learned.isEmpty) return;
    setState(() {
      cursor = (cursor + 1) % learned.length;
    });
  }

  void _prev() {
    if (learned.isEmpty) return;
    setState(() {
      cursor = (cursor - 1 + learned.length) % learned.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titleSuffix),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (learned.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  '${cursor + 1}/${learned.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          if (_currentEnglishWord.isNotEmpty)
            IconButton(
              tooltip: 'Seslendir (EN)',
              icon: const Icon(Icons.volume_up),
              onPressed: _speakEnglish,
            ),
          if (learned.isNotEmpty)
            IconButton(
              tooltip: 'Bu kelimeyi kutudan çıkar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                final idx = learned[cursor];
                final list =
                    prefs.getStringList(
                      SyncService().prefKey('${widget.levelLetter}_learned'),
                    ) ??
                    [];
                list.removeWhere((e) => int.tryParse(e) == idx);
                await prefs.setStringList(
                  SyncService().prefKey('${widget.levelLetter}_learned'),
                  list,
                );
                setState(() {
                  learned.removeAt(cursor);
                  if (cursor >= learned.length)
                    cursor = learned.isEmpty ? 0 : learned.length - 1;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Kelime kutudan çıkarıldı')),
                );
              },
            ),
        ],
      ),
      body: SafeArea(
        child: learned.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KutoMascot(size: 120, mood: KutoMood.sleep),
                      SizedBox(height: 12),
                      Text(
                        'Henüz bu seviyede öğrendiğiniz kelime yok.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    Container(
                      height: MediaQuery.of(context).size.height * 0.34,
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: LevelCardSide(
                        level: widget.levelLetter,
                        index: learned[cursor],
                        english: true,
                        scale: 0.95,
                      ),
                    ),
                    Container(
                      height: MediaQuery.of(context).size.height * 0.34,
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: LevelCardSide(
                        level: widget.levelLetter,
                        index: learned[cursor],
                        english: false,
                        scale: 0.95,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton.icon(
                          onPressed: learned.length > 1 ? _prev : null,
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Önceki'),
                        ),
                        ElevatedButton.icon(
                          onPressed: learned.length > 1 ? _next : null,
                          icon: const Icon(Icons.arrow_forward),
                          label: const Text('Sonraki'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
      ),
    );
  }
}
