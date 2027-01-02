import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/utils/second_click.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/second_click_area.dart';

import '../support/mac_layout_variant.dart';
import 'support/mac_guidelines.dart';
import 'support/painted_color.dart';

/// What the form rows are on the Mac alone, by the colours they are painted in
/// and by what a screen reader is told: under the pointer, with the keys, and
/// while the small window they opened stands beside them.
void main() {
  void nothing() {}

  const away = Offset(1000, 700);
  late final popover = find.bySemanticsIdentifier(SemanticsIds.popover);

  Future<void> pump(
    WidgetTester tester,
    List<Widget> rows, {
    bool isDark = false,
    double zoom = 1,
    bool isMac = true,
  }) async {
    if (isMac) useMacLayout(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: isDark ? AppTheme.dark() : AppTheme.light(),
        navigatorObservers: [SecondClickArea.routes],
        builder: (context, child) => SecondClickArea(
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: zoom,
            maxScaleFactor: zoom,
            child: child!,
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: Theme.of(context).colorScheme.pageGround,
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                child: FormRowGroup(trailingGap: false, children: rows),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder row(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is FormDividedRow),
  );

  /// A point of a row with no text or glyph at it, inside of its focus line.
  Offset groundOf(WidgetTester tester, String label) =>
      tester.getRect(row(label)).centerLeft + const Offset(8, 0);

  Future<void> click(WidgetTester tester, Finder target) async {
    await tester.tap(target, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
  }

  Color over(Color ground, Color tint, double alpha) =>
      Color.alphaBlend(tint.withValues(alpha: alpha), ground);

  /// As near as a colour of whole steps comes to one blended from two.
  Matcher isColor(Color expected) => predicate<Color>(
    (color) => [
      color.r - expected.r,
      color.g - expected.g,
      color.b - expected.b,
    ].every((difference) => difference.abs() * 255 <= 1.01),
    'about $expected',
  );

  group('a row that opened a small window', () {
    Widget sheet(String name, {String? next}) => Builder(
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Done $name'),
          ),
          if (next != null)
            FormPickerRow(
              label: 'next',
              onOpen: (anchor) => showFormSheet<void>(
                anchor,
                kind: FormSheetKind.subSheet,
                anchor: anchor,
                builder: (_) => sheet(next),
              ),
            ),
        ],
      ),
    );

    void open(BuildContext anchor) => showFormSheet<void>(
      anchor,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      builder: (_) => sheet('one', next: 'two'),
    );

    final openers = <String, Widget>{
      'a picker row': FormPickerRow(label: 'Date', value: 'Fri', onOpen: open),
      'a picker row with a button at its end': FormPickerRow(
        label: 'Date',
        value: 'Fri',
        onOpen: open,
        trailingButton: FormTrailingButton(
          icon: Icons.close_rounded,
          tooltip: 'Clear',
          onPressed: nothing,
        ),
      ),
      'a picker row with a switch': FormPickerSwitchRow(
        glyph: Icons.repeat_rounded,
        label: 'Date',
        caption: 'Fri',
        value: true,
        onOpen: open,
        onChanged: (_) {},
      ),
      'an action row': FormActionRow(
        glyph: Icons.add_rounded,
        label: 'Date',
        onOpen: open,
      ),
    };
    final ways = <String, Future<void> Function(WidgetTester)>{
      'Done': (tester) => click(tester, find.text('Done one')),
      'Esc': (tester) async {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        // Takes the pointer off the row, which has a tint for that too.
        await tester.tapAt(away, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
      },
      'a click outside': (tester) async {
        await tester.tapAt(away, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
      },
    };

    for (final MapEntry(key: name, value: opener) in openers.entries) {
      for (final MapEntry(key: way, value: close) in ways.entries) {
        testWidgets('$name is tinted until it closes by $way', (tester) async {
          await pump(tester, [
            opener,
            FormPickerRow(label: 'Repeat', onOpen: open),
          ]);
          final scheme = AppTheme.light().colorScheme;
          // From one end of the row to the other, and no further.
          final ends = [
            tester.getRect(row('Date').last).centerLeft + const Offset(8, 0),
            tester.getRect(row('Date').last).centerRight - const Offset(3, 0),
          ];
          final other = groundOf(tester, 'Repeat');
          for (final end in ends) {
            expect(await paintedColor(tester, end), isColor(scheme.rowGroup));
          }

          await click(tester, find.text('Date'));
          expect(popover, findsOneWidget);
          final tinted = over(scheme.rowGroup, scheme.onSurface, 0.08);
          for (final end in ends) {
            expect(await paintedColor(tester, end), isColor(tinted));
          }
          expect(await paintedColor(tester, other), isColor(scheme.rowGroup));

          await close(tester);
          expect(popover, findsNothing);
          for (final end in ends) {
            expect(await paintedColor(tester, end), isColor(scheme.rowGroup));
          }
        });
      }
    }

    testWidgets('is tinted under a second step too, and back on the first', (
      tester,
    ) async {
      await pump(tester, [openers['a picker row']!], isDark: true);
      final scheme = AppTheme.dark().colorScheme;
      final tinted = over(scheme.rowGroup, scheme.onSurface, 0.08);
      final at = groundOf(tester, 'Date');
      await click(tester, find.text('Date'));
      expect(await paintedColor(tester, at), isColor(tinted));
      await click(tester, find.text('next'));
      expect(find.text('Done two'), findsOneWidget);
      expect(await paintedColor(tester, at), isColor(tinted));
      await click(tester, find.text('Done two'));
      expect(find.text('Done one'), findsOneWidget);
      expect(await paintedColor(tester, at), isColor(tinted));
      // Or the click would be the second of a pair with the last one.
      await tester.pump(SecondClick.timeout * 2);
      await click(tester, find.text('Done one'));
      expect(popover, findsNothing);
      expect(await paintedColor(tester, at), isColor(scheme.rowGroup));
    });
  });

  /// One of each row with a well of its own.
  final wells = <String, Widget>{
    'a picker row': FormPickerRow(label: 'Row', onTap: nothing),
    'a switch row': FormSwitchRow(
      label: 'Row',
      value: false,
      onChanged: (_) {},
    ),
    'a radio row': FormRadioRow(label: 'Row', selected: false, onTap: nothing),
    'a check row': FormCheckRow(
      label: 'Row',
      checked: false,
      onChanged: (_) {},
    ),
    'an action row': FormActionRow(
      glyph: Icons.add_rounded,
      label: 'Row',
      onTap: nothing,
    ),
    'a disclosure row': FormActionRow.disclosure(
      glyph: Icons.expand_more_rounded,
      label: 'Row',
      onTap: nothing,
    ),
    'a meter row': FormMeterRow(label: 'Row', onTap: nothing),
    'a hero row': FormHeroRow(
      glyph: Icons.alarm_rounded,
      value: 'Row',
      caption: 'Tomorrow',
      tooltip: 'Pick a time',
      onTap: nothing,
    ),
  };

  for (final MapEntry(key: name, value: well) in wells.entries) {
    testWidgets('$name with the keys has its line and no fill under it', (
      tester,
    ) async {
      for (final isDark in [false, true]) {
        await pump(tester, [well], isDark: isDark);
        final scheme =
            (isDark ? AppTheme.dark() : AppTheme.light()).colorScheme;
        final rect = tester.getRect(row('Row'));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(
          await paintedColor(tester, rect.centerLeft + const Offset(1, 0)),
          isColor(scheme.primary),
        );
        expect(
          await paintedColor(tester, rect.centerLeft + const Offset(8, 0)),
          isColor(scheme.rowGroup),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('$name under the pointer stands off the sheet in both themes', (
      tester,
    ) async {
      for (final isDark in [false, true]) {
        await pump(tester, [well], isDark: isDark);
        final scheme =
            (isDark ? AppTheme.dark() : AppTheme.light()).colorScheme;
        final at = groundOf(tester, 'Row');
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(900, 700));
        await mouse.moveTo(at);
        await tester.pumpAndSettle();
        expect(
          await paintedColor(tester, at),
          isColor(
            over(scheme.rowGroup, scheme.onSurface, isDark ? 0.04 : 0.08),
          ),
        );
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }

  group('a screen reader', () {
    SemanticsData read(WidgetTester tester, String label) =>
        tester.getSemantics(find.text(label)).getSemanticsData();

    final rows = [
      FormPickerRow(label: 'Date', onOpen: (_) {}),
      FormPickerRow(label: 'Category', onTap: nothing),
      const FormPickerRow(label: 'Next', value: 'Oct 2', showChevron: false),
      FormPickerRow(label: 'Off', onTap: nothing, enabled: false),
      FormPickerRow(label: 'Heading', headingLevel: 3, onTap: nothing),
      FormPickerSwitchRow(
        glyph: Icons.repeat_rounded,
        label: 'Built in',
        caption: 'Shared',
        value: true,
        onChanged: (_) {},
      ),
    ];

    testWidgets('is told that a row that opens something is a button, and of '
        'no other', (tester) async {
      await pump(tester, rows);
      expect(read(tester, 'Date').flagsCollection.isButton, isTrue);
      expect(read(tester, 'Category').flagsCollection.isButton, isTrue);
      expect(read(tester, 'Next').flagsCollection.isButton, isFalse);
      expect(read(tester, 'Off').flagsCollection.isButton, isFalse);
      // A role stands in the place of another on the Mac: a button is read as
      // neither a heading nor a switch.
      expect(read(tester, 'Heading').flagsCollection.isButton, isFalse);
      expect(read(tester, 'Heading').flagsCollection.isHeader, isTrue);
      expect(read(tester, 'Built in').flagsCollection.isButton, isFalse);
    });

    testWidgets('is told what it was on the phone', (tester) async {
      await pump(tester, rows, isMac: false);
      for (final label in ['Date', 'Category', 'Next', 'Off', 'Built in']) {
        expect(
          read(tester, label).flagsCollection.isButton,
          isFalse,
          reason: label,
        );
      }
    });
  });

  for (final zoom in [1.0, 2.0]) {
    for (final isDark in [false, true]) {
      testWidgets(
        'a group meets the guidelines of labels, targets and contrast '
        'at $zoom, ${isDark ? 'dark' : 'light'}',
        (tester) async {
          await pump(
            tester,
            [
              for (final (i, well) in wells.values.indexed)
                if (i < 5) well,
              FormPickerRow(
                glyph: Icons.event_rounded,
                label: 'Date',
                value: 'Friday',
                onOpen: (_) {},
                trailingButton: FormTrailingButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Clear',
                  onPressed: nothing,
                ),
              ),
            ],
            zoom: zoom,
            isDark: isDark,
          );
          await expectMacGuidelines(tester);
        },
      );
    }
  }
}
