/// Kuto: uygulamanın kuzgun maskotu. Tamamen kodla (vektör) çizilir; ek
/// paket ya da resim dosyası gerekmez. [KutoPose] ile gövde, kanat, baş ve
/// göz kapakları hareket ettirilir, [KutoMood] yüz ifadesini belirler.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

enum KutoMood { idle, happy, sad, sleep }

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
  });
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
  canvas.translate(
    (size.width - 200 * s) / 2,
    (size.height - 200 * s) / 2,
  );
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
    _wing(back: false);
    c.restore();
  }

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

    // Baş tüyü: geriye yatan üç kıvrık tutam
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

    if (p.mood == KutoMood.sleep) _zzz();
    c.restore();
  }

  void _eyes() {
    final eyes = [
      (const Offset(100, 66), 14.0),
      (const Offset(130, 64), 12.0),
    ];
    final mood = p.mood;

    for (final (o, r) in eyes) {
      if (mood == KutoMood.happy) {
        // Gülen göz: "^" kavis
        c.drawPath(
          Path()
            ..moveTo(o.dx - r * 0.75, o.dy + 3)
            ..quadraticBezierTo(o.dx, o.dy - r * 0.9, o.dx + r * 0.75, o.dy + 3),
          stroke(Colors.white, 4.5),
        );
        continue;
      }
      if (mood == KutoMood.sleep || p.blink >= 0.98) {
        c.drawPath(
          Path()
            ..moveTo(o.dx - r * 0.75, o.dy + 2)
            ..quadraticBezierTo(o.dx, o.dy + r * 0.6, o.dx + r * 0.75, o.dy + 2),
          stroke(Colors.white.withValues(alpha: 0.9), 4),
        );
        continue;
      }

      c.save();
      // Göz kırpma: dikeyde basılır.
      c.translate(o.dx, o.dy);
      c.scale(1, 1 - p.blink * 0.95);
      c.translate(-o.dx, -o.dy);
      c.drawCircle(o, r, fill(Colors.white));
      final look = mood == KutoMood.sad
          ? const Offset(0, 4)
          : const Offset(3, 1);
      c.drawCircle(o + look, r * 0.55, fill(KutoColors.pupil));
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
    final open = p.mood == KutoMood.happy ? 5.0 : 0.0;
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
