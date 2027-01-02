import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../support/mac_layout_variant.dart';
import 'support/shell_harness.dart';

/// The Mac's focus line, on every kind of control that draws one: there once
/// the keyboard has moved the focus to it, not after a click, and never on the
/// phone.
void main() {
  void nothing() {}

  Future<void> pump(WidgetTester tester, Widget child, {ThemeData? theme}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: theme ?? AppTheme.light(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 400, child: child),
            ),
          ),
        ),
      );

  bool isLine(BorderSide side, Color color) =>
      side.width == ShellMetrics.focusRingWidth &&
      side.color == color &&
      side.strokeAlign == BorderSide.strokeAlignInside;

  /// Every focus line drawn, by the box it is drawn in and its corners: the
  /// foreground of a control's box, or the outline of a button's.
  List<(Rect, BorderRadiusGeometry?)> lines(WidgetTester tester) {
    final lines = <(Rect, BorderRadiusGeometry?)>[];
    for (final element in find.byType(DecoratedBox).evaluate()) {
      final box = element.widget as DecoratedBox;
      final color = Theme.of(element).colorScheme.primary;
      if (box case DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(:final top, isUniform: true),
          :final borderRadius,
        ),
      ) when isLine(top, color)) {
        lines.add((tester.getRect(find.byWidget(box)), borderRadius));
      }
    }
    for (final element in find.byType(Material).evaluate()) {
      final material = element.widget as Material;
      final color = Theme.of(element).colorScheme.primary;
      if (material.shape case OutlinedBorder(
        :final side,
      ) when isLine(side, color)) {
        lines.add((
          tester.getRect(find.byWidget(material)),
          switch (material.shape) {
            RoundedRectangleBorder(:final borderRadius) => borderRadius,
            _ => null,
          },
        ));
      }
    }
    return lines;
  }

  Future<void> tab(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }

  bool hasFocus(Finder control) => find
      .descendant(
        of: control,
        matching: find.byElementPredicate(
          (element) => element == FocusManager.instance.primaryFocus?.context,
        ),
      )
      .evaluate()
      .isNotEmpty;

  Future<void> tabTo(WidgetTester tester, Finder control) async {
    for (var i = 0; i < 40 && !hasFocus(control); i++) {
      await tab(tester);
    }
    expect(hasFocus(control), isTrue);
  }

  Widget contentRow({required bool isFlat}) => ContentRowShell(
    position: RowGroupPosition.single,
    isFlat: isFlat,
    child: InkWell(
      onTap: nothing,
      child: const SizedBox(height: 48, width: double.infinity),
    ),
  );

  Widget inGroup(Widget row) =>
      FormRowGroup(trailingGap: false, children: [row]);

  const card = BorderRadius.all(Radius.circular(10));
  final controls = <String, (Widget Function(), BorderRadius?)>{
    'an icon button': (
      () => Align(
        alignment: Alignment.topLeft,
        child: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: nothing,
        ),
      ),
      BorderRadius.circular(6),
    ),
    // A stadium, which has no radius to name.
    'a text button': (
      () => Align(
        alignment: Alignment.topLeft,
        child: TextButton(onPressed: nothing, child: const Text('Cancel')),
      ),
      null,
    ),
    'a flat content row': (
      () => contentRow(isFlat: true),
      BorderRadius.circular(8),
    ),
    'a carded content row': (() => contentRow(isFlat: false), card),
    'a picker row': (
      () => inGroup(
        FormPickerRow(
          glyph: Icons.repeat_rounded,
          label: 'Repeat',
          value: 'Never',
          onTap: nothing,
        ),
      ),
      card,
    ),
    'a switch row': (
      () => inGroup(
        FormSwitchRow(label: 'All day', value: false, onChanged: (_) {}),
      ),
      card,
    ),
    'a radio row': (
      () => inGroup(
        FormRadioRow(label: 'Weekly', selected: false, onTap: nothing),
      ),
      card,
    ),
    'a check row': (
      () => inGroup(
        FormCheckRow(label: 'Gym', checked: false, onChanged: (_) {}),
      ),
      card,
    ),
    'an action row': (
      () => inGroup(
        FormActionRow(
          glyph: Icons.add_rounded,
          label: 'Add alert',
          onTap: nothing,
        ),
      ),
      card,
    ),
    'a disclosure row': (
      () => inGroup(
        FormActionRow.disclosure(
          glyph: Icons.expand_more_rounded,
          label: '2 more',
          onTap: nothing,
        ),
      ),
      card,
    ),
    'a meter row': (
      () => inGroup(FormMeterRow(label: 'Gym', onTap: nothing)),
      card,
    ),
    'a hero row': (
      () => inGroup(
        FormHeroRow(
          glyph: Icons.alarm_rounded,
          value: '07:00',
          caption: 'Tomorrow',
          tooltip: 'Pick a time',
          onTap: nothing,
        ),
      ),
      card,
    ),
    'a chip': (
      () => Align(
        alignment: Alignment.topLeft,
        child: FormChip(label: 'Tonight', selected: false, onTap: nothing),
      ),
      BorderRadius.circular(FormMetrics.chipRadius),
    ),
  };

  for (final MapEntry(key: name, value: (build, radius)) in controls.entries) {
    group(name, () {
      testWidgets('has the line in its own shape, and does not move, once Tab '
          'has reached it', (tester) async {
        useMacLayout(tester);
        for (final theme in [AppTheme.light(), AppTheme.dark()]) {
          await tester.pumpWidget(const SizedBox.shrink());
          await pump(tester, build(), theme: theme);
          final well = find.byType(InkWell).first;
          final before = tester.getRect(well);
          expect(lines(tester), isEmpty);

          await tab(tester);
          final (rect, corners) = lines(tester).single;
          expect(rect, before);
          if (radius != null) expect(corners, radius);
          expect(tester.getRect(well), before);
        }
      });

      testWidgets('has none after a click', (tester) async {
        useMacLayout(tester);
        await pump(tester, build());
        await tester.tap(
          find.byType(InkWell).first,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(lines(tester), isEmpty);
      });

      testWidgets('has none on the phone, focused or not', (tester) async {
        await pump(tester, build());
        await tab(tester);
        expect(hasFocus(find.byType(Scaffold)), isTrue);
        expect(lines(tester), isEmpty);
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Focus && widget.focusNode?.debugLabel == 'FocusRing',
          ),
          findsNothing,
        );
      });
    });
  }

  testWidgets('leaves with the focus, and with the traditional highlight', (
    tester,
  ) async {
    useMacLayout(tester);
    await pump(
      tester,
      Column(children: [contentRow(isFlat: true), contentRow(isFlat: true)]),
    );
    await tab(tester);
    final first = lines(tester).single;
    await tab(tester);
    expect(lines(tester).single, isNot(first));

    // A finger's tap, which the highlight mode follows.
    await tester.tapAt(const Offset(600, 500));
    await tester.pumpAndSettle();
    expect(lines(tester), isEmpty);
  });

  testWidgets('is a control\'s own: not the row\'s for a switch in it, nor for '
      'a button beside it', (tester) async {
    useMacLayout(tester);
    await pump(
      tester,
      Column(
        children: [
          inGroup(
            FormSwitchRow(label: 'All day', value: true, onChanged: (_) {}),
          ),
          ContentRowShell(
            position: RowGroupPosition.single,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: nothing,
                    child: const SizedBox(height: 48),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert_rounded),
                  onPressed: nothing,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    await tabTo(tester, find.byType(Switch));
    expect(lines(tester), isEmpty);

    await tabTo(tester, find.byType(IconButton));
    expect(lines(tester).single.$1.size, const Size.square(28));
  });

  /// Two buttons and a well of 48 in a box of 400 by 100, the line round it.
  Widget several({bool within = false, bool fillsOnly = false}) => FocusRing(
    within: within,
    fillsOnly: fillsOnly,
    child: SizedBox(
      height: 100,
      child: Row(
        children: [
          TextButton(onPressed: nothing, child: const Text('One')),
          TextButton(onPressed: nothing, child: const Text('Two')),
          InkWell(onTap: nothing, child: const SizedBox.square(dimension: 48)),
        ],
      ),
    ),
  );

  testWidgets('within, is round the whole while any part has the focus', (
    tester,
  ) async {
    useMacLayout(tester);
    await pump(tester, several(within: true));
    const whole = Rect.fromLTWH(0, 0, 400, 100);
    bool isRoundIt() => lines(tester).any((line) => line.$1 == whole);
    expect(isRoundIt(), isFalse);
    for (var i = 0; i < 3; i++) {
      await tab(tester);
      expect(isRoundIt(), isTrue, reason: '$i');
    }
    await tester.tapAt(const Offset(600, 500));
    await tester.pumpAndSettle();
    expect(isRoundIt(), isFalse);
  });

  testWidgets('for what fills it alone, is not there for a part', (
    tester,
  ) async {
    useMacLayout(tester);
    for (final (fillsOnly, count) in [(true, 0), (false, 1)]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, several(fillsOnly: fillsOnly));
      await tabTo(tester, find.byType(InkWell).last);
      expect(lines(tester), hasLength(count));
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(
      tester,
      FocusRing(
        fillsOnly: true,
        child: InkWell(onTap: nothing, child: const SizedBox(height: 48)),
      ),
    );
    await tab(tester);
    expect(lines(tester).single.$1, const Rect.fromLTWH(0, 0, 400, 48));
  });

  testWidgets('is there through an ExcludeFocus that lets the keys by', (
    tester,
  ) async {
    useMacLayout(tester);
    for (final isHeld in [true, false]) {
      await pump(
        tester,
        FocusRing(
          child: ExcludeFocus(
            excluding: isHeld,
            child: InkWell(onTap: nothing, child: const SizedBox(height: 48)),
          ),
        ),
      );
      await tab(tester);
      expect(lines(tester), hasLength(isHeld ? 0 : 1));
    }
  });

  testWidgets('follows the corners of a row\'s place in its group', (
    tester,
  ) async {
    useMacLayout(tester);
    Widget row(int i) => FormPickerRow(
      key: ValueKey(i),
      glyph: Icons.repeat_rounded,
      label: 'Row $i',
      onTap: nothing,
    );
    final radius = Radius.circular(RowMetrics.groupRadius);
    final corners = [
      BorderRadius.vertical(top: radius),
      BorderRadius.zero,
      BorderRadius.vertical(bottom: radius),
    ];
    for (final rows in <Widget>[
      FormRowGroup(children: [for (var i = 0; i < 3; i++) row(i)]),
      Column(
        children: [
          for (var i = 0; i < 3; i++)
            FormRowShell(first: i == 0, last: i == 2, child: row(i)),
        ],
      ),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, rows);
      for (final expected in corners) {
        await tab(tester);
        expect(lines(tester).single.$2, expected);
      }
    }
  });

  testWidgets('a row keeps its state as the group grows before it', (
    tester,
  ) async {
    useMacLayout(tester);
    Widget row(String name) => FormPickerRow(
      key: ValueKey(name),
      glyph: Icons.repeat_rounded,
      label: name,
      onTap: nothing,
    );
    await pump(tester, FormRowGroup(children: [row('a')]));
    await tab(tester);
    await pump(tester, FormRowGroup(children: [row('b'), row('a')]));
    await tester.pumpAndSettle();

    expect(hasFocus(find.byKey(const ValueKey('a'))), isTrue);
    expect(
      lines(tester).single.$2,
      BorderRadius.vertical(bottom: Radius.circular(RowMetrics.groupRadius)),
    );
  });

  testWidgets('an icon button tints its square in the glyph\'s colour', (
    tester,
  ) async {
    useMacLayout(tester);
    const glyph = Color(0xFF123456);
    await pump(
      tester,
      IconButton(
        color: glyph,
        icon: const Icon(Icons.close_rounded),
        onPressed: nothing,
      ),
    );
    final well = tester.widget<InkWell>(find.byType(InkWell));
    expect(
      (well.customBorder! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(6),
    );
    for (final (state, alpha) in [
      (WidgetState.hovered, 0.08),
      (WidgetState.focused, 0.1),
      (WidgetState.pressed, 0.1),
    ]) {
      final tint = well.overlayColor!.resolve({state})!;
      expect(tint.a, closeTo(alpha, 0.005), reason: '$state');
      expect(tint.withValues(alpha: 1), glyph, reason: '$state');
    }
  });

  testWidgets('a sidebar row has it by Tab, and not after a click', (
    tester,
  ) async {
    await ShellHarness().pump(tester);
    final row = find.bySemanticsIdentifier(SemanticsIds.sidebarRoot);
    await tester.tap(row, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(lines(tester), isEmpty);

    await tabTo(tester, row);
    final (rect, corners) = lines(tester).single;
    expect(rect, tester.getRect(row));
    expect(corners, BorderRadius.circular(ShellMetrics.sidebarRowRadius));
  });

  testWidgets('the way back has it by Tab, and not after a click', (
    tester,
  ) async {
    final shell = ShellHarness();
    final back = find.bySemanticsIdentifier(SemanticsIds.shellDetailBack);
    Future<void> cover() async {
      shell.cover(const Scaffold(appBar: UnifiedAppBar(title: Text('over'))));
      await tester.pumpAndSettle();
    }

    await shell.pump(tester);
    unawaited(shell.open(calendarPlace));
    await cover();
    await tabTo(tester, back);
    final (rect, corners) = lines(tester).single;
    expect(rect, tester.getRect(back));
    expect(corners, BorderRadius.circular(ShellMetrics.backRadius));

    await tester.tap(back, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await cover();
    expect(lines(tester), isEmpty);
  });
}
