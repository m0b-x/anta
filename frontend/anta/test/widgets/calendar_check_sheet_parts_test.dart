import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/row_metrics.dart';
import 'package:anta/widgets/calendar_check_sheet_parts.dart';
import 'package:anta/widgets/form_rows.dart';

/// The checks' sizer (`sheets.md` §1): a row laid out over every value it
/// can show, so a choice never moves what lies below it. And the keyboard
/// reveal's guards, one by one.
void main() {
  const short = 'Total';
  const long = 'Times at least, a value that takes a second line';

  FormPickerRow row(String value, {VoidCallback? onTap, String? id}) =>
      FormPickerRow(
        glyph: Icons.functions_rounded,
        label: 'Use',
        value: value,
        identifier: id,
        onTap: onTap,
      );

  Future<void> pump(WidgetTester tester, Widget child) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            child: FormRowGroup(
              children: [
                child,
                FormPickerRow(label: 'Next', value: 'below', onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );
  }

  CheckSizedRow sized(String value, VoidCallback onTap) => CheckSizedRow(
    dividerIndent: FormMetrics.dividerIndentGlyph,
    candidates: [row(short), row(long)],
    child: row(value, onTap: onTap, id: 'live'),
  );

  testWidgets('the row is as tall as its tallest value, whichever it shows', (
    tester,
  ) async {
    await pump(tester, row(short, onTap: () {}));
    final alone = tester.getSize(find.byType(FormPickerRow).first).height;
    await pump(tester, row(long, onTap: () {}));
    final tallest = tester.getSize(find.byType(FormPickerRow).first).height;
    expect(tallest, greaterThan(alone), reason: 'the long value wraps');

    await pump(tester, sized(short, () {}));
    final below = tester.getRect(find.text('below'));
    expect(tester.getSize(find.byType(CheckSizedRow)).height, tallest);
    await pump(tester, sized(long, () {}));
    expect(tester.getSize(find.byType(CheckSizedRow)).height, tallest);
    expect(tester.getRect(find.text('below')), below);
  });

  testWidgets('only the live row is drawn, announced and tapped', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pump(tester, sized(short, () => taps++));

    for (final value in [short, long]) {
      final candidate = find.descendant(
        of: find.byType(Opacity),
        matching: find.text(value),
      );
      expect(candidate, findsOneWidget, reason: value);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: candidate, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 0);
    }
    expect(find.bySemanticsLabel(RegExp(long)), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Use')), findsOneWidget);

    await tester.tap(find.bySemanticsIdentifier('live'));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('the group draws the live row\'s hairline indent', (
    tester,
  ) async {
    await pump(tester, sized(short, () {}));
    expect(
      tester.widget<Divider>(find.byType(Divider)).indent,
      FormMetrics.dividerIndentGlyph,
    );
    expect(
      FormRowGroup.indentOf(
        const CheckSizedRow(
          dividerIndent: FormMetrics.dividerIndentPlain,
          candidates: [],
          child: SizedBox(),
        ),
      ),
      FormMetrics.dividerIndentPlain,
    );
  });

  // Each case removes one of the three things the reveal's frame reads, the
  // other two alive, so each guard is the one that holds (BY).
  group('the keyboard reveal', () {
    const keyboard = 300.0;
    const screen = Size(800, 600);
    final box = GlobalKey();
    late BuildContext outer;
    BuildContext? inner;

    // A 40 dp box whose bottom, at 540, is under the keyboard's top at 300,
    // inside a scroll view — or, with [scrolls] off, the same box in a bare
    // column. [inner] is a context of the content's own.
    Widget harness(
      CheckKeyboardReveal reveal, {
      bool withBox = true,
      bool scrolls = true,
      bool withInner = true,
    }) {
      final content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 500),
          if (withBox)
            KeyedSubtree(
              key: box,
              child: const SizedBox(width: 100, height: 40),
            ),
          if (withInner)
            Builder(
              builder: (context) {
                inner = context;
                return const SizedBox(height: 1);
              },
            ),
        ],
      );
      return Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(
            size: screen,
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: Builder(
            builder: (context) {
              outer = context;
              return scrolls
                  ? SingleChildScrollView(
                      controller: reveal.controller,
                      padding: const EdgeInsets.only(bottom: keyboard),
                      child: content,
                    )
                  : content;
            },
          ),
        ),
      );
    }

    testWidgets('with all three alive, the box\'s bottom meets the '
        'keyboard\'s top', (tester) async {
      final reveal = CheckKeyboardReveal();
      await tester.pumpWidget(harness(reveal));
      reveal.afterFrame(outer, box);
      await tester.pumpAndSettle();
      expect(reveal.controller.offset, 540 - (screen.height - keyboard));
      expect(tester.getRect(find.byKey(box)).bottom, screen.height - keyboard);
      await tester.pumpWidget(const SizedBox.shrink());
      reveal.dispose();
    });

    testWidgets('a box gone from the tree in the reveal\'s frame — a row '
        'built in one mode only — scrolls nothing and throws nothing', (
      tester,
    ) async {
      final reveal = CheckKeyboardReveal();
      await tester.pumpWidget(harness(reveal));
      reveal.afterFrame(outer, box);
      await tester.pumpWidget(harness(reveal, withBox: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reveal.controller.offset, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      reveal.dispose();
    });

    testWidgets('a controller whose scroll view is gone in the reveal\'s '
        'frame, the box and the context alive, throws nothing', (tester) async {
      final reveal = CheckKeyboardReveal();
      await tester.pumpWidget(harness(reveal));
      reveal.afterFrame(outer, box);
      await tester.pumpWidget(harness(reveal, scrolls: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reveal.controller.hasClients, isFalse);
      expect(find.byKey(box), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      reveal.dispose();
    });

    testWidgets('a context gone in the reveal\'s frame, the scroll view and '
        'the box alive, scrolls nothing and throws nothing', (tester) async {
      final reveal = CheckKeyboardReveal();
      await tester.pumpWidget(harness(reveal));
      reveal.afterFrame(inner!, box);
      await tester.pumpWidget(harness(reveal, withInner: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reveal.controller.hasClients, isTrue);
      expect(reveal.controller.offset, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      reveal.dispose();
    });
  });
}
