import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/sync_service.dart';

/// "Biliyorum" olarak işaretlenen düzensiz fiiller.
///
/// Yerelde kullanıcıya özel `verbs_known` listesi; bulutta `users/{uid}`
/// dokümanındaki `verbs_known` + `verbs_known_updated_at` alanları.
/// En yeni olan kazanır.
class VerbsProgressService {
  static final VerbsProgressService _instance = VerbsProgressService._();
  factory VerbsProgressService() => _instance;
  VerbsProgressService._();

  static const _key = 'verbs_known';
  static const _tsKey = 'verbs_known_updated_at';

  String _k(String b) => SyncService().prefKey(b);

  Future<Set<String>> loadKnown() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_k(_key)) ?? const []).toSet();
  }

  /// Yerele yazar ve buluta göndermeyi dener (hata olursa fırlatır).
  Future<void> saveKnown(Set<String> known) async {
    final prefs = await SharedPreferences.getInstance();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final list = known.toList()..sort();
    await prefs.setStringList(_k(_key), list);
    await prefs.setInt(_k(_tsKey), ts);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'verbs_known': list,
      'verbs_known_updated_at': ts,
    }, SetOptions(merge: true));
  }

  /// Buluttaki daha yeniyse onu alır (true döner); yereldeki daha yeniyse gönderir.
  Future<bool> reconcile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final prefs = await SharedPreferences.getInstance();
    final localMs = prefs.getInt(_k(_tsKey)) ?? 0;
    final snap = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final data = snap.data() ?? const <String, dynamic>{};
    final remoteMs = (data['verbs_known_updated_at'] as num?)?.toInt() ?? 0;
    if (remoteMs > localMs) {
      final list = ((data['verbs_known'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      await prefs.setStringList(_k(_key), list);
      await prefs.setInt(_k(_tsKey), remoteMs);
      return true;
    }
    if (localMs > remoteMs) await saveKnown(await loadKnown());
    return false;
  }
}
