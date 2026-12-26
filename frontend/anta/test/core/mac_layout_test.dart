import 'dart:io';

import 'package:anta/core/mac_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    MacLayout.debugActive = null;
  });

  group('MacLayout.active', () {
    for (final platform in TargetPlatform.values) {
      for (final phoneLayout in [false, true]) {
        final expected = platform == TargetPlatform.macOS && !phoneLayout;
        test('is $expected on ${platform.name} with the phone-layout switch '
            '${phoneLayout ? 'on' : 'off'}', () {
          debugDefaultTargetPlatformOverride = platform;
          MacLayout.resolve(phoneLayout: phoneLayout);
          expect(MacLayout.active, expected);
        });
      }
    }

    test('is false until it is resolved, on macOS too', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(MacLayout.active, isFalse);
    });

    test('keeps its answer when the platform reads differently later', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      MacLayout.resolve(phoneLayout: false);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(MacLayout.active, isTrue);
    });

    test('is settled once: a second resolve is refused', () {
      MacLayout.resolve(phoneLayout: false);
      expect(
        () => MacLayout.resolve(phoneLayout: true),
        throwsA(isA<AssertionError>()),
      );
    });

    // Read, not run: the assert stops a second call before it gets this far.
    test('keeps its first answer in a release build, which has no assert', () {
      expect(
        File('lib/core/mac_layout.dart').readAsStringSync(),
        contains('_active ??= defaultTargetPlatform'),
      );
    });

    test('follows the test setter, and null is unresolved again', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      MacLayout.debugActive = true;
      expect(MacLayout.active, isTrue);
      MacLayout.debugActive = null;
      expect(MacLayout.active, isFalse);
      MacLayout.resolve(phoneLayout: false);
      expect(MacLayout.active, isTrue);
    });
  });

  test('main settles it from the environment, once, before a frame can show '
      'and before the database opens', () {
    final code = File('lib/main.dart')
        .readAsStringSync()
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join(' ')
        .replaceAll(RegExp(r'\s+'), '');
    final main = code.indexOf('voidmain()async{');
    expect(main, isNonNegative);
    const call =
        'MacLayout.resolve(phoneLayout:'
        'MacLayout.phoneLayoutRequested(Platform.environment),);';
    final settles = code.indexOf(call);
    expect(settles, greaterThan(main));
    expect(code.indexOf('MacLayout.resolve(', settles + 1), -1);
    for (final after in ['openDatabaseForLaunch(', 'runApp(']) {
      expect(code.indexOf(after, main), greaterThan(settles), reason: after);
    }
  });

  group('MacLayout.phoneLayoutRequested', () {
    test('is asked for by 1 alone', () {
      bool requested(String value) => MacLayout.phoneLayoutRequested({
        MacLayout.phoneLayoutVariable: value,
      });

      expect(requested('1'), isTrue);
      for (final value in ['0', '', 'true', ' 1', '11']) {
        expect(requested(value), isFalse, reason: '"$value"');
      }
    });

    test('is not asked for by an environment without the variable', () {
      expect(MacLayout.phoneLayoutRequested(const {}), isFalse);
      expect(
        MacLayout.phoneLayoutRequested(const {'ANTA_PHONE': '1'}),
        isFalse,
      );
    });
  });
}
