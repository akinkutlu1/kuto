/// Kuto: uygulamanın kuzgun maskotu. Tamamen kodla (vektör) çizilir; ek
/// paket ya da resim dosyası gerekmez. [KutoPose] ile gövde, kanat, baş ve
/// göz kapakları hareket ettirilir, [KutoMood] yüz ifadesini belirler.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'kuto_look.dart';

export 'kuto_look.dart';

/// Bir karedeki duruş. Tüm değerler 0 civarında "dinlenme" hâlidir.
class KutoPose {
  /// Dikey kayma (çizim birimi; eksi yukarı).
  final double bob;

  /// Kanat açısı (radyan; eksi yukarı/dışa açılır).
  final double wing;

  /// Baş eğimi (radyan).
  final double tilt;

  /// Göz kapağı: 0 açık, 1 kapalı.
  final double blink;

  /// Gövdenin ezilip uzaması (1 normal; zıplarken >1, konarken <1).
  final double squash;

  final KutoMood mood;

  const KutoPose({
    this.bob = 0,
    this.wing = 0,
    this.tilt = 0,
    this.blink = 0,
    this.squash = 1,
    this.mood = KutoMood.idle,
    this.eyes,
    this.accessories = const {},
    this.beakOpen = false,
  });

  /// Ruh hâlinin gözlerini geçersiz kılar (göz kırpma, şaşkınlık...).
  final KutoEyes? eyes;

  /// Giydirilen aksesuarlar (şapka, gözlük, atkı...).
  final Set<KutoAccessory> accessories;

  /// Gaga açık mı (sevinçte her zaman açıktır).
  final bool beakOpen;

  /// Durağan görünümden duruş.
  factory KutoPose.fromLook(KutoLook l) => KutoPose(
    mood: l.mood,
    eyes: l.eyes,
    accessories: l.accessories,
    beakOpen: l.beakOpen,
    tilt: l.tilt,
  );
}

/// Maskot renkleri (koyu ve açık zeminde okunacak şekilde seçildi).
class KutoColors {
  static const bodyTop = Color(0xFF3A3F7A);
  static const bodyBottom = Color(0xFF1E1F45);
  static const bellyTop = Color(0xFF5A60A8);
  static const bellyBottom = Color(0xFF3B3F80);
  static const rim = Color(0xFFA9AEFF);
  static const beak = Color(0xFFFFB547);
  static const beakShade = Color(0xFFE0861B);
  static const pupil = Color(0xFF14142B);
  static const blush = Color(0xFFFF6FA3);
  static const feet = Color(0xFFFFA23A);
  static const featherA = Color(0xFFFF4081);
  static const featherB = Color(0xFF7C4DFF);
  static const featherC = Color(0xFF00BFA5);

  /// Uygulama simgesinin zemini (açılış sayfasındaki mor-lacivert geçiş).
  static const iconBg = [Color(0xFF3F51B5), Color(0xFF7B1FA2)];
}

/// 200×200 birimlik tuvale maskotu çizer; [size] alanına ölçeklenir.
void paintKuto(Canvas canvas, Size size, KutoPose pose) {
  final s = math.min(size.width, size.height) / 200;
  canvas.save();
  canvas.translate((size.width - 200 * s) / 2, (size.height - 200 * s) / 2);
  canvas.scale(s);
  _KutoDrawer(canvas, pose).draw();
  canvas.restore();
}

class _KutoDrawer {
  final Canvas c;
  final KutoPose p;
  _KutoDrawer(this.c, this.p);

  Paint fill(Color color) => Paint()
    ..color = color
    ..isAntiAlias = true;

