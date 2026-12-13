/// Animasyonlu Kuto maskotu. [mood] değişince duruş yumuşakça değişir;
/// dokununca kısa bir sevinç zıplaması yapar. Sistemde "animasyonları azalt"
/// açıksa hareketsiz çizilir.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kuto_painter.dart';

export 'kuto_painter.dart' show KutoMood;

class KutoMascot extends StatefulWidget {
  final KutoMood mood;
  final double size;

  /// Dokununca zıplasın mı?
  final bool interactive;

  const KutoMascot({
    super.key,
    this.mood = KutoMood.idle,
    this.size = 120,
    this.interactive = true,
  });

  @override
  State<KutoMascot> createState() => _KutoMascotState();
}

class _KutoMascotState extends State<KutoMascot>
    with SingleTickerProviderStateMixin {
  // 4 saniyelik döngü; tüm hareketler bu zamandan hesaplanır.
  static const _loop = 4.0;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4000),
  )..repeat();

  /// Dokunma ile başlayan kısa sevinç (saniye cinsinden bitiş zamanı).
  double? _burstUntil;
  double _clock = 0;
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _c.addListener(_tick);
  }

  void _tick() {
    // Döngü başa sarınca da ilerleyen sürekli saat.
    final v = _c.value * _loop;
    _clock += v >= _last ? v - _last : v + _loop - _last;
    _last = v;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _tap() {
    if (!widget.interactive) return;
    setState(() => _burstUntil = _clock + 1.6);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: 'Kuto, kuzgun maskot',
      image: true,
      child: GestureDetector(
        onTap: _tap,
        child: SizedBox.square(
          dimension: widget.size,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final burst =
                    _burstUntil != null && _clock < _burstUntil!;
                final mood = burst ? KutoMood.happy : widget.mood;
                return CustomPaint(
                  painter: _KutoPainter(
                    still ? KutoPose(mood: mood) : kutoPoseAt(mood, _clock),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// [t] saniyesindeki duruş (test edilebilir, saf fonksiyon).
KutoPose kutoPoseAt(KutoMood mood, double t) {
  double wave(double period, [double phase = 0]) =>
      math.sin(2 * math.pi * (t / period + phase));

  // Her 4 saniyede bir 0,18 sn'lik göz kırpma.
  final b = t % 4.0;
  final blink = b > 3.0 && b < 3.18 ? math.sin(math.pi * (b - 3.0) / 0.18) : 0.0;

  switch (mood) {
    case KutoMood.idle:
      return KutoPose(
        mood: mood,
        bob: wave(2.0) * 1.6,
        tilt: wave(4.0) * 0.05,
        wing: wave(2.0, 0.25) * 0.03,
        squash: 1 + wave(2.0, 0.5) * 0.012,
        blink: blink,
      );
    case KutoMood.happy:
      final ph = (t % 0.8) / 0.8;
      final h = math.sin(math.pi * ph); // 0 → 1 → 0 zıplama
      final land = math.pow(1 - h, 6).toDouble(); // yere değerken ezilme
      return KutoPose(
        mood: mood,
        bob: -18 * h,
        squash: 1 + 0.07 * h - 0.08 * land,
        wing: -0.75 * h * (0.6 + 0.4 * wave(0.2).abs()),
        tilt: wave(1.6) * 0.06,
      );
    case KutoMood.sad:
      return KutoPose(
        mood: mood,
        bob: 2 + wave(4.0) * 1.2,
        tilt: 0.14 + wave(4.0) * 0.03,
        wing: 0.12,
        squash: 0.96,
        blink: blink,
      );
    case KutoMood.sleep:
      return KutoPose(
        mood: mood,
        bob: 1,
        tilt: 0.1 + wave(3.0) * 0.02,
        squash: 1 + wave(3.0) * 0.022,
      );
  }
}

class _KutoPainter extends CustomPainter {
  final KutoPose pose;
  _KutoPainter(this.pose);

  @override
  void paint(Canvas canvas, Size size) => paintKuto(canvas, size, pose);

  @override
  bool shouldRepaint(_KutoPainter old) => true;
}
