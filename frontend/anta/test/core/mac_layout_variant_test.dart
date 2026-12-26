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

  void expectMac() {
    expect(defaultTargetPlatform, TargetPlatform.macOS);
    expect(MacLayout.active, isTrue);
  }

  void expectPhone() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!;
    expect(debugDefaultTargetPlatformOverride, isNull);
    expect(MacLayout.active, isFalse);
    expect(view.physicalSize / view.devicePixelRatio, const Size(800, 600));
    expect(view.devicePixelRatio, 3);
  }

  // After every test of the file, whichever ran before it: the reset is a
  // tear-down of the test's own, and those run ahead of this one.
  tearDown(expectPhone);

  testWidgets('the test is the Mac app at 1280 x 800', (tester) async {
    expectMac();
    expect(await pumpedSize(tester), const Size(1280, 800));
  }, variant: const MacLayoutVariant());

  testWidgets('another window size is one argument', (tester) async {
    expectMac();
    expect(await pumpedSize(tester), const Size(900, 600));
  }, variant: const MacLayoutVariant(surface: Size(900, 600)));

  testWidgets('the function form is the same Mac', (tester) async {
    useMacLayout(tester);
    expectMac();
    expect(await pumpedSize(tester), const Size(1280, 800));
  });

  testWidgets('the function form takes a window size', (tester) async {
    useMacLayout(tester, surface: const Size(700, 480));
    expectMac();
    expect(await pumpedSize(tester), const Size(700, 480));
  });

  final variant = ValueVariant<int>({1, 2});
  testWidgets('the function form works under another variant', (tester) async {
    useMacLayout(tester);
    expectMac();
    expect(variant.currentValue, isNotNull);
    expect(await pumpedSize(tester), const Size(1280, 800));
  }, variant: variant);

  testWidgets('and under one that sets the platform itself, which it does '
      'not put back', (tester) async {
    expect(defaultTargetPlatform, TargetPlatform.windows);
    useMacLayout(tester);
    expectMac();
    expect(await pumpedSize(tester), const Size(1280, 800));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  group('a dispose at the end of the test sees the Mac', () {
    (bool, TargetPlatform)? seen;
    void record() => seen = (MacLayout.active, defaultTargetPlatform);

    setUp(() => seen = null);
    tearDown(() => expect(seen, (true, TargetPlatform.macOS)));

    testWidgets('under the variant', (tester) async {
      await tester.pumpWidget(_OnDispose(record));
    }, variant: const MacLayoutVariant());

    testWidgets('under the function', (tester) async {
      useMacLayout(tester);
      await tester.pumpWidget(_OnDispose(record));
    });
  });

  testWidgets('the variant\'s own tear-down leaves the Mac on, since a body '
      'that hangs never reaches it', (tester) async {
    const variant = MacLayoutVariant();
    await variant.setUp(variant.surface);
    await variant.tearDown(variant.surface, null);
    expectMac();
  });
}

class _OnDispose extends StatefulWidget {
  const _OnDispose(this.record);

  final VoidCallback record;

  @override
  State<_OnDispose> createState() => _OnDisposeState();
}

class _OnDisposeState extends State<_OnDispose> {
  @override
  void dispose() {
    widget.record();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