  Paint grad(Rect r, List<Color> colors) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
    ).createShader(r);

  Paint stroke(Color color, double w) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void draw() {
    // Zemin gölgesi: zıplayınca küçülür.
    final lift = (-p.bob).clamp(0, 30) / 30;
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(100, 189),
        width: 92 - 30 * lift,
        height: 10 - 3 * lift,
      ),
      fill(Colors.black.withValues(alpha: 0.18 - 0.08 * lift)),
    );

    c.save();
    // Ayaklar yere basar; gövde ayakların üstünde ezilip uzar.
    c.translate(0, p.bob);
    _feet();
    c.translate(100, 182);
    c.scale(1 / math.sqrt(p.squash), p.squash);
    c.translate(-100, -182);

    _tail();
    _body();
    _wing(back: true);
    _head();
    if (_has(KutoAccessory.scarf)) _scarf();
    if (_has(KutoAccessory.medal)) _medal();
    _wing(back: false);
    c.restore();
  }

  bool _has(KutoAccessory a) => p.accessories.contains(a);

  /// Başın üstünü kaplayan şapkalar (varsa baş tüyü çizilmez).
  bool get _hatted => p.accessories.any(_hats.contains);

  static const _hats = {
    KutoAccessory.gradCap,
    KutoAccessory.crown,
    KutoAccessory.bandana,
    KutoAccessory.partyHat,
    KutoAccessory.beanie,
    KutoAccessory.wizardHat,
    KutoAccessory.chefHat,
    KutoAccessory.nightcap,
  };

  void _feet() {
    final paint = stroke(KutoColors.feet, 4.5);
    for (final x in [90.0, 112.0]) {
      c.drawLine(Offset(x, 170), Offset(x, 183), paint);
      c.drawLine(Offset(x, 183), Offset(x - 7, 186), paint);
      c.drawLine(Offset(x, 183), Offset(x + 7, 186), paint);
      c.drawLine(Offset(x, 183), Offset(x, 188), paint);
    }
  }

  /// Kuzgunun kama biçimli kuyruğu (karganınkinden farklı, sivri uçlu).
  void _tail() {
    final path = Path()
      ..moveTo(70, 132)
      ..quadraticBezierTo(46, 150, 26, 176)
      ..lineTo(40, 174)
      ..lineTo(36, 184)
      ..lineTo(52, 176)
      ..lineTo(54, 186)
      ..quadraticBezierTo(70, 168, 86, 150)
      ..close();
    c.drawPath(path, fill(KutoColors.bodyBottom));
    c.drawPath(path, stroke(KutoColors.rim.withValues(alpha: 0.35), 1.6));
  }

  void _body() {
    final r = const Rect.fromLTRB(52, 78, 150, 178);
    final body = Path()..addOval(r);
    c.drawPath(body, grad(r, [KutoColors.bodyTop, KutoColors.bodyBottom]));

    final belly = const Rect.fromLTRB(90, 104, 142, 172);
    c.drawOval(
      belly,
      grad(belly, [KutoColors.bellyTop, KutoColors.bellyBottom]),
    );
    // Göğüs tüyleri: birkaç yumuşak "v".
    final v = stroke(KutoColors.bellyTop.withValues(alpha: 0.9), 2);
    for (final (x, y) in [(108.0, 130.0), (124.0, 136.0), (114.0, 150.0)]) {
      c.drawPath(
        Path()
          ..moveTo(x - 5, y - 3)
          ..quadraticBezierTo(x, y + 3, x + 5, y - 3),
        v,
      );
    }
    c.drawPath(body, stroke(KutoColors.rim.withValues(alpha: 0.45), 2));
  }

  /// Katlanmış kanat; uçlarında uygulamanın renkleriyle üç tüy.
  void _wing({required bool back}) {
    if (back) return; // tek kanat görünür (yarı profil)
    c.save();
    c.translate(86, 106);
    c.rotate(p.wing);
    // Uç tüyleri: kanadın arkasından taşan, uygulama renginde üç tüy.
    final tips = [
      (KutoColors.featherC, 1.85),
      (KutoColors.featherA, 2.2),
      (KutoColors.featherB, 2.55),
    ];
    for (final (color, a) in tips) {
      c.save();
      c.translate(-8, 46);
      c.rotate(a);
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, -4.5, 34, 9),
          const Radius.circular(4),
        ),
        fill(color),
      );
      c.restore();
    }
    final wing = Path()
      ..moveTo(0, 0)
      ..cubicTo(24, 4, 24, 40, -4, 60)
      ..quadraticBezierTo(-14, 64, -18, 58)
      ..cubicTo(-28, 36, -24, 8, 0, 0)
      ..close();
    final r = const Rect.fromLTRB(-28, 0, 24, 62);
    c.drawPath(
      wing,
      grad(r, [const Color(0xFF2B2F63), const Color(0xFF191A3A)]),
    );
    // Kanat çizgileri
    final line = stroke(KutoColors.rim.withValues(alpha: 0.3), 1.6);
    c.drawPath(
      Path()
        ..moveTo(-4, 16)
        ..quadraticBezierTo(8, 30, -2, 48),
      line,
    );
    c.drawPath(
      Path()
        ..moveTo(-14, 22)
        ..quadraticBezierTo(-6, 34, -12, 50),
      line,
    );
    c.drawPath(wing, stroke(KutoColors.rim.withValues(alpha: 0.5), 1.8));
    c.restore();
  }

  void _head() {
    c.save();
    c.translate(112, 86);
    c.rotate(p.tilt);
    c.translate(-112, -86);

    // Baş tüyü: geriye yatan üç kıvrık tutam (şapka yoksa)
    if (!_hatted) _tuft();

    // Boğaz tüyleri (kuzgunun tüylü boynu)
    final hackles = Path()..moveTo(104, 96);
    for (var i = 0; i < 4; i++) {
      final x = 108.0 + i * 9;
      hackles
        ..lineTo(x + 2, 112 + (i.isEven ? 4 : 0))
        ..lineTo(x + 7, 100);
    }
    hackles
      ..lineTo(146, 92)
      ..close();
    c.drawPath(hackles, fill(KutoColors.bodyTop));

    final head = Rect.fromCircle(center: const Offset(112, 70), radius: 40);
    c.drawOval(head, grad(head, [const Color(0xFF454A8C), KutoColors.bodyTop]));
    c.drawOval(head, stroke(KutoColors.rim.withValues(alpha: 0.5), 2));

    _eyes();
    _beak();

    // Yanak allığı
    final blush = fill(KutoColors.blush.withValues(alpha: 0.32));
    c.drawOval(
      Rect.fromCenter(center: const Offset(90, 88), width: 14, height: 7),
      blush,
    );

    _headAccessories();
    if (p.mood == KutoMood.sleep) _zzz();
    c.restore();
  }

  void _tuft() {
    final tuftPaint = fill(KutoColors.bodyTop);
    final tuftRim = stroke(KutoColors.rim.withValues(alpha: 0.45), 1.8);
    for (final (bx, tx, ty) in [
      (100.0, 78.0, 18.0),
      (110.0, 92.0, 6.0),
      (120.0, 110.0, 10.0),
    ]) {
      final f = Path()
        ..moveTo(bx - 7, 38)
        ..quadraticBezierTo(bx - 6, ty + 14, tx, ty)
        ..quadraticBezierTo(bx + 2, ty + 10, bx + 7, 36)
        ..close();
      c.drawPath(f, tuftPaint);
      c.drawPath(f, tuftRim);
    }
  }

  void _eyes() {
    final eyes = [(const Offset(100, 66), 14.0), (const Offset(130, 64), 12.0)];
    final mood = p.mood;
    final style =
        p.eyes ??
        switch (mood) {
          KutoMood.happy => KutoEyes.happy,
          KutoMood.sleep => KutoEyes.closed,
          _ => KutoEyes.normal,
        };

    for (final (o, r) in eyes) {
      final front = o.dx < 115;
      if (style == KutoEyes.happy || (style == KutoEyes.wink && front)) {
        // Gülen göz: "^" kavis
        c.drawPath(
          Path()
            ..moveTo(o.dx - r * 0.75, o.dy + 3)
            ..quadraticBezierTo(
              o.dx,
              o.dy - r * 0.9,
              o.dx + r * 0.75,
              o.dy + 3,
            ),
          stroke(Colors.white, 4.5),
        );
        continue;
      }
      if (style == KutoEyes.closed || p.blink >= 0.98) {
        c.drawPath(
          Path()
            ..moveTo(o.dx - r * 0.75, o.dy + 2)
            ..quadraticBezierTo(
              o.dx,
              o.dy + r * 0.6,
              o.dx + r * 0.75,
              o.dy + 2,
            ),
          stroke(Colors.white.withValues(alpha: 0.9), 4),
        );
        continue;
      }

      c.save();
      // Göz kırpma: dikeyde basılır.
      c.translate(o.dx, o.dy);
      c.scale(1, 1 - p.blink * 0.95);
      c.translate(-o.dx, -o.dy);
      final wide = style == KutoEyes.surprised;
      c.drawCircle(o, wide ? r * 1.12 : r, fill(Colors.white));
      final look = wide
          ? Offset.zero
          : mood == KutoMood.sad
          ? const Offset(0, 4)
          : const Offset(3, 1);
      c.drawCircle(o + look, r * (wide ? 0.34 : 0.55), fill(KutoColors.pupil));
      c.drawCircle(
        o + look + Offset(-r * 0.18, -r * 0.25),
        r * 0.2,
        fill(Colors.white),
      );
      c.restore();

      if (mood == KutoMood.sad) {
        // Üzgün kaş: dışa doğru inen çizgi
        final inner = o.dx < 115;
        c.drawLine(
          Offset(o.dx - r * 0.8, o.dy - r - (inner ? 1 : 7)),
          Offset(o.dx + r * 0.8, o.dy - r - (inner ? 7 : 1)),
          stroke(KutoColors.bodyBottom, 3.5),
        );
      }
    }
  }

  void _beak() {
    final open = p.mood == KutoMood.happy || p.beakOpen ? 6.0 : 0.0;
    // Kuzgun gagası: kalın, ucu aşağı kıvrık.
    final upper = Path()
      ..moveTo(112, 72)
      ..quadraticBezierTo(142, 64, 158, 80)
      ..quadraticBezierTo(163, 88, 156, 94)
      ..quadraticBezierTo(150, 86, 116, 90)
      ..close();
    final lower = Path()
      ..moveTo(116, 90)
      ..quadraticBezierTo(136, 90 + open, 148, 92 + open)
      ..quadraticBezierTo(132, 101 + open, 118, 98)
      ..close();
    c.drawPath(lower, fill(KutoColors.beakShade));
    c.drawPath(upper, fill(KutoColors.beak));
    c.drawPath(
      Path()
        ..moveTo(118, 75)
        ..quadraticBezierTo(138, 69, 152, 78),
      stroke(Colors.white.withValues(alpha: 0.5), 2),
    );
  }

  // ── Aksesuarlar ────────────────────────────────────────────────────────────

  void _headAccessories() {
    if (_has(KutoAccessory.tear)) _tear();
    if (_has(KutoAccessory.roundGlasses)) _roundGlasses();
    if (_has(KutoAccessory.sunglasses)) _sunglasses();
    if (_has(KutoAccessory.eyePatch)) _eyePatch();
    if (_has(KutoAccessory.headband)) _headband();
    if (_has(KutoAccessory.headphones)) _headphones();
    if (_has(KutoAccessory.flower)) _flower();
    if (_has(KutoAccessory.bandana)) _bandana();
    if (_has(KutoAccessory.beanie)) _beanie();
    if (_has(KutoAccessory.gradCap)) _gradCap();
    if (_has(KutoAccessory.crown)) _crown();
    if (_has(KutoAccessory.partyHat)) _partyHat();
    if (_has(KutoAccessory.wizardHat)) _wizardHat();
    if (_has(KutoAccessory.chefHat)) _chefHat();
    if (_has(KutoAccessory.nightcap)) _nightcap();
  }

  void _tear() {
    final t = Path()
      ..moveTo(96, 80)
      ..quadraticBezierTo(89, 92, 96, 97)
      ..quadraticBezierTo(103, 92, 96, 80)
      ..close();
    c.drawPath(t, fill(const Color(0xFF64B5F6)));
    c.drawCircle(const Offset(94.5, 91), 1.6, fill(Colors.white));
  }

  void _roundGlasses() {
    final frame = stroke(const Color(0xFF1B1B1B), 3.6);
    final tint = fill(Colors.white.withValues(alpha: 0.12));
    c.drawCircle(const Offset(100, 66), 17, tint);
    c.drawCircle(const Offset(130, 64), 15, tint);
    c.drawCircle(const Offset(100, 66), 17, frame);
    c.drawCircle(const Offset(130, 64), 15, frame);
    c.drawLine(const Offset(117, 64), const Offset(115, 64), frame);
    c.drawLine(const Offset(83, 63), const Offset(74, 59), frame);
  }

  void _sunglasses() {
    final lens = fill(const Color(0xFF121212));
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(82, 54, 116, 78),
        const Radius.circular(9),
      ),
      lens,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(119, 53, 146, 75),
        const Radius.circular(8),
      ),
      lens,
    );
    final bar = stroke(const Color(0xFF121212), 4);
    c.drawLine(const Offset(114, 60), const Offset(121, 59), bar);
    c.drawLine(const Offset(84, 60), const Offset(74, 58), bar);
    final shine = stroke(Colors.white.withValues(alpha: 0.7), 2.4);
    c.drawLine(const Offset(88, 60), const Offset(96, 58), shine);
    c.drawLine(const Offset(124, 58), const Offset(131, 57), shine);
  }

  void _eyePatch() {
    final strap = stroke(const Color(0xFF121212), 3);
    c.drawLine(const Offset(120, 50), const Offset(82, 34), strap);
    c.drawLine(const Offset(142, 72), const Offset(150, 78), strap);
    c.drawOval(
      Rect.fromCenter(center: const Offset(130, 64), width: 27, height: 23),
      fill(const Color(0xFF121212)),
    );
    c.drawCircle(
      const Offset(125, 59),
      2.2,
      fill(Colors.white.withValues(alpha: 0.35)),
    );
  }

  void _headband() {
    const red = Color(0xFFD32F2F);
    c.save();
    c.translate(112, 44);
    c.rotate(-0.08);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-39, -6, 39, 6),
        const Radius.circular(3),
      ),
      fill(red),
    );
    c.drawRect(
      const Rect.fromLTRB(-8, -6, 8, 6),
      fill(const Color(0xFFECEFF1)),
    );
    c.restore();
    // Arkada uçuşan bağcıklar
    c.drawPath(
      Path()
        ..moveTo(75, 46)
        ..lineTo(50, 38)
        ..lineTo(54, 50)
        ..close(),
      fill(red),
    );
    c.drawPath(
      Path()
        ..moveTo(75, 48)
        ..lineTo(52, 58)
        ..lineTo(60, 63)
        ..close(),
      fill(red),
    );
  }

  void _headphones() {
    c.drawArc(
      Rect.fromCircle(center: const Offset(108, 66), radius: 46),
      math.pi * 1.02,
      math.pi * 0.96,
      false,
      stroke(const Color(0xFF263238), 7),
    );
    final cup = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(68, 72), width: 18, height: 28),
      const Radius.circular(8),
    );
    c.drawRRect(cup, fill(const Color(0xFF00BFA5)));
    c.drawRRect(cup, stroke(const Color(0xFF263238), 2.5));
    c.drawCircle(
      const Offset(68, 72),
      4,
      fill(Colors.white.withValues(alpha: 0.6)),
    );
  }

  void _flower() {
    const center = Offset(86, 38);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5 - math.pi / 2;
      c.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * 8,
        6.5,
        fill(const Color(0xFFFF80AB)),
      );
    }
    c.drawCircle(center, 5, fill(const Color(0xFFFFD54F)));
    c.drawPath(
      Path()
        ..moveTo(78, 48)
        ..quadraticBezierTo(68, 52, 66, 60)
        ..quadraticBezierTo(76, 58, 78, 48)
        ..close(),
      fill(const Color(0xFF66BB6A)),
    );
  }

  void _bandana() {
    const red = Color(0xFFE53935);
    c.drawPath(
      Path()
        ..moveTo(73, 60)
        ..quadraticBezierTo(76, 26, 112, 26)
        ..quadraticBezierTo(146, 26, 151, 56)
        ..quadraticBezierTo(112, 44, 73, 60)
        ..close(),
      fill(red),
    );
    for (final o in const [
      Offset(96, 36),
      Offset(112, 32),
      Offset(128, 36),
      Offset(104, 46),
      Offset(124, 45),
      Offset(140, 46),
    ]) {
      c.drawCircle(o, 2.4, fill(Colors.white));
    }
    // Düğüm
    c.drawPath(
      Path()
        ..moveTo(76, 54)
        ..lineTo(56, 48)
        ..lineTo(60, 60)
        ..close(),
      fill(red),
    );
    c.drawPath(
      Path()
        ..moveTo(76, 56)
        ..lineTo(60, 70)
        ..lineTo(70, 72)
        ..close(),
      fill(red),
    );
    c.drawCircle(const Offset(75, 56), 5, fill(const Color(0xFFC62828)));
  }

  void _beanie() {
    c.drawPath(
      Path()
        ..moveTo(72, 52)
        ..quadraticBezierTo(74, 18, 112, 16)
        ..quadraticBezierTo(150, 18, 152, 50)
        ..close(),
      fill(const Color(0xFF1E88E5)),
    );
    final rib = stroke(const Color(0xFF1565C0), 2);
    for (var x = 88.0; x <= 136; x += 12) {
      c.drawLine(Offset(x, 26), Offset(x, 46), rib);
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(68, 44, 156, 58),
        const Radius.circular(7),
      ),
      fill(const Color(0xFF90CAF9)),
    );
    c.drawCircle(const Offset(112, 14), 9, fill(Colors.white));
  }

  void _scarf() {
    const red = Color(0xFFE53935);
    c.drawPath(
      Path()
        ..moveTo(82, 98)
        ..quadraticBezierTo(116, 116, 148, 96)
        ..lineTo(148, 108)
        ..quadraticBezierTo(116, 128, 84, 110)
        ..close(),
      fill(red),
    );
    c.drawPath(
      Path()
        ..moveTo(92, 106)
        ..lineTo(86, 140)
        ..lineTo(100, 142)
        ..lineTo(104, 112)
        ..close(),
      fill(red),
    );
    final stripe = stroke(Colors.white.withValues(alpha: 0.9), 3);
    c.drawLine(const Offset(88, 128), const Offset(101, 130), stripe);
    c.drawLine(const Offset(87, 135), const Offset(100, 137), stripe);
    c.drawPath(
      Path()
        ..moveTo(120, 112)
        ..quadraticBezierTo(126, 110, 132, 106),
      stripe,
    );
  }

  void _gradCap() {
    c.drawPath(
      Path()
        ..moveTo(88, 40)
        ..lineTo(136, 40)
        ..lineTo(134, 54)
        ..quadraticBezierTo(112, 48, 90, 54)
        ..close(),
      fill(const Color(0xFF263238)),
    );
    final board = Path()
      ..moveTo(66, 32)
      ..lineTo(112, 16)
      ..lineTo(158, 32)
      ..lineTo(112, 46)
      ..close();
    c.drawPath(board, fill(const Color(0xFF212121)));
    c.drawPath(board, stroke(Colors.white.withValues(alpha: 0.25), 1.5));
    const gold = Color(0xFFFFC107);
    c.drawCircle(const Offset(112, 31), 3, fill(gold));
    c.drawPath(
      Path()
        ..moveTo(112, 31)
        ..quadraticBezierTo(140, 30, 146, 40)
        ..lineTo(146, 58),
      stroke(gold, 2.4),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(142, 56, 8, 10),
        const Radius.circular(2),
      ),
      fill(gold),
    );
  }

  void _crown() {
    final crown = Path()
      ..moveTo(84, 44)
      ..lineTo(80, 14)
      ..lineTo(96, 28)
      ..lineTo(112, 6)
      ..lineTo(128, 28)
      ..lineTo(144, 14)
      ..lineTo(140, 44)
      ..close();
    c.drawPath(crown, fill(const Color(0xFFFFC107)));
    c.drawPath(crown, stroke(const Color(0xFFFF8F00), 2));
    c.drawCircle(const Offset(112, 34), 5, fill(const Color(0xFFE53935)));
    c.drawCircle(const Offset(95, 36), 3.5, fill(const Color(0xFF1E88E5)));
    c.drawCircle(const Offset(129, 36), 3.5, fill(const Color(0xFF43A047)));
    for (final o in const [Offset(80, 14), Offset(112, 6), Offset(144, 14)]) {
      c.drawCircle(o, 3.5, fill(const Color(0xFFFFF59D)));
    }
  }

  void _partyHat() {
    c.save();
    c.translate(110, 36);
    c.rotate(-0.18);
    final cone = Path()
      ..moveTo(-20, 4)
      ..lineTo(0, -40)
      ..lineTo(20, 4)
      ..close();
    c.drawPath(cone, fill(const Color(0xFFAB47BC)));
    c.save();
    c.clipPath(cone);
    final stripe = stroke(const Color(0xFFFFEB3B), 5);
    for (var y = -30.0; y < 10; y += 12) {
      c.drawLine(Offset(-30, y + 10), Offset(30, y - 6), stripe);
    }
    c.restore();
    c.drawCircle(const Offset(0, -42), 6, fill(const Color(0xFFFF4081)));
    c.restore();
  }

  void _wizardHat() {
    c.drawOval(
      const Rect.fromLTRB(66, 32, 158, 50),
      fill(const Color(0xFF4527A0)),
    );
    c.drawPath(
      Path()
        ..moveTo(84, 42)
        ..quadraticBezierTo(96, 10, 90, -8)
        ..quadraticBezierTo(126, 6, 140, 40)
        ..close(),
      fill(const Color(0xFF5E35B1)),
    );
    c.drawPath(
      Path()
        ..moveTo(86, 36)
        ..quadraticBezierTo(112, 30, 138, 34),
      stroke(const Color(0xFFFFC107), 4),
    );
    _star(c, const Offset(108, 18), 6, fill(const Color(0xFFFFEB3B)));
    _star(c, const Offset(122, 30), 3.5, fill(const Color(0xFFFFEB3B)));
  }

  void _chefHat() {
    final white = fill(Colors.white);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(86, 24, 138, 44),
        const Radius.circular(4),
      ),
      white,
    );
    for (final (o, r) in const [
      (Offset(92, 16), 14.0),
      (Offset(112, 8), 17.0),
      (Offset(132, 16), 14.0),
    ]) {
      c.drawCircle(o, r, white);
    }
    c.drawLine(
      const Offset(88, 36),
      const Offset(136, 36),
      stroke(const Color(0xFFCFD8DC), 2),
    );
  }

  void _nightcap() {
    // Yana sarkan, yıldızlı açık mavi gece şapkası.
    c.drawPath(
      Path()
        ..moveTo(74, 46)
        ..quadraticBezierTo(80, 10, 118, 14)
        ..quadraticBezierTo(156, 20, 170, 54)
        ..quadraticBezierTo(156, 40, 148, 42)
        ..quadraticBezierTo(112, 32, 74, 46)
        ..close(),
      fill(const Color(0xFF81D4FA)),
    );
    for (final o in const [Offset(100, 26), Offset(122, 22), Offset(142, 32)]) {
      _star(c, o, 4, fill(const Color(0xFFFFEB3B)));
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(70, 38, 152, 50),
        const Radius.circular(6),
      ),
      fill(Colors.white),
    );
    c.drawCircle(const Offset(170, 56), 8, fill(Colors.white));
  }

  /// Göğüste kurdeleli altın madalya.
  void _medal() {
    c.drawPath(
      Path()
        ..moveTo(100, 102)
        ..lineTo(110, 102)
        ..lineTo(116, 126)
        ..lineTo(108, 126)
        ..close(),
      fill(const Color(0xFFE53935)),
    );
    c.drawPath(
      Path()
        ..moveTo(124, 102)
        ..lineTo(134, 102)
        ..lineTo(118, 126)
        ..lineTo(110, 126)
        ..close(),
      fill(const Color(0xFF1E88E5)),
    );
    c.drawCircle(const Offset(113, 134), 12, fill(const Color(0xFFFFC107)));
    c.drawCircle(
      const Offset(113, 134),
      12,
      stroke(const Color(0xFFFF8F00), 2.5),
    );
    _star(c, const Offset(113, 134), 6.5, fill(const Color(0xFFFFF59D)));
  }

  void _zzz() {
    final z = stroke(Colors.white.withValues(alpha: 0.85), 3);
    for (final (x, y, k) in [(148.0, 34.0, 1.0), (164.0, 18.0, 0.7)]) {
      final w = 10 * k;
      c.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(x + w, y)
          ..lineTo(x, y + w)
          ..lineTo(x + w, y + w),
        z,
      );
    }
  }
}

