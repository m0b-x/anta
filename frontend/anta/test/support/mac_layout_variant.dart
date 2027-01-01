import 'dart:ui' show Size;

import 'package:anta/core/mac_layout.dart';
import 'package:anta/utils/second_click.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// The window a Mac test gets unless it names another.
const Size _defaultSurface = Size(1280, 800);

/// Makes the rest of this test the Mac app: the macOS platform override,
/// [MacLayout] on, a [surface] of logical pixels, and pairs of clicks told by
/// the test's own clock. Call it before the first pump; a test that already
/// has a variant can be a Mac test this way.
///
/// The reset is a tear-down, which also runs when the body never returns,
/// and only after the tree is unmounted, so a `dispose` still sees the Mac.
/// The binding's check for a leaked platform override runs after it.
///
/// It resets to no override at all, never to the one it found: a
/// `TargetPlatformVariant` around the test has removed its own by then, and
/// putting that back would leak it. For the same reason a `dispose` under
/// such a variant sees the Mac's layout but a test's default platform.
void useMacLayout(WidgetTester tester, {Size surface = _defaultSurface}) =>
    _becomeMac(tester.view, surface);

void _becomeMac(TestFlutterView view, Size surface) {
  addTearDown(() {
    debugDefaultTargetPlatformOverride = null;
    MacLayout.debugActive = null;
    SecondClick.now = DateTime.now;
    view
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  MacLayout.debugActive = true;
  SecondClick.now = () => TestWidgetsFlutterBinding.instance.clock.now();
  view
    ..physicalSize = surface
    ..devicePixelRatio = 1;
}

/// [useMacLayout] as a variant, for a test that needs no other one.
class MacLayoutVariant extends TestVariant<Size> {
  const MacLayoutVariant({this.surface = _defaultSurface});

  final Size surface;

  @override
  Iterable<Size> get values => [surface];

  @override
  String describeValue(Size value) =>
      'Mac layout ${value.width.toInt()}x${value.height.toInt()}';

  @override
  Future<void> setUp(Size value) async => _becomeMac(
    TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!,
    value,
  );

  /// Nothing: this runs before the tree is unmounted, and not at all when
  /// the body hangs. [setUp] has registered the reset.
  @override
  Future<void> tearDown(Size value, void memento) async {}
}
