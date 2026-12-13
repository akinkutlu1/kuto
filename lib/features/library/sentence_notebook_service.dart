import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/sync_service.dart';

/// Kayıt türü: tek bir cümle mi, yoksa bir kelimenin geçtiği bağlam mı?
enum SentenceKind { sentence, context }

extension SentenceKindX on SentenceKind {
  String get id => this == SentenceKind.sentence ? 'sentence' : 'context';
  String get label => this == SentenceKind.sentence ? 'Cümle' : 'Bağlam';

  static SentenceKind fromId(String? id) =>
      id == 'context' ? SentenceKind.context : SentenceKind.sentence;
}

/// Cümle & Bağlam Defteri'ndeki tek bir kayıt.
class SentenceEntry {
  final String id;
  final SentenceKind kind;

  /// İngilizce cümle ya da bağlam metni (zorunlu).
  final String text;

  /// Türkçe çeviri / anlam (isteğe bağlı).
  final String translation;

  /// Odaklanılan kelime veya ifade; metin içinde vurgulanır (isteğe bağlı).
  final String keyword;

  /// Nerede görüldü: dizi, kitap, haber, şarkı... (isteğe bağlı).
  final String source;

  /// Kişisel not (isteğe bağlı).
  final String note;

  final DateTime createdAt;
  final DateTime? deletedAt;

  const SentenceEntry({
    required this.id,
    required this.kind,
    required this.text,
    this.translation = '',
    this.keyword = '',
    this.source = '',
    this.note = '',
    required this.createdAt,
    this.deletedAt,
  });

  factory SentenceEntry.create({
    required SentenceKind kind,
    required String text,
    String translation = '',
    String keyword = '',
    String source = '',
    String note = '',
  }) {
    final now = DateTime.now();
    return SentenceEntry(
      id: '${now.microsecondsSinceEpoch}',
      kind: kind,
      text: text,
      translation: translation,
      keyword: keyword,
      source: source,
      note: note,
      createdAt: now,
    );
  }

