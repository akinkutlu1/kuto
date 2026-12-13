import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../core/services/sync_service.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'dart:async';
import '../../core/tts/english_tts.dart';

class WordNotebookPage extends StatefulWidget {
  const WordNotebookPage({super.key});

  @override
  State<WordNotebookPage> createState() => _WordNotebookPageState();
}

class _WordNotebookPageState extends State<WordNotebookPage> {
  final TextEditingController _turkishController = TextEditingController();
  final TextEditingController _englishController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  List<Map<String, String>> words = [];
  final FlutterTts _tts = FlutterTts();
  List<Map<String, dynamic>> trash = [];
  bool showTrash = false;
  int? _openedGroupIndex; // null => grup görünümü (>=100'de) veya normal liste (<100'de)
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadWords();
    _loadTrash();
    _initTts();
    _purgeOldTrash();
    // Diğer cihazlarda eklenen kelimeleri anlık almak için canlı senkronu başlat
    SyncService().startRealtimeNotebookSync(onRemoteNotebookUpdated: () async {
      // Uzak güncelleme geldiğinde listeyi yenile
      await _loadWords();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _turkishController.dispose();
    _englishController.dispose();
    _searchController.dispose();
    EnglishTts.instance.stop();
    // Canlı dinleyiciyi kapat
    SyncService().stopRealtimeNotebookSync();
    super.dispose();
  }

  Future<void> _initTts() async {
    try {
      // Dil önceliği: en-US, yoksa ilk bulunan İngilizce dili
      try {
        await _tts.setLanguage('en-US');
      } catch (_) {
        final langs = await _tts.getLanguages;
        final en = (langs as List?)?.firstWhere((l) => l.toString().toLowerCase().startsWith('en'), orElse: () => 'en-US');
        await _tts.setLanguage((en ?? 'en-US').toString());
      }
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {}
  }

  Future<void> _speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await EnglishTts.instance.stop();
      await EnglishTts.instance.speak(text);
    } catch (_) {}
  }

  Future<void> _loadWords() async {
    final prefs = await SharedPreferences.getInstance();
    final wordsJson = prefs.getString(SyncService().prefKey('notebook_words')) ?? '[]';
    setState(() {
      words = List<Map<String, String>>.from(
        json.decode(wordsJson).map((word) => Map<String, String>.from(word))
      );
      _normalizeOpenedGroup();
    });
  }

  Future<void> _loadTrash() async {
    final prefs = await SharedPreferences.getInstance();
    final trashJson = prefs.getString(SyncService().prefKey('notebook_trash')) ?? '[]';
    setState(() {
      trash = List<Map<String, dynamic>>.from(
        json.decode(trashJson).map((w) => Map<String, dynamic>.from(w))
      );
    });
  }

