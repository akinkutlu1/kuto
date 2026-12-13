// Kuto maskotunu ve uygulama simgesini PNG olarak üretir.
//
//   flutter test tool/render_kuto_test.dart
//
// Çıktılar: assets/mascot/kuto_sheet.png (ruh hâlleri yan yana, inceleme
// için), assets/mascot/kuto_stickers.png (profil çıkartmaları),
// assets/icon/app_icon.png (1024, zeminli) ve
// assets/icon/app_icon_foreground.png (1024, saydam; Android uyarlanabilir
// simgesi). Ardından simgeler için: dart run flutter_launcher_icons
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/core/mascot/kuto_painter.dart';
import 'package:learn_words/features/account/account_logic.dart';

Future<void> _save(
  String path,
  Size size,
  void Function(Canvas, Size) paint,
) async {
  final rec = ui.PictureRecorder();
  paint(Canvas(rec), size);
  final img = await rec.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  test('Kuto görsellerini üret', () async {
    const cell = 400.0;
    const poses = [
      KutoPose(),
      KutoPose(mood: KutoMood.happy, bob: -14, wing: -0.6, squash: 1.06),
      KutoPose(mood: KutoMood.sad, tilt: 0.12, wing: 0.12, squash: 0.96),
      KutoPose(mood: KutoMood.sleep, tilt: 0.08),
      KutoPose(blink: 0.6, tilt: -0.08),
    ];
    for (final dark in [false, true]) {
      await _save(
        'assets/mascot/kuto_sheet${dark ? '_dark' : ''}.png',
        Size(cell * poses.length, cell),
        (c, s) {
          c.drawRect(
            Offset.zero & s,
            Paint()
              ..color = dark ? const Color(0xFF1C1C1E) : const Color(0xFFF5F5F7),
          );
          for (var i = 0; i < poses.length; i++) {
            c.save();
            c.translate(i * cell, 0);
            paintKuto(c, const Size(cell, cell), poses[i]);
            c.restore();
          }
        },
      );
    }
    await _save(
      'assets/icon/app_icon.png',
      const Size(1024, 1024),
      (c, s) => paintKutoIcon(c, s),
    );
    await _save(
      'assets/icon/app_icon_foreground.png',
      const Size(1024, 1024),
      (c, s) => paintKutoIcon(c, s, background: false),
    );
    // Profil çıkartmaları: 5 sütunluk ızgara, yuvarlatılmış köşeler.
    const tile = 220.0, gap = 24.0, cols = 5;
    final rows = (kStickers.length / cols).ceil();
    await _save(
      'assets/mascot/kuto_stickers.png',
      Size(cols * (tile + gap) + gap, rows * (tile + gap) + gap),
      (c, s) {
        c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFF5F5F7));
        for (var i = 0; i < kStickers.length; i++) {
          final st = kStickers[i];
          final o = Offset(
            gap + (i % cols) * (tile + gap),
            gap + (i ~/ cols) * (tile + gap),
          );
          c.save();
          c.translate(o.dx, o.dy);
          c.clipRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(0, 0, tile, tile),
              const Radius.circular(tile * 0.3),
            ),
          );
          paintKutoSticker(
            c,
            const Size(tile, tile),
            st.look,
            background: [Color(st.colorA), Color(st.colorB)],
          );
          c.restore();
        }
      },
    );
  });
}
