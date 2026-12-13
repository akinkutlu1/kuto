import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener, AppLifecycleState;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/cards/card_order.dart';
import '../../features/game/word_game_logic.dart' show bestScoreFields;

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;

  // ── Biriktirilmiş yazma ─────────────────────────────────────────────────────
  // Favori / öğrenilen / istatistik değişiklikleri her dokunuşta ayrı ayrı
  // yazılmaz; kısa bir süre biriktirilip tek `set` ile gönderilir. Böylece
  // Firestore yazma kotası (ücretsiz planda günde 20 bin) çok daha geç dolar.
  Timer? _levelSyncTimer;
  AppLifecycleListener? _lifecycle;

  /// Favori, öğrenilen ve istatistik değişikliğinden sonra çağrılır. Değişiklik
  /// [delay] kadar biriktirilir; uygulama arka plana geçerse hemen gönderilir.
  void scheduleLevelSync({Duration delay = const Duration(seconds: 3)}) {
    if (_auth.currentUser == null) return;
    _lifecycle ??= AppLifecycleListener(
      onStateChange: (s) {
        if (s == AppLifecycleState.hidden ||
            s == AppLifecycleState.paused ||
            s == AppLifecycleState.detached) {
          flushLevelSync();
        }
      },
    );
    _levelSyncTimer?.cancel();
    _levelSyncTimer = Timer(delay, flushLevelSync);
  }

  /// Bekleyen favori / öğrenilen / istatistik değişikliklerini tek yazmayla
  /// gönderir (bekleyen yoksa bir şey yapmaz).
  Future<void> flushLevelSync() async {
    final pending = _levelSyncTimer?.isActive ?? false;
    _levelSyncTimer?.cancel();
    _levelSyncTimer = null;
    if (!pending) return;
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await ensureRemoteCardOrder();
      await _db
          .collection('users')
          .doc(user.uid)
          .set(await _levelPayload(), SetOptions(merge: true));
    } catch (_) {
      // Ağ yoksa sonraki senkronda gönderilir.
    }
  }

  // ── Kart sırası (A/B/C, sürüm 2) ────────────────────────────────────────────
  final Set<String> _cardOrderReady = {};

  /// Buluttaki seviye verisi (favorites.X, learned.X, progress.X) eski
  /// numaralarla ise her seviye için bir kez yeni numaralara çevirir ve
  /// `a_order` / `b_order` / `c_order` alanını işaretler. Seviye verisi buluta yazılmadan
  /// önce çağrılmalı; çevrilemezse (ör. ağ yok) hata fırlatır, böylece eski
  /// numaralı bulut yeni numaralarla karışmaz.
  Future<void> ensureRemoteCardOrder() async {
    final user = _auth.currentUser;
    if (user == null || _cardOrderReady.contains(user.uid)) return;
    final ref = _db.collection('users').doc(user.uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) {
        tx.set(ref, {
          for (final l in shuffledLevels) cardOrderField(l): cardOrderVersion,
        }, SetOptions(merge: true));
        return;
      }
      final update = <String, dynamic>{};
      for (final l in shuffledLevels) {
        final field = cardOrderField(l);
        if (((data[field] as num?)?.toInt() ?? 0) >= cardOrderVersion) continue;
        update[field] = cardOrderVersion;
        final favs = data['favorites'];
        if (favs is Map && favs[l] is List) {
          update['favorites.$l'] = remapIndexList(l, favs[l] as List);
        }
        final learned = data['learned'];
        if (learned is Map && learned[l] is List) {
          update['learned.$l'] = remapIndexList(l, learned[l] as List);
        }
        final prog = data['progress'];
        if (prog is Map && prog[l] is num) {
          update['progress.$l'] = newCardIndex(l, (prog[l] as num).toInt());
        }
      }
      if (update.isNotEmpty) tx.update(ref, update);
    });
    _cardOrderReady.add(user.uid);
  }

  // ── UID-aware key helpers ─────────────────────────────────────────────────
  /// Returns a SharedPreferences key scoped to the current user.
  /// Falls back to the legacy (no-uid) key when no user is signed in so that
  /// offline / guest usage keeps working.
  String prefKey(String base) {
    final uid = _auth.currentUser?.uid;
    return uid != null ? '${uid}_$base' : base;
  }

  /// Migrate legacy (no-uid) keys to UID-scoped keys for the given user once.
  /// Call this right after sign-in. Already-migrated keys are skipped.
  Future<void> migrateKeysToUid(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final migrationFlag = '${uid}_keys_migrated';
    if (prefs.getBool(migrationFlag) == true) return;

    final legacyKeys = [
      'A_favorites', 'B_favorites', 'C_favorites',
      'A_learned',   'B_learned',   'C_learned',
      'A_word_index','B_word_index','C_word_index',
      'notebook_words', 'notebook_trash',
    ];

    for (final key in legacyKeys) {
      final newKey = '${uid}_$key';
      if (prefs.containsKey(key) && !prefs.containsKey(newKey)) {
        // string list keys
        if (key.endsWith('_favorites') || key.endsWith('_learned')) {
          final val = prefs.getStringList(key);
          if (val != null) await prefs.setStringList(newKey, val);
        }
        // int keys
        else if (key.endsWith('_word_index')) {
          final val = prefs.getInt(key);
          if (val != null) await prefs.setInt(newKey, val);
        }
        // string keys
        else {
          final val = prefs.getString(key);
          if (val != null) await prefs.setString(newKey, val);
        }
      }
    }

    await prefs.setBool(migrationFlag, true);
  }
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> syncAll() async {
    final user = _auth.currentUser;
    if (user == null) return; // oturum yoksa senkron yok

    try {
      await _backfillBestScores(user);
    } catch (_) {}

    try {
      await ensureRemoteCardOrder();
      // Açılışta buluttaki veriler her zaman kanonik olacak şekilde yereli güncelle
      await forcePullRemoteOverwriteLocal();
      _levelSyncTimer?.cancel();
      _levelSyncTimer = null;
      await _db
          .collection('users')
          .doc(user.uid)
          .set(await _levelPayload(), SetOptions(merge: true));
    } catch (_) {
      // Ağ yoksa sessizce geç
    }
  }

  /// Açılışta BULUT KANONİK: Her zaman uzaktaki veriyi yerelin üzerine yazar.
  /// Bulutu asla yerelden gelen verilerle ezmez.
  Future<void> forcePullRemoteOverwriteLocal() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();

    // Uzak
    final snap = await _db.collection('users').doc(user.uid).get();
    final data = snap.data() ?? <String, dynamic>{};
    final remoteWords = (data['notebook_words'] as List?)?.cast<dynamic>() ?? const [];
    final remoteTrash = (data['notebook_trash'] as List?)?.cast<dynamic>() ?? const [];
    final prog = (data['progress'] as Map<String, dynamic>?) ?? const {};
    final remoteA = (prog['A'] as num?)?.toInt() ?? 1;
    final remoteB = (prog['B'] as num?)?.toInt() ?? 1;
    final remoteC = (prog['C'] as num?)?.toInt() ?? 1;

    await prefs.setString(prefKey('notebook_words'), json.encode(remoteWords));
    await prefs.setString(prefKey('notebook_trash'), json.encode(remoteTrash));
    await prefs.setInt(prefKey('notebook_updated_at'), DateTime.now().millisecondsSinceEpoch);
    await prefs.setInt(prefKey('A_word_index'), remoteA);
    await prefs.setInt(prefKey('B_word_index'), remoteB);
    await prefs.setInt(prefKey('C_word_index'), remoteC);
    await prefs.setInt(prefKey('progress_updated_at'), DateTime.now().millisecondsSinceEpoch);
  }

  /// Eylem sonrası push: cihazdaki defter, çöp kutusu ve ilerleme değerlerini
  /// tek yazmayla Firestore'a gönderir. Bekleyen favori / öğrenilen
  /// değişiklikleri de aynı yazmaya katılır.
  Future<void> pushNotebookAndProgress() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    var orderOk = true;
    try {
      await ensureRemoteCardOrder();
    } catch (_) {
      // bulut kart sırası çevrilemedi; ilerleme sonraki senkronda gönderilir
      orderOk = false;
    }
    final data = <String, dynamic>{
      'notebook_words':
          json.decode(prefs.getString(prefKey('notebook_words')) ?? '[]'),
      'notebook_trash':
          json.decode(prefs.getString(prefKey('notebook_trash')) ?? '[]'),
      'updated_at': FieldValue.serverTimestamp(),
      if (orderOk) ..._progressPayload(prefs),
      if (orderOk && (_levelSyncTimer?.isActive ?? false))
        ...await _levelPayload(),
    };
    try {
      await _db
          .collection('users')
          .doc(user.uid)
          .set(data, SetOptions(merge: true));
    } catch (e) {
      // ignore: avoid_print
      print('sync notebook error: $e');
      rethrow;
    }
    if (data.containsKey('favorites')) {
      _levelSyncTimer?.cancel();
      _levelSyncTimer = null;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await prefs.setInt(prefKey('notebook_updated_at'), nowMs);
    if (orderOk) await prefs.setInt(prefKey('progress_updated_at'), nowMs);
  }

  /// Manuel senkron: cihazdaki ve buluttaki veriyi karşılaştırır,
  /// hangisi daha çok kelime içeriyorsa onu hem cihaza hem buluta yazar.
  /// İlerleme için (A/B/C) daha büyük indeks tercih edilir.
  Future<void> reconcilePreferMoreAndSync() async {
    final user = _auth.currentUser;
    if (user == null) return;

    await ensureRemoteCardOrder();
    final prefs = await SharedPreferences.getInstance();
    // Yerel verileri oku
    final localWordsJson = prefs.getString(prefKey('notebook_words')) ?? '[]';
    final localWords = (json.decode(localWordsJson) as List).cast<dynamic>();
    final localTrashJson = prefs.getString(prefKey('notebook_trash')) ?? '[]';
    final localTrash = (json.decode(localTrashJson) as List).cast<dynamic>();
    final localA = prefs.getInt(prefKey('A_word_index')) ?? 1;
    final localB = prefs.getInt(prefKey('B_word_index')) ?? 1;
    final localC = prefs.getInt(prefKey('C_word_index')) ?? 1;

    // Uzak verileri oku
    final snap = await _db.collection('users').doc(user.uid).get();
    final data = snap.data() ?? <String, dynamic>{};
    final remoteWords = (data['notebook_words'] as List?)?.cast<dynamic>() ?? const [];
    final remoteTrash = (data['notebook_trash'] as List?)?.cast<dynamic>() ?? const [];
    final remoteProg = (data['progress'] as Map<String, dynamic>?) ?? const {};
    final remoteA = (remoteProg['A'] as num?)?.toInt() ?? 1;
    final remoteB = (remoteProg['B'] as num?)?.toInt() ?? 1;
    final remoteC = (remoteProg['C'] as num?)?.toInt() ?? 1;

    // Karar ver: daha çok öğe/daha büyük indeks kazansın
    final chosenWords = localWords.length >= remoteWords.length ? localWords : remoteWords;
    final chosenTrash = localTrash.length >= remoteTrash.length ? localTrash : remoteTrash;
    final chosenA = localA >= remoteA ? localA : remoteA;
    final chosenB = localB >= remoteB ? localB : remoteB;
    final chosenC = localC >= remoteC ? localC : remoteC;

    // Yereli güncelle
    await prefs.setString(prefKey('notebook_words'), json.encode(chosenWords));
    await prefs.setString(prefKey('notebook_trash'), json.encode(chosenTrash));
    await prefs.setInt(prefKey('A_word_index'), chosenA);
    await prefs.setInt(prefKey('B_word_index'), chosenB);
    await prefs.setInt(prefKey('C_word_index'), chosenC);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await prefs.setInt(prefKey('notebook_updated_at'), nowMs);
    await prefs.setInt(prefKey('progress_updated_at'), nowMs);

    // Bulutu güncelle
    await _db.collection('users').doc(user.uid).set({
      'notebook_words': chosenWords,
      'notebook_trash': chosenTrash,
      'progress': {
        'A': chosenA,
        'B': chosenB,
        'C': chosenC,
        'updated_at': FieldValue.serverTimestamp(),
      },
      'updated_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Yerel veri boşsa/eksikse Firestore'dan indir ve SharedPreferences'e yaz.
  /// Yerelde veri varsa yereli korur; sadece boş alanları doldurur.
  Future<void> reconcileFromRemoteIfLocalEmpty() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await ensureRemoteCardOrder();
      final prefs = await SharedPreferences.getInstance();
      final snap = await _db.collection('users').doc(user.uid).get();
      if (!snap.exists) return;
      final data = snap.data() ?? {};

      // Favorites
      final favs = (data['favorites'] as Map<String, dynamic>?) ?? {};
      for (final level in ['A','B','C']) {
        final key = prefKey('${level}_favorites');
        final local = prefs.getStringList(key) ?? [];
        if (local.isEmpty) {
          final remote = (favs[level] as List?)?.map((e) => e.toString()).toList() ?? [];
          await prefs.setStringList(key, remote);
        }
      }

      // Progress
      final prog = (data['progress'] as Map<String, dynamic>?) ?? {};
      for (final level in ['A','B','C']) {
        final key = prefKey('${level}_word_index');
        final local = prefs.getInt(key) ?? 0;
        if (local <= 1) {
          final remote = (prog[level] as num?)?.toInt() ?? 1;
          await prefs.setInt(key, remote);
        }
      }

      // Stats (yalnızca boşsa/0'sa doldur)
      final stats = (data['stats'] as Map<String, dynamic>?) ?? {};
      final monthly = prefs.getInt('stats_monthly_count') ?? 0;
      final yearly = prefs.getInt('stats_yearly_count') ?? 0;
      if (monthly == 0) {
        await prefs.setInt('stats_monthly_count', (stats['monthly_count'] as num?)?.toInt() ?? 0);
      }
      if (yearly == 0) {
        await prefs.setInt('stats_yearly_count', (stats['yearly_count'] as num?)?.toInt() ?? 0);
      }

      // Notebook Words
      final localNotebook = prefs.getString(prefKey('notebook_words')) ?? '[]';
      if (localNotebook == '[]') {
        final remoteNotebook = (data['notebook_words'] as List?) ?? [];
        await prefs.setString(prefKey('notebook_words'), json.encode(remoteNotebook));
      }

      // Notebook Trash
      final localTrash = prefs.getString(prefKey('notebook_trash')) ?? '[]';
      if (localTrash == '[]') {
        final remoteTrash = (data['notebook_trash'] as List?) ?? [];
        await prefs.setString(prefKey('notebook_trash'), json.encode(remoteTrash));
      }

      // Learned indices per level
      final learned = (data['learned'] as Map<String, dynamic>?) ?? {};
      for (final level in ['A','B','C']) {
        final key = prefKey('${level}_learned');
        final local = prefs.getStringList(key) ?? [];
        if (local.isEmpty) {
          final remote = (learned[level] as List?)?.map((e) => e.toString()).toList() ?? [];
          await prefs.setStringList(key, remote);
        }
      }
    } catch (_) {
      // offline/erişim yoksa atla
    }
  }

  /// Eski skor belgelerine liderlik tablosunun sıraladığı `best_<alan>`
  /// alanlarını bir kez ekler (kullanıcı başına 1 okuma, gerekirse 1 yazma).
  Future<void> _backfillBestScores(User user) async {
    final prefs = await SharedPreferences.getInstance();
    final flag = '${user.uid}_best_scores_v1';
    if (prefs.getBool(flag) == true) return;
    final ref = _db.collection('game_scores').doc(user.uid);
    final data = (await ref.get()).data();
    if (data != null) {
      final best = bestScoreFields(data);
      final missing = {
        for (final e in best.entries)
          if (data[e.key] != e.value) e.key: e.value,
      };
      if (missing.isNotEmpty) {
        await ref.set(missing, SetOptions(merge: true));
      }
    }
    await prefs.setBool(flag, true);
  }

  /// İstatistik, favoriler ve öğrenilenler (tek yazma için alan haritası).
  Future<Map<String, dynamic>> _levelPayload() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> list(String base) => prefs.getStringList(prefKey(base)) ?? [];
    return {
      'stats': {
        'monthly_count': prefs.getInt('stats_monthly_count') ?? 0,
        'yearly_count': prefs.getInt('stats_yearly_count') ?? 0,
        'last_month': prefs.getString('stats_last_month') ?? '',
        'last_year': prefs.getInt('stats_last_year') ?? 0,
        'updated_at': FieldValue.serverTimestamp(),
      },
      'favorites': {
        for (final l in const ['A', 'B', 'C']) l: list('${l}_favorites'),
        'updated_at': FieldValue.serverTimestamp(),
      },
      'learned': {
        for (final l in const ['A', 'B', 'C']) l: list('${l}_learned'),
        'updated_at': FieldValue.serverTimestamp(),
      },
    };
  }

  /// Seviyelerde kalınan yer (tek yazma için alan haritası).
  Map<String, dynamic> _progressPayload(SharedPreferences prefs) => {
    'progress': {
      for (final l in const ['A', 'B', 'C'])
        l: prefs.getInt(prefKey('${l}_word_index')) ?? 1,
      'updated_at': FieldValue.serverTimestamp(),
    },
  };

  /// Firestore'daki kullanıcı dökümanını gerçek zamanlı dinler ve
  /// uzak tarafta "updated_at" bizde kayıtlı zamandan daha yeni ise
  /// `notebook_words` ve `progress` alanlarını SharedPreferences'e yazar.
  /// Böylece diğer cihazda eklenen kelimeler ve kaldığın yer bu cihaza iner.
  void startRealtimeNotebookSync({
    void Function()? onRemoteNotebookUpdated,
    void Function()? onRemoteProgressUpdated,
  }) {
    final user = _auth.currentUser;
    if (user == null) return;

    _userDocSub?.cancel();
    _userDocSub = _db.collection('users').doc(user.uid).snapshots().listen((snap) async {
      if (!snap.exists) return;
      final data = snap.data();
      if (data == null) return;

      final ts = data['updated_at'];
      if (ts is! Timestamp) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        final localNotebookMs = prefs.getInt(prefKey('notebook_updated_at')) ?? 0;
        final localProgressMs = prefs.getInt(prefKey('progress_updated_at')) ?? 0;
        final remoteMs = ts.millisecondsSinceEpoch;

        // Notebook değişikliklerini uygula
        if (remoteMs > localNotebookMs && data.containsKey('notebook_words')) {
          final remoteNotebook = (data['notebook_words'] as List?) ?? const [];
          await prefs.setString(prefKey('notebook_words'), json.encode(remoteNotebook));
          await prefs.setInt(prefKey('notebook_updated_at'), remoteMs);
          onRemoteNotebookUpdated?.call();
        }

        // Progress değişikliklerini uygula (A/B/C numaraları yeni sıradaysa)
        final orderOk = shuffledLevels.every(
          (l) =>
              ((data[cardOrderField(l)] as num?)?.toInt() ?? 0) >=
              cardOrderVersion,
        );
        if (orderOk &&
            remoteMs > localProgressMs &&
            data.containsKey('progress')) {
          final prog = (data['progress'] as Map<String, dynamic>?);
          if (prog != null) {
            final a = (prog['A'] as num?)?.toInt();
            final b = (prog['B'] as num?)?.toInt();
            final c = (prog['C'] as num?)?.toInt();
            if (a != null) { await prefs.setInt(prefKey('A_word_index'), a); }
            if (b != null) { await prefs.setInt(prefKey('B_word_index'), b); }
            if (c != null) { await prefs.setInt(prefKey('C_word_index'), c); }
            await prefs.setInt(prefKey('progress_updated_at'), remoteMs);
            onRemoteProgressUpdated?.call();
          }
        }
      } catch (_) {
        // offline/erişim hatası durumda sessiz geç
      }
    });
  }

  void stopRealtimeNotebookSync() {
    _userDocSub?.cancel();
    _userDocSub = null;
  }
}