  Future<void> _saveTrash() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SyncService().prefKey('notebook_trash'), json.encode(trash));
  }

  Future<void> _saveWords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SyncService().prefKey('notebook_words'), json.encode(words));
  }

  Future<void> _addWord() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        words.insert(0, {
          'turkish': _turkishController.text.trim(),
          'english': _englishController.text.trim(),
        });
        _normalizeOpenedGroup();
      });
      await _saveWords();
      try {
        await SyncService().pushNotebookAndProgress();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Buluta senkronlanamadı: $e')),
          );
        }
      }
      _turkishController.clear();
      _englishController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kelime eklendi!'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _deleteWord(int absoluteIndex) async {
    final removed = words[absoluteIndex];
    setState(() {
      words.removeAt(absoluteIndex);
      trash.insert(0, {
        'turkish': removed['turkish'],
        'english': removed['english'],
        'deletedAt': DateTime.now().toIso8601String(),
      });
      _normalizeOpenedGroup();
    });
    await _saveWords();
    await _saveTrash();
    try {
      await SyncService().pushNotebookAndProgress();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Buluta senkronlanamadı: $e')),
        );
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Çöp kutusuna taşındı!'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _restoreFromTrash(int index) async {
    final item = trash[index];
    setState(() {
      words.insert(0, {
        'turkish': item['turkish']?.toString() ?? '',
        'english': item['english']?.toString() ?? '',
      });
      trash.removeAt(index);
      _normalizeOpenedGroup();
    });
    await _saveWords();
    await _saveTrash();
    try {
      await SyncService().pushNotebookAndProgress();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Buluta senkronlanamadı: $e')),
        );
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Geri alındı!'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _purgeOldTrash() {
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: 15));
    bool changed = false;
    trash = trash.where((item) {
      final ts = DateTime.tryParse(item['deletedAt']?.toString() ?? '') ?? now;
      final keep = ts.isAfter(cutoff);
      if (!keep) changed = true;
      return keep;
    }).toList();
    if (changed) {
      _saveTrash();
      SyncService().pushNotebookAndProgress().catchError((_) {});
    }
  }

  // === Grup/Ayraç mantığı ===
  int get _totalWords => words.length;
  int get _groupCount => _totalWords == 0 ? 0 : ((_totalWords - 1) ~/ 100) + 1; // 1..100 =>1, 101..200=>2
  bool get _useGrouping => _totalWords >= 100;

  void _normalizeOpenedGroup() {
    // Gruplar değiştiyse görünümü düzelt
    if (!_useGrouping) {
      _openedGroupIndex = null;
      return;
    }
    final gc = _groupCount;
    if (_openedGroupIndex != null && (_openedGroupIndex! < 0 || _openedGroupIndex! >= gc)) {
      _openedGroupIndex = null;
    }
  }

  // Ekranda gruplar en güncelden eskiye doğru listelenecek
  // Görünen indeks (displayIndex) 0 => en güncel grup (Ayraç-N), N-1 => en eski (Ayraç-1)
  int _displayGroupLabelNumber(int displayIndex) => _groupCount - displayIndex; // Ayraç-<num>
  int _displayGroupStart(int displayIndex) {
    final end = _totalWords - (displayIndex * 100);
    final start = end - 100;
    return start < 0 ? 0 : start;
  }
  int _displayGroupEndExclusive(int displayIndex) {
    final end = _totalWords - (displayIndex * 100);
    return end < 0 ? 0 : end;
  }

  // === Arama ===
  List<int> _searchIndices() {
    if (_searchQuery.trim().isEmpty) return const [];
    final q = _searchQuery.toLowerCase();
    final List<int> res = [];
    for (int i = 0; i < words.length; i++) {
      final tr = (words[i]['turkish'] ?? '').toLowerCase();
      final en = (words[i]['english'] ?? '').toLowerCase();
      if (tr.contains(q) || en.contains(q)) {
        res.add(i);
      }
    }
    return res;
  }

  @override
  Widget build(BuildContext context) {
    final searching = !showTrash && _searchQuery.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(_useGrouping && _openedGroupIndex != null ? 'Ayraç-${(_openedGroupIndex! + 1)}' : 'Kelime Defterim'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: _useGrouping && _openedGroupIndex != null && !searching ? IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            setState(() { _openedGroupIndex = null; });
          },
          tooltip: 'Ayraçlara dön',
        ) : null,
        actions: [
          IconButton(
            tooltip: showTrash ? 'Kelimeler' : 'Çöp Kutusu',
            icon: Icon(showTrash ? Icons.list_alt : Icons.delete_outline),
            onPressed: () {
              setState(() { showTrash = !showTrash; });
            },
          ),
          IconButton(
            tooltip: 'Bulut ile Senkronize Et',
            icon: const Icon(Icons.sync),
            onPressed: () async {
              try {
                await SyncService().reconcilePreferMoreAndSync();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Senkronizasyon tamamlandı (en çok veriye sahip kaynak tercih edildi)')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Senkronizasyon başarısız: $e')),
                  );
                }
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Kelime ekleme bölümü
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(Theme.of(context).brightness == Brightness.dark ? 0.25 : 0.6),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(Theme.of(context).brightness == Brightness.dark ? 0.2 : 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Yeni Kelime Ekle',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _turkishController,
                          decoration: InputDecoration(
                            labelText: 'Türkçe',
                            hintText: 'Türkçe kelimeyi girin',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: Icon(Icons.language, color: Theme.of(context).colorScheme.error),
                            filled: true,
                            fillColor: Theme.of(context).cardColor,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Türkçe kelime gerekli';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _englishController,
                          decoration: InputDecoration(
                            labelText: 'İngilizce',
                            hintText: 'İngilizce kelimeyi girin',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: Icon(Icons.language, color: Theme.of(context).colorScheme.primary),
                            filled: true,
                            fillColor: Theme.of(context).cardColor,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'İngilizce kelime gerekli';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _addWord,
                      icon: const Icon(Icons.add),
                      label: const Text('Kelime Ekle'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Arama kutusu (çöp kutusunda gizli)
          if (!showTrash)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color),
                decoration: InputDecoration(
                  hintText: 'Kelime ara...',
                  hintStyle: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.6)),
                  prefixIcon: Icon(Icons.search, color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7)),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7)),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                            });
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withOpacity(0.3)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.outline.withOpacity(0.3)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                  ),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                ),
                onChanged: (v) {
                  setState(() { _searchQuery = v; });
                },
              ),
            ),
          // Liste bölümü
          Expanded(
            child: showTrash
                ? _buildTrashList()
                : (searching
                    ? _buildSearchList()
                    : (!_useGrouping
                        ? _buildWordListAll()
                        : (_openedGroupIndex == null
                            ? _buildGroupOverview()
                            : _buildWordListForGroup(_openedGroupIndex!)))),
          ),
        ],
      ),
    );
  }

  Widget _buildTrashList() {
    return (trash.isEmpty)
        ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.delete_outline,
                  size: 64,
                  color: Colors.grey,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Çöp kutusu boş',
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Çöp kutusuna taşınan kelimeler 15 gün sonra otomatik silinir',
                  style: TextStyle(
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: trash.length,
            itemBuilder: (context, index) {
              final word = trash[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 4),
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  title: Row(
                    children: [
                      Text(
                        word['turkish']?.toString() ?? '',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '- ${word['english']?.toString() ?? ''}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: Icon(Icons.restore, color: Theme.of(context).colorScheme.tertiary, size: 18),
                    onPressed: () => _restoreFromTrash(index),
                    tooltip: 'Geri al',
                  ),
                ),
              );
            },
          );
  }

  Widget _buildGroupOverview() {
    // Ayraç kartları (Ayraç-1 en eski 1..100, Ayraç-2 101..200 ...)
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _groupCount,
      itemBuilder: (context, g) {
        // g: 0 => Ayraç-1 (en eski blok)
        final end = _totalWords - (g * 100);
        final startRaw = end - 100;
        final start = startRaw < 0 ? 0 : startRaw;
        final safeEnd = end < 0 ? 0 : (end > _totalWords ? _totalWords : end);
        final count = safeEnd - start;
        final label = g + 1;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text('$label', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            title: Text('Ayraç-$label', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('$count kelime'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              setState(() { _openedGroupIndex = g; });
            },
          ),
        );
      },
    );
  }

  Widget _buildWordListAll() {
    // 100'den az kelimede eski davranış
    return (words.isEmpty)
        ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.book_outlined,
                  size: 64,
                  color: Colors.grey,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Henüz kelime eklenmemiş',
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Yukarıdan ilk kelimenizi ekleyin',
                  style: TextStyle(
                    color: Colors.grey,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: words.length,
            itemBuilder: (context, index) {
              final word = words[index];
              return _buildWordTile(word, index);
            },
          );
  }

  Widget _buildWordListForGroup(int groupIndex) {
    // groupIndex: 0 => Ayraç-1 (en eski), 1 => Ayraç-2 ...
    final end = _totalWords - (groupIndex * 100);
    final startRaw = end - 100;
    final start = startRaw < 0 ? 0 : startRaw;
    final safeEnd = end < 0 ? 0 : (end > _totalWords ? _totalWords : end);
    final count = safeEnd - start;
    if (count <= 0) {
      // Grup boşaldıysa gruplara dön
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() { _openedGroupIndex = null; });
      });
      return const SizedBox.shrink();
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: count,
      itemBuilder: (context, i) {
        final absoluteIndex = start + i;
        final word = words[absoluteIndex];
        return _buildWordTile(word, absoluteIndex);
      },
    );
  }

  Widget _buildSearchList() {
    final indices = _searchIndices();
    if (indices.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Text(
            'Aramaya uygun sonuç yok',
            style: TextStyle(
              fontSize: 16,
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.6),
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: indices.length,
      itemBuilder: (context, i) {
        final absoluteIndex = indices[i];
        final word = words[absoluteIndex];
        return _buildWordTile(word, absoluteIndex);
      },
    );
  }

  Widget _buildWordTile(Map<String, dynamic> word, int absoluteIndex) {
    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        leading: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              '${(_totalWords) - absoluteIndex}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
                fontSize: 10,
              ),
            ),
          ),
        ),
        title: Row(
          children: [
            Text(
              word['turkish']?.toString() ?? '',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '- ${word['english']?.toString() ?? ''}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Icons.volume_up, color: Theme.of(context).colorScheme.primary, size: 20),
              onPressed: () => _speak((word['english'] ?? '').toString()),
              tooltip: 'Dinle (EN)',
            ),
            IconButton(
              icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error, size: 18),
              onPressed: () {
                _deleteWord(absoluteIndex);
              },
              tooltip: 'Sil',
            ),
          ],
        ),
      ),
    );
  }
}
