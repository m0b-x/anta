import 'dart:typed_data';
import 'dart:ui' show Color, Image, Offset;

import 'package:flutter/widgets.dart' show View;
import 'package:flutter_test/flutter_test.dart';

/// The colour the window has at [at], in logical pixels, as the last frame
/// painted it: every tint, ink and line over one another, which no one widget
/// names.
Future<Color> paintedColor(WidgetTester tester, Offset at) async {
  final (image, bytes) = (await tester.runAsync(() async {
    final Image image = await captureImage(find.byType(View).evaluate().single);
    return (image, (await image.toByteData())!);
  }))!;
  final ByteData(:getUint8) = bytes;
  final pixel = (at.dy.floor() * image.width + at.dx.floor()) * 4;
  image.dispose();
  return Color.fromARGB(
    getUint8(pixel + 3),
    getUint8(pixel),
    getUint8(pixel + 1),
    getUint8(pixel + 2),
  );
}
