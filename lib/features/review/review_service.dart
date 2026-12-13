import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../library/sentence_notebook_service.dart';
import '../../core/services/srs_scheduler.dart';
import '../../core/services/sync_service.dart';
import '../verbs/verbs_data.dart';
import '../verbs/verbs_logic.dart';

enum ReviewItemKind { word, sentence, context, verb }

enum ReviewFilter { all, words, sentences }

/// Tekrar kuyruğundaki tek kart.
class ReviewItem {
  final String key;
  final ReviewItemKind kind;

  /// Ön yüz (İngilizce kelime / cümle / bağlam).
  final String front;

  /// Arka yüz (Türkçe anlam / çeviri).
  final String back;
  final String keyword;
  final String source;
  final String note;
  final ReviewState? state;

  const ReviewItem({
    required this.key,
    required this.kind,
    required this.front,
    required this.back,
    this.keyword = '',
    this.source = '',
    this.note = '',
    this.state,
  });

  bool get isNew => state == null;

  /// Seslendirilecek İngilizce metin (fiilde ön yüz Türkçe, arka yüz İngilizce).
  String get speakText =>
      kind == ReviewItemKind.verb ? back.replaceAll(' · ', ', ') : front;

  String get kindLabel => switch (kind) {
    ReviewItemKind.word => 'Kelime',
    ReviewItemKind.sentence => 'Cümle',
    ReviewItemKind.context => 'Bağlam',
    ReviewItemKind.verb => 'Fiil',
  };
}

/// Kelime Defteri ve Cümle & Bağlam Defteri'ndeki kayıtlar için aralıklı tekrar.
///
/// Durum yerelde `srs_state` (kullanıcıya özel) anahtarında, bulutta
/// `users/{uid}` dokümanındaki `srs_state_json` + `srs_updated_at`
/// alanlarında tutulur. En yeni olan kazanır.
class ReviewService {
  static final ReviewService _instance = ReviewService._();
  factory ReviewService() => _instance;
  ReviewService._();

  /// Günde en fazla kaç yeni (hiç tekrar edilmemiş) kart gösterilir.
  static const int dailyNewLimit = 15;

  static const String _stateKey = 'srs_state';
  static const String _tsKey = 'srs_updated_at';
  static const String _newDateKey = 'srs_new_date';
  static const String _newCountKey = 'srs_new_count';

  String _k(String base) => SyncService().prefKey(base);

  static String wordKey(String english, String turkish) =>
      'w:${english.trim().toLowerCase()}|${turkish.trim().toLowerCase()}';
  static String sentenceKey(String id) => 's:$id';

  // ── Durum ────────────────────────────────────────────────────────────────

  Future<Map<String, ReviewState>> loadState() async {
    final prefs = await SharedPreferences.getInstance();
    return _decodeState(prefs.getString(_k(_stateKey)));
  }