  SentenceEntry copyWith({
    SentenceKind? kind,
    String? text,
    String? translation,
    String? keyword,
    String? source,
    String? note,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return SentenceEntry(
      id: id,
      kind: kind ?? this.kind,
      text: text ?? this.text,
      translation: translation ?? this.translation,
      keyword: keyword ?? this.keyword,
      source: source ?? this.source,
      note: note ?? this.note,
      createdAt: createdAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.id,
        'text': text,
        'translation': translation,
        'keyword': keyword,
        'source': source,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      };

  factory SentenceEntry.fromJson(Map<String, dynamic> j) {
    return SentenceEntry(
      id: j['id']?.toString() ?? '${DateTime.now().microsecondsSinceEpoch}',
      kind: SentenceKindX.fromId(j['kind']?.toString()),
      text: j['text']?.toString() ?? '',
      translation: j['translation']?.toString() ?? '',
      keyword: j['keyword']?.toString() ?? '',
      source: j['source']?.toString() ?? '',
      note: j['note']?.toString() ?? '',
      createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
      deletedAt: DateTime.tryParse(j['deletedAt']?.toString() ?? ''),
    );
  }

  bool matches(String query) {
    final q = query.toLowerCase();
    return text.toLowerCase().contains(q) ||
        translation.toLowerCase().contains(q) ||
        keyword.toLowerCase().contains(q) ||
        source.toLowerCase().contains(q) ||
        note.toLowerCase().contains(q);
  }
}

class SentenceNotebookData {
  final List<SentenceEntry> items;
  final List<SentenceEntry> trash;
  const SentenceNotebookData(this.items, this.trash);
}

/// Cümle & Bağlam Defteri deposu.
///
/// Yerelde SharedPreferences (kullanıcıya özel anahtarlar), bulutta
/// `users/{uid}` dokümanındaki `sentence_notebook`, `sentence_trash` ve
/// `sentence_updated_at` alanları kullanılır. Kelime defterinin kullandığı
/// `updated_at` alanına dokunulmaz; böylece iki defterin senkronu birbirini
/// etkilemez.
class SentenceNotebookService {
  static final SentenceNotebookService _instance = SentenceNotebookService._();
  factory SentenceNotebookService() => _instance;
  SentenceNotebookService._();

  static const String _itemsKey = 'sentence_notebook_items';
  static const String _trashKey = 'sentence_notebook_trash';
  static const String _tsKey = 'sentence_notebook_updated_at';
  static const Duration trashRetention = Duration(days: 15);

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  String _k(String base) => SyncService().prefKey(base);

  List<SentenceEntry> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = json.decode(raw) as List;
      return list
          .whereType<Map>()
          .map((e) => SentenceEntry.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.text.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  List<SentenceEntry> _fromRemote(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => SentenceEntry.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.text.trim().isNotEmpty)
        .toList();
  }

  Future<SentenceNotebookData> loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final items = _decode(prefs.getString(_k(_itemsKey)));
    var trash = _decode(prefs.getString(_k(_trashKey)));

    // 15 günden eski çöpleri temizle
    final cutoff = DateTime.now().subtract(trashRetention);
    final purged = trash.where((e) => (e.deletedAt ?? DateTime.now()).isAfter(cutoff)).toList();
    if (purged.length != trash.length) {
      trash = purged;
      await prefs.setString(_k(_trashKey), json.encode(trash.map((e) => e.toJson()).toList()));
    }
    return SentenceNotebookData(items, trash);
  }

  /// Yerele yazar ve (oturum varsa) buluta gönderir.
  /// Buluta yazılamazsa hata fırlatır; yerel kayıt yine de yapılmış olur.
  Future<void> save(List<SentenceEntry> items, List<SentenceEntry> trash) async {
    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final itemsJson = items.map((e) => e.toJson()).toList();
    final trashJson = trash.map((e) => e.toJson()).toList();
    await prefs.setString(_k(_itemsKey), json.encode(itemsJson));
    await prefs.setString(_k(_trashKey), json.encode(trashJson));
    await prefs.setInt(_k(_tsKey), nowMs);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'sentence_notebook': itemsJson,
      'sentence_trash': trashJson,
      'sentence_updated_at': nowMs,
    }, SetOptions(merge: true));
  }

  /// Başka ekranlardan tek kayıt eklemek için (örn. Cümle Çevir).
  Future<void> addEntry(SentenceEntry entry) async {
    final data = await loadLocal();
    await save([entry, ...data.items], data.trash);
  }

  /// Bulut ile yerel arasında en yeni olanı kazandırır.
  /// Buluttan yeni veri alındıysa `true` döner.
  Future<bool> reconcile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final prefs = await SharedPreferences.getInstance();
    final localMs = prefs.getInt(_k(_tsKey)) ?? 0;

    final snap = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final data = snap.data() ?? const <String, dynamic>{};
    final remoteMs = (data['sentence_updated_at'] as num?)?.toInt() ?? 0;

    if (remoteMs > localMs) {
      await _writeRemoteToLocal(prefs, data, remoteMs);
      return true;
    }
    if (localMs > remoteMs) {
      final local = await loadLocal();
      await save(local.items, local.trash);
    }
    return false;
  }

  Future<void> _writeRemoteToLocal(
    SharedPreferences prefs,
    Map<String, dynamic> data,
    int remoteMs,
  ) async {
    final items = _fromRemote(data['sentence_notebook']);
    final trash = _fromRemote(data['sentence_trash']);
    await prefs.setString(_k(_itemsKey), json.encode(items.map((e) => e.toJson()).toList()));
    await prefs.setString(_k(_trashKey), json.encode(trash.map((e) => e.toJson()).toList()));
    await prefs.setInt(_k(_tsKey), remoteMs);
  }

  /// Diğer cihazlarda yapılan değişiklikleri canlı olarak alır.
  void startRealtime(void Function() onRemoteUpdate) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _sub?.cancel();
    _sub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((snap) async {
      final data = snap.data();
      if (data == null) return;
      final remoteMs = (data['sentence_updated_at'] as num?)?.toInt() ?? 0;
      if (remoteMs == 0) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        final localMs = prefs.getInt(_k(_tsKey)) ?? 0;
        if (remoteMs > localMs) {
          await _writeRemoteToLocal(prefs, data, remoteMs);
          onRemoteUpdate();
        }
      } catch (_) {}
    }, onError: (_) {});
  }

  void stopRealtime() {
    _sub?.cancel();
    _sub = null;
  }

  /// Kütüphane ekranındaki sayaçlar için.
  Future<({int sentences, int contexts})> counts() async {
    final data = await loadLocal();
    final s = data.items.where((e) => e.kind == SentenceKind.sentence).length;
    return (sentences: s, contexts: data.items.length - s);
  }
}
