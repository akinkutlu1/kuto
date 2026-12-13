import 'package:flutter/material.dart';
import 'word_game.dart';
import 'leaderboard.dart';
import '../library/notebook_quiz_page.dart';
import 'word_game_logic.dart';

class WordGameSettingPage extends StatefulWidget {
  const WordGameSettingPage({super.key});

  @override
  State<WordGameSettingPage> createState() => _WordGameSettingPageState();
}

class _WordGameSettingPageState extends State<WordGameSettingPage> {
  String _mode = 'TR-ENG';
  String _level = 'A1-A2';
  GameKind _kind = GameKind.classic;

  void _startGame() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WordGamePage(mode: _mode, level: _level, kind: _kind),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWeb = MediaQuery.of(context).size.width >= 800;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelime Oyunu'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: isWeb ? _buildWebLayout(context) : _buildMobileLayout(context),
    );
  }

  // ── Mobil layout ──────────────────────────────────────────────────────────
  Widget _buildMobileLayout(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Oyun Türü'),
          const SizedBox(height: 8),
          _kindChips(context),
          const SizedBox(height: 20),
          _sectionLabel('Yön Seçimi'),
          const SizedBox(height: 8),
          _modeChips(context),
          const SizedBox(height: 20),
          _sectionLabel('Seviye Seçimi'),
          const SizedBox(height: 8),
          _levelChips(context),
          const Spacer(),
          _leaderboardCard(context),
          const SizedBox(height: 12),
          _startButton(context),
          const SizedBox(height: 10),
          _notebookQuizButton(context),
        ],
      ),
    );
  }

  // ── Web layout ────────────────────────────────────────────────────────────
  Widget _buildWebLayout(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sol: ayarlar kartı
              Expanded(
                flex: 5,
                child: _WebCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _cardTitle(context, Icons.settings, 'Oyun Ayarları'),
                      const SizedBox(height: 28),
                      _sectionLabel('Oyun Türü'),
                      const SizedBox(height: 10),
                      _kindChips(context),
                      const SizedBox(height: 28),
                      _sectionLabel('Yön Seçimi'),
                      const SizedBox(height: 10),
                      _modeChips(context),
                      const SizedBox(height: 28),
                      _sectionLabel('Seviye Seçimi'),
                      const SizedBox(height: 10),
                      _levelChips(context),
                      const SizedBox(height: 32),
                      _startButton(context),
                      const SizedBox(height: 12),
                      _notebookQuizButton(context),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // Sağ: sıralama kartı
              Expanded(
                flex: 4,
                child: _WebCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _cardTitle(
                        context,
                        Icons.leaderboard,
                        'Dünya Sıralaması',
                      ),
                      const SizedBox(height: 20),
                      _leaderboardWebButtons(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Paylaşılan parçalar ───────────────────────────────────────────────────
  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    );
  }

  Widget _cardTitle(BuildContext context, IconData icon, String text) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          text,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _kindChips(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _Chip(
          label: 'Klasik · 3 can',
          icon: Icons.favorite,
          selected: _kind == GameKind.classic,
          color: Colors.red,
          onTap: () => setState(() => _kind = GameKind.classic),
        ),
        _Chip(
          label: '60 saniye',
          icon: Icons.timer,
          selected: _kind == GameKind.timed,
          color: Colors.deepPurple,
          onTap: () => setState(() => _kind = GameKind.timed),
        ),
      ],
    );
  }

  Widget _modeChips(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _Chip(
          label: 'TR → ENG',
          icon: Icons.translate,
          selected: _mode == 'TR-ENG',
          color: Colors.blue,
          onTap: () => setState(() => _mode = 'TR-ENG'),
        ),
        _Chip(
          label: 'ENG → TR',
          icon: Icons.swap_horiz,
          selected: _mode == 'ENG-TR',
          color: Colors.indigo,
          onTap: () => setState(() => _mode = 'ENG-TR'),
        ),
      ],
    );
  }

  Widget _levelChips(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _Chip(
          label: 'A1-A2',
          icon: Icons.looks_one,
          selected: _level == 'A1-A2',
          color: Colors.green,
          onTap: () => setState(() => _level = 'A1-A2'),
        ),
        _Chip(
          label: 'B1-B2',
          icon: Icons.looks_two,
          selected: _level == 'B1-B2',
          color: Colors.orange,
          onTap: () => setState(() => _level = 'B1-B2'),
        ),
        _Chip(
          label: 'C1-C2',
          icon: Icons.looks_3,
          selected: _level == 'C1-C2',
          color: Colors.red,
          onTap: () => setState(() => _level = 'C1-C2'),
        ),
      ],
    );
  }

  Widget _startButton(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: _startGame,
      icon: const Icon(Icons.play_arrow),
      label: const Text('Oyuna Başla'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _notebookQuizButton(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NotebookQuizPage()),
      ),
      icon: const Icon(Icons.quiz_outlined),
      label: const Text('Kendi Defterimden Test'),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF3949AB),
        side: const BorderSide(color: Color(0xFF3949AB)),
        padding: const EdgeInsets.symmetric(vertical: 14),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _leaderboardCard(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Dünya Sıralaması',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 10),
            _leaderboardWebButtons(context),
          ],
        ),
      ),
    );
  }

  Widget _leaderboardWebButtons(BuildContext context) {
    return Column(
      children: [
        _LeaderBtn(
          label: 'A1-A2 Sıralaması',
          color: Colors.green,
          level: 'A1-A2',
        ),
        const SizedBox(height: 8),
        _LeaderBtn(
          label: 'B1-B2 Sıralaması',
          color: Colors.orange,
          level: 'B1-B2',
        ),
        const SizedBox(height: 8),
        _LeaderBtn(
          label: 'C1-C2 Sıralaması',
          color: Colors.red,
          level: 'C1-C2',
        ),
      ],
    );
  }
}

// ── Yardımcı widgetlar ────────────────────────────────────────────────────────

class _WebCard extends StatelessWidget {
  final Widget child;
  const _WebCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.08)
              : Colors.black.withOpacity(0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? 0.3 : 0.07),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? color
              : (dark ? const Color(0xFF2A2A2A) : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? Colors.white
                  : (dark ? Colors.white54 : Colors.black54),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? Colors.white
                    : (dark ? Colors.white70 : Colors.black87),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeaderBtn extends StatelessWidget {
  final String label;
  final Color color;
  final String level;
  const _LeaderBtn({
    required this.label,
    required this.color,
    required this.level,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LeaderboardPage(level: level)),
        ),
        icon: Icon(Icons.leaderboard, color: color, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          side: BorderSide(color: color.withOpacity(0.5)),
          foregroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}
