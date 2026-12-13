/// Hesap parçaları: profil çıkartması (servis + avatar + seçici),
/// isim düzenleme, şifre değiştirme ve "şifremi unuttum" pencereleri.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_logic.dart';
import '../../core/mascot/kuto_painter.dart';
import '../../core/services/sync_service.dart';

// ── Profil çıkartması servisi ────────────────────────────────────────────────

/// Seçili çıkartma: yerelde `profile_avatar`, bulutta `users/{uid}.avatar`.
class AvatarService {
  AvatarService._();
  static final AvatarService instance = AvatarService._();

  /// Seçili çıkartma kimliği (yoksa null → baş harfler gösterilir).
  final ValueNotifier<String?> avatar = ValueNotifier<String?>(null);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    // Eski emoji kimlikleri karşılık gelen Kuto çıkartmasına çevrilir.
    avatar.value = stickerById(
      prefs.getString(SyncService().prefKey('profile_avatar')),
    )?.id;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final raw = snap.data()?['avatar'];
      final remote = raw is String ? stickerById(raw)?.id : null;
      if (remote != null && remote != avatar.value) {
        avatar.value = remote;
        await prefs.setString(SyncService().prefKey('profile_avatar'), remote);
      }
    } catch (_) {}
  }

  Future<void> save(String? id) async {
    avatar.value = id;
    final prefs = await SharedPreferences.getInstance();
    final key = SyncService().prefKey('profile_avatar');
    if (id == null) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, id);
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'avatar': id ?? FieldValue.delete(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}

// ── Avatar ───────────────────────────────────────────────────────────────────

/// Çıkartma seçiliyse renkli zeminde Kuto, değilse baş harfler.
class StickerAvatar extends StatelessWidget {
  final String? stickerId;
  final String initials;
  final double size;
  final bool onDark;

  const StickerAvatar({
    super.key,
    required this.stickerId,
    required this.initials,
    this.size = 72,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = stickerById(stickerId);
    final radius = BorderRadius.circular(size * 0.3);
    if (s == null) {
      final primary = Theme.of(context).colorScheme.primary;
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onDark
              ? Colors.white.withOpacity(0.2)
              : primary.withOpacity(0.12),
          borderRadius: radius,
        ),
        child: Text(
          initials,
          style: TextStyle(
            color: onDark ? Colors.white : primary,
            fontSize: size * 0.38,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withOpacity(0.7),
          width: size > 60 ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Color(s.colorB).withOpacity(0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          size: Size.square(size),
          painter: _StickerPainter(s),
        ),
      ),
    );
  }
}

class _StickerPainter extends CustomPainter {
  final Sticker sticker;
  _StickerPainter(this.sticker);

  @override
  void paint(Canvas canvas, Size size) => paintKutoSticker(
    canvas,
    size,
    sticker.look,
    background: [Color(sticker.colorA), Color(sticker.colorB)],
  );

