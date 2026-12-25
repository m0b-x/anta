import 'package:anta/core/mac_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/mac_layout_variant.dart';

void main() {
  Future<Size> pumpedSize(WidgetTester tester) async {
    late Size size;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          size = MediaQuery.sizeOf(context);
          return const SizedBox();
        },
      ),
    );
    return size;
  }

  void expectPhone() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!;
    expect(debugDefaultTargetPlatformOverride, isNull);
    expect(MacLayout.active, isFalse);
    expect(view.physicalSize / view.devicePixelRatio, const Size(800, 600));
    expect(view.devicePixelRatio, 3);
  }

  testWidgets('the test is the Mac app at 1280 x 800', (tester) async {
    expect(defaultTargetPlatform, TargetPlatform.macOS);
    expect(MacLayout.active, isTrue);
    expect(await pumpedSize(tester), const Size(1280, 800));
  }, variant: const MacLayoutVariant());

  // Leans on the order of the file: the test above has just been the Mac.
  testWidgets('the next test is the phone again', (tester) async {
    expectPhone();
    expect(await pumpedSize(tester), const Size(800, 600));
  });

  testWidgets('another window size is one argument', (tester) async {
    expect(MacLayout.active, isTrue);
    expect(await pumpedSize(tester), const Size(900, 600));
  }, variant: const MacLayoutVariant(surface: Size(900, 600)));

  testWidgets('its tear-down puts all three back', (tester) async {
    const variant = MacLayoutVariant();
    final memento = await variant.setUp(variant.surface);
    expect(defaultTargetPlatform, TargetPlatform.macOS);
    expect(MacLayout.active, isTrue);

    await variant.tearDown(variant.surface, memento);
    expectPhone();
  });
}