/// Uygulama simgesi: renkli zemin üzerinde baş ve göğüs büyütülmüş Kuto.
/// [background] false ise saydam zemin (Android uyarlanabilir simgesinin ön
/// planı için; o durumda maskot güvenli alana sığacak kadar küçültülür).
void paintKutoIcon(Canvas canvas, Size size, {bool background = true}) {
  final w = size.width;
  if (background) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: KutoColors.iconBg,
        ).createShader(Offset.zero & size),
    );
    // Hafif ışık halkası
    canvas.drawCircle(
      Offset(w * 0.5, w * 0.42),
      w * 0.36,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );
  }
  canvas.save();
  // Baş merkeze, gövdenin üstü görünür; altı kırpılır.
  final zoom = background ? 1.15 : 0.62;
  final s = w / 200 * zoom;
  canvas.clipRect(Offset.zero & size);
  canvas.translate(w / 2, w * 0.5);
  canvas.scale(s);
  canvas.translate(-102, background ? -96 : -100);
  _KutoDrawer(canvas, const KutoPose()).draw();
  canvas.restore();
}

void _star(Canvas c, Offset o, double r, Paint paint) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final pt = o + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * 0.45);
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  c.drawPath(path..close(), paint);
}

void _heart(Canvas c, Offset o, double r, Paint paint) {
  final p = Path()
    ..moveTo(o.dx, o.dy + r * 0.9)
    ..cubicTo(
      o.dx - r * 1.6,
      o.dy - r * 0.2,
      o.dx - r * 0.6,
      o.dy - r * 1.3,
      o.dx,
      o.dy - r * 0.4,
    )
    ..cubicTo(
      o.dx + r * 0.6,
      o.dy - r * 1.3,
      o.dx + r * 1.6,
      o.dy - r * 0.2,
      o.dx,
      o.dy + r * 0.9,
    )
    ..close();
  c.drawPath(p, paint);
}