  @override
  bool shouldRepaint(_StickerPainter old) => old.sticker != sticker;
}

/// Kuto çıkartmalarının seçim ızgarası; dokununca hemen kaydeder.
class StickerGrid extends StatelessWidget {
  final String initials;
  final double tileSize;
  final VoidCallback? onPicked;
  const StickerGrid({
    super.key,
    required this.initials,
    this.tileSize = 64,
    this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return ValueListenableBuilder<String?>(
      valueListenable: AvatarService.instance.avatar,
      builder: (context, current, _) {
        Widget tile({
          required String? id,
          required Widget child,
          required String label,
        }) {
          final selected = current == id;
          return Tooltip(
            message: label,
            child: InkWell(
              borderRadius: BorderRadius.circular(tileSize * 0.36),
              onTap: () {
                AvatarService.instance.save(id);
                onPicked?.call();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(tileSize * 0.36),
                  border: Border.all(
                    color: selected ? primary : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    child,
                    const SizedBox(height: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: selected ? primary : Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final s in kStickers)
              tile(
                id: s.id,
                label: s.name,
                child: StickerAvatar(
                  stickerId: s.id,
                  initials: initials,
                  size: tileSize,
                ),
              ),
            tile(
              id: null,
              label: 'Baş harfler',
              child: StickerAvatar(
                stickerId: null,
                initials: initials,
                size: tileSize,
              ),
            ),
          ],
        );
      },
    );
  }
}

Future<void> showStickerPicker(
  BuildContext context, {
  required String initials,
}) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Profil çıkartmanı seç',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            StickerGrid(
              initials: initials,
              tileSize: 58,
              onPicked: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    ),
  );
}

// ── İsim düzenleme ───────────────────────────────────────────────────────────

Future<bool> showEditNameDialog(BuildContext context, User user) async {
  final ctrl = TextEditingController(text: user.displayName ?? '');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('İsmini düzenle'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        maxLength: 40,
        decoration: const InputDecoration(
          labelText: 'İsim',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => Navigator.pop(ctx, true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
  final name = ctrl.text.trim();
  ctrl.dispose();
  if (ok != true || name.length < 2 || name == user.displayName) return false;
  try {
    await user.updateDisplayName(name);
    await user.reload();
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('İsim güncellenemedi')));
    }
    return false;
  }
}

// ── Şifre değiştirme ─────────────────────────────────────────────────────────

String _authError(FirebaseAuthException e) {
  switch (e.code) {
    case 'wrong-password':
    case 'invalid-credential':
      return 'Mevcut şifre yanlış';
    case 'weak-password':
      return 'Yeni şifre çok zayıf';
    case 'too-many-requests':
      return 'Çok fazla deneme yapıldı, biraz bekle';
    case 'network-request-failed':
      return 'İnternet bağlantısı yok';
    case 'requires-recent-login':
      return 'Güvenlik için çıkış yapıp tekrar giriş yapman gerekiyor';
    default:
      return e.message ?? 'İşlem başarısız';
  }
}

/// Mevcut şifreyle yeniden doğrulayıp yeni şifreyi ayarlar.
Future<void> showChangePasswordDialog(BuildContext context) {
  return showDialog(
    context: context,
    builder: (_) => const _ChangePasswordDialog(),
  );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final err = validateNewPassword(
      current: _current.text,
      next: _next.text,
      confirm: _confirm.text,
    );
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: _current.text),
      );
      await user.updatePassword(_next.text);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Şifren değiştirildi ✅')));
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _authError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputAction action = TextInputAction.next,
  }) {
    return TextField(
      controller: c,
      obscureText: _obscure,
      textInputAction: action,
      onSubmitted: action == TextInputAction.done ? (_) => _submit() : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Şifre değiştir'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(_current, 'Mevcut şifre'),
            const SizedBox(height: 12),
            _field(_next, 'Yeni şifre (en az 6 karakter)'),
            const SizedBox(height: 12),
            _field(
              _confirm,
              'Yeni şifre (tekrar)',
              action: TextInputAction.done,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: !_obscure,
              onChanged: (v) => setState(() => _obscure = !(v ?? false)),
              title: const Text('Şifreleri göster'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Değiştir'),
        ),
      ],
    );
  }
}

// ── Şifremi unuttum ──────────────────────────────────────────────────────────

/// E-postaya Firebase şifre sıfırlama bağlantısı gönderir.
Future<void> showForgotPasswordDialog(
  BuildContext context, {
  String initialEmail = '',
}) {
  return showDialog(
    context: context,
    builder: (_) => _ForgotPasswordDialog(initialEmail: initialEmail),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;
  const _ForgotPasswordDialog({required this.initialEmail});

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail.trim(),
  );
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!RegExp(r'^.+@.+\..+$').hasMatch(email)) {
      setState(() => _error = 'Geçerli bir e-posta gir');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.setLanguageCode('tr');
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) setState(() => _sent = true);
    } on FirebaseAuthException catch (e) {
      // Hesabın var olup olmadığını belli etmemek için "kullanıcı yok" da başarılı sayılır.
      if (!mounted) return;
      if (e.code == 'user-not-found') {
        setState(() => _sent = true);
      } else {
        setState(
          () => _error = e.code == 'invalid-email'
              ? 'Geçerli bir e-posta gir'
              : _authError(e),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AlertDialog(
        icon: const Icon(
          Icons.mark_email_read_outlined,
          size: 40,
          color: Colors.green,
        ),
        title: const Text('E-postanı kontrol et'),
        content: Text(
          '${_email.text.trim()} adresine kayıtlı bir hesap varsa şifre sıfırlama bağlantısı gönderildi.\n\n'
          'Bağlantıya tıklayıp yeni şifreni belirle, sonra buradan giriş yap. Gelmezse spam klasörüne de bak.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tamam'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Şifreni mi unuttun?'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Hesabının e-postasını yaz, sana şifre sıfırlama bağlantısı gönderelim.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _email,
              autofocus: widget.initialEmail.isEmpty,
              keyboardType: TextInputType.emailAddress,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                labelText: 'E-posta',
                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                errorText: _error,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: _busy ? null : _send,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Bağlantı gönder'),
        ),
      ],
    );
  }
}

/// Giriş formlarında şifre alanının altındaki sağa yaslı bağlantı.
class ForgotPasswordLink extends StatelessWidget {
  final TextEditingController emailController;
  const ForgotPasswordLink({super.key, required this.emailController});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: () => showForgotPasswordDialog(
          context,
          initialEmail: emailController.text,
        ),
        child: const Text('Şifremi unuttum'),
      ),
    );
  }
}
