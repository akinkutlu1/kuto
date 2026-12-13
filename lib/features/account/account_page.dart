import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_logic.dart';
import 'account_widgets.dart';
import 'admin_panel.dart';
import '../library/sentence_notebook_service.dart';
import '../../core/services/sync_service.dart';
import '../verbs/verbs_data.dart';
import '../verbs/verbs_progress_service.dart';
import '../cards/word_card.dart';
import '../auth/google_auth.dart';

/// Giriş yapılmış kullanıcının Hesabım sayfası.
/// Geniş ekranda (>= 900 px) iki sütun, mobilde tek sütun.
class AccountPage extends StatefulWidget {
  final User user;
  const AccountPage({super.key, required this.user});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _Stats {
  final Map<String, (int, int)> levels; // seviye → (Kutum'da, toplam)
  final int favorites,
      notebookWords,
      sentences,
      contexts,
      verbsKnown,
      verbsTotal;
  const _Stats({
    required this.levels,
    required this.favorites,
    required this.notebookWords,
    required this.sentences,
    required this.contexts,
    required this.verbsKnown,
    required this.verbsTotal,
  });

  int get kutum => levels.values.fold(0, (a, e) => a + e.$1);
  int get totalWords => levels.values.fold(0, (a, e) => a + e.$2);
}

class _AccountPageState extends State<AccountPage> {
  _Stats? _stats;

  User get _user => FirebaseAuth.instance.currentUser ?? widget.user;
  String get _initials => initialsOf(_user.displayName, _user.email);

  @override
  void initState() {
    super.initState();
    AvatarService.instance.load();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final prefs = await SharedPreferences.getInstance();
    final levels = <String, (int, int)>{};
    var favs = 0;
    for (final l in kLevels) {
      final words = (await loadLevelWords(l)).keys.toSet();
      levels[l] = (
        readIntSetPref(prefs, '${l}_learned').intersection(words).length,
        words.length,
      );
      favs += readIntSetPref(prefs, '${l}_favorites').length;
    }
    var notebook = 0;
    try {
      final raw =
          prefs.getString(SyncService().prefKey('notebook_words')) ?? '[]';
      notebook = (json.decode(raw) as List).length;
    } catch (_) {}
    var sentences = 0, contexts = 0;
    try {
      final c = await SentenceNotebookService().counts();
      sentences = c.sentences;
      contexts = c.contexts;
    } catch (_) {}
    var verbsKnown = 0;
    try {
      verbsKnown = (await VerbsProgressService().loadKnown()).length;
    } catch (_) {}
    if (!mounted) return;
    setState(
      () => _stats = _Stats(
        levels: levels,
        favorites: favs,
        notebookWords: notebook,
        sentences: sentences,
        contexts: contexts,
        verbsKnown: verbsKnown,
        verbsTotal: VerbsDataset.verbs.length,
      ),
    );
  }

