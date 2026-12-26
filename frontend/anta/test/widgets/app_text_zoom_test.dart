import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/settings_keys.dart';
import 'package:anta/core/qa/qa_overrides.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/services/device_state.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/widgets/app_text_zoom.dart';

import '../support/mac_layout_variant.dart';
import '../support/scripted_prefs_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => QaOverrides.textScale.value = null);

  Future<double?> kept() async {
    await pumpEventQueue();
    final preferences = await SharedPreferences.getInstance();
    return preferences.getDouble(SettingsKeys.macTextZoom);
  }

  group('the steps', () {
    test(
      'go up and down one at a time, stop at the ends, and are kept',
      () async {
        final zoom = TextZoom();
        expect(zoom.value, 1.0);
        expect(await kept(), isNull);

        final up = <double>[];
        while (zoom.canZoomIn) {
          zoom.zoomIn();
          up.add(zoom.value);
        }
        expect(up, [1.15, 1.3, 1.5, 1.75, 2.0]);
        zoom.zoomIn();
        expect(zoom.value, 2.0);
        expect(await kept(), 2.0);

        while (zoom.canZoomOut) {
          zoom.zoomOut();
        }
        zoom.zoomOut();
        expect(zoom.value, 0.85);
        expect(await kept(), 0.85);

        zoom.reset();
        expect(zoom.value, 1.0);
        expect(await kept(), 1.0);
      },
    );

    test('a kept step is taken up by the next launch, anything else left '
        'aside', () async {
      for (final (stored, value) in <(Object?, double)>[
        (1.3, 1.3),
        (1.4, 1.0),
        (double.nan, 1.0),
        ('large', 1.0),
        (null, 1.0),
      ]) {
        SharedPreferences.setMockInitialValues({
          SettingsKeys.macTextZoom: ?stored,
        });
        final zoom = TextZoom();
        await zoom.restore();
        expect(zoom.value, value, reason: '$stored');
      }
    });

    test('one that cannot be kept still zooms', () async {
      ScriptedPrefsStore.install().failWrite = (_) => true;
      final zoom = TextZoom()..zoomIn();
      await pumpEventQueue();
      expect(zoom.value, 1.15);
      zoom.zoomIn();
      await pumpEventQueue();
      expect(zoom.value, 1.3);
    });

    test('one picked before the kept one is read stays, and is kept in its '
        'place', () async {
      for (final (pick, value) in <(void Function(TextZoom), double)>[
        ((zoom) => zoom.zoomIn(), 1.15),
        ((zoom) => zoom.reset(), 1.0),
      ]) {
        final read = Completer<void>();
        final store = ScriptedPrefsStore.install({
          SettingsKeys.macTextZoom: 1.5,
        });
        store.onRead = (_) => read.future;
        // Asked for before, as the launch does: whoever asks first is told
        // last, and the restore would find the pick already there.
        unawaited(SharedPreferences.getInstance());
        final zoom = TextZoom();
        final restored = zoom.restore();
        pick(zoom);
        read.complete();
        await restored;
        expect(zoom.value, value);
        expect(await kept(), value);
      }
    });

    test('is this machine\'s: a database switch leaves it, and it is no state '
        'a new phone drops', () async {
      final zoom = TextZoom()..zoomIn();
      await pumpEventQueue();
      DatabaseLifecycle.notifyDatabaseSwitching();
      expect(zoom.value, 1.15);
      final next = TextZoom();
      await next.restore();
      expect(next.value, 1.15);
      expect(DeviceState.keys, isNot(contains(SettingsKeys.macTextZoom)));
    });
  });

  group('drawn', () {
    late TextZoom zoom;
    setUp(() => zoom = TextZoom());

    Widget host({double platform = 1}) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(platform)),
        child: AppTextZoom(
          zoom: zoom,
          child: QaTextScale(child: child!),
        ),
      ),
      home: const _Page(),
    );

    double scale(WidgetTester tester) =>
        MediaQuery.textScalerOf(tester.element(find.byType(Text))).scale(10);

    testWidgets('scales the text over the platform\'s own scale, and keeps '
        'the page', (tester) async {
      useMacLayout(tester);
      await tester.pumpWidget(host(platform: 1.2));
      final page = tester.state(find.byType(_Page));
      expect(scale(tester), 12);

      zoom.value = 1.5;
      await tester.pump();
      expect(scale(tester), closeTo(18, 0.001));
      zoom.reset();
      await tester.pump();
      expect(scale(tester), 12);
      expect(tester.state(find.byType(_Page)), same(page));
    });

    testWidgets('gives way to a QA override', (tester) async {
      useMacLayout(tester);
      await tester.pumpWidget(host());
      zoom.value = 1.5;
      QaOverrides.textScale.value = 2.0;
      await tester.pump();
      expect(scale(tester), 20);
      QaOverrides.textScale.value = null;
      await tester.pump();
      expect(scale(tester), 15);
    });

    testWidgets('off the Mac layout is not there', (tester) async {
      zoom.value = 1.5;
      await tester.pumpWidget(host());
      expect(scale(tester), 10);
    });
  });
}

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  Widget build(BuildContext context) => const Text('page');
}
