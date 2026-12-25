import 'dart:ui' show Size;

import 'package:anta/core/mac_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs a widget test as the Mac app: the macOS platform override,
/// [MacLayout] on, and a [surface] of logical pixels.
///
/// A variant and not a call with an `addTearDown`: the binding checks for a
/// leaked platform override before the test's tear-downs run, while a
/// variant is torn down ahead of that check, also when the test fails.
class MacLayoutVariant extends TestVariant<Size> {
  const MacLayoutVariant({this.surface = const Size(1280, 800)});

  final Size surface;

  @override
  Iterable<Size> get values => [surface];

  @override
  String describeValue(Size value) =>
      'Mac layout ${value.width.toInt()}x${value.height.toInt()}';

  @override
  Future<TargetPlatform?> setUp(Size value) async {
    final previous = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    MacLayout.debugActive = true;
    _view
      ..physicalSize = value
      ..devicePixelRatio = 1;
    return previous;
  }

  @override
  Future<void> tearDown(Size value, TargetPlatform? memento) async {
    debugDefaultTargetPlatformOverride = memento;
    MacLayout.debugActive = null;
    _view
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  }

  TestFlutterView get _view =>
      TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!;
}