  Future<void> _editName() async {
    if (await showEditNameDialog(context, _user) && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB);

    if (!wide) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: const Text('Hesabım'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        body: RefreshIndicator(
          onRefresh: _loadStats,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _hero(compact: true),
              const SizedBox(height: 16),
              _statsGrid(columns: 2),
              const SizedBox(height: 16),
              _levelsCard(),
              const SizedBox(height: 16),
              _settingsCard(showStickerRow: true),
              const SizedBox(height: 24),
            ],
          ),
        ),
      );
    }

    return Container(
      color: bg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _hero(compact: false),
                      const SizedBox(height: 20),
                      _statsGrid(columns: 3),
                      const SizedBox(height: 20),
                      _levelsCard(),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: 360,
                  child: Column(
                    children: [
                      _Panel(
                        title: 'Profil çıkartması',
                        icon: Icons.emoji_emotions_outlined,
                        child: StickerGrid(initials: _initials, tileSize: 52),
                      ),
                      const SizedBox(height: 20),
                      _settingsCard(showStickerRow: false),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Üst kart ─────────────────────────────────────────────────────────────

  Widget _hero({required bool compact}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final name = _user.displayName?.trim() ?? '';
    final created = _user.metadata.creationTime;
    final avatarSize = compact ? 84.0 : 104.0;

    final avatar = ValueListenableBuilder<String?>(
      valueListenable: AvatarService.instance.avatar,
      builder: (_, id, __) => GestureDetector(
        onTap: () => showStickerPicker(context, initials: _initials),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              StickerAvatar(
                stickerId: id,
                initials: _initials,
                size: avatarSize,
                onDark: true,
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.edit,
                    size: 16,
                    color: Color(0xFF3949AB),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final info = Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name.isEmpty ? 'İsimsiz kullanıcı' : name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 22 : 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'İsmi düzenle',
              onPressed: _editName,
              icon: Icon(
                Icons.edit_outlined,
                color: Colors.white.withOpacity(0.85),
                size: 18,
              ),
            ),
          ],
        ),
        Text(
          _user.email ?? '-',
          style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            const _HeroChip(icon: Icons.verified, label: 'Aktif hesap'),
            if (created != null)
              _HeroChip(
                icon: Icons.calendar_month,
                label:
                    '${created.day.toString().padLeft(2, '0')}.${created.month.toString().padLeft(2, '0')}.${created.year}\'den beri',
              ),
            if (_stats != null)
              _HeroChip(
                icon: Icons.inventory_2_outlined,
                label: '${_stats!.kutum} kelime Kutum\'da',
              ),
          ],
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 24 : 32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: dark
              ? const [Color(0xFF311B92), Color(0xFF0D1B4B)]
              : const [Color(0xFF7E57C2), Color(0xFF1E88E5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3949AB).withOpacity(0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: compact
          ? Column(children: [avatar, const SizedBox(height: 14), info])
          : Row(
              children: [
                avatar,
                const SizedBox(width: 28),
                Expanded(child: info),
              ],
            ),
    );
  }

  // ── İstatistikler ────────────────────────────────────────────────────────

  Widget _statsGrid({required int columns}) {
    final s = _stats;
    final items = [
      (
        Icons.inventory_2_rounded,
        Colors.green,
        'Kelime Kutum',
        s == null ? '…' : '${s.kutum}',
      ),
      (
        Icons.star_rounded,
        Colors.amber,
        'Favori',
        s == null ? '…' : '${s.favorites}',
      ),
      (
        Icons.menu_book_rounded,
        Colors.blue,
        'Kelime Defteri',
        s == null ? '…' : '${s.notebookWords}',
      ),
      (
        Icons.format_quote_rounded,
        Colors.purple,
        'Cümle & Bağlam',
        s == null ? '…' : '${s.sentences + s.contexts}',
      ),
      (
        Icons.swap_horiz_rounded,
        Colors.teal,
        'Bilinen fiil',
        s == null ? '…' : '${s.verbsKnown}/${s.verbsTotal}',
      ),
      (
        Icons.translate_rounded,
        Colors.indigo,
        'Toplam kelime',
        s == null ? '…' : '${s.totalWords}',
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        final w = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (icon, color, label, value) in items)
              SizedBox(
                width: w,
                child: _StatTile(
                  icon: icon,
                  color: color,
                  label: label,
                  value: value,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _levelsCard() {
    final s = _stats;
    return _Panel(
      title: 'Seviye ilerlemesi',
      icon: Icons.trending_up_rounded,
      child: Column(
        children: [
          for (final l in kLevels) ...[
            Builder(
              builder: (context) {
                final (known, total) = s?.levels[l] ?? (0, 0);
                final c = kLevelColors[l]!;
                final pct = total == 0 ? 0.0 : known / total;
                return Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        l,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '${kLevelLabels[l]} · ${kLevelNames[l]}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                s == null
                                    ? ''
                                    : '$known / $total  ·  %${(pct * 100).round()}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).hintColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: s == null ? null : pct,
                              minHeight: 8,
                              color: c,
                              backgroundColor: c.withOpacity(0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            if (l != kLevels.last) const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }

  // ── Ayarlar ──────────────────────────────────────────────────────────────

  Widget _settingsCard({required bool showStickerRow}) {
    return _Panel(
      title: 'Hesap ve güvenlik',
      icon: Icons.shield_outlined,
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Column(
        children: [
          if (showStickerRow)
            _ActionRow(
              icon: Icons.emoji_emotions_outlined,
              color: Colors.orange,
              title: 'Profil çıkartması',
              subtitle: '${kStickers.length} Kuto çıkartmasından birini seç',
              onTap: () => showStickerPicker(context, initials: _initials),
            ),
          _ActionRow(
            icon: Icons.badge_outlined,
            color: Colors.blue,
            title: 'İsmi düzenle',
            subtitle: 'Sıralamalarda da bu isim görünür',
            onTap: _editName,
          ),
          // Yalnızca Google ile giren hesapların şifresi yoktur.
          if (hasPasswordLogin(_user))
          _ActionRow(
            icon: Icons.password_rounded,
            color: Colors.indigo,
            title: 'Şifre değiştir',
            subtitle: 'Mevcut şifrenle yeni şifre belirle',
            onTap: () => showChangePasswordDialog(context),
          ),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('admins')
                .doc(_user.uid)
                .snapshots(),
            builder: (context, snap) {
              if (snap.data?.exists != true) return const SizedBox.shrink();
              return _ActionRow(
                icon: Icons.admin_panel_settings_outlined,
                color: Colors.purple,
                title: 'Admin paneli',
                subtitle: 'Yönetici olarak erişebilirsin',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminPanelPage()),
                ),
              );
            },
          ),
          const Divider(height: 16),
          _ActionRow(
            icon: Icons.logout_rounded,
            color: Colors.red,
            title: 'Çıkış yap',
            subtitle: 'Bu cihazdan güvenli çıkış',
            danger: true,
            onTap: _confirmSignOut,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkış yapılsın mı?'),
        content: const Text(
          'İlerlemen bulutta kayıtlı; tekrar giriş yaptığında kaldığın yerden devam edersin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await SyncService().flushLevelSync();
      await FirebaseAuth.instance.signOut();
    }
  }
}

// ── Küçük parçalar ───────────────────────────────────────────────────────────

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _HeroChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final EdgeInsets padding;
  const _Panel({
    required this.title,
    required this.icon,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? Colors.white10 : Colors.black.withOpacity(0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: padding.left < 20 ? 12 : 0,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;
  const _ActionRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    // Renkli kart içinde dokunma dalgası görünsün diye kendi Material'ı var.
    return Material(
      type: MaterialType.transparency,
      child: _tile(context),
    );
  }

  Widget _tile(BuildContext context) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: danger ? Colors.red : null,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: Icon(Icons.chevron_right, color: Theme.of(context).hintColor),
    );
  }
}
