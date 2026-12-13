import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../account/account_page.dart';
import '../account/account_widgets.dart';
import 'web_landing.dart';
import 'sign_in.dart';
import 'sign_up.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/services/sync_service.dart';
import '../../core/mascot/kuto_mascot.dart';
import 'google_auth.dart';

// ── AuthScreen ────────────────────────────────────────────────────────────────

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isWeb = kIsWeb && MediaQuery.of(context).size.width >= 800;
    return Scaffold(
      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        // İlk karede akış henüz bir şey bildirmediği için giriş ekranı bir
        // anlığına görünüyordu; oturum açıksa kullanıcıyı hemen kullan.
        initialData: FirebaseAuth.instance.currentUser,
        builder: (context, snapshot) {
          final user = snapshot.data;
          if (user != null) {
            return AccountPage(user: user);
          }
          return isWeb ? const WebLandingPage() : _MobileAuthPage();
        },
      ),
    );
  }
}

// ── Mobile: giriş yapılmamış ──────────────────────────────────────────────────

class _MobileAuthPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hesabim'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: const AuthCard(),
          ),
        ),
      ),
    );
  }
}

// ── Paylaşılan: auth kart ─────────────────────────────────────────────────────

/// Giriş / kayıt kartı (aralarında geçiş yapar). Web açılış sayfası da kullanır.
class AuthCard extends StatefulWidget {
  const AuthCard({super.key});

  @override
  State<AuthCard> createState() => _AuthCardState();
}

class _AuthCardState extends State<AuthCard> {
  bool _showSignUp = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: _showSignUp
          ? _EmbeddedSignUp(
              key: const ValueKey('signup'),
              onBackToSignIn: () => setState(() => _showSignUp = false),
            )
          : _EmbeddedSignIn(
              key: const ValueKey('signin'),
              onGoSignUp: () => setState(() => _showSignUp = true),
            ),
    );
  }
}

// ── Embedded sign-in ──────────────────────────────────────────────────────────

class _EmbeddedSignIn extends StatefulWidget {
  final VoidCallback onGoSignUp;
  const _EmbeddedSignIn({super.key, required this.onGoSignUp});

  @override
  State<_EmbeddedSignIn> createState() => _EmbeddedSignInState();
}

