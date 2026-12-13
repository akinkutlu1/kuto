import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LeaderboardPage extends StatefulWidget {
  final String level; // 'A1-A2' | 'B1-B2' | 'C1-C2'
  final bool timed;
  const LeaderboardPage({super.key, required this.level, this.timed = false});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  late bool _timed = widget.timed;

  String get level => widget.level;

  /// Klasik skorlar seviye alanında, 60 sn skorları "<seviye>_timed" alanında.
  String get _field => _timed ? '${level}_timed' : level;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Dünya Sıralaması · $level'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.favorite),
                  label: Text('Klasik'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.timer),
                  label: Text('60 saniye'),
                ),
              ],
              selected: {_timed},
              onSelectionChanged: (s) => setState(() => _timed = s.first),
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('game_scores')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          // Her kullanıcı için bu seviyedeki en yüksek puanı çek
          final List<_Entry> entries = [];
          for (final d in docs) {
            final data = d.data() as Map<String, dynamic>;
            // Eski kayıtlarda isim yerine e-posta yazılmış olabilir: maskele
            final name = maskPublicName((data['name'] as String?) ?? '');
            int best = 0;
            final levelMap = (data[_field] as Map<String, dynamic>?) ?? {};
            for (final v in levelMap.values) {
              final n = (v as num?)?.toInt() ?? 0;
              if (n > best) best = n;
            }
            if (best > 0) entries.add(_Entry(name: name, score: best));
          }

          entries.sort((a, b) => b.score.compareTo(a.score));
          if (entries.length > 100) entries.removeRange(100, entries.length);
          if (entries.isEmpty) {
            return Center(
              child: Text(
                'Bu modda henüz skor yok. İlk sen ol!',
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemBuilder: (context, index) {
              final e = entries[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: index < 3 ? Colors.amber : Colors.blue[100],
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                title: Text(
                  e.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: Text(
                  '${e.score}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            },
            separatorBuilder: (_, __) => const Divider(height: 12),
            itemCount: entries.length,
          );
        },
      ),
    );
  }
}

/// Herkese açık sıralamada gösterilecek ad. E-posta asla açık gösterilmez:
/// "akin.k@x.com" → "ak***".
String maskPublicName(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return 'Anonim';
  if (!s.contains('@')) return s;
  final local = s.split('@').first;
  final visible = local.length <= 2 ? local : local.substring(0, 2);
  return '$visible***';
}

/// Skor kaydederken kullanılacak ad (görünen ad yoksa maskelenmiş e-posta).
String publicNameOf(String? displayName, String? email) {
  final d = displayName?.trim() ?? '';
  if (d.isNotEmpty) return maskPublicName(d);
  return maskPublicName(email ?? '');
}

class _Entry {
  final String name;
  final int score;
  _Entry({required this.name, required this.score});
}
