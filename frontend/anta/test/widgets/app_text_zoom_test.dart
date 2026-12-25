import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/core/qa/qa_overrides.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/widgets/app_text_zoom.dart';

import '../support/mac_layout_variant.dart';

void main() {
  tearDown(() => QaOverrides.textScale.value = null);

  group('the steps', () {
    test('go up and down one at a time, and stop at the ends', () async {
      final kept = <double>[];
      final zoom = TextZoom(keep: (step) async => kept.add(step));
      expect(zoom.value, 1.0);

      final up = <double>[];
      while (zoom.canZoomIn) {
        zoom.zoomIn();
        up.add(zoom.value);
      }
      expect(up, [1.15, 1.3, 1.5, 1.75, 2.0]);
      zoom.zoomIn();
      expect(zoom.value, 2.0);

      while (zoom.canZoomOut) {
        zoom.zoomOut();
      }
      zoom.zoomOut();
      expect(zoom.value, 0.85);

      zoom
        ..reset()
        ..reset();
      expect(zoom.value, 1.0);
      expect(kept, [...up, 1.75, 1.5, 1.3, 1.15, 1.0, 0.85, 1.0]);
    });

    test('a kept step is taken up and written no second time; anything else is '
        'left aside', () {
      final kept = <double>[];
      final zoom = TextZoom(keep: (step) async => kept.add(step))
        ..restore(1.4)
        ..restore(double.nan);
      expect(zoom.value, 1.0);
      zoom.restore(1.3);
      expect(zoom.value, 1.3);
      expect(kept, isEmpty);
    });

    test('one that cannot be kept still zooms', () async {
      final zoom = TextZoom(keep: (_) async => throw StateError('full'))
        ..zoomIn();
      await pumpEventQueue();
      expect(zoom.value, 1.15);
    });
  });

  group('drawn', () {
    late TextZoom zoom;
    setUp(() => zoom = TextZoom(keep: (_) async {}));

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