class _EmbeddedSignInState extends State<_EmbeddedSignIn> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) await SyncService().migrateKeysToUid(uid);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _snack(_friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return 'E-posta veya sifre yanlis';
      case 'user-disabled':
        return 'Bu hesap devre disi';
      case 'too-many-requests':
        return 'Cok fazla deneme, bekleyin';
      case 'network-request-failed':
        return 'Internet baglantisi yok';
      default:
        return e.message ?? 'Giris basarisiz';
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return _FormShell(
      title: 'Tekrar hosgeldin',
      subtitle: 'Hesabina giris yap',
      icon: Icons.login_rounded,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Field(
              controller: _emailCtrl,
              label: 'E-posta',
              icon: Icons.email_outlined,
              keyboard: TextInputType.emailAddress,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'E-posta zorunlu';
                if (!RegExp(r'^.+@.+\..+$').hasMatch(t)) return 'Gecerli bir e-posta girin';
                return null;
              },
            ),
            const SizedBox(height: 14),
            _Field(
              controller: _passCtrl,
              label: 'Sifre',
              icon: Icons.lock_outline,
              obscure: _obscure,
              onToggleObscure: () => setState(() => _obscure = !_obscure),
              onSubmitted: (_) => _submit(),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Sifre zorunlu';
                if (v.length < 6) return 'En az 6 karakter';
                return null;
              },
            ),
            ForgotPasswordLink(emailController: _emailCtrl),
            const SizedBox(height: 8),
            _PrimaryBtn(
              label: 'Giris Yap',
              loading: _loading,
              onTap: _submit,
            ),
            const GoogleSignInSection(),
            const SizedBox(height: 14),
            _SecondaryLink(
              text: 'Hesabin yok mu?',
              action: 'Kaydol',
              onTap: widget.onGoSignUp,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Embedded sign-up ──────────────────────────────────────────────────────────

class _EmbeddedSignUp extends StatefulWidget {
  final VoidCallback onBackToSignIn;
  const _EmbeddedSignUp({super.key, required this.onBackToSignIn});

  @override
  State<_EmbeddedSignUp> createState() => _EmbeddedSignUpState();
}

class _EmbeddedSignUpState extends State<_EmbeddedSignUp> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    AuthFlowGuard.isSigningUp.value = true;
    try {
      final name = _nameCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email, password: _passCtrl.text);
      final user = cred.user;
      if (user != null) {
        await user.updateDisplayName(name);
        await user.sendEmailVerification();
      }
      if (!mounted) return;
      _snack('Kaydın alındı, doğrulama e-postası gönderildi.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _snack(e.message ?? 'Kayit basarisiz');
    } catch (e) {
      try { await FirebaseAuth.instance.signOut(); } catch (_) {}
      if (!mounted) return;
      _snack('Kayit tamamlanamadi: $e');
    } finally {
      AuthFlowGuard.isSigningUp.value = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return _FormShell(
      title: 'Hesap olustur',
      subtitle: 'Ucretsiz kaydol, buluta baglan',
      icon: Icons.person_add_alt_1_rounded,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Field(
              controller: _nameCtrl,
              label: 'Isim',
              icon: Icons.badge_outlined,
              capitalization: TextCapitalization.words,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Isim zorunlu';
                if (v.trim().length < 2) return 'Isim cok kisa';
                return null;
              },
            ),
            const SizedBox(height: 14),
            _Field(
              controller: _emailCtrl,
              label: 'E-posta',
              icon: Icons.email_outlined,
              keyboard: TextInputType.emailAddress,
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'E-posta zorunlu';
                if (!RegExp(r'^.+@.+\..+$').hasMatch(t)) return 'Gecerli e-posta girin';
                return null;
              },
            ),
            const SizedBox(height: 14),
            _Field(
              controller: _passCtrl,
              label: 'Sifre',
              icon: Icons.lock_outline,
              obscure: _obscure,
              onToggleObscure: () => setState(() => _obscure = !_obscure),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Sifre zorunlu';
                if (v.length < 6) return 'En az 6 karakter';
                return null;
              },
            ),
            const SizedBox(height: 24),
            _PrimaryBtn(label: 'Kaydol', loading: _loading, onTap: _submit),
            const GoogleSignInSection(),
            const SizedBox(height: 14),
            _SecondaryLink(
              text: 'Zaten hesabin var mi?',
              action: 'Giris Yap',
              onTap: widget.onBackToSignIn,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Form paylaşılan parçalar ──────────────────────────────────────────────────

class _FormShell extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  const _FormShell({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A1A1A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? 0.4 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: primary, size: 22),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 13,
                          color: dark ? Colors.white38 : Colors.black38)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 28),
          child,
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType keyboard;
  final TextCapitalization capitalization;
  final bool obscure;
  final VoidCallback? onToggleObscure;
  final ValueChanged<String>? onSubmitted;
  final String? Function(String?)? validator;

  const _Field({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboard = TextInputType.text,
    this.capitalization = TextCapitalization.none,
    this.obscure = false,
    this.onToggleObscure,
    this.onSubmitted,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      textCapitalization: capitalization,
      obscureText: obscure,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: onToggleObscure != null
            ? IconButton(
                icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                onPressed: onToggleObscure,
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

class _PrimaryBtn extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback onTap;

  const _PrimaryBtn({required this.label, required this.loading, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: loading ? null : onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: loading
          ? const SizedBox(
              width: 20, height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Text(label),
    );
  }
}

class _SecondaryLink extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;

  const _SecondaryLink({required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(text,
            style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white54
                    : Colors.black45)),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: onTap,
          child: Text(action,
              style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

// ── AuthFlowGuard + VerifyEmailPage ───────────────────────────────────────────

class AuthFlowGuard {
  AuthFlowGuard._();
  static final ValueNotifier<bool> isSigningUp = ValueNotifier<bool>(false);
}

/// Yeni hesap e-postasını doğrulayana kadar gösterilir. Doğrulamayı birkaç
/// saniyede bir kendisi de denetler; doğrulanınca [onVerified] çağrılır.
class VerifyEmailPage extends StatefulWidget {
  final User user;
  final VoidCallback onVerified;

  const VerifyEmailPage({
    super.key,
    required this.user,
    required this.onVerified,
  });

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  Timer? _poll;
  Timer? _cooldownTimer;
  int _cooldown = 0;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<bool> _check({bool manual = false}) async {
    if (_checking) return false;
    _checking = true;
    try {
      await widget.user.reload();
      final verified =
          FirebaseAuth.instance.currentUser?.emailVerified ?? false;
      if (verified) {
        _poll?.cancel();
        widget.onVerified();
      } else if (manual && mounted) {
        _snack('E-posta henüz doğrulanmamış görünüyor.');
      }
      return verified;
    } catch (_) {
      if (manual && mounted) _snack('Bağlantı kurulamadı, tekrar dene.');
      return false;
    } finally {
      _checking = false;
    }
  }

  Future<void> _resend() async {
    try {
      await widget.user.sendEmailVerification();
      if (!mounted) return;
      _snack('Doğrulama e-postası tekrar gönderildi.');
      setState(() => _cooldown = 60);
      _cooldownTimer?.cancel();
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _cooldown <= 1) {
          t.cancel();
          if (mounted) setState(() => _cooldown = 0);
          return;
        }
        setState(() => _cooldown--);
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _snack(
        e.code == 'too-many-requests'
            ? 'Çok sık denendi, biraz sonra tekrar dene.'
            : 'Gönderilemedi: ${e.message ?? e.code}',
      );
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? Colors.white60 : Colors.black54;
    return Scaffold(
      body: Container(
        color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF5F7FA),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF1A1A1A) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: dark
                        ? Colors.white.withOpacity(0.07)
                        : Colors.black.withOpacity(0.07),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const KutoMascot(size: 110),
                    const SizedBox(height: 16),
                    const Text(
                      'E-postanı doğrula',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: widget.user.email ?? 'E-posta adresine',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const TextSpan(
                            text:
                                ' adresine bir doğrulama bağlantısı gönderdik. '
                                'Bağlantıya tıkla, bu sayfa kendiliğinden '
                                'açılacak. Gelmediyse istenmeyen (spam) '
                                'klasörüne de bak.',
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: muted, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _check(manual: true),
                        icon: const Icon(Icons.verified_outlined, size: 18),
                        label: const Text('Doğruladım, devam et'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _cooldown > 0 ? null : _resend,
                        icon: const Icon(Icons.forward_to_inbox, size: 18),
                        label: Text(
                          _cooldown > 0
                              ? 'Tekrar gönder ($_cooldown sn)'
                              : 'E-postayı tekrar gönder',
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () async {
                        await SyncService().flushLevelSync();
                        await FirebaseAuth.instance.signOut();
                      },
                      icon: const Icon(Icons.logout, size: 16),
                      label: const Text('Çıkış yap'),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