/// Profil çıkartması: renkli zemin, süsler ve göğüsten yukarısı görünen Kuto.
/// Köşe yuvarlatma çağıran taraftadır (ClipRRect).
void paintKutoSticker(
  Canvas canvas,
  Size size,
  KutoLook look, {
  required List<Color> background,
}) {
  final w = size.width;
  final rect = Offset.zero & size;
  canvas.save();
  canvas.clipRect(rect);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: background,
      ).createShader(rect),
  );
  canvas.drawCircle(
    Offset(w * 0.5, w * 0.48),
    w * 0.38,
    Paint()..color = Colors.white.withValues(alpha: 0.14),
  );
  _decor(canvas, w, look.decor, behind: true);

  canvas.save();
  final s = w / 200 * 1.22;
  canvas.translate(w / 2, w * 0.5);
  canvas.scale(s);
  canvas.translate(-108, -72);
  _KutoDrawer(canvas, KutoPose.fromLook(look)).draw();
  canvas.restore();

  _decor(canvas, w, look.decor, behind: false);
  canvas.restore();
}

void _decor(Canvas c, double w, KutoDecor d, {required bool behind}) {
  Paint f(Color color) => Paint()..color = color;
  switch (d) {
    case KutoDecor.none:
      return;
    case KutoDecor.hearts:
      if (behind) return;
      for (final (x, y, r) in [
        (0.15, 0.2, 0.07),
        (0.87, 0.3, 0.05),
        (0.84, 0.8, 0.06),
      ]) {
        _heart(c, Offset(w * x, w * y), w * r, f(const Color(0xFFFF4081)));
      }
    case KutoDecor.sparkles:
      if (behind) return;
      for (final (x, y, r) in [
        (0.15, 0.18, 0.07),
        (0.86, 0.22, 0.05),
        (0.88, 0.72, 0.045),
        (0.12, 0.7, 0.035),
      ]) {
        _star(c, Offset(w * x, w * y), w * r, f(Colors.white));
      }
    case KutoDecor.confetti:
      if (!behind) return;
      const colors = [
        Color(0xFFFFEB3B),
        Color(0xFF00E5FF),
        Color(0xFFFF4081),
        Color(0xFF76FF03),
      ];
      final rnd = math.Random(7);
      for (var i = 0; i < 18; i++) {
        c.save();
        c.translate(rnd.nextDouble() * w, rnd.nextDouble() * w);
        c.rotate(rnd.nextDouble() * math.pi);
        c.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: w * 0.05,
            height: w * 0.022,
          ),
          f(colors[i % colors.length]),
        );
        c.restore();
      }
    case KutoDecor.night:
      if (!behind) return;
      c.drawCircle(
        Offset(w * 0.18, w * 0.2),
        w * 0.09,
        f(const Color(0xFFFFF59D)),
      );
      c.drawCircle(
        Offset(w * 0.23, w * 0.16),
        w * 0.08,
        f(const Color(0xFF303F9F)),
      );
      for (final (x, y) in [
        (0.82, 0.14),
        (0.9, 0.42),
        (0.1, 0.55),
        (0.62, 0.08),
      ]) {
        _star(
          c,
          Offset(w * x, w * y),
          w * 0.028,
          f(Colors.white.withValues(alpha: 0.9)),
        );
      }
    case KutoDecor.notes:
      if (behind) return;
      final ink = Colors.white.withValues(alpha: 0.95);
      final stem = Paint()
        ..color = ink
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round;
      for (final (x, y, k) in [(0.85, 0.24, 1.0), (0.13, 0.3, 0.8)]) {
        final o = Offset(w * x, w * y);
        final r = w * 0.032 * k;
        c.drawOval(
          Rect.fromCenter(center: o, width: r * 2.4, height: r * 1.8),
          f(ink),
        );
        c.drawLine(o + Offset(r * 1.1, 0), o + Offset(r * 1.1, -r * 4), stem);
        c.drawLine(
          o + Offset(r * 1.1, -r * 4),
          o + Offset(r * 2.6, -r * 3),
          stem,
        );
      }
    case KutoDecor.snow:
      if (!behind) return;
      final rnd = math.Random(3);
      for (var i = 0; i < 16; i++) {
        c.drawCircle(
          Offset(rnd.nextDouble() * w, rnd.nextDouble() * w),
          w * (0.01 + rnd.nextDouble() * 0.015),
          f(Colors.white.withValues(alpha: 0.85)),
        );
      }
  }
}
