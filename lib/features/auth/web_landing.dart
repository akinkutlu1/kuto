import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'auth.dart' show AuthCard;
import '../cards/word_card.dart';
import '../../core/tts/english_tts.dart';

/// Web açılış sayfası: giriş yapmamış ziyaretçiye uygulamayı tanıtır ve
/// yanında giriş / kayıt kartını gösterir.
///
/// Geniş ekran (>= 1280): tanıtım · canlı kart · form üç sütun.
/// Orta (>= 900): tanıtım · form. Dar: tek sütun, kaydırılabilir.
class WebLandingPage extends StatefulWidget {
  const WebLandingPage({super.key});

  @override
  State<WebLandingPage> createState() => _WebLandingPageState();
}

class _WebLandingPageState extends State<WebLandingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bg = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  /// Bu oturumda indirme penceresi gösterildi mi (her açılışta tekrar çıkmasın).
  static bool _promptShown = false;

  @override
  void initState() {
    super.initState();
    if (isAndroidWebVisitor && !_promptShown) {
      _promptShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showApkDownloadSheet(context);
      });
    }
  }

  @override
  void dispose() {
    _bg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 900;
    final xwide = w >= 1280;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: _AnimatedBackdrop(animation: _bg)),
          Positioned.fill(
            child: SafeArea(child: wide ? _wideLayout(xwide) : _narrowLayout()),
          ),
        ],
      ),
    );
  }

  Widget _wideLayout(bool xwide) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.sizeOf(context).height - 1,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 36),
          child: Column(
            children: [
              const _Brand(),
              const SizedBox(height: 20),
              const _ApkBanner(),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(flex: 6, child: _Pitch(large: true)),
                  if (xwide) ...[
                    const SizedBox(width: 40),
                    const _Reveal(
                      delayMs: 500,
                      child: SizedBox(
                        width: 320,
                        height: 420,
                        child: _DemoCard(),
                      ),
                    ),
                  ],
                  const SizedBox(width: 48),
                  const _Reveal(
                    delayMs: 300,
                    child: SizedBox(
                      width: 420,
                      child: _FormTheme(child: AuthCard()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 48),
              const _Features(columns: 4),
              const SizedBox(height: 32),
              const _Footer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _narrowLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Brand(),
              SizedBox(height: 20),
              _ApkBanner(),
              _Pitch(large: false),
              SizedBox(height: 28),
              _Reveal(delayMs: 300, child: _FormTheme(child: AuthCard())),
              SizedBox(height: 28),
              _Reveal(
                delayMs: 450,
                child: Center(
                  child: SizedBox(width: 300, height: 380, child: _DemoCard()),
                ),
              ),
              SizedBox(height: 28),
              _Features(columns: 2),
              SizedBox(height: 24),
              _Footer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Giriş kartını, uygulamanın açık/koyu temasından bağımsız olarak açık ve
/// canlı mor vurgulu gösterir; koyu arka planda öne çıksın diye.
class _FormTheme extends StatelessWidget {
  final Widget child;
  const _FormTheme({required this.child});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C4DFF),
          primary: const Color(0xFF6A3DE8),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C4DFF).withOpacity(0.45),
              blurRadius: 60,
              offset: const Offset(0, 20),
            ),
          ],
        ),
        // Material, yazı rengini koyu temadan değil bu açık temadan alsın diye.
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

// ── Arka plan ────────────────────────────────────────────────────────────────