  Map<String, ReviewState> _decodeState(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final m = json.decode(raw) as Map<String, dynamic>;
      return m.map(
        (k, v) => MapEntry(
          k,
          ReviewState.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  String _encodeState(Map<String, ReviewState> s) =>
      json.encode(s.map((k, v) => MapEntry(k, v.toJson())));

  Future<int> _newSeenToday(SharedPreferences prefs) async {
    final today = SrsScheduler.startOfDay(
      DateTime.now(),
    ).millisecondsSinceEpoch;
    if (prefs.getInt(_k(_newDateKey)) != today) {
      await prefs.setInt(_k(_newDateKey), today);
      await prefs.setInt(_k(_newCountKey), 0);
      return 0;
    }
    return prefs.getInt(_k(_newCountKey)) ?? 0;
  }

  // ── Kaynaklar ────────────────────────────────────────────────────────────

  Future<List<ReviewItem>> _allItems(Map<String, ReviewState> state) async {
    final prefs = await SharedPreferences.getInstance();
    final items = <ReviewItem>[];
    final seen = <String>{};

    // Kelime Defteri
    try {
      final raw = prefs.getString(_k('notebook_words')) ?? '[]';
      for (final w in (json.decode(raw) as List).whereType<Map>()) {
        final en = w['english']?.toString().trim() ?? '';
        final tr = w['turkish']?.toString().trim() ?? '';
        if (en.isEmpty && tr.isEmpty) continue;
        final key = wordKey(en, tr);
        if (!seen.add(key)) continue; // aynı kelime iki kez eklendiyse tek kart
        items.add(
          ReviewItem(
            key: key,
            kind: ReviewItemKind.word,
            front: en,
            back: tr,
            state: state[key],
          ),
        );
      }
    } catch (_) {}

    // Cümle & Bağlam Defteri
    final notebook = await SentenceNotebookService().loadLocal();
    for (final e in notebook.items) {
      final key = sentenceKey(e.id);
      items.add(
        ReviewItem(
          key: key,
          kind: e.kind == SentenceKind.context
              ? ReviewItemKind.context
              : ReviewItemKind.sentence,
          front: e.text,
          back: e.translation,
          keyword: e.keyword,
          source: e.source,
          note: e.note,
          state: state[key],
        ),
      );
    }

    // Düzensiz fiiller: yalnızca testte yanlış yapılıp tekrar sistemine girmiş olanlar
    for (final v in VerbsDataset.verbs) {
      final key = VerbsLogic.keyOf(v);
      final st = state[key];
      if (st == null) continue;
      items.add(
        ReviewItem(
          key: key,
          kind: ReviewItemKind.verb,
          front: v.turkish,
          back: '${v.baseForm} · ${v.pastSimple} · ${v.pastParticiple}',
          note: 'Üç halini hatırla',
          state: st,
        ),
      );
    }
    return items;
  }

  bool _matches(ReviewItem i, ReviewFilter f) => switch (f) {
    ReviewFilter.all => true,
    ReviewFilter.words =>
      i.kind == ReviewItemKind.word || i.kind == ReviewItemKind.verb,
    ReviewFilter.sentences =>
      i.kind == ReviewItemKind.sentence || i.kind == ReviewItemKind.context,
  };

  /// Bugünün kuyruğu: önce vadesi gelen tekrarlar (en gecikmiş önce),
  /// ardından günlük limite kadar yeni kartlar (en eski eklenen önce).
  Future<List<ReviewItem>> buildQueue({
    ReviewFilter filter = ReviewFilter.all,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final state = await loadState();
    final now = DateTime.now();
    final all = (await _allItems(
      state,
    )).where((i) => _matches(i, filter)).toList();

    final due =
        all.where((i) => !i.isNew && SrsScheduler.isDue(i.state, now)).toList()
          ..sort((a, b) => a.state!.dueMs.compareTo(b.state!.dueMs));

    final quota = (dailyNewLimit - await _newSeenToday(prefs)).clamp(
      0,
      dailyNewLimit,
    );
    // Defterlerde en yeni kayıt başta; yeni kartları eskiden yeniye ver
    final fresh = all
        .where((i) => i.isNew)
        .toList()
        .reversed
        .take(quota)
        .toList();

    return [...due, ...fresh];
  }

  /// Ana ekran kartı için: bugün kaç tekrar ve kaç yeni kart var, toplam kayıt.
  Future<({int due, int fresh, int total})> todayCounts() async {
    final prefs = await SharedPreferences.getInstance();
    final state = await loadState();
    final now = DateTime.now();
    final all = await _allItems(state);
    final due = all
        .where((i) => !i.isNew && SrsScheduler.isDue(i.state, now))
        .length;
    final quota = (dailyNewLimit - await _newSeenToday(prefs)).clamp(
      0,
      dailyNewLimit,
    );
    final newCount = all.where((i) => i.isNew).length;
    return (
      due: due,
      fresh: newCount < quota ? newCount : quota,
      total: all.length,
    );
  }

  /// Bir kartın puanını kaydeder (yerel). Buluta göndermek için [flush] çağrılır.
  Future<ReviewState> record(ReviewItem item, ReviewRating rating) =>
      recordKey(item.key, rating);

  /// Anahtarla puan kaydı. Defterden Test'teki yanlışlar da buradan işlenir;
  /// orada [countAsNew] false verilir ki günlük yeni kart kotası harcanmasın.
  Future<ReviewState> recordKey(
    String key,
    ReviewRating rating, {
    bool countAsNew = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final state = await loadState();
    final wasNew = !state.containsKey(key);
    final next = SrsScheduler.rate(state[key], rating, DateTime.now());
    state[key] = next;
    await prefs.setString(_k(_stateKey), _encodeState(state));
    await prefs.setInt(_k(_tsKey), DateTime.now().millisecondsSinceEpoch);
    if (wasNew && countAsNew) {
      final n = await _newSeenToday(prefs);
      await prefs.setInt(_k(_newCountKey), n + 1);
    }
    return next;
  }

  // ── Bulut ────────────────────────────────────────────────────────────────

  /// Yerel durumu buluta yazar. Hata olursa fırlatır.
  Future<void> flush() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_k(_stateKey)) ?? '{}';
    final ts =
        prefs.getInt(_k(_tsKey)) ?? DateTime.now().millisecondsSinceEpoch;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'srs_state_json': raw,
      'srs_updated_at': ts,
    }, SetOptions(merge: true));
  }

  /// Bulut ile yerel arasında en yeni olanı kazandırır; ayrıca cümle defterini de eşitler.
  Future<void> reconcile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await SentenceNotebookService().reconcile();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    final localMs = prefs.getInt(_k(_tsKey)) ?? 0;
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final data = snap.data() ?? const <String, dynamic>{};
    final remoteMs = (data['srs_updated_at'] as num?)?.toInt() ?? 0;
    if (remoteMs > localMs) {
      final raw = data['srs_state_json']?.toString() ?? '{}';
      await prefs.setString(_k(_stateKey), raw);
      await prefs.setInt(_k(_tsKey), remoteMs);
    } else if (localMs > remoteMs) {
      await flush();
    }
  }
}
