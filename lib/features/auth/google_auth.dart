import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../core/services/sync_service.dart';

/// Google hesabıyla giriş. Web'de açılır pencere, mobilde sistem tarayıcısı
/// kullanılır (ayrı bir paket gerekmez). Kullanıcı vazgeçerse `null` döner.
Future<UserCredential?> signInWithGoogle() async {
  final provider = GoogleAuthProvider()
    ..setCustomParameters({'prompt': 'select_account'});
  final auth = FirebaseAuth.instance;
  try {
    final cred = kIsWeb
        ? await auth.signInWithPopup(provider)
        : await auth.signInWithProvider(provider);
    final uid = cred.user?.uid;
    if (uid != null) await SyncService().migrateKeysToUid(uid);
    return cred;
  } on FirebaseAuthException catch (e) {
    if (googleCancelCodes.contains(e.code)) return null;
    rethrow;
  }
}

/// Kullanıcının pencereyi kapatması gibi hata sayılmayan durumlar.
const googleCancelCodes = {
  'popup-closed-by-user',
  'cancelled-popup-request',
  'web-context-canceled',
  'canceled',
};

String googleErrorText(FirebaseAuthException e) => switch (e.code) {
  'operation-not-allowed' => 'Google ile giriş şu an kapalı.',
  'popup-blocked' => 'Tarayıcı açılır pencereyi engelledi, izin verip dene.',
  'network-request-failed' => 'İnternet bağlantısı yok.',
  'user-disabled' => 'Bu hesap devre dışı.',
  _ => 'Google ile giriş yapılamadı (${e.code}).',
};

/// Şifreyle giriş yapabilen (şifre tanımlı) bir hesap mı?
bool hasPasswordLogin(User? user) =>
    user?.providerData.any((p) => p.providerId == 'password') ?? false;

/// "veya" ayracı ve altında "Google ile devam et" düğmesi.
class GoogleSignInSection extends StatefulWidget {
  /// Giriş başarılı olunca çağrılır (ör. sayfayı kapatmak için).
  final VoidCallback? onSignedIn;
  const GoogleSignInSection({super.key, this.onSignedIn});

  @override
  State<GoogleSignInSection> createState() => _GoogleSignInSectionState();
}

class _GoogleSignInSectionState extends State<GoogleSignInSection> {
  bool _loading = false;

  Future<void> _go() async {
    setState(() => _loading = true);
    try {
      final cred = await signInWithGoogle();
      if (cred != null && mounted) widget.onSignedIn?.call();
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(googleErrorText(e))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).hintColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('veya', style: TextStyle(color: muted)),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: _loading ? null : _go,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF1F1F1F),
            side: const BorderSide(color: Color(0xFFDADCE0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_loading)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const _GoogleG(size: 20),
              const SizedBox(width: 12),
              const Text('Google ile devam et'),
            ],
          ),
        ),
      ],
    );
  }
}

/// Google'ın dört renkli "G" harfi (görsel dosyası olmadan çizilir).
class _GoogleG extends StatelessWidget {
  final double size;
  const _GoogleG({required this.size});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GPainter());
}

class _GPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromCircle(
      center: Offset(s / 2, s / 2),
      radius: s / 2 - stroke / 2,
    );
    Paint p(int c) => Paint()
      ..color = Color(c)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const deg = 3.14159265 / 180;
    // Sağ üstte açık bırakılan halka: kırmızı, sarı, yeşil, mavi.
    canvas.drawArc(rect, -150 * deg, 110 * deg, false, p(0xFFEA4335));
    canvas.drawArc(rect, 150 * deg, 60 * deg, false, p(0xFFFBBC05));
    canvas.drawArc(rect, 60 * deg, 90 * deg, false, p(0xFF34A853));
    canvas.drawArc(rect, 0, 60 * deg, false, p(0xFF4285F4));
    // Ortadaki yatay çizgi.
    canvas.drawRect(
      Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2 - stroke * 0.1, stroke),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(_GPainter old) => false;
}