/// Koyu degrade üzerinde yavaşça dolaşan renkli ışık lekeleri.
class _AnimatedBackdrop extends StatelessWidget {
  final Animation<double> animation;
  const _AnimatedBackdrop({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value * 2 * pi;
        Widget blob(Color c, double size, double x, double y) => Align(
          alignment: Alignment(x, y),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [c.withOpacity(0.55), c.withOpacity(0)],
              ),
            ),
          ),
        );
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0B0B2B), Color(0xFF1A0B3D), Color(0xFF2A0B33)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              blob(
                const Color(0xFF7C4DFF),
                720,
                -0.9 + 0.3 * sin(t),
                -0.8 + 0.25 * cos(t),
              ),
              blob(
                const Color(0xFFFF4081),
                620,
                0.9 + 0.25 * cos(t * 1.3),
                -0.2 + 0.3 * sin(t * 1.1),
              ),
              blob(
                const Color(0xFF00E5FF),
                560,
                -0.2 + 0.35 * sin(t * 0.8 + 1),
                1.0 + 0.2 * cos(t * 0.9),
              ),
              blob(
                const Color(0xFFFFAB40),
                420,
                0.5 + 0.3 * cos(t * 0.7 + 2),
                0.6 + 0.25 * sin(t * 1.2),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Giriş animasyonu ─────────────────────────────────────────────────────────

/// İçeriği gecikmeli olarak aşağıdan kayarak ve belirerek gösterir.
class _Reveal extends StatefulWidget {
  final Widget child;
  final int delayMs;
  const _Reveal({required this.child, this.delayMs = 0});

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _shown ? 1 : 0,
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _shown ? Offset.zero : const Offset(0, 0.06),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

// ── Marka, tanıtım, özellikler ───────────────────────────────────────────────

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C4DFF), Color(0xFFFF4081)],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF4081).withOpacity(0.4),
                blurRadius: 16,
              ),
            ],
          ),
          child: const Icon(Icons.auto_stories_rounded, color: Colors.white),
        ),
        const SizedBox(width: 12),
        const Text(
          'Kelime Ezberleme',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

class _Pitch extends StatelessWidget {
  final bool large;
  const _Pitch({required this.large});

  @override
  Widget build(BuildContext context) {
    final h = large ? 56.0 : 36.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Reveal(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white24),
            ),
            child: const Text(
              '✨  Ücretsiz · Web ve mobilde · Bulutta senkron',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        _Reveal(
          delayMs: 120,
          child: Text.rich(
            TextSpan(
              style: TextStyle(
                color: Colors.white,
                fontSize: h,
                fontWeight: FontWeight.w900,
                height: 1.08,
              ),
              children: [
                const TextSpan(text: 'İngilizce kelimeleri\n'),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: ShaderMask(
                    shaderCallback: (r) => const LinearGradient(
                      colors: [
                        Color(0xFFFFAB40),
                        Color(0xFFFF4081),
                        Color(0xFF7C4DFF),
                      ],
                    ).createShader(r),
                    child: Text(
                      'oyun gibi',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: h,
                        fontWeight: FontWeight.w900,
                        height: 1.08,
                      ),
                    ),
                  ),
                ),
                const TextSpan(text: ' öğren.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _Reveal(
          delayMs: 240,
          child: Text(
            'Örnek cümleli kartlarla 3.454 kelime, akıllı günlük tekrar, düzensiz fiiller, '
            'kelime oyunu ve kendi defterlerin. Her gün birkaç dakika, kalıcı bir kelime hazinesi.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.78),
              fontSize: large ? 18 : 15,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: 28),
        const _Reveal(
          delayMs: 360,
          child: Wrap(
            spacing: 28,
            runSpacing: 16,
            children: [
              _Stat(value: '3.454', label: 'kartlı kelime'),
              _Stat(value: 'A1 → C2', label: '3 seviye'),
              _Stat(value: '86', label: 'fiilin üç hâli'),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 13),
        ),
      ],
    );
  }
}

class _Features extends StatelessWidget {
  final int columns;
  const _Features({required this.columns});

  static const _items = [
    (
      Icons.event_repeat_rounded,
      Color(0xFF7C4DFF),
      'Günün Tekrarı',
      'Unutmak üzere olduğun kelimeler tam zamanında karşına çıkar.',
    ),
    (
      Icons.style_rounded,
      Color(0xFFFF4081),
      'Renkli kartlar',
      'Kartı çevir, anlamı hatırla, bildiklerini Kelime Kutun\'a at.',
    ),
    (
      Icons.sports_esports_rounded,
      Color(0xFF00BFA5),
      'Kelime oyunu',
      '3 can ya da 60 saniye; sıralamada adını yukarı taşı.',
    ),
    (
      Icons.menu_book_rounded,
      Color(0xFFFFAB40),
      'Kendi defterlerin',
      'Kelime, cümle ve bağlam defterlerinden kendine test hazırla.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 16.0;
        final w = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < _items.length; i++)
              SizedBox(
                width: w,
                child: _Reveal(
                  delayMs: 500 + i * 120,
                  child: _FeatureCard(
                    icon: _items[i].$1,
                    color: _items[i].$2,
                    title: _items[i].$3,
                    text: _items[i].$4,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FeatureCard extends StatefulWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String text;
  const _FeatureCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });

  @override
  State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        transform: Matrix4.translationValues(0, _hover ? -4 : 0, 0),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(_hover ? 0.1 : 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _hover ? widget.color.withOpacity(0.6) : Colors.white12,
          ),
          boxShadow: _hover
              ? [
                  BoxShadow(
                    color: widget.color.withOpacity(0.25),
                    blurRadius: 24,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: widget.color.withOpacity(0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(widget.icon, color: widget.color),
            ),
            const SizedBox(height: 14),
            Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.text,
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Text(
      '© ${DateTime.now().year} Kelime Ezberleme · Kayıt sonrası hesabın yönetici onayıyla açılır.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 12),
    );
  }
}

// ── Canlı kelime kartı ───────────────────────────────────────────────────────

/// Kendi kendine çevrilip kelime değiştiren örnek kart (A seviyesinden).
/// Düğmeyle elle çevrilir; seslendirme düğmesi çalışır.
class _DemoCard extends StatefulWidget {
  const _DemoCard();

  @override
  State<_DemoCard> createState() => _DemoCardState();
}

class _DemoCardState extends State<_DemoCard> {
  static const _demoIndices = [5, 12, 23, 41, 57, 88, 103, 140, 176, 210];
  final FlutterTts _tts = FlutterTts();
  Map<int, String> _words = {};
  int _i = 0;
  bool _flipped = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('en-US').catchError((_) => null);
    loadLevelWords('A').then((w) {
      if (!mounted) return;
      setState(() => _words = w);
      _timer = Timer.periodic(
        const Duration(milliseconds: 2600),
        (_) => _tick(),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    EnglishTts.instance.stop();
    super.dispose();
  }

  List<int> get _indices => _demoIndices.where(_words.containsKey).toList();

  void _tick() {
    if (!mounted || _indices.isEmpty) return;
    setState(() {
      if (_flipped) {
        _flipped = false;
        _i = (_i + 1) % _indices.length;
      } else {
        _flipped = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = _indices;
    if (list.isEmpty) return const SizedBox.shrink();
    final idx = list[_i % list.length];
    final word = _words[idx] ?? '';
    return Column(
      children: [
        Expanded(
          child: Transform.rotate(
            angle: -0.03,
            child: Theme(
              data: ThemeData(brightness: Brightness.light, useMaterial3: true),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: KeyedSubtree(
                  key: ValueKey(idx),
                  child: WordFlipCard(
                    level: 'A',
                    index: idx,
                    english: word,
                    enFirst: true,
                    flipped: _flipped,
                    known: false,
                    wordTap: false,
                    flipButton: true,
                    onFlip: () => setState(() => _flipped = !_flipped),
                    onSpeak: () async {
                      try {
                        await EnglishTts.instance.stop();
                        await EnglishTts.instance.speak(word);
                      } catch (_) {}
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Canlı örnek kart · düğmeyle çevirebilirsin',
          style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
        ),
      ],
    );
  }
}

// ── Android uygulamasını indir ───────────────────────────────────────────────

/// Sunucuda public_html/indir/learn_words.apk → sitenin /indir/learn_words.apk adresi.
const kApkPath = '/indir/learn_words.apk';

/// Siteyi Android telefon/tabletten açan ziyaretçi mi? (APK yalnızca Android'e kurulur.)
bool get isAndroidWebVisitor =>
    kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Uri get apkUri => Uri.base.resolve(kApkPath);

Future<void> downloadApk(BuildContext context) async {
  final ok = await launchUrl(apkUri, webOnlyWindowName: '_self');
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('İndirme başlatılamadı, biraz sonra tekrar dene.'),
      ),
    );
  }
}

/// Telefondan girenlere bir kez açılan "uygulamayı indir" penceresi.
Future<void> showApkDownloadSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        decoration: BoxDecoration(
          color: const Color(0xFF15122E),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white12),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C4DFF).withOpacity(0.35),
              blurRadius: 40,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C4DFF), Color(0xFFFF4081)],
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF4081).withOpacity(0.45),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: const Icon(
                Icons.auto_stories_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Mobil uygulamayı indir',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Telefonda daha akıcı: tam ekran kartlar, sesli telaffuz ve ilerlemen bulutta, web ile aynı hesap.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.75),
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  downloadApk(context);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C4DFF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.android_rounded),
                label: const Text(
                  'Android uygulamasını indir (APK)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Web\'de devam et',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Kurulumda telefon "bilinmeyen kaynaklardan yüklemeye" izin isteyebilir; '
              'dosya indikten sonra açıp Yükle\'ye dokun.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withOpacity(0.45),
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Android ziyaretçiler için sayfanın üstünde kalan indirme şeridi.
class _ApkBanner extends StatelessWidget {
  const _ApkBanner();

  @override
  Widget build(BuildContext context) {
    if (!isAndroidWebVisitor) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showApkDownloadSheet(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF7C4DFF).withOpacity(0.35),
                  const Color(0xFFFF4081).withOpacity(0.3),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.android_rounded,
                  color: Color(0xFF69F0AE),
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Android uygulaması hazır',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Telefonuna kur, her yerde çalış',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => downloadApk(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF5E35B1),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text(
                    'İndir',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
