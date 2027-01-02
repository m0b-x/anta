import 'dart:ui' show CheckedState, PointerDeviceKind, SemanticsRole, Tristate;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_reorder.dart';
import 'package:anta/widgets/value_change_highlight.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// The grouped-row primitives every calendar sheet is built from. These pin
/// the contract the `calendar-ui` skill states: an `identifier` lands on the
/// row's own node together with its label and its tap, a two-target row keeps
/// its trailing button as a second node, a chip's tap target is padded to
/// 48 dp, and a disabled row is drawn at the disabled opacity without ink.
void main() {
  group('formMenuPosition and the keyboard (U1.6)', () {
    testWidgets('a menu that fits the screen but not above the keyboard '
        'opens above its anchor, and below again once it closes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final anchorKey = GlobalKey();
      // A Scaffold that resizes for the keyboard strips the inset from its
      // body, where the anchor sits: the overlay is what still knows it.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 380),
                child: SizedBox(key: anchorKey, width: 48, height: 48),
              ),
            ),
          ),
        ),
      );
      double top() => formMenuPosition(
        anchorKey.currentContext!,
        const BoxConstraints.tightFor(width: 360, height: 780),
        menuHeight: 200,
      ).top;

      expect(top(), 428);

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      expect(top(), 180);

      tester.view.resetViewInsets();
      await tester.pump();
      expect(top(), 428);

      // The system bar counts the same way, and the taller of the two wins.
      tester.view.viewPadding = const FakeViewPadding(bottom: 160);
      await tester.pump();
      expect(top(), 180);
      tester.view.viewInsets = const FakeViewPadding(bottom: 100);
      await tester.pump();
      expect(top(), 180);
      tester.view.viewPadding = const FakeViewPadding(bottom: 100);
      await tester.pump();
      expect(top(), 428);
    });

    testWidgets('an open menu keeps the side its first layout chose while '
        'the keyboard closes, and is capped to the room beside its anchor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final anchorKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 380),
                child: SizedBox(key: anchorKey, width: 48, height: 48),
              ),
            ),
          ),
        ),
      );
      final side = FormMenuSide();
      double top() => formMenuPosition(
        anchorKey.currentContext!,
        const BoxConstraints.tightFor(width: 360, height: 780),
        menuHeight: 200,
        side: side,
      ).top;

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      expect(top(), 180);
      // Above the anchor, less the route's 8 dp margin; below it the
      // keyboard leaves 780 - 320 - 428 - 8.
      expect(formMenuMaxHeight(anchorKey.currentContext!), 372);

      tester.view.resetViewInsets();
      await tester.pump();
      expect(top(), 180);
    });
  });

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: FormRowGroup(children: [child])),
  );

  group('picker row with a switch', () {
    Widget row({
      bool value = true,
      VoidCallback? onTap,
      ValueChanged<bool>? onChanged,
      bool dimOff = false,
    }) => host(
      FormPickerSwitchRow(
        glyph: Icons.summarize_rounded,
        label: 'Birthdays',
        caption: 'Monthly on the 1st, 09:00',
        value: value,
        dimOff: dimOff,
        identifier: 'row',
        switchIdentifier: 'row-switch',
        onTap: onTap ?? () {},
        onChanged: onChanged,
      ),
    );

    testWidgets('the row and its switch are two targets, two nodes', (
      tester,
    ) async {
      var taps = 0;
      bool? switched;
      await tester.pumpWidget(
        row(onTap: () => taps++, onChanged: (value) => switched = value),
      );

      await tester.tap(find.bySemanticsIdentifier('row'));
      expect(taps, 1);
      expect(switched, isNull);

      await tester.tap(find.bySemanticsIdentifier('row-switch'));
      expect(switched, isFalse);
      expect(taps, 1);
      // The switch is named for what it switches.
      expect(
        find.ancestor(
          of: find.byType(Switch),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.label == 'Birthdays',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('off and dimOff dims the text, never the switch; on is full', (
      tester,
    ) async {
      Finder dimmed() => find.byWidgetPredicate(
        (widget) =>
            widget is Opacity &&
            widget.opacity == FormMetrics.switchedOffOpacity,
      );
      await tester.pumpWidget(row(value: false, dimOff: true));
      expect(
        find.descendant(of: dimmed(), matching: find.text('Birthdays')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dimmed(), matching: find.byType(Switch)),
        findsNothing,
      );

      await tester.pumpWidget(row(value: true, dimOff: true));
      expect(dimmed(), findsNothing);
      await tester.pumpWidget(row(value: false));
      expect(dimmed(), findsNothing);
    });

    testWidgets('a null onChanged disables the switch alone', (tester) async {
      var taps = 0;
      await tester.pumpWidget(row(onTap: () => taps++));

      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      await tester.tap(find.bySemanticsIdentifier('row'));
      expect(taps, 1);
    });
  });

  group('trailing button', () {
    Color glyphColor(WidgetTester tester) => tester
        .widget<RichText>(
          find.descendant(
            of: find.byType(Icon),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!
        .color!;

    testWidgets('disabledColor paints the disabled glyph; without it the '
        'theme\'s disabled grey stays', (tester) async {
      const ink = Color(0xFF123456);
      final dim = ink.withValues(alpha: FormMetrics.disabledOpacity);
      // A fresh button per state: a rebuilt one animates its glyph's colour
      // from the old state (the button's AnimatedTheme).
      Widget button({VoidCallback? onPressed, Color? disabledColor}) => host(
        FormTrailingButton(
          key: UniqueKey(),
          icon: Icons.skip_next_rounded,
          tooltip: 'Skip',
          color: ink,
          disabledColor: disabledColor,
          onPressed: onPressed,
        ),
      );

      await tester.pumpWidget(button(disabledColor: dim));
      expect(glyphColor(tester), isSameColorAs(dim));

      await tester.pumpWidget(button(disabledColor: dim, onPressed: () {}));
      expect(glyphColor(tester), isSameColorAs(ink));

      await tester.pumpWidget(button());
      final onSurface = Theme.of(
        tester.element(find.byType(Icon)),
      ).colorScheme.onSurface;
      expect(
        glyphColor(tester),
        isSameColorAs(onSurface.withValues(alpha: 0.38)),
      );
    });

    testWidgets('width narrows the target and never its 48 dp height', (
      tester,
    ) async {
      Widget button({double? width}) => host(
        Align(
          alignment: Alignment.topLeft,
          child: width == null
              ? FormTrailingButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  onPressed: () {},
                )
              : FormTrailingButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  width: width,
                  onPressed: () {},
                ),
        ),
      );

      await tester.pumpWidget(button());
      expect(
        tester.getSize(find.byType(FormTrailingButton)),
        Size.square(FormMetrics.trailingButtonSize),
      );

      await tester.pumpWidget(button(width: 40));
      expect(
        tester.getSize(find.byType(FormTrailingButton)),
        Size(40, FormMetrics.trailingButtonSize),
      );
      expect(
        tester.getSize(find.byType(Icon)),
        Size.square(FormMetrics.trailingIconSize),
      );
    });
  });

  testWidgets('on the Mac a picker row that a pick gives a button, and takes its '
      'id from, keeps its well and the keys on it', (tester) async {
    Future<FocusNode> pump({required bool isSet}) async {
      await tester.pumpWidget(
        host(
          FormPickerRow(
            label: 'Ends',
            value: isSet ? '10:00' : 'No end time',
            identifier: isSet ? null : 'ends',
            onTap: () {},
            trailingButton: isSet
                ? FormTrailingButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Remove',
                    onPressed: () {},
                  )
                : null,
          ),
        ),
      );
      return Focus.of(tester.element(find.text('Ends')));
    }

    final well = (await pump(isSet: false))..requestFocus();
    await tester.pump();
    for (final isSet in [true, false]) {
      expect(await pump(isSet: isSet), same(well));
      expect(well.hasPrimaryFocus, isTrue);
    }
  }, variant: const MacLayoutVariant());

  group('identifiers', () {
    testWidgets('a picker row merges the id, the label and the tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          FormPickerRow(
            glyph: Icons.label_outlined,
            label: 'Category',
            value: 'Strength',
            identifier: 'event-category',
            onTap: () => taps++,
          ),
        ),
      );
      expect(find.bySemanticsIdentifier('event-category'), findsOneWidget);
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier('event-category'),
          matching: find.text('Category'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsIdentifier('event-category'));
      expect(taps, 1);
    });

    testWidgets('a two-target row keeps its trailing button as its own node', (
      tester,
    ) async {
      var rowTaps = 0;
      var removes = 0;
      await tester.pumpWidget(
        host(
          FormPickerRow(
            glyph: Icons.event_outlined,
            label: 'Sep 30',
            identifier: 'event-date-row',
            onTap: () => rowTaps++,
            trailingButton: FormTrailingButton(
              icon: Icons.close_rounded,
              tooltip: 'Remove date',
              onPressed: () => removes++,
            ),
          ),
        ),
      );
      final row = tester.getSemantics(
        find.bySemanticsIdentifier('event-date-row'),
      );
      expect(row.label, isNot(contains('Remove date')));
      await tester.tap(find.byTooltip('Remove date'));
      expect(removes, 1);
      expect(rowTaps, 0);
      await tester.tap(find.bySemanticsIdentifier('event-date-row'));
      expect(rowTaps, 1);
    });

    testWidgets('a heading row is a header on the node with its id, label and '
        'tap; its trailing button is not', (tester) async {
      var rowTaps = 0;
      await tester.pumpWidget(
        host(
          FormPickerRow(
            label: 'Legs',
            labelWeight: FontWeight.w500,
            headingLevel: 2,
            identifier: 'section-row',
            showChevron: false,
            onTap: () => rowTaps++,
            trailingButton: FormTrailingButton(
              icon: Icons.more_vert_rounded,
              tooltip: 'Section actions',
              onPressed: () {},
            ),
          ),
        ),
      );
      final row = tester
          .getSemantics(find.bySemanticsIdentifier('section-row'))
          .getSemanticsData();
      expect(row.flagsCollection.isHeader, isTrue);
      expect(row.headingLevel, 2);
      expect(row.label, 'Legs');
      expect(row.hasAction(SemanticsAction.tap), isTrue);
      final menu = tester
          .getSemantics(find.byTooltip('Section actions'))
          .getSemanticsData();
      expect(menu.flagsCollection.isHeader, isFalse);
      await tester.tap(find.bySemanticsIdentifier('section-row'));
      expect(rowTaps, 1);

      await tester.pumpWidget(
        host(FormPickerRow(label: 'Legs', identifier: 'plain', onTap: () {})),
      );
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier('plain'))
            .getSemanticsData()
            .flagsCollection
            .isHeader,
        isFalse,
      );
    });

    testWidgets('a switch row is one node that toggles from the id', (
      tester,
    ) async {
      bool? received;
      await tester.pumpWidget(
        host(
          FormSwitchRow(
            glyph: Icons.schedule_outlined,
            label: 'All day',
            value: false,
            identifier: 'event-all-day',
            onChanged: (v) => received = v,
          ),
        ),
      );
      expect(find.bySemanticsIdentifier('event-all-day'), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier('event-all-day'));
      expect(received, isTrue);
    });

    testWidgets('an action row carries its id and its label', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          FormActionRow(
            glyph: Icons.delete_outline,
            label: 'Delete event',
            destructive: true,
            identifier: 'event-delete',
            onTap: () => taps++,
          ),
        ),
      );
      expect(find.bySemanticsIdentifier('event-delete'), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier('event-delete'));
      expect(taps, 1);
    });

    testWidgets('a menu row passes its id to the row it draws', (tester) async {
      await tester.pumpWidget(
        host(
          FormMenuRow<int>(
            glyph: Icons.flag_outlined,
            label: 'Priority',
            value: 'Normal',
            selected: 3,
            identifier: 'event-priority',
            menuWidth: 200,
            items: const [
              FormMenuItem(value: 1, label: 'Highest'),
              FormMenuItem(value: 3, label: 'Normal'),
            ],
            onSelected: (_) {},
          ),
        ),
      );
      expect(find.bySemanticsIdentifier('event-priority'), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier('event-priority'));
      await tester.pumpAndSettle();
      expect(find.text('Highest'), findsOneWidget);
    });

    testWidgets('a row without an identifier exposes no id node', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(FormPickerRow(label: 'Starts', value: '18:00', onTap: () {})),
      );
      expect(find.bySemanticsIdentifier('event-starts'), findsNothing);
      expect(find.text('Starts'), findsOneWidget);
    });
  });

  group('geometry', () {
    testWidgets('a chip is padded to the 48 dp tap target', (tester) async {
      await tester.pumpWidget(
        host(
          FormChipRow(
            chips: [
              FormChip(label: 'Count from 1', selected: true, onTap: () {}),
            ],
          ),
        ),
      );
      final size = tester.getSize(find.byType(FormChip));
      expect(size.height, FormMetrics.chipTapTarget);
    });

    testWidgets('a short chip takes its minimum width, its label centred; '
        'a long one is left alone', (tester) async {
      await tester.pumpWidget(
        host(
          FormChipRow(
            chips: [
              FormChip(
                label: '1Y',
                selected: false,
                onTap: () {},
                minWidth: 80,
              ),
              FormChip(
                label: 'Count from 1',
                selected: false,
                onTap: () {},
                minWidth: 80,
              ),
              FormChip(label: 'Count from 1', selected: false, onTap: () {}),
            ],
          ),
        ),
      );
      final short = tester.getRect(find.byType(FormChip).at(0));
      expect(short.width, 80);
      expect(tester.getCenter(find.text('1Y')).dx, short.center.dx);
      expect(
        tester.getSize(find.byType(FormChip).at(1)).width,
        tester.getSize(find.byType(FormChip).at(2)).width,
      );
    });

    testWidgets('a picker row is at least the row minimum', (tester) async {
      await tester.pumpWidget(
        host(FormPickerRow(label: 'Repeat', value: 'Weekly', onTap: () {})),
      );
      expect(
        tester.getSize(find.byType(FormPickerRow)).height,
        greaterThanOrEqualTo(FormMetrics.rowMinHeight),
      );
    });

    group('one line', () {
      const longLabel =
          'Wednesday, September 30, 2026 — a label far wider than its row';
      const longCaption =
          'Gym · Every week on Mon, Wed, Fri · 18:00–19:30 · a caption that '
          'would wrap';

      Future<double> heightOf(WidgetTester tester, Widget row) async {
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
              body: ListView(
                children: [
                  FormRowGroup(children: [row]),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        return tester.getSize(find.byType(row.runtimeType)).height;
      }

      testWidgets('a single-line picker row keeps a long label beside its '
          'value, one row high', (tester) async {
        final short = await heightOf(
          tester,
          const FormPickerRow(
            label: 'Today',
            value: '3 entries',
            onTap: null,
            showChevron: false,
            singleLine: true,
          ),
        );
        final long = await heightOf(
          tester,
          const FormPickerRow(
            label: longLabel,
            value: '31 entries · 2 missed',
            onTap: null,
            showChevron: false,
            singleLine: true,
          ),
        );
        expect(long, short);
        // The value stays on the label's line instead of dropping under it.
        expect(
          tester.getCenter(find.text('31 entries · 2 missed')).dy,
          moreOrLessEquals(tester.getCenter(find.text(longLabel)).dy),
        );

        final wrapped = await heightOf(
          tester,
          const FormPickerRow(
            label: longLabel,
            value: '31 entries · 2 missed',
            onTap: null,
            showChevron: false,
          ),
        );
        expect(wrapped, greaterThan(short), reason: 'the default still wraps');
      });

      testWidgets('valueSingleLine cuts a long value to one line in the room '
          'the label leaves, so the row keeps the height its templates give '
          'it — beside at 1.0, stacked at 2.0', (tester) async {
        const name = 'Weekday mornings at the gym before work with Maria';
        Future<double> heightAt(double scale, String value) async {
          addTearDown(tester.view.reset);
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = const Size(360, 780);
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: ListView(
                  children: [
                    FormRowGroup(
                      children: [
                        FormPickerRow(
                          glyph: Icons.bookmark_border_rounded,
                          label: 'Saved filter',
                          value: value,
                          valueSingleLine: true,
                          valueTemplates: const ['None'],
                          onTap: () {},
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          return tester.getSize(find.byType(FormPickerRow)).height;
        }

        final none = await heightAt(1.0, 'None');
        expect(await heightAt(1.0, name), none);
        final value = tester.renderObject<RenderParagraph>(find.text(name));
        expect(value.maxLines, 1);
        expect(value.didExceedMaxLines, isTrue);
        expect(
          tester
              .renderObject<RenderParagraph>(find.text('Saved filter'))
              .didExceedMaxLines,
          isFalse,
        );
        expect(
          tester.getCenter(find.text(name)).dy,
          moreOrLessEquals(tester.getCenter(find.text('Saved filter')).dy),
          reason: 'beside the label',
        );
        expect(
          tester.getTopRight(find.text(name)).dx,
          lessThan(tester.getTopRight(find.byType(FormChevron)).dx),
        );

        final stacked = await heightAt(2.0, 'None');
        expect(stacked, greaterThan(none), reason: 'None drops at 2.0');
        expect(await heightAt(2.0, name), stacked);
        expect(
          tester.renderObject<RenderParagraph>(find.text(name)).maxLines,
          1,
        );
      });

      testWidgets('labelMaxLines clamps a wrapping label with an ellipsis; '
          'without it the label wraps whole', (tester) async {
        const word = 'Körpergewichtsentwicklungsprotokollierungsheft';
        const label = '$word $word $word';
        final clamped = await heightOf(
          tester,
          const FormPickerRow(
            label: label,
            onTap: null,
            showChevron: false,
            labelMaxLines: 2,
          ),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        expect(paragraph.maxLines, 2);
        expect(paragraph.overflow, TextOverflow.ellipsis);
        expect(paragraph.didExceedMaxLines, isTrue);

        final whole = await heightOf(
          tester,
          const FormPickerRow(label: label, onTap: null, showChevron: false),
        );
        expect(whole, greaterThan(clamped));
        expect(
          tester.renderObject<RenderParagraph>(find.text(label)).maxLines,
          isNull,
        );
      });

      testWidgets('a single-line row with a leading widget keeps its title '
          'and a one-line caption to one line each', (tester) async {
        Widget row(String title, String caption) => FormPickerRow(
          leading: const EventAvatar(
            icon: Icons.fitness_center,
            color: Colors.blue,
          ),
          label: title,
          caption: caption,
          captionMaxLines: 1,
          singleLine: true,
          showChevron: false,
          onTap: () {},
        );
        final short = await heightOf(tester, row('Leg day', 'Gym'));
        final long = await heightOf(tester, row(longLabel, longCaption));
        expect(long, short);
      });

      testWidgets('a single-line section label keeps a long label and its '
          'count to one line', (tester) async {
        final short = await heightOf(
          tester,
          const FormSectionLabel(
            text: 'May',
            trailing: '3 entries',
            singleLine: true,
          ),
        );
        final long = await heightOf(
          tester,
          const FormSectionLabel(
            text: 'September 2026',
            trailing: '31 entries · 12 missed',
            singleLine: true,
          ),
        );
        expect(long, short);
      });
    });

    testWidgets('a picker row with a leading widget takes the title row '
        'shape, the title indent and stays one node', (tester) async {
      var taps = 0;
      final row = FormPickerRow(
        leading: const EventAvatar(
          icon: Icons.fitness_center,
          color: Colors.blue,
        ),
        label: 'Leg day',
        identifier: 'template-pick-t1',
        showChevron: false,
        onTap: () => taps++,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormRowGroup(
              children: [
                row,
                FormPickerRow(label: 'Blank event', onTap: () {}),
              ],
            ),
          ),
        ),
      );
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentTitle);
      expect(
        tester.widget<Divider>(find.byType(Divider)).indent,
        FormMetrics.dividerIndentTitle,
      );
      expect(
        tester.getSize(find.byType(FormPickerRow).first).height,
        FormMetrics.titleRowMinHeight,
      );
      expect(
        tester.getTopLeft(find.text('Leg day')).dx,
        RowMetrics.groupInset + FormMetrics.rowLeadingSize + FormMetrics.gap,
      );
      // The avatar is decoration: the row is still one node carrying the
      // id, the label and the tap.
      expect(find.bySemanticsIdentifier('template-pick-t1'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Leg day')), findsOneWidget);
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('template-pick-t1'))
          .getSemanticsData();
      expect(data.identifier, 'template-pick-t1');
      expect(data.label, contains('Leg day'));
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      await tester.tap(find.bySemanticsIdentifier('template-pick-t1'));
      expect(taps, 1);
    });

    testWidgets('a picker row with a leading widget and a caption takes the '
        'two-line shape, centres the widget against both lines and stays '
        'one node', (tester) async {
      const summary = 'Gym · Every week on Mon, Wed · 18:00–19:30';
      var taps = 0;
      await tester.pumpWidget(
        host(
          FormPickerRow(
            leading: const EventAvatar(
              icon: Icons.fitness_center,
              color: Colors.blue,
            ),
            label: 'Leg day',
            caption: summary,
            identifier: 'template-pick-t1',
            showChevron: false,
            onTap: () => taps++,
          ),
        ),
      );
      final row = tester.getRect(find.byType(FormPickerRow));
      expect(row.height, FormMetrics.twoLineRowMinHeight);
      // The avatar sits on the row's centre line — between the label and the
      // caption — not on the label's, where it floated with the caption
      // hanging under it.
      expect(
        tester.getCenter(find.byType(EventAvatar)).dy,
        closeTo(row.center.dy, 0.5),
      );
      final label = tester.getRect(find.text('Leg day'));
      final caption = tester.getRect(find.text(summary));
      expect(caption.left, label.left);
      expect(caption.top, greaterThanOrEqualTo(label.bottom));
      expect(label.top - row.top, closeTo(row.bottom - caption.bottom, 0.5));
      // Clamped like a value: a summary at 200 % German ran four lines.
      expect(tester.widget<Text>(find.text(summary)).maxLines, 2);
      // One node carrying the id, the label, the caption and the tap.
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('template-pick-t1'))
          .getSemanticsData();
      expect(data.label, contains('Leg day'));
      expect(data.label, contains('18:00'));
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      await tester.tap(find.bySemanticsIdentifier('template-pick-t1'));
      expect(taps, 1);
    });

    for (final scale in const [1.0, 2.0]) {
      testWidgets('a glyph row in the check row shape is a captioned check '
          'row\'s height at $scale, its caption tight under the label, '
          'clamped while enabled and whole while disabled', (tester) async {
        const caption = 'Last used Mar 4, 2020';
        const long =
            'Another database of this phone syncs with this space, so it '
            'cannot be picked here until that one stops syncing with it';
        Widget at(List<Widget> rows) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: FormRowGroup(children: rows)),
        );
        await tester.pumpWidget(
          at([
            FormPickerRow(
              glyph: Icons.sync_rounded,
              label: 'Sync with',
              caption: caption,
              checkRowShape: true,
              showChevron: false,
              identifier: 'join',
              onTap: () {},
            ),
            FormCheckRow(
              label: 'Tablet',
              caption: caption,
              checked: false,
              exclusive: true,
              identifier: 'check',
              onChanged: (_) {},
            ),
          ]),
        );
        Rect rectOf(String id) =>
            tester.getRect(find.bySemanticsIdentifier(id));
        Rect textIn(String id, String text) => tester.getRect(
          find.descendant(
            of: find.bySemanticsIdentifier(id),
            matching: find.text(text),
          ),
        );
        final join = rectOf('join');
        final check = rectOf('check');
        expect(join.height, check.height);
        final joinLabel = textIn('join', 'Sync with');
        final checkLabel = textIn('check', 'Tablet');
        final joinCaption = textIn('join', caption);
        final checkCaption = textIn('check', caption);
        expect(joinLabel.top - join.top, checkLabel.top - check.top);
        expect(
          joinCaption.top - joinLabel.bottom,
          checkCaption.top - checkLabel.bottom,
        );
        expect(joinCaption.top - joinLabel.bottom, RowMetrics.lineGap);
        // The glyph names the action against both lines, as a two-line
        // tile's glyph does.
        expect(
          tester.getCenter(find.byIcon(Icons.sync_rounded)).dy,
          closeTo(join.center.dy, 0.5),
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: find.bySemanticsIdentifier('join'),
                  matching: find.text(caption),
                ),
              )
              .maxLines,
          2,
        );

        await tester.pumpWidget(
          at([
            FormPickerRow(
              glyph: Icons.sync_rounded,
              label: 'Sync with',
              caption: long,
              checkRowShape: true,
              showChevron: false,
              enabled: false,
              identifier: 'join',
              onTap: () {},
            ),
          ]),
        );
        final reason = find.text(long);
        expect(tester.widget<Text>(reason).maxLines, isNull);
        expect(
          find.ancestor(of: reason, matching: find.byType(Opacity)),
          findsNothing,
        );
      });
    }

    testWidgets('a row in the check row shape with nothing to lead with and '
        'a styled caption that wraps: 62 tall on one line, growing by its '
        'lines alone, its runs in their own styles', (tester) async {
      const strong = TextStyle(fontWeight: FontWeight.w500);
      TextSpan runs(int count) => TextSpan(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const TextSpan(text: ' · '),
            TextSpan(text: 'Waist$i\u00A0'),
            const TextSpan(text: '83.5', style: strong),
          ],
        ],
      );
      Future<void> pumpRow(TextSpan caption) => tester.pumpWidget(
        host(
          FormPickerRow(
            label: 'Sun 13',
            captionSpan: caption,
            checkRowShape: true,
            captionWraps: true,
            identifier: 'day',
            onTap: () {},
          ),
        ),
      );

      final line = find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().startsWith('Waist0'),
      );

      await pumpRow(runs(1));
      final one = tester.getRect(find.bySemanticsIdentifier('day'));
      expect(one.height, FormMetrics.twoLineRowMinHeight);
      final label = tester.getRect(find.text('Sun 13'));
      expect(tester.getTopLeft(line).dy - label.bottom, RowMetrics.lineGap);
      expect(tester.getTopLeft(line).dx, label.left);
      final drawn = tester.widget<RichText>(line).text as TextSpan;
      expect(drawn.style?.fontSize, FormMetrics.captionSize);
      final number = (drawn.children!.single as TextSpan).children!.last;
      expect((number as TextSpan).style?.fontWeight, FontWeight.w500);
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier('day'))
            .getSemanticsData()
            .label,
        contains('Waist0\u00A083.5'),
      );

      // Wrapped whole, never clamped: the row is its air, its label and as
      // many caption lines as the runs take.
      await pumpRow(runs(12));
      final lines = tester.getSize(line).height / FormMetrics.captionLineHeight;
      expect(lines, greaterThan(2));
      expect(tester.widget<RichText>(line).maxLines, isNull);
      expect(
        tester.getSize(find.bySemanticsIdentifier('day')).height,
        RowMetrics.twoLinePadding.vertical +
            FormMetrics.labelLineHeight +
            RowMetrics.lineGap +
            lines * FormMetrics.captionLineHeight,
      );
    });

    testWidgets('a disabled action row is faded and inert', (tester) async {
      await tester.pumpWidget(
        host(
          FormActionRow(
            glyph: Icons.add,
            label: 'Add alert',
            identifier: 'event-alert-add',
            onTap: null,
          ),
        ),
      );
      final opacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(FormActionRow),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, FormMetrics.disabledOpacity);
      final node = tester.getSemantics(
        find.bySemanticsIdentifier('event-alert-add'),
      );
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('an action row is a button to a screen reader, and a '
        'disabled one says that it is off', (tester) async {
      // An ink well with no tap is nothing to a screen reader: the disabled
      // row used to be read out as a line of text, with no word that it is
      // an action or that it is switched off.
      Future<SemanticsData> dataOf({required bool enabled}) async {
        await tester.pumpWidget(
          host(
            FormActionRow(
              glyph: Icons.add,
              label: 'Add alert',
              identifier: 'event-alert-add',
              onTap: enabled ? () {} : null,
            ),
          ),
        );
        return tester
            .getSemantics(find.bySemanticsIdentifier('event-alert-add'))
            .getSemanticsData();
      }

      final live = await dataOf(enabled: true);
      expect(live.label, 'Add alert');
      expect(live.flagsCollection.isButton, isTrue);
      expect(live.flagsCollection.isEnabled, Tristate.isTrue);
      expect(live.hasAction(SemanticsAction.tap), isTrue);

      final off = await dataOf(enabled: false);
      // The same one node, under the same id, with the same name.
      expect(off.identifier, 'event-alert-add');
      expect(off.label, 'Add alert');
      expect(off.flagsCollection.isButton, isTrue);
      expect(off.flagsCollection.isEnabled, Tristate.isFalse);
      expect(off.hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('an action row without an id is one button node all the same', (
      tester,
    ) async {
      // No merge is asked for here, so the role, the tap and the label have
      // to land on one node by themselves: two would be two stops for a
      // screen reader, and a driver's tap by label would hit the one that
      // has no action.
      for (final enabled in [true, false]) {
        await tester.pumpWidget(
          host(
            FormActionRow(
              glyph: Icons.select_all,
              label: 'Select all',
              onTap: enabled ? () {} : null,
            ),
          ),
        );
        expect(find.semantics.byLabel('Select all'), findsOne);
        final data = tester
            .getSemantics(find.byType(FormActionRow))
            .getSemanticsData();
        expect(data.label, 'Select all');
        expect(data.flagsCollection.isButton, isTrue);
        expect(
          data.flagsCollection.isEnabled,
          enabled ? Tristate.isTrue : Tristate.isFalse,
        );
        expect(data.hasAction(SemanticsAction.tap), enabled);
      }
    });

    testWidgets('a single-line action row ellipsizes a long label and keeps '
        'the height of a short one', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<double> heightOf(String label) async {
        await tester.pumpWidget(
          host(
            FormActionRow(
              glyph: Icons.sync_rounded,
              label: label,
              identifier: 'row',
              singleLine: true,
              onTap: () {},
            ),
          ),
        );
        return tester.getSize(find.bySemanticsIdentifier('row')).height;
      }

      const long =
          'Update "Every training session that I missed in the last season"';
      final short = await heightOf('Update');
      final tall = await heightOf(long);

      expect(tall, short);
      final text = find.text(long);
      expect(tester.widget<Text>(text).maxLines, 1);
      expect(
        tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });
  group('shared chrome and read rows', () {
    Widget page(Widget child, {double width = 412}) => MediaQuery(
      data: MediaQueryData(size: Size(width, 915)),
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: FormRowGroup(children: [child]),
          ),
        ),
      ),
    );

    testWidgets('the header text button carries its id and its label', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormHeaderTextButton(
              label: 'Done',
              identifier: 'look-done',
              onPressed: () => taps++,
            ),
          ),
        ),
      );
      expect(find.bySemanticsIdentifier('look-done'), findsOneWidget);
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier('look-done'),
          matching: find.text('Done'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byType(TextButton)).height,
        FormMetrics.headerHeight,
      );
      await tester.tap(find.bySemanticsIdentifier('look-done'));
      expect(taps, 1);
    });

    testWidgets('a disabled header text button has no tap', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FormHeaderTextButton(
              label: 'Done',
              identifier: 'repeat-done',
              onPressed: null,
            ),
          ),
        ),
      );
      final node = tester.getSemantics(
        find.bySemanticsIdentifier('repeat-done'),
      );
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('a header text button is named by its semantics label, and '
        'still reads its own word', (tester) async {
      // A one-word button beside the sentence it answers: a screen reader
      // reaches it on its own and has to hear what the word is about.
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormHeaderTextButton(
              label: 'Keep',
              semanticsLabel: 'Keep the event',
              identifier: 'alarm-keep-event',
              onPressed: () => taps++,
            ),
          ),
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('alarm-keep-event'))
          .getSemanticsData();
      // The name replaces the word; it is not read after it.
      expect(data.label, 'Keep the event');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(find.text('Keep'), findsOneWidget);
      expect(find.text('Keep the event'), findsNothing);
      await tester.tap(find.bySemanticsIdentifier('alarm-keep-event'));
      expect(taps, 1);
    });

    testWidgets('a header text button draws its colour role while enabled and '
        'the disabled colour without a tap', (tester) async {
      // The delete sheet's Delete: `error` while it can act, the theme's
      // disabled colour while the counts load or the delete runs.
      Future<Color?> labelColor({Color? color, required bool enabled}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => FormHeaderTextButton(
                  label: 'Delete',
                  color: color == null
                      ? null
                      : Theme.of(context).colorScheme.error,
                  onPressed: enabled ? () {} : null,
                ),
              ),
            ),
          ),
        );
        // The button's `Material` animates its text style to a new colour.
        await tester.pumpAndSettle();
        return tester
            .renderObject<RenderParagraph>(find.text('Delete'))
            .text
            .style
            ?.color;
      }

      final scheme = ThemeData().colorScheme;
      expect(await labelColor(enabled: true), scheme.primary);
      expect(
        await labelColor(color: scheme.error, enabled: true),
        scheme.error,
      );
      final disabled = (await labelColor(color: scheme.error, enabled: false))!;
      expect(disabled.withValues(alpha: 1), scheme.onSurface);
      expect(disabled.a, closeTo(0.38, 0.01));
    });

    testWidgets('a header text button without one is named by its label', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormHeaderTextButton(
              label: 'Done',
              identifier: 'look-done',
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier('look-done'))
            .getSemanticsData()
            .label,
        'Done',
      );
    });

    testWidgets('a header text button without a hint or a name draws its word '
        'alone, as before the hint', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormHeaderTextButton(label: 'Done', onPressed: () {}),
          ),
        ),
      );
      expect(
        tester.widget<TextButton>(find.byType(TextButton)).child,
        isA<Text>(),
      );
    });

    testWidgets("a held header text button says why on its own node, with or "
        'without a semantics label', (tester) async {
      // The rule sheet's Done, held while its read-back names a problem.
      Future<void> pump({String? name, required bool enabled}) =>
          tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: FormHeaderTextButton(
                  label: 'Done',
                  semanticsLabel: name,
                  semanticsHint: 'Needs a category',
                  identifier: 'rule-done',
                  onPressed: enabled ? () {} : null,
                ),
              ),
            ),
          );

      for (final enabled in [false, true]) {
        await pump(enabled: enabled);
        expect(
          tester.getSemantics(find.bySemanticsIdentifier('rule-done')),
          isSemantics(
            label: 'Done',
            hint: 'Needs a category',
            isButton: true,
            hasEnabledState: true,
            isEnabled: enabled,
            hasTapAction: enabled,
          ),
          reason: 'enabled: $enabled',
        );
      }

      await pump(name: 'Keep the rule', enabled: false);
      expect(
        tester.getSemantics(find.bySemanticsIdentifier('rule-done')),
        isSemantics(
          label: 'Keep the rule',
          hint: 'Needs a category',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Keep the rule'), findsNothing);
    });

    testWidgets("a picker row's caption sits inside the row's own node", (
      tester,
    ) async {
      await tester.pumpWidget(
        page(
          const FormPickerRow(
            glyph: Icons.next_plan_outlined,
            label: 'Next occurrence',
            value: 'Mon, Sep 28',
            caption: 'then Oct 1 · Oct 5 · Oct 8',
            identifier: 'next-row',
            onTap: null,
            showChevron: false,
          ),
        ),
      );
      // The merging node reports its merged label and id through its data,
      // not through the node's own getters.
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('next-row'))
          .getSemanticsData();
      expect(data.identifier, 'next-row');
      expect(data.label, contains('Next occurrence'));
      expect(data.label, contains('then Oct 1'));
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      // The caption is aligned with the label, past the glyph column.
      expect(
        tester.getTopLeft(find.text('then Oct 1 · Oct 5 · Oct 8')).dx,
        tester.getTopLeft(find.text('Next occurrence')).dx,
      );
      expect(
        tester.getSize(find.byType(FormPickerRow)).height,
        greaterThan(FormMetrics.rowMinHeight),
      );
    });

    testWidgets("a glyph row's caption clamps at captionMaxLines with an "
        'ellipsis, and wraps freely without it', (tester) async {
      const long =
          'Keep it light and simple, fish on the weekends, no meat on '
          'Wednesdays and Fridays, oil and wine only on the feast days of the '
          'period, and nothing at all on the strict days before the great '
          'feast at the end';
      Widget row({int? maxLines}) => FormPickerRow(
        glyph: Icons.notes_rounded,
        label: 'Description',
        caption: long,
        captionMaxLines: maxLines,
        onTap: () {},
      );
      await tester.pumpWidget(page(row(maxLines: FormMetrics.valueMaxLines)));
      final clamped = tester.widget<Text>(find.text(long));
      expect(clamped.maxLines, FormMetrics.valueMaxLines);
      expect(clamped.overflow, TextOverflow.ellipsis);
      expect(
        tester.renderObject<RenderParagraph>(find.text(long)).didExceedMaxLines,
        isTrue,
      );
      final clampedHeight = tester.getSize(find.byType(FormPickerRow)).height;

      await tester.pumpWidget(page(row()));
      final free = tester.widget<Text>(find.text(long));
      expect(free.maxLines, isNull);
      expect(
        tester.renderObject<RenderParagraph>(find.text(long)).didExceedMaxLines,
        isFalse,
      );
      expect(
        tester.getSize(find.byType(FormPickerRow)).height,
        greaterThan(clampedHeight),
        reason: 'unclamped, the caption takes every line it needs',
      );
    });

    testWidgets('a value dot is a circle of the value-dot size in its colour, '
        'before the value and out of the row\'s announcement', (tester) async {
      const color = Color(0xFF2E7D32);
      await tester.pumpWidget(
        page(
          FormPickerRow(
            glyph: Icons.palette_outlined,
            label: 'Icon & color',
            value: 'Custom',
            valueLeading: const FormValueDot(color: color),
            identifier: 'event-look',
            onTap: () {},
          ),
        ),
      );
      final dot = find.byType(FormValueDot);
      expect(tester.getSize(dot), const Size.square(FormMetrics.valueDotSize));
      // The browser's label dot, so a colour dot is one size everywhere.
      expect(FormMetrics.valueDotSize, RowMetrics.labelDotSize);
      final decoration =
          tester
                  .widget<Container>(
                    find.descendant(of: dot, matching: find.byType(Container)),
                  )
                  .decoration!
              as BoxDecoration;
      expect(decoration.color, color);
      expect(decoration.shape, BoxShape.circle);
      // Before the value on the value's own line, and nothing a screen
      // reader stops on: the row still reads its label and its value.
      final value = tester.getRect(find.text('Custom'));
      final rect = tester.getRect(dot);
      expect(rect.right, lessThan(value.left));
      expect(rect.center.dy, moreOrLessEquals(value.center.dy, epsilon: 0.01));
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('event-look'))
          .getSemanticsData();
      expect(data.label, 'Icon & color\nCustom');
      expect(
        find.descendant(of: dot, matching: find.byType(ExcludeSemantics)),
        findsOneWidget,
      );
    });

    testWidgets('a labelled chip row keeps the label and the chips on one '
        'line while they fit', (tester) async {
      // The test font draws every glyph 15 px wide, so the phone width that
      // fits "Presence" beside two chips on a device is 600 here.
      await tester.pumpWidget(
        page(
          FormChipRow(
            glyph: Icons.how_to_reg_outlined,
            label: 'Presence',
            chips: [
              FormChip(label: 'Present', selected: true, onTap: () {}),
              FormChip(label: 'Missed', selected: false, onTap: () {}),
            ],
          ),
          width: 600,
        ),
      );
      final label = tester.getCenter(find.text('Presence'));
      final chip = tester.getCenter(find.text('Missed'));
      expect(chip.dy, moreOrLessEquals(label.dy, epsilon: 1));
      expect(chip.dx, greaterThan(label.dx));
      for (final chipFinder in [find.text('Present'), find.text('Missed')]) {
        expect(
          tester
              .getSize(
                find.ancestor(of: chipFinder, matching: find.byType(FormChip)),
              )
              .height,
          FormMetrics.chipTapTarget,
        );
      }
      expect(
        tester.getSize(find.byType(FormChipRow)).height,
        FormMetrics.rowMinHeight,
      );
    });

    testWidgets('a labelled chip row drops the chips under a long label on '
        'a narrow phone and keeps their 48 dp targets', (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpWidget(
        page(
          FormChipRow(
            glyph: Icons.how_to_reg_outlined,
            label: 'Anwesenheit an diesem einen Tag der Woche',
            chips: [
              FormChip(label: 'Anwesend', selected: true, onTap: () {}),
              FormChip(label: 'Verpasst', selected: false, onTap: () {}),
            ],
            caption: const FormCaption(text: '12/14 wahrgenommen'),
          ),
          width: 360,
        ),
      );
      expect(tester.takeException(), isNull);
      final labelBottom = tester
          .getBottomLeft(find.text('Anwesenheit an diesem einen Tag der Woche'))
          .dy;
      final chipTop = tester.getTopLeft(find.text('Anwesend')).dy;
      expect(chipTop, greaterThan(labelBottom));
      expect(
        tester.getSize(find.byType(FormChip).first).height,
        FormMetrics.chipTapTarget,
      );
      expect(
        tester.getTopLeft(find.text('12/14 wahrgenommen')).dx,
        tester
            .getTopLeft(find.text('Anwesenheit an diesem einen Tag der Woche'))
            .dx,
      );
    });

    testWidgets("a chip's id lands on the chip's own node", (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        page(
          FormChipRow(
            chips: [
              FormChip(
                label: 'Present',
                selected: true,
                identifier: 'event-detail-present',
                onTap: () => taps++,
              ),
            ],
          ),
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('event-detail-present'))
          .getSemanticsData();
      expect(data.identifier, 'event-detail-present');
      expect(data.label, 'Present');
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      await tester.tap(find.bySemanticsIdentifier('event-detail-present'));
      expect(taps, 1);
    });

    testWidgets("a chip's glyph leads its label in the label's ink, inside "
        'the 48 dp target, and says nothing of its own', (tester) async {
      await tester.pumpWidget(
        page(
          FormChipRow(
            indented: false,
            chips: [
              FormChip(
                label: 'Fill it in',
                selected: false,
                glyph: Icons.touch_app_rounded,
                identifier: 'guide-fill',
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      final glyph = find.byIcon(Icons.touch_app_rounded);
      final label = find.text('Fill it in');
      expect(tester.getRect(glyph).right, lessThan(tester.getRect(label).left));
      expect(tester.getSize(glyph).width, FormMetrics.chipGlyphSize);
      final scheme = Theme.of(tester.element(label)).colorScheme;
      expect(tester.widget<Icon>(glyph).color, scheme.onSurfaceVariant);
      expect(
        tester.getSize(find.bySemanticsIdentifier('guide-fill')).height,
        FormMetrics.chipTapTarget,
      );
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier('guide-fill'))
            .getSemanticsData()
            .label,
        'Fill it in',
      );
    });

    testWidgets("a chip's glyphColor paints the glyph alone; the label keeps "
        'its ink', (tester) async {
      const tint = Color(0xFF1E88E5);
      await tester.pumpWidget(
        page(
          FormChipRow(
            indented: false,
            chips: [
              FormChip(
                label: 'Birthday',
                selected: false,
                glyph: Icons.cake_rounded,
                glyphColor: tint,
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      final label = find.text('Birthday');
      final scheme = Theme.of(tester.element(label)).colorScheme;
      expect(tester.widget<Icon>(find.byIcon(Icons.cake_rounded)).color, tint);
      expect(tester.widget<Text>(label).style!.color, scheme.onSurfaceVariant);
    });

    testWidgets('a singleLine chip shortens its label inside the width it is '
        'given and stays its height; without it the label wraps and the chip '
        'grows', (tester) async {
      const name = 'Quarterly planning and budgeting meeting';
      Widget boxed({required bool singleLine}) => page(
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 200,
            child: FormChip(
              label: name,
              selected: false,
              glyph: Icons.event_rounded,
              singleLine: singleLine,
              onTap: () {},
            ),
          ),
        ),
      );
      RenderParagraph paragraph() =>
          tester.renderObject<RenderParagraph>(find.text(name));
      Size body() => tester.getSize(
        find.descendant(
          of: find.byType(FormChip),
          matching: find.byType(InkWell),
        ),
      );

      await tester.pumpWidget(boxed(singleLine: true));
      expect(paragraph().didExceedMaxLines, isTrue);
      expect(body().width, 200);
      expect(body().height, FormMetrics.chipHeight);
      expect(
        tester.getSemantics(find.text(name)).getSemanticsData().label,
        name,
        reason: 'a shortened label is still read whole',
      );

      await tester.pumpWidget(boxed(singleLine: false));
      expect(paragraph().didExceedMaxLines, isFalse);
      expect(body().height, greaterThan(FormMetrics.chipHeight));
      expect(tester.takeException(), isNull);
    });

    List<Widget> unitChips() => [
      FormChip(label: 'Minuten', selected: true, onTap: () {}),
      FormChip(label: 'Stunden', selected: false, onTap: () {}),
      FormChip(label: 'Tage', selected: false, onTap: () {}),
    ];

    testWidgets('a chip row under a switch is set in at the sub-row inset '
        'with its own air, the hairline from the glyph column', (tester) async {
      // The shape every chip row had before `indented` existed, and the one
      // it still has when nothing is said.
      final row = FormChipRow(chips: unitChips());
      await tester.pumpWidget(page(row, width: 600));

      expect(row.indented, isTrue);
      final rowRect = tester.getRect(find.byType(FormChipRow));
      final first = tester.getRect(find.byType(FormChip).first);
      expect(first.left - rowRect.left, FormMetrics.subRowInset);
      expect(first.top - rowRect.top, FormMetrics.chipRowPadding.top);
      expect(
        rowRect.height,
        FormMetrics.chipTapTarget + FormMetrics.chipRowPadding.vertical,
      );
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentGlyph);
    });

    testWidgets('a standalone chip row starts at the group inset, is one '
        '48 dp row and draws a plain hairline', (tester) async {
      final row = FormChipRow(indented: false, chips: unitChips());
      await tester.pumpWidget(page(row, width: 600));

      final rowRect = tester.getRect(find.byType(FormChipRow));
      expect(rowRect.height, FormMetrics.rowMinHeight);
      final chips = [
        for (final chip in find.byType(FormChip).evaluate())
          tester.getRect(find.byWidget(chip.widget)),
      ];
      expect(chips.first.left - rowRect.left, RowMetrics.groupInset);
      for (final chip in chips) {
        // No air of the row's own: a chip's 48 dp target is the row.
        expect(chip.top, rowRect.top);
        expect(chip.height, FormMetrics.chipTapTarget);
      }
      expect(chips[1].left - chips[0].right, FormMetrics.chipSpacing);
      expect(chips[2].left - chips[1].right, FormMetrics.chipSpacing);
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentPlain);
    });

    testWidgets('a standalone chip row wraps to whole 48 dp runs short of '
        "the row's end, its caption from the group inset", (tester) async {
      await tester.pumpWidget(
        page(
          FormChipRow(
            indented: false,
            chips: unitChips(),
            caption: const FormCaption(text: '45 Min. vorher'),
          ),
          width: 300,
        ),
      );

      expect(tester.takeException(), isNull);
      final rowRect = tester.getRect(find.byType(FormChipRow));
      final chips = [
        for (final chip in find.byType(FormChip).evaluate())
          tester.getRect(find.byWidget(chip.widget)),
      ];
      // Two fit the first run, the third starts the second at the same inset.
      expect(chips[1].top, rowRect.top);
      expect(chips[2].top, rowRect.top + FormMetrics.chipTapTarget);
      expect(chips[2].left, chips[0].left);
      for (final chip in chips) {
        expect(
          chip.right,
          lessThanOrEqualTo(rowRect.right - FormMetrics.rowEndPadding),
        );
      }
      final caption = tester.getRect(find.text('45 Min. vorher'));
      expect(caption.left - rowRect.left, RowMetrics.groupInset);
      expect(caption.top, rowRect.top + 2 * FormMetrics.chipTapTarget);
      expect(
        rowRect.bottom - caption.bottom,
        FormMetrics.rowCaptionBottomPadding,
      );
    });

    testWidgets('a labelled chip row is the same row whatever indented says', (
      tester,
    ) async {
      FormChipRow labelled({required bool indented}) => FormChipRow(
        glyph: Icons.notifications_outlined,
        label: 'Type',
        indented: indented,
        chips: [
          FormChip(label: 'Reminder', selected: true, onTap: () {}),
          FormChip(label: 'Alarm', selected: false, onTap: () {}),
        ],
        caption: const FormCaption(text: 'Sits in the shade.'),
      );
      Map<String, Rect> rects() => {
        for (final text in ['Type', 'Reminder', 'Alarm', 'Sits in the shade.'])
          text: tester.getRect(find.text(text)),
        'row': tester.getRect(find.byType(FormChipRow)),
      };

      await tester.pumpWidget(page(labelled(indented: true), width: 600));
      final indentedRects = rects();
      await tester.pumpWidget(page(labelled(indented: false), width: 600));

      expect(rects(), indentedRects);
      expect(
        FormRowGroup.indentOf(labelled(indented: false)),
        FormMetrics.dividerIndentGlyph,
      );
    });

    testWidgets('an indented row hands the group the hairline indent its '
        'child cannot, and draws nothing of its own', (tester) async {
      Widget group(Widget first) => MaterialApp(
        home: Scaffold(
          body: FormRowGroup(
            children: [
              first,
              FormPickerRow(label: 'Ends', value: 'None', onTap: () {}),
            ],
          ),
        ),
      );
      final highlighted = ValueChangeHighlight(
        value: 18 * 60,
        child: FormPickerRow(
          label: 'Starts',
          value: '18:00',
          dividerIndent: FormMetrics.dividerIndentPlain,
          onTap: () {},
        ),
      );
      Divider hairline() => tester.widget<Divider>(find.byType(Divider));

      // Bare, the group cannot see the row through the highlight and falls
      // back to the glyph indent, whatever the row inside says.
      await tester.pumpWidget(group(highlighted));
      expect(hairline().indent, FormMetrics.dividerIndentGlyph);
      final bare = tester.getRect(find.byType(ValueChangeHighlight));

      final indented = FormIndentedRow(
        dividerIndent: FormMetrics.dividerIndentPlain,
        child: highlighted,
      );
      await tester.pumpWidget(group(indented));
      expect(hairline().indent, FormMetrics.dividerIndentPlain);
      expect(FormRowGroup.indentOf(indented), FormMetrics.dividerIndentPlain);
      expect(tester.getRect(find.byType(ValueChangeHighlight)), bare);
      expect(tester.getRect(find.byType(FormIndentedRow)), bare);
    });
  });

  group('check, search and menu rows', () {
    SemanticsData dataOf(WidgetTester tester, String id) =>
        tester.getSemantics(find.bySemanticsIdentifier(id)).getSemanticsData();

    testWidgets('a section label writes ß as SS in capitals', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: FormSectionLabel(text: 'Außerdem anzeigen')),
        ),
      );
      expect(find.text('AUSSERDEM ANZEIGEN'), findsOneWidget);
    });

    testWidgets('a section label carries a trailing count in its own '
        'capitals at the row\'s end, on the same line, in one node', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FormSectionLabel(text: 'Deine Farben', trailing: '24 of 24'),
              ],
            ),
          ),
        ),
      );
      final label = find.text('DEINE FARBEN');
      final count = find.text('24 OF 24');
      expect(label, findsOneWidget);
      expect(count, findsOneWidget);
      expect(tester.getTopLeft(count).dy, tester.getTopLeft(label).dy);
      expect(
        tester.getRect(count).right,
        tester.getRect(find.byType(FormSectionLabel)).right -
            RowMetrics.sectionLabelInset,
      );
      final labelStyle = tester.widget<Text>(label).style!;
      final countStyle = tester.widget<Text>(count).style!;
      expect(countStyle.fontSize, labelStyle.fontSize);
      expect(countStyle.letterSpacing, labelStyle.letterSpacing);
      expect(countStyle.color, labelStyle.color);
      // One node: the section and its count are one line to a screen
      // reader, spoken as written — capitals can be spelt letter by letter.
      final node = tester.getSemantics(label);
      expect(node.id, tester.getSemantics(count).id);
      expect(node.label, 'Deine Farben, 24 of 24');
    });

    testWidgets('a section label with a count stays one node under a '
        'heading wrapper, which marks that node', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Semantics(
              container: true,
              identifier: 'list',
              child: Column(
                children: [
                  MergeSemantics(
                    child: Semantics(
                      header: true,
                      headingLevel: 2,
                      child: const FormSectionLabel(
                        text: 'December 2026',
                        trailing: '12 values',
                      ),
                    ),
                  ),
                  const Text('a row'),
                ],
              ),
            ),
          ),
        ),
      );

      final node = tester
          .getSemantics(find.text('DECEMBER 2026'))
          .getSemanticsData();
      expect(node.label, 'December 2026, 12 values');
      expect(node.flagsCollection.isHeader, isTrue);
      expect(node.headingLevel, 2);
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier('list'))
            .getSemanticsData()
            .flagsCollection
            .isHeader,
        isFalse,
      );
      semantics.dispose();
    });

    testWidgets('a section label with a count wraps its own text rather '
        'than pushing the count off the line', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: 200,
                  child: FormSectionLabel(
                    text: 'A long section label that wraps',
                    trailing: '24 of 24',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final label = find.text('A LONG SECTION LABEL THAT WRAPS');
      final count = find.text('24 OF 24');
      final oneLine = tester.getSize(count).height;
      expect(tester.getSize(label).height, greaterThan(oneLine));
      expect(tester.getTopLeft(count).dy, tester.getTopLeft(label).dy);
      expect(
        tester.getRect(count).right,
        tester.getRect(find.byType(FormSectionLabel)).right -
            RowMetrics.sectionLabelInset,
      );
      expect(tester.getRect(label).right, lessThan(tester.getRect(count).left));
    });

    testWidgets('a swatch row is a container node over its dots, at the '
        'plain indent, with the strip\'s own air', (tester) async {
      await tester.pumpWidget(
        host(
          FormSwatchRow(
            identifier: 'swatch-row',
            child: Row(
              key: const Key('strip'),
              children: [
                for (var i = 0; i < 3; i++)
                  Semantics(
                    button: true,
                    label: 'dot $i',
                    child: SizedBox.square(
                      dimension: FormMetrics.trailingButtonSize,
                      child: InkWell(onTap: () {}),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      final rowFinder = find.byType(FormSwatchRow);
      expect(
        tester.widget<FormSwatchRow>(rowFinder).dividerIndent,
        FormMetrics.dividerIndentPlain,
      );
      // Three dots stay three nodes under the row's: never a merge.
      final node = tester.getSemantics(
        find.bySemanticsIdentifier('swatch-row'),
      );
      expect(node.childrenCount, 3);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('dot 1'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
      final row = tester.getRect(rowFinder);
      final strip = tester.getRect(find.byKey(const Key('strip')));
      expect(strip.left, row.left + RowMetrics.groupInset);
      expect(strip.right, row.right - RowMetrics.groupInset);
      expect(strip.top, row.top + FormMetrics.swatchRowTopPadding);
      expect(strip.bottom, row.bottom - FormMetrics.swatchRowBottomPadding);
      // The Look sheet's height for one run of dots.
      expect(
        row.height,
        FormMetrics.swatchRowTopPadding +
            FormMetrics.trailingButtonSize +
            FormMetrics.swatchRowBottomPadding,
      );
    });

    testWidgets('a swatch row without an identifier adds no node of its own', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          FormSwatchRow(
            child: Semantics(
              button: true,
              label: 'dot',
              child: SizedBox.square(
                dimension: FormMetrics.trailingButtonSize,
                child: InkWell(onTap: () {}),
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsIdentifier('swatch-row'), findsNothing);
      expect(find.bySemanticsLabel('dot'), findsOneWidget);
    });

    testWidgets('a check row is one node with its checked state and id, and '
        'toggles from the id', (tester) async {
      bool? received;
      await tester.pumpWidget(
        host(
          FormCheckRow(
            glyph: Icons.checklist_rounded,
            label: 'Tracked',
            checked: false,
            identifier: 'filter-list-tracked',
            onChanged: (v) => received = v,
          ),
        ),
      );
      final data = dataOf(tester, 'filter-list-tracked');
      expect(data.identifier, 'filter-list-tracked');
      expect(data.label, contains('Tracked'));
      expect(data.flagsCollection.isChecked, CheckedState.isFalse);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(find.byType(Checkbox), findsOneWidget);
      await tester.tap(find.bySemanticsIdentifier('filter-list-tracked'));
      expect(received, isTrue);
    });

    testWidgets("a disabled check row's semanticsHint lands on its one node", (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const FormCheckRow(
            glyph: Icons.checklist_rounded,
            label: 'Tracked',
            checked: false,
            identifier: 'filter-list-tracked',
            semanticsHint: 'Pick two pages.',
            onChanged: null,
          ),
        ),
      );
      final data = dataOf(tester, 'filter-list-tracked');
      expect(data.label, contains('Tracked'));
      expect(data.hint, 'Pick two pages.');
      expect(data.flagsCollection.isChecked, CheckedState.isFalse);
    });

    testWidgets('a check row is 48, 62 or 56 tall by shape', (tester) async {
      await tester.pumpWidget(
        host(
          FormCheckRow(
            glyph: Icons.flag_outlined,
            label: 'High',
            checked: true,
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(FormCheckRow)).height,
        FormMetrics.rowMinHeight,
      );
      await tester.pumpWidget(
        host(
          FormCheckRow(
            label: 'Top priority',
            caption: 'Highest, High',
            checked: true,
            exclusive: true,
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(FormCheckRow)).height,
        FormMetrics.twoLineRowMinHeight,
      );
      await tester.pumpWidget(
        host(
          FormCheckRow(
            leading: const EventAvatar(
              icon: Icons.fitness_center,
              color: Colors.blue,
            ),
            label: 'Gym',
            checked: false,
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(FormCheckRow)).height,
        FormMetrics.titleRowMinHeight,
      );
      expect(
        tester.getTopLeft(find.text('Gym')).dx,
        RowMetrics.groupInset + EventAvatar.radius * 2 + FormMetrics.gap,
      );
    });

    testWidgets('a disabled check row is faded and inert', (tester) async {
      await tester.pumpWidget(
        host(
          const FormCheckRow(
            glyph: Icons.no_food_rounded,
            label: 'Fasting',
            checked: true,
            identifier: 'filter-fasting-row',
            onChanged: null,
          ),
        ),
      );
      final opacity = tester.widget<Opacity>(
        find
            .descendant(
              of: find.byType(FormCheckRow),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity.opacity, FormMetrics.disabledOpacity);
      final data = dataOf(tester, 'filter-fasting-row');
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
    });

    testWidgets('a disabled check row dims its glyph, label and control and '
        'keeps its caption — the reason — whole and unclamped', (tester) async {
      const reason =
          'Synced by “Datenbank des Telefons” on this device, which is why '
          'this space cannot be picked here, said in full however long';
      Widget row({required bool enabled}) => host(
        FormCheckRow(
          glyph: Icons.cloud_outlined,
          label: 'Phone',
          caption: reason,
          checked: true,
          exclusive: true,
          identifier: 'held-space',
          onChanged: enabled ? (_) {} : null,
        ),
      );
      double? opacityOver(Finder finder) => tester
          .widgetList<Opacity>(
            find.ancestor(of: finder, matching: find.byType(Opacity)),
          )
          .firstOrNull
          ?.opacity;

      await tester.pumpWidget(row(enabled: false));

      final caption = find.text(reason);
      expect(opacityOver(caption), isNull);
      expect(
        tester.renderObject<RenderParagraph>(caption).text.style?.color,
        Theme.of(tester.element(caption)).colorScheme.onSurfaceVariant,
      );
      expect(tester.widget<Text>(caption).maxLines, isNull);
      expect(opacityOver(find.text('Phone')), FormMetrics.disabledOpacity);
      expect(
        opacityOver(find.byIcon(Icons.cloud_outlined)),
        FormMetrics.disabledOpacity,
      );
      expect(
        opacityOver(find.byIcon(Icons.check_rounded)),
        FormMetrics.disabledOpacity,
      );
      final data = dataOf(tester, 'held-space');
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(data.label, contains(reason));

      // Enabled, the caption is a value read back, clamped at two lines.
      await tester.pumpWidget(row(enabled: true));
      expect(tester.widget<Text>(find.text(reason)).maxLines, 2);
      expect(opacityOver(find.text('Phone')), isNull);
    });

    testWidgets('an exclusive check row is a radio node with the check glyph', (
      tester,
    ) async {
      var picks = 0;
      await tester.pumpWidget(
        host(
          FormCheckRow(
            label: 'No filter',
            checked: true,
            exclusive: true,
            identifier: 'filter-preset-none',
            onChanged: (_) => picks++,
          ),
        ),
      );
      final data = dataOf(tester, 'filter-preset-none');
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
      await tester.tap(find.bySemanticsIdentifier('filter-preset-none'));
      expect(picks, 1);

      await tester.pumpWidget(
        host(
          FormCheckRow(
            label: 'No filter',
            checked: false,
            exclusive: true,
            identifier: 'filter-preset-none',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(
        dataOf(tester, 'filter-preset-none').flagsCollection.isChecked,
        CheckedState.isFalse,
      );
    });

    testWidgets('captionTemplates keep a check row one height whatever its '
        'caption says, and null leaves the row as it was', (tester) async {
      const templates = [
        'Counting…',
        'None found',
        '9,999 dates found in a caption long enough to take a second line',
      ];
      Future<Size> sizeWith(String caption, {List<String>? templates}) async {
        await tester.pumpWidget(
          host(
            SizedBox(
              width: 240,
              child: FormCheckRow(
                label: '14.12.2026',
                caption: caption,
                captionTemplates: templates,
                checked: false,
                exclusive: true,
                identifier: 'dates-row',
                onChanged: (_) {},
              ),
            ),
          ),
        );
        return tester.getSize(find.bySemanticsIdentifier('dates-row'));
      }

      final plainShort = await sizeWith('None found');
      final plainLong = await sizeWith(templates.last);
      expect(plainLong.height, greaterThan(plainShort.height));
      final heights = {
        for (final caption in templates)
          (await sizeWith(caption, templates: templates)).height,
      };
      expect(heights, {plainLong.height});
      // The slot draws one caption: the templates are laid out, not shown.
      await sizeWith('None found', templates: templates);
      expect(dataOf(tester, 'dates-row').label, isNot(contains('Counting')));
      expect(dataOf(tester, 'dates-row').label, contains('None found'));
      expect(find.byType(FormCaptionSlot), findsOneWidget);
      await sizeWith('None found');
      expect(find.byType(FormCaptionSlot), findsNothing);
    });

    testWidgets("a check row's trailing button is its own node beside the "
        "row's", (tester) async {
      var picks = 0;
      var menus = 0;
      await tester.pumpWidget(
        host(
          FormCheckRow(
            label: 'Top priority',
            caption: 'Highest, High',
            checked: false,
            exclusive: true,
            identifier: 'filter-preset-p1',
            onChanged: (_) => picks++,
            trailingButton: FormTrailingButton(
              icon: Icons.more_vert_rounded,
              tooltip: 'Saved filter options',
              identifier: 'filter-preset-options-p1',
              onPressed: () => menus++,
            ),
          ),
        ),
      );
      final row = dataOf(tester, 'filter-preset-p1');
      expect(row.label, contains('Top priority'));
      expect(row.label, contains('Highest, High'));
      expect(row.label, isNot(contains('Saved filter options')));
      // An icon button's words are its tooltip, not a label.
      final button = dataOf(tester, 'filter-preset-options-p1');
      expect(button.tooltip, 'Saved filter options');
      expect(
        tester.getSize(find.byTooltip('Saved filter options')),
        Size(
          FormMetrics.trailingButtonSize,
          FormMetrics.trailingButtonSize,
        ),
      );
      await tester.tap(find.bySemanticsIdentifier('filter-preset-options-p1'));
      expect(menus, 1);
      expect(picks, 0);
      await tester.tap(find.bySemanticsIdentifier('filter-preset-p1'));
      expect(picks, 1);
    });

    testWidgets("a check row's handle is a third node at the row's start, "
        'the text at the glyph column', (tester) async {
      var picks = 0;
      await tester.pumpWidget(
        host(
          FormCheckRow(
            label: 'Top priority',
            caption: 'Highest, High',
            checked: false,
            exclusive: true,
            identifier: 'filter-preset-p1',
            onChanged: (_) => picks++,
            handle: const FormDragHandle(
              label: 'Drag to reorder',
              identifier: 'filter-preset-handle-p1',
            ),
            trailingButton: FormTrailingButton(
              icon: Icons.more_vert_rounded,
              tooltip: 'Saved filter options',
              identifier: 'filter-preset-options-p1',
              onPressed: () {},
            ),
          ),
        ),
      );
      final handle = dataOf(tester, 'filter-preset-handle-p1');
      expect(handle.label, 'Drag to reorder');
      final row = dataOf(tester, 'filter-preset-p1');
      expect(row.label, isNot(contains('Drag to reorder')));
      expect(
        dataOf(tester, 'filter-preset-options-p1').tooltip,
        'Saved filter options',
      );
      // The 48 dp slot leads the row; the text sits where a glyph row's
      // text does, so the rows above and below line up with the names.
      final slot = find.byType(FormDragHandle);
      expect(
        tester.getSize(slot),
        Size(FormMetrics.dragHandleSlot, FormMetrics.dragHandleSlot),
      );
      expect(
        tester.getTopLeft(slot).dx,
        tester.getTopLeft(find.byType(FormCheckRow)).dx,
      );
      expect(
        tester.getTopLeft(find.text('Top priority')).dx,
        tester.getTopLeft(find.byType(FormCheckRow)).dx +
            FormMetrics.dividerIndentGlyph,
      );
      expect(
        tester.getSize(find.byType(FormCheckRow)).height,
        FormMetrics.twoLineRowMinHeight,
      );
      expect(
        tester.widget<FormCheckRow>(find.byType(FormCheckRow)).dividerIndent,
        FormMetrics.dividerIndentGlyph,
      );
      // A tap on the handle is not a pick.
      await tester.tap(find.bySemanticsIdentifier('filter-preset-handle-p1'));
      expect(picks, 0);
      await tester.tap(find.bySemanticsIdentifier('filter-preset-p1'));
      expect(picks, 1);
    });

    testWidgets("a picker row's handle is a third node at the row's start, "
        'the text at the glyph column, the hairline with it', (tester) async {
      var taps = 0;
      var deletes = 0;
      await tester.pumpWidget(
        host(
          FormPickerRow(
            label: '#3F51B5',
            identifier: 'palette-row-3f51b5',
            showChevron: false,
            onTap: () => taps++,
            handle: const FormDragHandle(
              label: 'Drag to reorder',
              identifier: 'palette-handle-3f51b5',
            ),
            trailingButton: FormTrailingButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Delete color',
              identifier: 'palette-delete-3f51b5',
              onPressed: () => deletes++,
            ),
          ),
        ),
      );
      final handle = dataOf(tester, 'palette-handle-3f51b5');
      expect(handle.label, 'Drag to reorder');
      final row = dataOf(tester, 'palette-row-3f51b5');
      expect(row.label, contains('#3F51B5'));
      expect(row.label, isNot(contains('Drag to reorder')));
      expect(dataOf(tester, 'palette-delete-3f51b5').tooltip, 'Delete color');
      // The check row's geometry, mirrored: the 48 dp slot leads the row and
      // the text sits at the glyph column, where the hairline starts.
      final slot = find.byType(FormDragHandle);
      final rowFinder = find.byType(FormPickerRow);
      expect(
        tester.getSize(slot),
        Size(FormMetrics.dragHandleSlot, FormMetrics.dragHandleSlot),
      );
      expect(tester.getTopLeft(slot).dx, tester.getTopLeft(rowFinder).dx);
      expect(
        tester.getTopLeft(find.text('#3F51B5')).dx,
        tester.getTopLeft(rowFinder).dx + FormMetrics.dividerIndentGlyph,
      );
      expect(tester.getSize(rowFinder).height, FormMetrics.rowMinHeight);
      expect(
        tester.widget<FormPickerRow>(rowFinder).dividerIndent,
        FormMetrics.dividerIndentGlyph,
      );
      final delete = find.bySemanticsIdentifier('palette-delete-3f51b5');
      expect(tester.getRect(delete).right, tester.getRect(rowFinder).right);
      // Three targets, each its own: the handle is not a tap, the delete is
      // not the row's.
      await tester.tap(find.bySemanticsIdentifier('palette-handle-3f51b5'));
      expect(taps, 0);
      await tester.tap(find.bySemanticsIdentifier('palette-row-3f51b5'));
      expect(taps, 1);
      await tester.tap(find.bySemanticsIdentifier('palette-delete-3f51b5'));
      expect((taps, deletes), (1, 1));
    });

    testWidgets('a locked handle greys in place and drags nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const Row(
            children: [
              FormDragHandle(
                index: 0,
                enabled: false,
                label: 'Drag to reorder',
                identifier: 'filter-preset-handle-p1',
              ),
            ],
          ),
        ),
      );
      // Still there, still 48 dp: the row keeps its shape while a search
      // locks the list.
      expect(
        tester.getSize(find.byType(FormDragHandle)),
        Size(FormMetrics.dragHandleSlot, FormMetrics.dragHandleSlot),
      );
      expect(find.byType(ReorderableDragStartListener), findsNothing);
      expect(find.byIcon(Icons.drag_handle), findsOneWidget);
      expect(
        dataOf(tester, 'filter-preset-handle-p1').label,
        'Drag to reorder',
      );
    });

    group('the shared reorder handle', () {
      Future<void> pumpHandle(WidgetTester tester, ReorderHandle handle) =>
          tester.pumpWidget(host(Row(children: [handle])));

      Color outlineOf(WidgetTester tester) => Theme.of(
        tester.element(find.byType(ReorderHandle)),
      ).colorScheme.outline;

      Finder dimmer() => find.ancestor(
        of: find.byIcon(Icons.drag_handle),
        matching: find.byType(Opacity),
      );

      testWidgets('is a 48 dp target around an outline glyph, named by its '
          'label', (tester) async {
        await pumpHandle(
          tester,
          const ReorderHandle(index: 0, label: 'Reorder Gym'),
        );
        expect(
          tester.getSize(find.byType(ReorderHandle)),
          Size(FormMetrics.dragHandleSlot, FormMetrics.dragHandleSlot),
        );
        expect(
          tester.getSize(find.byType(ReorderableDragStartListener)),
          Size(FormMetrics.dragHandleSlot, FormMetrics.dragHandleSlot),
          reason: 'the whole target lifts the row, not only the glyph',
        );
        final glyph = tester.widget<Icon>(find.byIcon(Icons.drag_handle));
        expect(glyph.color, outlineOf(tester));
        expect(glyph.size, 24);
        expect(dimmer(), findsNothing);
        expect(find.bySemanticsLabel('Reorder Gym'), findsOneWidget);
      });

      testWidgets('disabled, it keeps its slot and dims the same glyph to '
          '38 %', (tester) async {
        await pumpHandle(tester, const ReorderHandle(enabled: false));
        expect(
          tester.getSize(find.byType(ReorderHandle)),
          Size(FormMetrics.dragHandleSlot, FormMetrics.dragHandleSlot),
        );
        expect(find.byType(ReorderableDragStartListener), findsNothing);
        expect(
          tester.widget<Icon>(find.byIcon(Icons.drag_handle)).color,
          outlineOf(tester),
        );
        expect(
          tester.widget<Opacity>(dimmer()).opacity,
          FormMetrics.disabledOpacity,
        );
      });

      // An API trap a review found: every live caller passed `index: null`
      // when disabled, and a caller that did not got a handle that dragged.
      testWidgets('disabled with an index, it still lifts nothing', (
        tester,
      ) async {
        await pumpHandle(
          tester,
          const ReorderHandle(index: 0, enabled: false, label: 'Reorder Gym'),
        );
        expect(find.byType(ReorderableDragStartListener), findsNothing);
        expect(
          tester.widget<Opacity>(dimmer()).opacity,
          FormMetrics.disabledOpacity,
        );
      });
    });

    testWidgets('a row shell rounds the ends only and draws a hairline under '
        'every row but the last', (tester) async {
      Widget shells({required bool trailingGap}) => MaterialApp(
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < 3; i++)
                FormRowShell(
                  first: i == 0,
                  last: i == 2,
                  trailingGap: trailingGap,
                  child: FormCheckRow(
                    label: 'Row $i',
                    checked: false,
                    exclusive: true,
                    onChanged: (_) {},
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(shells(trailingGap: false));
      final materials = tester
          .widgetList<Material>(
            find.descendant(
              of: find.byType(FormRowShell),
              matching: find.byType(Material),
            ),
          )
          .where((m) => m.type == MaterialType.card)
          .toList();
      expect(materials, hasLength(2), reason: 'only the ends are clipped');
      final radius = Radius.circular(RowMetrics.groupRadius);
      expect(materials.first.borderRadius, BorderRadius.vertical(top: radius));
      expect(
        materials.last.borderRadius,
        BorderRadius.vertical(bottom: radius),
      );
      expect(find.byType(Divider), findsNWidgets(2));
      // The hairline sits at the child's own indent, as in a group.
      final divider = tester.widget<Divider>(find.byType(Divider).first);
      expect(divider.indent, FormMetrics.dividerIndentPlain);
      // Three shells, no air between them, none below the last.
      final tops = [
        for (var i = 0; i < 3; i++) tester.getTopLeft(find.text('Row $i')).dy,
      ];
      expect(tops[1] - tops[0], FormMetrics.rowMinHeight + 1);
      expect(tops[2] - tops[1], FormMetrics.rowMinHeight + 1);
      expect(
        tester.getSize(find.byType(FormRowShell).last).height,
        FormMetrics.rowMinHeight,
      );

      await tester.pumpWidget(shells(trailingGap: true));
      expect(
        tester.getSize(find.byType(FormRowShell).last).height,
        FormMetrics.rowMinHeight + RowMetrics.groupGap,
      );
    });

    testWidgets("a search row's field carries its id and its clear button is "
        'a second node that empties it', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        host(
          FormSearchRow(
            controller: controller,
            hint: 'Search categories',
            clearTooltip: 'Clear search',
            identifier: 'category-pick-search',
            onChanged: changes.add,
          ),
        ),
      );
      expect(
        dataOf(tester, 'category-pick-search').flagsCollection.isTextField,
        isTrue,
      );
      expect(find.byTooltip('Clear search'), findsNothing);
      final fieldWidth = tester.getSize(find.byType(TextField)).width;

      await tester.enterText(find.byType(TextField), 'gym');
      await tester.pump();

      expect(changes, ['gym']);
      expect(find.byTooltip('Clear search'), findsOneWidget);
      expect(tester.getSize(find.byType(TextField)).width, fieldWidth);
      expect(
        dataOf(tester, 'category-pick-search').label,
        isNot(contains('Clear search')),
      );

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();

      expect(controller.text, isEmpty);
      expect(changes.last, '');
      expect(find.byTooltip('Clear search'), findsNothing);
    });

    testWidgets("a tap at the search row's top or bottom edge focuses the "
        'field, and a tap outside unfocuses it', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          FormSearchRow(
            controller: controller,
            hint: 'Search categories',
            clearTooltip: 'Clear search',
            onChanged: (_) {},
          ),
        ),
      );
      final rect = tester.getRect(find.byType(FormSearchRow));
      expect(rect.height, FormMetrics.rowMinHeight);
      FocusNode node() =>
          tester.widget<EditableText>(find.byType(EditableText)).focusNode;

      await tester.tapAt(Offset(rect.center.dx, rect.top + 2));
      await tester.pump();
      expect(node().hasFocus, isTrue);

      // Below the group: the pointer lands on nothing, and the field still
      // hears it through its tap region.
      await tester.tapAt(Offset(rect.center.dx, rect.bottom + 120));
      await tester.pump();
      expect(node().hasFocus, isFalse);

      await tester.tapAt(Offset(rect.center.dx, rect.bottom - 2));
      await tester.pump();
      expect(node().hasFocus, isTrue);
    });

    testWidgets("a check row's caption clamps at two lines at 200 %", (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      const caption =
          'Mit Anwesenheit · Verpasst · Wiederkehrend · Mit Geld · '
          'Mit Beschreibung · Gezählt · Nicht beendet';
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: FormRowGroup(
              children: [
                FormCheckRow(
                  label: 'Verpasste Einheiten',
                  caption: caption,
                  checked: false,
                  exclusive: true,
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text(caption));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      // Two 36 px lines, not the four the words would need.
      expect(
        tester.getSize(find.text(caption)).height,
        lessThanOrEqualTo(2 * 18 * 2.0 + 1),
      );
    });

    // With an id the field's node is the id's merged one, which the labelled
    // guideline judges; without, the guideline leaves a text field out and
    // the label is the pin.
    for (final identifier in const [null, 'category-pick-search']) {
      testWidgets("a search row's field keeps its hint as its name once text "
          'is typed (id: $identifier)', (tester) async {
        final semantics = tester.ensureSemantics();
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            FormSearchRow(
              controller: controller,
              hint: 'Search categories',
              clearTooltip: 'Clear search',
              identifier: identifier,
              onChanged: (_) {},
            ),
          ),
        );
        SemanticsData field() =>
            tester.getSemantics(find.byType(EditableText)).getSemanticsData();
        expect(field().flagsCollection.isTextField, isTrue);
        expect(field().label, 'Search categories');
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        await tester.enterText(find.byType(TextField), 'yoga');
        // Past the hint's fade, after which it leaves the tree's semantics.
        await tester.pumpAndSettle();

        expect(field().label, 'Search categories');
        expect(field().value, 'yoga');
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });
    }

    testWidgets('a search row never autofocuses', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          FormSearchRow(
            controller: controller,
            hint: 'Search',
            clearTooltip: 'Clear search',
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isFalse,
      );
    });

    testWidgets("a search row's focus node is its field's, so a caller that "
        'reveals the row can focus it', (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        host(
          FormSearchRow(
            controller: controller,
            focusNode: focusNode,
            hint: 'Search',
            clearTooltip: 'Clear search',
            onChanged: (_) {},
          ),
        ),
      );
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode, same(focusNode));
      expect(focusNode.hasFocus, isFalse);

      focusNode.requestFocus();
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
    });

    FormMenuRow<int> repeatRow({ValueChanged<int>? onSelected}) =>
        FormMenuRow<int>(
          glyph: Icons.repeat_rounded,
          label: 'Repeat',
          value: 'Recurring',
          selected: 2,
          identifier: 'filter-repeat',
          menuWidth: 220,
          items: const [
            FormMenuItem(
              value: 1,
              label: 'All',
              identifier: 'filter-repeat-all',
            ),
            FormMenuItem(
              value: 2,
              label: 'Recurring',
              icon: Icons.repeat_rounded,
              identifier: 'filter-repeat-recurring',
            ),
          ],
          onSelected: onSelected ?? (_) {},
        );

    /// A group inset from the screen edges as a sheet's is, so the menu's
    /// right edge has somewhere to align to short of the screen.
    Widget sheetLike(Widget row, {Alignment alignment = Alignment.topCenter}) =>
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: alignment,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: RowMetrics.groupInset,
                ),
                child: FormRowGroup(children: [row]),
              ),
            ),
          ),
        );

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.bySemanticsIdentifier('filter-repeat'));
      await tester.pumpAndSettle();
    }

    testWidgets('a menu row gone while its menu is up is not answered', (
      tester,
    ) async {
      // A sheet closed by a sync while its Count menu is up: the pick has no
      // caller left to reach.
      var shown = true;
      late StateSetter setShown;
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setShown = setState;
                return shown
                    ? FormRowGroup(
                        children: [repeatRow(onSelected: (_) => calls++)],
                      )
                    : const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await openMenu(tester);
      setShown(() => shown = false);
      await tester.pump();
      await tester.tap(find.bySemanticsIdentifier('filter-repeat-all'));
      await tester.pumpAndSettle();
      expect(calls, 0);
    });

    testWidgets("a menu row's items are radio nodes with ids and the current "
        'one checked', (tester) async {
      int? picked;
      await tester.pumpWidget(
        sheetLike(repeatRow(onSelected: (v) => picked = v)),
      );
      await openMenu(tester);

      final current = dataOf(tester, 'filter-repeat-recurring');
      expect(current.role, SemanticsRole.menuItemRadio);
      expect(current.flagsCollection.isChecked, CheckedState.isTrue);
      expect(current.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(current.label, contains('Recurring'));
      final other = dataOf(tester, 'filter-repeat-all');
      expect(other.role, SemanticsRole.menuItemRadio);
      expect(other.flagsCollection.isChecked, CheckedState.isFalse);
      expect(
        find.descendant(
          of: find.byType(FormMenuChoiceItem<int>),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsIdentifier('filter-repeat-all'));
      await tester.pumpAndSettle();

      expect(picked, 1);
      expect(find.byType(FormMenuChoiceItem<int>), findsNothing);
    });

    group('showFormMenu items', () {
      const error = Color(0xFFB3261E);
      String? picked;
      var closed = false;

      Future<void> openActions(WidgetTester tester) async {
        picked = null;
        closed = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    picked = await showFormMenu<String>(
                      context,
                      selected: null,
                      menuWidth: FormMetrics.menuWidth,
                      items: const [
                        FormMenuItem(
                          value: 'edit',
                          label: 'Edit',
                          icon: Icons.edit_outlined,
                          identifier: 'menu-edit',
                        ),
                        FormMenuItem(
                          value: 'top',
                          label: 'Move to top',
                          icon: Icons.vertical_align_top_rounded,
                          identifier: 'menu-top',
                          enabled: false,
                          color: error,
                        ),
                        FormMenuItem(
                          value: 'delete',
                          label: 'Delete…',
                          icon: Icons.delete_outline_rounded,
                          identifier: 'menu-delete',
                          color: error,
                        ),
                      ],
                    );
                    closed = true;
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      Color? labelColor(WidgetTester tester, String label) =>
          tester.widget<Text>(find.text(label)).style?.color;

      Color? glyphColor(WidgetTester tester, IconData glyph) =>
          tester.widget<Icon>(find.byIcon(glyph)).color;

      testWidgets('a disabled item stays a radio node with its id, announced '
          'disabled, and a tap on it picks nothing', (tester) async {
        await openActions(tester);

        final off = dataOf(tester, 'menu-top');
        expect(off.role, SemanticsRole.menuItemRadio);
        expect(off.label, contains('Move to top'));
        expect(off.flagsCollection.isEnabled, Tristate.isFalse);
        expect(off.hasAction(SemanticsAction.tap), isFalse);

        await tester.tap(find.text('Move to top'));
        await tester.pumpAndSettle();
        expect(closed, isFalse, reason: 'the menu stays open');
        expect(find.byType(FormMenuChoiceItem<String>), findsNWidgets(3));

        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        expect((closed, picked), (true, 'edit'));
      });

      testWidgets('a disabled item dims its label to 38 % and drops its '
          'colour', (tester) async {
        await openActions(tester);
        final onSurface = Theme.of(
          tester.element(find.text('Move to top')),
        ).colorScheme.onSurface;
        expect(
          labelColor(tester, 'Move to top'),
          onSurface.withValues(alpha: FormMetrics.disabledOpacity),
        );
        expect(
          glyphColor(tester, Icons.vertical_align_top_rounded),
          isNot(error),
        );
      });

      testWidgets('a coloured item draws its glyph and label in the colour', (
        tester,
      ) async {
        await openActions(tester);
        final on = dataOf(tester, 'menu-delete');
        expect(on.flagsCollection.isEnabled, Tristate.isTrue);
        expect(labelColor(tester, 'Delete…'), error);
        expect(glyphColor(tester, Icons.delete_outline_rounded), error);
      });

      testWidgets('an item that sets neither keeps the anatomy every existing '
          'caller sees', (tester) async {
        await openActions(tester);
        final plain = dataOf(tester, 'menu-edit');
        expect(plain.role, SemanticsRole.menuItemRadio);
        expect(plain.flagsCollection.isEnabled, Tristate.isTrue);
        expect(plain.hasAction(SemanticsAction.tap), isTrue);
        expect(labelColor(tester, 'Edit'), isNull);
        expect(
          glyphColor(tester, Icons.edit_outlined),
          Theme.of(
            tester.element(find.text('Edit')),
          ).colorScheme.onSurfaceVariant,
        );
        const defaults = FormMenuItem(value: 1, label: 'A');
        expect(
          (defaults.enabled, defaults.color, defaults.dividerBefore),
          (true, null, false),
        );
        expect(find.byType(PopupMenuDivider), findsNothing);
      });

      /// A menu of two items, the second set apart by a divider when
      /// [divided], opened from a 48 dp anchor whose room below holds the
      /// two rows and the padding with [spare] dp left over.
      Future<void> openDivided(
        WidgetTester tester, {
        required bool divided,
        double spare = 200,
      }) async {
        picked = null;
        const anchorHeight = 48.0;
        final room = formMenuHeight(2) + spare;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: constraints.maxHeight - room - anchorHeight,
                      height: anchorHeight,
                      child: Builder(
                        builder: (context) => TextButton(
                          onPressed: () async {
                            picked = await showFormMenu<String>(
                              context,
                              selected: 'unit',
                              menuWidth: FormMetrics.menuWidth,
                              items: [
                                const FormMenuItem(
                                  value: 'unit',
                                  label: 'Every week',
                                  identifier: 'menu-unit',
                                ),
                                FormMenuItem(
                                  value: 'custom',
                                  label: 'Custom…',
                                  identifier: 'menu-custom',
                                  dividerBefore: divided,
                                ),
                              ],
                            );
                          },
                          child: const Text('Open'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      testWidgets('dividerBefore draws one menu divider right before its '
          'item, and the item still picks', (tester) async {
        await openDivided(tester, divided: true);
        final divider = find.byType(PopupMenuDivider);
        expect(divider, findsOneWidget);
        expect(
          tester.widget<PopupMenuDivider>(divider).height,
          AppTheme.menuDividerHeight,
        );
        final unit = tester.getRect(find.text('Every week'));
        final custom = tester.getRect(find.text('Custom…'));
        final line = tester.getRect(divider);
        expect(line.top, greaterThanOrEqualTo(unit.bottom));
        expect(line.bottom, lessThanOrEqualTo(custom.top));
        expect(dataOf(tester, 'menu-custom').role, SemanticsRole.menuItemRadio);

        await tester.tap(find.text('Custom…'));
        await tester.pumpAndSettle();
        expect(picked, 'custom');
      });

      testWidgets('the divider counts in the flip: a menu that fits below '
          'without it opens above with it', (tester) async {
        final spare = AppTheme.menuDividerHeight / 2;
        await openDivided(tester, divided: false, spare: spare);
        final anchor = tester.getRect(find.text('Open'));
        expect(
          tester.getRect(find.text('Every week')).top,
          greaterThan(anchor.bottom),
          reason: 'it fits below without the divider',
        );
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();

        await openDivided(tester, divided: true, spare: spare);
        expect(
          tester.getRect(find.text('Custom…')).bottom,
          lessThan(tester.getRect(find.text('Open')).top),
          reason: 'with the divider it does not, and flips above',
        );
      });
    });

    testWidgets('the menu opens right-aligned with the group, under the row '
        'while there is room', (tester) async {
      await tester.pumpWidget(sheetLike(repeatRow()));
      final rowRect = tester.getRect(find.byType(FormPickerRow));
      final groupRect = tester.getRect(find.byType(FormRowGroup));
      await openMenu(tester);

      final items = find.byType(FormMenuChoiceItem<int>);
      final first = tester.getRect(items.first);
      // The popup sizes to its labels in 56 px steps between the floor and
      // the cap; the test font's 15 px glyphs put "Recurring" just past 220.
      expect(first.width, inInclusiveRange(220, FormMetrics.menuMaxWidth));
      expect(first.right, moreOrLessEquals(groupRect.right, epsilon: 0.5));
      expect(
        first.top,
        moreOrLessEquals(
          rowRect.bottom + FormMetrics.menuPadding.top,
          epsilon: 0.5,
        ),
      );
      expect(first.height, FormMetrics.menuRowHeight);
    });

    testWidgets('a long label widens the menu past menuWidth up to the cap, '
        'still on the group\'s right edge', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: RowMetrics.groupInset,
              ),
              child: FormRowGroup(
                children: [
                  FormMenuRow<int>(
                    glyph: Icons.repeat_rounded,
                    label: 'Wiederholung',
                    value: 'Alle',
                    selected: 1,
                    identifier: 'filter-repeat',
                    menuWidth: 220,
                    items: const [
                      FormMenuItem(value: 1, label: 'Alle'),
                      FormMenuItem(
                        value: 2,
                        label: 'Wiederkehrend',
                        icon: Icons.repeat_rounded,
                      ),
                    ],
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final groupRect = tester.getRect(find.byType(FormRowGroup));
      await openMenu(tester);

      // The test font's 30 px glyphs push the label past even the cap, so
      // what this pins is the widening itself and the edge it keeps; that
      // Roboto then fits the word on one line is the device pass's fact.
      final item = tester.getRect(find.byType(FormMenuChoiceItem<int>).first);
      expect(item.width, FormMetrics.menuMaxWidth);
      expect(item.right, moreOrLessEquals(groupRect.right, epsilon: 0.5));
    });

    testWidgets('the menu opens above the row when there is no room below', (
      tester,
    ) async {
      await tester.pumpWidget(
        sheetLike(repeatRow(), alignment: Alignment.bottomCenter),
      );
      final rowRect = tester.getRect(find.byType(FormPickerRow));
      await openMenu(tester);

      final last = tester.getRect(find.byType(FormMenuChoiceItem<int>).last);
      expect(
        last.bottom + FormMetrics.menuPadding.bottom,
        lessThanOrEqualTo(rowRect.top + 0.5),
      );
    });

    testWidgets('a menu row drops focus before it opens', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: focusNode),
                FormRowGroup(children: [repeatRow()]),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      await openMenu(tester);
      // The route holds focus while open, so the check runs once it is gone:
      // a focus dropped only by the push would come back with the pop.
      await tester.tapAt(const Offset(5, 590));
      await tester.pumpAndSettle();

      expect(find.byType(FormMenuChoiceItem<int>), findsNothing);
      expect(focusNode.hasFocus, isFalse);
    });

    testWidgets('a disabled menu row is faded, inert and not enabled, and '
        'opens nothing', (tester) async {
      await tester.pumpWidget(
        sheetLike(
          FormMenuRow<int>(
            glyph: Icons.no_food_rounded,
            label: 'Fasting rows',
            value: 'Periods',
            selected: 2,
            identifier: 'agenda-filter-fasting-rows',
            menuWidth: 220,
            items: const [
              FormMenuItem(
                value: 1,
                label: 'Every day',
                identifier: 'agenda-filter-fasting-rows-every-day',
              ),
              FormMenuItem(
                value: 2,
                label: 'Periods',
                identifier: 'agenda-filter-fasting-rows-periods',
              ),
            ],
            onSelected: null,
          ),
        ),
      );
      // The glyph, the label, the value and the chevron each fade.
      for (final part in [
        find.byIcon(Icons.no_food_rounded),
        find.text('Fasting rows'),
        find.text('Periods'),
        find.byIcon(Icons.chevron_right),
      ]) {
        final opacity = tester.widget<Opacity>(
          find.ancestor(of: part, matching: find.byType(Opacity)),
        );
        expect(opacity.opacity, FormMetrics.disabledOpacity, reason: '$part');
      }
      final well = tester.widget<InkWell>(
        find.descendant(
          of: find.byType(FormMenuRow<int>),
          matching: find.byType(InkWell),
        ),
      );
      expect(well.onTap, isNull);
      final data = dataOf(tester, 'agenda-filter-fasting-rows');
      expect(data.label, contains('Fasting rows'));
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);

      await tester.tap(
        find.bySemanticsIdentifier('agenda-filter-fasting-rows'),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FormMenuChoiceItem<int>), findsNothing);
      expect(find.text('Every day'), findsNothing);
    });

    testWidgets('a menu row\'s caption is a line of its one node, and keeps '
        'full onSurfaceVariant while the rest of a disabled row dims: it is '
        'the reason the row is off', (tester) async {
      FormMenuRow<int> countsAs({ValueChanged<int>? onSelected}) =>
          FormMenuRow<int>(
            glyph: Icons.timelapse_rounded,
            label: 'Counts as',
            value: 'Off',
            caption: 'Suggested: 1 h',
            selected: 0,
            identifier: 'category-editor-counts-as',
            menuWidth: 220,
            items: const [FormMenuItem(value: 0, label: 'Off')],
            onSelected: onSelected,
          );
      await tester.pumpWidget(sheetLike(countsAs(onSelected: (_) {})));
      final data = dataOf(tester, 'category-editor-counts-as');
      expect(data.label, contains('Counts as'));
      expect(data.label, contains('Off'));
      expect(data.label, contains('Suggested: 1 h'));
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      final caption = find.text('Suggested: 1 h');
      expect(
        find.ancestor(of: caption, matching: find.byType(Opacity)),
        findsNothing,
      );
      final enabledHeight = tester
          .getSize(find.bySemanticsIdentifier('category-editor-counts-as'))
          .height;

      await tester.pumpWidget(sheetLike(countsAs()));
      expect(
        find.ancestor(of: caption, matching: find.byType(Opacity)),
        findsNothing,
      );
      final colorScheme = Theme.of(tester.element(caption)).colorScheme;
      expect(
        tester.widget<Text>(caption).style?.color,
        colorScheme.onSurfaceVariant,
      );
      expect(colorScheme.onSurfaceVariant.a, 1.0);
      // The label beside it does fade.
      expect(
        tester
            .widget<Opacity>(
              find.ancestor(
                of: find.text('Counts as'),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        FormMetrics.disabledOpacity,
      );
      expect(
        dataOf(tester, 'category-editor-counts-as').label,
        contains('Suggested: 1 h'),
      );
      // Disabled in place: the caption keeps its line.
      expect(
        tester
            .getSize(find.bySemanticsIdentifier('category-editor-counts-as'))
            .height,
        enabledHeight,
      );
    });

    testWidgets('a menu row\'s hint lands on its one node, disabled or not; '
        'without one the node is what it was', (tester) async {
      const id = 'check-editor-match';
      FormMenuRow<int> keptWhen({String? hint, bool live = false}) =>
          FormMenuRow<int>(
            glyph: Icons.rule_rounded,
            label: 'Kept when',
            value: 'All rules',
            selected: 0,
            identifier: id,
            menuWidth: 220,
            items: const [FormMenuItem(value: 0, label: 'All rules')],
            onSelected: live ? (_) {} : null,
            semanticsHint: hint,
          );
      Iterable<SemanticsNode> nodes() => find.semantics
          .byPredicate(
            (node) =>
                !node.isMergedIntoParent &&
                node.getSemanticsData().identifier == id,
          )
          .evaluate();

      for (final live in [false, true]) {
        await tester.pumpWidget(sheetLike(keptWhen(live: live)));
        final plain = dataOf(tester, id);
        expect(plain.hint, isEmpty);
        expect(nodes(), hasLength(1));

        await tester.pumpWidget(
          sheetLike(keptWhen(hint: 'Needs two rules', live: live)),
        );
        final hinted = dataOf(tester, id);
        expect(nodes(), hasLength(1), reason: 'no second node');
        expect(hinted.hint, 'Needs two rules');
        expect(hinted.label, plain.label);
        expect(hinted.flagsCollection, plain.flagsCollection);
        expect(
          hinted.hasAction(SemanticsAction.tap),
          plain.hasAction(SemanticsAction.tap),
        );
        expect(
          hinted.flagsCollection.isEnabled,
          live ? isNot(Tristate.isFalse) : Tristate.isFalse,
        );
      }
    });

    testWidgets('a menu row\'s spoken label replaces its drawn words on its '
        'one node; without one the node is what it was', (tester) async {
      const id = 'chart-setup-range';
      FormMenuRow<int> opensOn({String? spoken}) => FormMenuRow<int>(
        glyph: Icons.history_rounded,
        label: 'Opens on',
        value: '1Y',
        selected: 0,
        identifier: id,
        menuWidth: 220,
        items: const [FormMenuItem(value: 0, label: '1 year')],
        onSelected: (_) {},
        semanticsLabel: spoken,
      );
      Iterable<SemanticsNode> nodes() => find.semantics
          .byPredicate(
            (node) =>
                !node.isMergedIntoParent &&
                node.getSemanticsData().identifier == id,
          )
          .evaluate();

      await tester.pumpWidget(sheetLike(opensOn()));
      final plain = dataOf(tester, id);
      expect(plain.label, contains('Opens on'));
      expect(plain.label, contains('1Y'));
      expect(nodes(), hasLength(1));

      await tester.pumpWidget(sheetLike(opensOn(spoken: 'Opens on, 1 year')));
      final spoken = dataOf(tester, id);
      expect(nodes(), hasLength(1), reason: 'no second node');
      expect(spoken.label, 'Opens on, 1 year');
      expect(spoken.flagsCollection.isButton, isTrue);
      expect(spoken.hasAction(SemanticsAction.tap), isTrue);
    });
  });

  SemanticsData dataOf(WidgetTester tester, String id) =>
      tester.getSemantics(find.bySemanticsIdentifier(id)).getSemanticsData();

  /// A 360 × 780 phone at 200 % (or [textScale]), the group inset from the
  /// edges and free to grow downwards, as a sheet's scrolling body holds it.
  Future<void> pumpOnNarrowPhoneAtDouble(
    WidgetTester tester,
    Widget row, {
    double textScale = 2.0,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            child: FormRowGroup(children: [row]),
          ),
        ),
      ),
    );
  }

  group('entry row', () {
    late TextEditingController controller;
    setUp(() => controller = TextEditingController());
    tearDown(() => controller.dispose());

    FormEntryRow entry({
      FormTrailingButton? trailingButton,
      bool reserveTrailingSlot = false,
      bool keepFocusOnSubmit = false,
      bool enabled = true,
      String? identifier,
      ValueChanged<String>? onSubmitted,
      String hint = 'New term',
    }) => FormEntryRow(
      glyph: Icons.add_rounded,
      controller: controller,
      hint: hint,
      enabled: enabled,
      textInputAction: TextInputAction.done,
      keepFocusOnSubmit: keepFocusOnSubmit,
      trailingButton: trailingButton,
      reserveTrailingSlot: reserveTrailingSlot,
      identifier: identifier,
      onSubmitted: onSubmitted,
    );

    FocusNode node(WidgetTester tester) =>
        tester.widget<EditableText>(find.byType(EditableText)).focusNode;

    testWidgets('the row is at least 48 dp and its field fills it', (
      tester,
    ) async {
      await tester.pumpWidget(host(entry()));
      final row = tester.getRect(find.byType(FormEntryRow));
      final field = tester.getRect(find.byType(TextField));
      expect(row.height, greaterThanOrEqualTo(FormMetrics.rowMinHeight));
      expect(field.height, row.height);

      await tester.tapAt(Offset(field.center.dx, row.top + 2));
      await tester.pump();
      expect(node(tester).hasFocus, isTrue);
    });

    testWidgets('its formatters reach the field', (tester) async {
      await tester.pumpWidget(
        host(
          FormEntryRow(
            glyph: Icons.add_rounded,
            controller: controller,
            hint: 'New term',
            inputFormatters: [FilteringTextInputFormatter.deny('x')],
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'axb');
      expect(controller.text, 'ab');
    });

    testWidgets('its keyboard and autocorrect reach the field; both default '
        'to a text field\'s', (tester) async {
      await tester.pumpWidget(host(entry()));
      var field = tester.widget<TextField>(find.byType(TextField));
      expect(field.keyboardType, TextInputType.text);
      expect(field.autocorrect, isTrue);
      expect(field.enableSuggestions, isTrue);

      await tester.pumpWidget(
        host(
          FormEntryRow(
            glyph: Icons.add_rounded,
            controller: controller,
            hint: 'Goal',
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            autocorrect: false,
          ),
        ),
      );
      field = tester.widget<TextField>(find.byType(TextField));
      expect(
        field.keyboardType,
        const TextInputType.numberWithOptions(signed: true, decimal: true),
      );
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
    });

    testWidgets('its scroll padding and hint lines reach the field; they '
        'default to a text field\'s', (tester) async {
      await tester.pumpWidget(host(entry()));
      var field = tester.widget<TextField>(find.byType(TextField));
      expect(field.scrollPadding, const TextField().scrollPadding);
      expect(field.decoration!.hintMaxLines, isNull);
      expect(field.maxLines, 1);
      expect(field.minLines, isNull);

      await tester.pumpWidget(
        host(
          FormEntryRow(
            glyph: Icons.add_rounded,
            controller: controller,
            hint: 'Label, like kg',
            hintMaxLines: 2,
            scrollPadding: EdgeInsets.zero,
          ),
        ),
      );
      field = tester.widget<TextField>(find.byType(TextField));
      expect(field.scrollPadding, EdgeInsets.zero);
      expect(field.decoration!.hintMaxLines, 2);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('with more lines it grows with the text to as many, then '
          'scrolls inside itself, its glyph on the first line: text scale '
          '$scale', (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 780);
        Widget row({
          required int maxLines,
        }) => MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: FormEntryRow(
            glyph: Icons.add_rounded,
            controller: controller,
            hint:
                'A hint far too long for the one line that a phone has for it',
            maxLines: maxLines,
          ),
        );
        double height() => tester.getSize(find.byType(FormEntryRow)).height;
        double glyph() => tester.getCenter(find.byType(FormGlyph)).dy;

        await tester.pumpWidget(host(row(maxLines: 1)));
        final (oneLine, onIt) = (height(), glyph());
        await tester.pumpWidget(host(row(maxLines: 3)));
        expect(height(), oneLine, reason: 'a long hint takes no second line');
        expect(glyph(), onIt);

        final line = FormMetrics.labelLineHeight * scale;
        for (final (text, lines) in [
          ('a', 1),
          ('a\nb', 2),
          ('a\nb\nc', 3),
          ('a\nb\nc\nd', 3),
        ]) {
          await tester.enterText(find.byType(TextField), text);
          await tester.pumpAndSettle();
          expect(controller.text, text);
          expect(
            height(),
            moreOrLessEquals(oneLine + (lines - 1) * line),
            reason: text,
          );
          expect(glyph(), onIt, reason: text);
        }
      });
    }

    testWidgets('hint templates size the row by the tallest, unseen and '
        'unread; the field keeps its top', (tester) async {
      final handle = tester.ensureSemantics();
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      const long = 'A hint long enough to take a second line on a phone';
      FormEntryRow row(String hint) => FormEntryRow(
        glyph: Icons.add_rounded,
        controller: controller,
        hint: hint,
        hintMaxLines: 2,
        hintTemplates: const [long, 'Short'],
      );
      await tester.pumpWidget(host(row('Short')));
      expect(find.byType(TextField), findsNWidgets(3));
      expect(find.bySemanticsLabel(long), findsNothing);
      final short = tester.getRect(find.byType(FormEntryRow));
      final shortField = tester.getTopLeft(find.byType(TextField).last);

      await tester.pumpWidget(host(row(long)));
      expect(tester.getRect(find.byType(FormEntryRow)), short);
      expect(tester.getTopLeft(find.byType(TextField).last), shortField);
      expect(
        tester.getSize(find.byType(TextField).last).height,
        greaterThan(FormMetrics.rowMinHeight),
      );
      handle.dispose();
    });

    testWidgets('the trailing slot keeps its width with and without a button', (
      tester,
    ) async {
      await tester.pumpWidget(host(entry(reserveTrailingSlot: true)));
      final reserved = tester.getSize(find.byType(TextField)).width;

      await tester.pumpWidget(
        host(
          entry(
            reserveTrailingSlot: true,
            trailingButton: FormTrailingButton(
              icon: Icons.check_rounded,
              tooltip: 'Done',
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.byTooltip('Done'), findsOneWidget);
      expect(tester.getSize(find.byType(TextField)).width, reserved);

      // Without a slot to keep, the row ends at its end padding.
      await tester.pumpWidget(host(entry()));
      expect(
        tester.getSize(find.byType(TextField)).width,
        reserved + FormMetrics.trailingButtonSize - FormMetrics.rowEndPadding,
      );
    });

    for (final keep in const [true, false]) {
      testWidgets('Enter submits and ${keep ? 'keeps' : 'drops'} the focus '
          '(keepFocusOnSubmit: $keep)', (tester) async {
        final submitted = <String>[];
        await tester.pumpWidget(
          host(entry(keepFocusOnSubmit: keep, onSubmitted: submitted.add)),
        );
        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.enterText(find.byType(TextField), 'Squat');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(submitted, ['Squat']);
        expect(node(tester).hasFocus, keep);
      });
    }

    testWidgets("the identifier sits on the field's node, and the hint names "
        'it once text is typed', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          entry(
            identifier: 'vocabulary-composer-field',
            reserveTrailingSlot: true,
            trailingButton: FormTrailingButton(
              icon: Icons.check_rounded,
              tooltip: 'Done',
              onPressed: () {},
            ),
          ),
        ),
      );
      final data = dataOf(tester, 'vocabulary-composer-field');
      expect(data.flagsCollection.isTextField, isTrue);
      expect(data.label, 'New term');
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tester.enterText(find.byType(TextField), 'Squat');
      await tester.pumpAndSettle();

      final typed = dataOf(tester, 'vocabulary-composer-field');
      expect(typed.label, 'New term');
      expect(typed.value, 'Squat');
      expect(typed.label, isNot(contains('Done')));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('a disabled row dims in place and takes no input', (
      tester,
    ) async {
      await tester.pumpWidget(host(entry()));
      final enabledHeight = tester.getSize(find.byType(FormEntryRow)).height;

      await tester.pumpWidget(host(entry(enabled: false)));
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.getSize(find.byType(FormEntryRow)).height, enabledHeight);
      final opacity = tester.widget<Opacity>(
        find.ancestor(
          of: find.byType(TextField),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, FormMetrics.disabledOpacity);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

      await tester.tap(find.byType(TextField), warnIfMissed: false);
      await tester.pump();
      expect(node(tester).hasFocus, isFalse);
    });

    testWidgets('German at 200 % on a 360 phone does not overflow', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      controller.text = 'Bankdrücken mit Kurzhanteln auf der Schrägbank';
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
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
                  entry(
                    hint: 'Neuer Begriff',
                    reserveTrailingSlot: true,
                    trailingButton: FormTrailingButton(
                      icon: Icons.check_rounded,
                      tooltip: 'Fertig',
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(FormEntryRow)).height,
        greaterThanOrEqualTo(FormMetrics.rowMinHeight),
      );
      expect(
        tester.getRect(find.byType(FormEntryRow)).right,
        lessThanOrEqualTo(360),
      );
    });

    test(
      'a switched-off label holds 4.5:1 on the row group in both themes',
      () {
        for (final theme in [AppTheme.light(), AppTheme.dark()]) {
          final scheme = theme.colorScheme;
          final ground = scheme.rowGroup;
          final ink = Color.alphaBlend(
            scheme.onSurface.withValues(
              alpha: FormMetrics.switchedOffTextAlpha,
            ),
            ground,
          );
          expect(
            MarkerContrast.contrastRatio(
              ink.computeLuminance(),
              ground.computeLuminance(),
            ),
            greaterThanOrEqualTo(4.5),
            reason: '${theme.brightness}',
          );
        }
      },
    );
  });

  testWidgets("a picker row's label takes the weight it is given", (
    tester,
  ) async {
    FontWeight? weightOf(String label) =>
        tester.widget<Text>(find.text(label)).style?.fontWeight;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormRowGroup(
            children: [
              FormPickerRow(glyph: Icons.list, label: 'Plain', onTap: () {}),
              FormPickerRow(
                glyph: Icons.list,
                label: 'Heading',
                labelWeight: FontWeight.w600,
                value: '3',
                onTap: () {},
              ),
              FormPickerRow(
                glyph: Icons.list,
                label: 'Check shaped',
                caption: 'caption',
                checkRowShape: true,
                labelWeight: FontWeight.w600,
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(weightOf('Plain'), FontWeight.w400);
    expect(weightOf('Heading'), FontWeight.w600);
    expect(weightOf('Check shaped'), FontWeight.w600);
  });

  group('stepper row', () {
    const less = 'alert-custom-less';
    const more = 'alert-custom-more';

    FormStepperRow stepper({
      String value = '45',
      VoidCallback? onDecrement,
      VoidCallback? onIncrement,
    }) => FormStepperRow(
      label: 'Minutes',
      value: value,
      decrementTooltip: 'Less time before',
      incrementTooltip: 'More time before',
      decrementIdentifier: less,
      incrementIdentifier: more,
      onDecrement: onDecrement,
      onIncrement: onIncrement,
    );

    testWidgets('each button carries its id and its tooltip and steps its own '
        'way', (tester) async {
      var value = 45;
      await tester.pumpWidget(
        host(stepper(onDecrement: () => value--, onIncrement: () => value++)),
      );
      final lessData = dataOf(tester, less);
      expect(lessData.identifier, less);
      expect(lessData.tooltip, 'Less time before');
      expect(lessData.hasAction(SemanticsAction.tap), isTrue);
      final moreData = dataOf(tester, more);
      expect(moreData.identifier, more);
      expect(moreData.tooltip, 'More time before');
      expect(moreData.hasAction(SemanticsAction.tap), isTrue);
      // The label and the value stay out of both buttons' nodes.
      expect(lessData.label, isEmpty);
      expect(moreData.label, isEmpty);
      expect(find.text('Minutes'), findsOneWidget);
      expect(find.text('45'), findsOneWidget);

      await tester.tap(find.bySemanticsIdentifier(more));
      await tester.tap(find.bySemanticsIdentifier(more));
      expect(value, 47);
      await tester.tap(find.bySemanticsIdentifier(less));
      expect(value, 46);
    });

    testWidgets('by default the label and the value are nodes of their own '
        'beside the two buttons', (tester) async {
      await tester.pumpWidget(
        host(stepper(onDecrement: () {}, onIncrement: () {})),
      );
      expect(stepper().valueInLabelNode, isFalse);
      expect(find.bySemanticsLabel('Minutes'), findsOneWidget);
      expect(find.bySemanticsLabel('45'), findsOneWidget);
      expect(find.bySemanticsLabel('Minutes\n45'), findsNothing);
    });

    testWidgets('valueInLabelNode: the label\'s node says the value after it, '
        'the value has no node, the buttons keep theirs; disabled, the node '
        'says so', (tester) async {
      for (final enabled in [true, false]) {
        await tester.pumpWidget(
          host(
            FormStepperRow(
              label: 'Minutes',
              value: '45',
              decrementTooltip: 'Less time before',
              incrementTooltip: 'More time before',
              decrementIdentifier: less,
              incrementIdentifier: more,
              onDecrement: () {},
              onIncrement: () {},
              enabled: enabled,
              valueInLabelNode: true,
            ),
          ),
        );
        final name = find.bySemanticsLabel('Minutes\n45');
        expect(name, findsOneWidget, reason: 'enabled $enabled');
        expect(find.bySemanticsLabel('Minutes'), findsNothing);
        expect(find.bySemanticsLabel('45'), findsNothing);
        expect(
          tester
              .getSemantics(name)
              .getSemanticsData()
              .flagsCollection
              .isEnabled,
          enabled ? Tristate.none : Tristate.isFalse,
          reason: 'enabled $enabled',
        );
        expect(dataOf(tester, less).tooltip, 'Less time before');
        expect(dataOf(tester, more).tooltip, 'More time before');
        expect(dataOf(tester, less).label, isEmpty);
        expect(dataOf(tester, more).label, isEmpty);
      }
    });

    testWidgets('each button is disabled on its own, in place', (tester) async {
      await tester.pumpWidget(
        host(stepper(onDecrement: () {}, onIncrement: () {})),
      );
      final lessRect = tester.getRect(find.byTooltip('Less time before'));
      final moreRect = tester.getRect(find.byTooltip('More time before'));

      Future<void> expectOnly(
        String enabledId, {
        required String disabledId,
      }) async {
        final disabled = dataOf(tester, disabledId);
        expect(disabled.hasAction(SemanticsAction.tap), isFalse);
        expect(disabled.flagsCollection.isEnabled, Tristate.isFalse);
        final enabled = dataOf(tester, enabledId);
        expect(enabled.hasAction(SemanticsAction.tap), isTrue);
        expect(enabled.flagsCollection.isEnabled, Tristate.isTrue);
        // Disabled, never hidden: both buttons are where they were.
        expect(tester.getRect(find.byTooltip('Less time before')), lessRect);
        expect(tester.getRect(find.byTooltip('More time before')), moreRect);
      }

      var steps = 0;
      await tester.pumpWidget(host(stepper(onIncrement: () => steps++)));
      await expectOnly(more, disabledId: less);
      await tester.tap(find.bySemanticsIdentifier(less), warnIfMissed: false);
      expect(steps, 0);
      await tester.tap(find.bySemanticsIdentifier(more));
      expect(steps, 1);

      await tester.pumpWidget(host(stepper(onDecrement: () => steps--)));
      await expectOnly(less, disabledId: more);
      await tester.tap(find.bySemanticsIdentifier(more), warnIfMissed: false);
      expect(steps, 1);
      await tester.tap(find.bySemanticsIdentifier(less));
      expect(steps, 0);
    });

    testWidgets('the row is 48 dp with a plain hairline, and the value box '
        'keeps the minus button still while the text changes', (tester) async {
      final row = stepper(
        value: '1 day',
        onDecrement: () {},
        onIncrement: () {},
      );
      await tester.pumpWidget(host(row));
      expect(
        tester.getSize(find.byType(FormStepperRow)).height,
        FormMetrics.rowMinHeight,
      );
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentPlain);
      expect(tester.getTopLeft(find.text('Minutes')).dx, RowMetrics.groupInset);
      final button = Size(
        FormMetrics.trailingButtonSize,
        FormMetrics.trailingButtonSize,
      );
      expect(tester.getSize(find.byTooltip('Less time before')), button);
      expect(tester.getSize(find.byTooltip('More time before')), button);
      final lessRect = tester.getRect(find.byTooltip('Less time before'));
      final moreRect = tester.getRect(find.byTooltip('More time before'));
      // "1 day" is narrower than the box, so the box is what parts the two.
      expect(moreRect.left - lessRect.right, FormMetrics.stepperValueMinWidth);
      final valueStyle = tester.widget<Text>(find.text('1 day')).style!;
      expect(valueStyle.fontSize, FormMetrics.labelSize);
      expect(valueStyle.fontWeight, FontWeight.w500);
      expect(valueStyle.fontFeatures, const [FontFeature.tabularFigures()]);

      await tester.pumpWidget(
        host(stepper(value: '9 days', onDecrement: () {}, onIncrement: () {})),
      );
      expect(tester.getRect(find.byTooltip('Less time before')), lessRect);
      expect(tester.getRect(find.byTooltip('More time before')), moreRect);
    });

    testWidgets('the value box is as wide as the widest value, laid out '
        'unseen, and the buttons stand still from the narrowest value to '
        'that one', (tester) async {
      FormStepperRow weeks(String value) => FormStepperRow(
        label: 'Repeat every',
        value: value,
        widestValue: '99 weeks',
        decrementTooltip: 'More frequent',
        incrementTooltip: 'Less frequent',
        onDecrement: () {},
        onIncrement: () {},
      );
      double box() =>
          tester.getRect(find.byTooltip('Less frequent')).left -
          tester.getRect(find.byTooltip('More frequent')).right;

      await tester.pumpWidget(host(weeks('1 week')));
      final lessRect = tester.getRect(find.byTooltip('More frequent'));
      final moreRect = tester.getRect(find.byTooltip('Less frequent'));
      final width = box();
      // Wider than the floor: "99 weeks" is, in the test font.
      expect(width, greaterThan(FormMetrics.stepperValueMinWidth));
      expect(find.text('99 weeks'), findsNothing);

      for (final value in ['12 weeks', '99 weeks', '1 week']) {
        await tester.pumpWidget(host(weeks(value)));
        expect(box(), width, reason: value);
        expect(
          tester.getRect(find.byTooltip('More frequent')),
          lessRect,
          reason: value,
        );
        expect(
          tester.getRect(find.byTooltip('Less frequent')),
          moreRect,
          reason: value,
        );
      }
    });

    testWidgets('at 200 % on a narrow phone a label that cannot sit beside '
        'the stepper whole drops it under itself, end-aligned, and nothing '
        'overflows', (tester) async {
      await pumpOnNarrowPhoneAtDouble(
        tester,
        FormStepperRow(
          label: 'Minuten',
          value: '45',
          widestValue: '59',
          decrementTooltip: 'Weniger Vorlauf',
          incrementTooltip: 'Mehr Vorlauf',
          onDecrement: () {},
          onIncrement: () {},
        ),
      );
      expect(tester.takeException(), isNull);
      // "Minuten" is one word, wider at this scale than the stepper leaves
      // beside it: whole on its one line, with the stepper under it.
      final label = tester.getRect(find.text('Minuten'));
      expect(
        label.height,
        moreOrLessEquals(FormMetrics.labelLineHeight * 2.0, epsilon: 1),
      );
      final less = tester.getRect(find.byTooltip('Weniger Vorlauf'));
      final more = tester.getRect(find.byTooltip('Mehr Vorlauf'));
      expect(less.top, greaterThanOrEqualTo(label.bottom));
      expect(less.size, Size.square(FormMetrics.trailingButtonSize));
      expect(more.size, Size.square(FormMetrics.trailingButtonSize));
      expect(more.right, tester.getRect(find.byType(FormStepperRow)).right);
      expect(
        more.left - less.right,
        greaterThanOrEqualTo(FormMetrics.stepperValueMinWidth),
      );
      expect(
        tester.getSize(find.byType(FormStepperRow)).height,
        greaterThanOrEqualTo(label.height + FormMetrics.trailingButtonSize),
      );
    });

    testWidgets('at 100 % the same row keeps its stepper beside the label: '
        'the drop follows the scale, not the value', (tester) async {
      await pumpOnNarrowPhoneAtDouble(
        tester,
        FormStepperRow(
          label: 'Minuten',
          value: '45',
          widestValue: '59',
          decrementTooltip: 'Weniger Vorlauf',
          incrementTooltip: 'Mehr Vorlauf',
          onDecrement: () {},
          onIncrement: () {},
        ),
        textScale: 1.0,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(FormStepperRow)).height,
        FormMetrics.rowMinHeight,
      );
      final label = tester.getRect(find.text('Minuten'));
      final less = tester.getRect(find.byTooltip('Weniger Vorlauf'));
      expect(less.top, lessThan(label.bottom));
      expect(less.left, greaterThanOrEqualTo(label.right));
    });

    group('with an editable value', () {
      late TextEditingController controller;
      late FocusNode focusNode;

      setUp(() {
        controller = TextEditingController(text: '3');
        focusNode = FocusNode();
      });
      tearDown(() {
        controller.dispose();
        focusNode.dispose();
      });

      FormStepperRow amount({bool editable = true}) => FormStepperRow(
        label: 'Count',
        value: '3',
        widestValue: '9999',
        controller: editable ? controller : null,
        focusNode: editable ? focusNode : null,
        maxDigits: 3,
        fieldIdentifier: editable ? 'category-goal-value' : null,
        decrementTooltip: 'Less',
        incrementTooltip: 'More',
        onDecrement: () {},
        onIncrement: () {},
      );

      double box(WidgetTester tester) =>
          tester.getRect(find.byTooltip('More')).left -
          tester.getRect(find.byTooltip('Less')).right;

      testWidgets('the field stands in the text\'s box: the same width, the '
          'same row height, the buttons where they were', (tester) async {
        await tester.pumpWidget(host(amount(editable: false)));
        final width = box(tester);
        final height = tester.getSize(find.byType(FormStepperRow)).height;
        final less = tester.getRect(find.byTooltip('Less'));
        final textRect = tester.getRect(find.text('3'));

        await tester.pumpWidget(host(amount()));
        expect(find.byType(TextField), findsOneWidget);
        expect(box(tester), width);
        expect(tester.getSize(find.byType(FormStepperRow)).height, height);
        expect(tester.getRect(find.byTooltip('Less')), less);
        // The typed digits sit on the line the text sat on.
        expect(
          tester.getRect(find.byType(EditableText)).center.dy,
          moreOrLessEquals(textRect.center.dy, epsilon: 1),
        );
        final style = tester.widget<EditableText>(find.byType(EditableText));
        expect(style.style.fontSize, FormMetrics.labelSize);
        expect(style.style.fontWeight, FontWeight.w500);
        expect(style.textAlign, TextAlign.center);
      });

      testWidgets('the field is named by the row\'s label, carries its id and '
          'takes digits only, up to its limit', (tester) async {
        await tester.pumpWidget(host(amount()));
        final data = dataOf(tester, 'category-goal-value');
        expect(data.flagsCollection.isTextField, isTrue);
        expect(data.label, contains('Count'));

        await tester.enterText(find.byType(TextField), '12a45');
        expect(controller.text, '124');
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.keyboardType, TextInputType.number);
        expect(field.autofocus, isFalse);
      });

      testWidgets('the field\'s box is a 48 dp target, a tap at its corner '
          'focuses it, and an underline in onSurfaceVariant says it can be '
          'typed into', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(host(amount()));
        final node = tester.getSemantics(
          find.bySemanticsIdentifier('category-goal-value'),
        );
        expect(
          node.rect.height,
          greaterThanOrEqualTo(FormMetrics.trailingButtonSize),
        );
        final box = tester.getRect(
          find.bySemanticsIdentifier('category-goal-value'),
        );
        expect(
          box.height,
          greaterThanOrEqualTo(FormMetrics.trailingButtonSize),
        );
        final corner = box.topLeft + const Offset(2, 2);
        // Outside the field's own text box: the box around it takes the tap.
        expect(
          tester.getRect(find.byType(TextField)).contains(corner),
          isFalse,
        );

        await tester.tapAt(corner);
        await tester.pump();
        expect(focusNode.hasFocus, isTrue);

        final decoration = tester
            .widget<TextField>(find.byType(TextField))
            .decoration!;
        final colorScheme = Theme.of(
          tester.element(find.byType(TextField)),
        ).colorScheme;
        expect(
          (decoration.enabledBorder! as UnderlineInputBorder).borderSide.color,
          colorScheme.onSurfaceVariant,
        );
        expect(
          (decoration.focusedBorder! as UnderlineInputBorder).borderSide.color,
          colorScheme.primary,
        );
        handle.dispose();
      });

      FormStepperRow typed({int decimals = 0, bool enabled = true}) =>
          FormStepperRow(
            label: 'Count',
            value: '3',
            widestValue: '999.99',
            controller: controller,
            focusNode: focusNode,
            maxDigits: 3,
            decimals: decimals,
            enabled: enabled,
            fieldIdentifier: 'category-goal-value',
            decrementTooltip: 'Less',
            incrementTooltip: 'More',
            onDecrement: () {},
            onIncrement: () {},
          );

      testWidgets('decimals let in one . or , and that many digits after it, '
          'still maxDigits before it, on the decimal keyboard', (tester) async {
        await tester.pumpWidget(host(typed(decimals: 2)));
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(
          field.keyboardType,
          const TextInputType.numberWithOptions(decimal: true),
        );

        Future<String> type(String text) async {
          await tester.enterText(find.byType(TextField), text);
          return controller.text;
        }

        expect(await type('12.5'), '12.5');
        expect(await type('12,25'), '12,25');
        expect(await type('12,255'), '12,25', reason: 'a third decimal');
        expect(await type('12,2.5'), '12,25', reason: 'a second mark');
        expect(await type('1234'), '12,25', reason: 'a fourth digit before');
        expect(await type('123.'), '123.');
        expect(await type(',5'), ',5');
        expect(await type('1a'), ',5');
      });

      testWidgets('deleting the mark where the digits left would pass '
          'maxDigits is refused whole: no digit the user did not touch is '
          'rewritten', (tester) async {
        await tester.pumpWidget(
          host(
            FormStepperRow(
              label: 'Threshold',
              value: '',
              widestValue: '999999.99',
              controller: controller,
              focusNode: focusNode,
              maxDigits: 6,
              decimals: 2,
              decrementTooltip: 'Less',
              incrementTooltip: 'More',
              onDecrement: () {},
              onIncrement: () {},
            ),
          ),
        );
        await tester.enterText(find.byType(TextField), '123456.12');
        expect(controller.text, '123456.12');
        await tester.enterText(find.byType(TextField), '12345612');
        expect(controller.text, '123456.12');
      });

      testWidgets('decimals: 0 is the digits-only field', (tester) async {
        await tester.pumpWidget(host(typed()));
        expect(
          tester.widget<TextField>(find.byType(TextField)).keyboardType,
          TextInputType.number,
        );
        await tester.enterText(find.byType(TextField), '12.5');
        expect(controller.text, '125');
      });

      testWidgets('enabled: false dims the label, the field and both buttons '
          'in place, turns the buttons off, and leaves the field read-only, '
          'unfocusable and announced disabled', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(host(typed(decimals: 2)));
        final height = tester.getSize(find.byType(FormStepperRow)).height;
        final less = tester.getRect(find.byTooltip('Less'));

        await tester.pumpWidget(host(typed(decimals: 2, enabled: false)));
        expect(tester.getSize(find.byType(FormStepperRow)).height, height);
        expect(tester.getRect(find.byTooltip('Less')), less);
        for (final part in [
          find.text('Count'),
          find.byType(EditableText),
          find.byTooltip('Less'),
          find.byTooltip('More'),
        ]) {
          final opacity = tester.widget<Opacity>(
            find.ancestor(of: part, matching: find.byType(Opacity)).first,
          );
          expect(opacity.opacity, FormMetrics.disabledOpacity);
        }
        for (final button in tester.widgetList<IconButton>(
          find.byType(IconButton),
        )) {
          expect(button.onPressed, isNull);
        }
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.readOnly, isTrue);
        expect(field.enabled, isFalse);
        final data = dataOf(tester, 'category-goal-value');
        expect(data.flagsCollection.isTextField, isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.label, contains('Count'));

        await tester.tap(
          find.bySemanticsIdentifier('category-goal-value'),
          warnIfMissed: false,
        );
        await tester.pump();
        expect(focusNode.hasFocus, isFalse);
        focusNode.requestFocus();
        await tester.pump();
        expect(focusNode.hasFocus, isFalse);
        handle.dispose();
      });
    });

    testWidgets('enabled: false on a stepped value dims the text and turns the '
        'buttons off', (tester) async {
      await tester.pumpWidget(
        host(
          FormStepperRow(
            label: 'Days',
            value: '3',
            enabled: false,
            decrementTooltip: 'Less',
            incrementTooltip: 'More',
            onDecrement: () {},
            onIncrement: () {},
          ),
        ),
      );
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text('3'), matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, FormMetrics.disabledOpacity);
      for (final button in tester.widgetList<IconButton>(
        find.byType(IconButton),
      )) {
        expect(button.onPressed, isNull);
      }
    });

    group('the buttons\' colour', () {
      Color glyphOf(WidgetTester tester, IconData icon) => tester
          .widget<RichText>(
            find.descendant(
              of: find.byIcon(icon),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!
          .color!;

      List<double> dimsOver(WidgetTester tester, IconData icon) => [
        for (final o in tester.widgetList<Opacity>(
          find.ancestor(of: find.byIcon(icon), matching: find.byType(Opacity)),
        ))
          if (o.opacity < 1) o.opacity,
      ];

      FormStepperRow row({bool? enabled, VoidCallback? onDecrement}) =>
          enabled == null
          ? FormStepperRow(
              label: 'Days',
              value: '3',
              decrementTooltip: 'Less',
              incrementTooltip: 'More',
              onDecrement: onDecrement,
              onIncrement: () {},
            )
          : FormStepperRow(
              label: 'Days',
              value: '3',
              enabled: enabled,
              decrementTooltip: 'Less',
              incrementTooltip: 'More',
              onDecrement: onDecrement,
              onIncrement: () {},
            );

      testWidgets('a disabled row dims its buttons once: both glyphs keep '
          'primary under the row\'s one opacity', (tester) async {
        await tester.pumpWidget(host(row(enabled: false, onDecrement: () {})));
        final primary = Theme.of(
          tester.element(find.byType(FormStepperRow)),
        ).colorScheme.primary;
        for (final icon in [Icons.remove_rounded, Icons.add_rounded]) {
          expect(glyphOf(tester, icon), primary, reason: '$icon');
          expect(dimsOver(tester, icon), [FormMetrics.disabledOpacity]);
        }
      });

      testWidgets('in an enabled row a button off at its limit draws in the '
          'theme\'s disabled colour, as before', (tester) async {
        await tester.pumpWidget(host(row(enabled: true)));
        final less = glyphOf(tester, Icons.remove_rounded);
        final more = glyphOf(tester, Icons.add_rounded);
        await tester.pumpWidget(
          host(
            Builder(
              builder: (context) => FormTrailingButton(
                icon: Icons.remove_rounded,
                tooltip: 'Less',
                color: Theme.of(context).colorScheme.primary,
                onPressed: null,
              ),
            ),
          ),
        );
        expect(less, glyphOf(tester, Icons.remove_rounded));
        expect(less, isNot(more));
        expect(dimsOver(tester, Icons.remove_rounded), isEmpty);
      });

      testWidgets('a stepper built without enabled: draws as before', (
        tester,
      ) async {
        await tester.pumpWidget(host(row(onDecrement: () {})));
        final primary = Theme.of(
          tester.element(find.byType(FormStepperRow)),
        ).colorScheme.primary;
        for (final icon in [Icons.remove_rounded, Icons.add_rounded]) {
          expect(glyphOf(tester, icon), primary);
          expect(dimsOver(tester, icon), isEmpty);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(host(row()));
        expect(glyphOf(tester, Icons.remove_rounded), isNot(primary));
      });
    });

    testWidgets('widestLabel decides beside or stacked for every label the '
        'row can carry, so a short label stacks as the long one does and '
        'the buttons do not move between them', (tester) async {
      FormStepperRow unit(String label, {String? widestLabel}) =>
          FormStepperRow(
            label: label,
            value: '3',
            widestValue: '99',
            widestLabel: widestLabel,
            decrementTooltip: 'Weniger',
            incrementTooltip: 'Mehr',
            onDecrement: () {},
            onIncrement: () {},
          );

      // Alone, the short label sits beside the stepper and the long one
      // stacks it: the jump a switch of label made.
      await pumpOnNarrowPhoneAtDouble(tester, unit('Tag'));
      final besideLess = tester.getRect(find.byTooltip('Weniger'));
      expect(besideLess.top, lessThan(tester.getRect(find.text('Tag')).bottom));
      await pumpOnNarrowPhoneAtDouble(tester, unit('Aufgaben'));
      final stackedLess = tester.getRect(find.byTooltip('Weniger'));
      expect(
        stackedLess.top,
        greaterThanOrEqualTo(tester.getRect(find.text('Aufgaben')).bottom),
      );

      for (final label in ['Tag', 'Aufgaben']) {
        await pumpOnNarrowPhoneAtDouble(
          tester,
          unit(label, widestLabel: 'Aufgaben Tag'),
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byTooltip('Weniger')),
          stackedLess,
          reason: label,
        );
      }
    });
  });

  group('title row', () {
    FormTitleRow titleRow(
      TextEditingController controller, {
      bool autofocus = false,
      FocusNode? focusNode,
      TextCapitalization textCapitalization = TextCapitalization.none,
      ValueChanged<String>? onSubmitted,
      String? warning,
    }) => FormTitleRow(
      leading: const EventAvatar(
        icon: Icons.alarm_outlined,
        color: Colors.blue,
      ),
      controller: controller,
      focusNode: focusNode,
      hint: 'Template name',
      maxLength: 60,
      counterFrom: 50,
      counterLabel: (length, max) => '$length/$max',
      autofocus: autofocus,
      textCapitalization: textCapitalization,
      onSubmitted: onSubmitted,
      identifier: 'template-name',
      warning: warning,
    );

    TextEditingController controllerOf([String text = '']) {
      final controller = TextEditingController(text: text);
      addTearDown(controller.dispose);
      return controller;
    }

    testWidgets('the row is 56 dp with the field at the title indent and the '
        'hairline under it', (tester) async {
      final row = titleRow(controllerOf());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormRowGroup(
              children: [
                row,
                FormPickerRow(label: 'Category', onTap: () {}),
              ],
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byType(FormTitleRow));
      expect(rect.height, FormMetrics.titleRowMinHeight);
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentTitle);
      expect(
        tester.widget<Divider>(find.byType(Divider)).indent,
        FormMetrics.dividerIndentTitle,
      );
      // The avatar's 40 dp box sits at the group inset, the field one gap
      // past it — on the hairline's indent.
      final avatar = tester.getRect(find.byType(EventAvatar));
      expect(avatar.left, RowMetrics.groupInset);
      expect(avatar.size, Size.square(FormMetrics.rowLeadingSize));
      final field = tester.getRect(find.byType(TextField));
      expect(field.left, FormMetrics.dividerIndentTitle);
      // One 26 px line, dropped so it centres on the avatar.
      expect(
        field.height,
        moreOrLessEquals(
          FormMetrics.titleFontSize * FormMetrics.titleLineHeight,
          epsilon: 0.01,
        ),
      );
      expect(
        field.center.dy,
        moreOrLessEquals(avatar.center.dy, epsilon: 0.01),
      );
      expect(find.text('Template name'), findsOneWidget);
    });

    testWidgets('the typed text is 20 / 500 and the hint 20 / 400', (
      tester,
    ) async {
      await tester.pumpWidget(host(titleRow(controllerOf())));
      final field = tester.widget<TextField>(find.byType(TextField));
      final colorScheme = Theme.of(
        tester.element(find.byType(TextField)),
      ).colorScheme;
      expect(field.style!.fontSize, FormMetrics.titleFontSize);
      expect(field.style!.fontWeight, FontWeight.w500);
      expect(field.style!.color, colorScheme.onSurface);
      final hint = field.decoration!.hintStyle!;
      expect(hint.fontSize, FormMetrics.titleFontSize);
      expect(hint.fontWeight, FontWeight.w400);
      // `onSurfaceVariant`, never `outline`: a hint is text.
      expect(hint.color, colorScheme.onSurfaceVariant);
    });

    testWidgets('the counter appears at counterFrom and turns to the error '
        'colour at the limit', (tester) async {
      await tester.pumpWidget(host(titleRow(controllerOf())));
      final colorScheme = Theme.of(
        tester.element(find.byType(TextField)),
      ).colorScheme;

      await tester.enterText(find.byType(TextField), 'a' * 49);
      await tester.pump();
      expect(find.text('49/60'), findsNothing);
      final withoutCounter = tester.getSize(find.byType(FormTitleRow)).height;

      await tester.enterText(find.byType(TextField), 'a' * 50);
      await tester.pump();
      final counter = tester.widget<Text>(find.text('50/60'));
      expect(counter.style!.color, colorScheme.onSurfaceVariant);
      expect(counter.style!.fontSize, FormMetrics.counterSize);
      expect(counter.textAlign, TextAlign.end);
      // The counter is a line under the field: it adds to the row rather
      // than taking room from the title.
      expect(
        tester.getSize(find.byType(FormTitleRow)).height,
        greaterThan(withoutCounter),
      );
      expect(
        tester.getTopLeft(find.text('50/60')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(TextField)).dy),
      );

      await tester.enterText(find.byType(TextField), 'a' * 59);
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('59/60')).style!.color,
        colorScheme.onSurfaceVariant,
      );

      await tester.enterText(find.byType(TextField), 'a' * 60);
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('60/60')).style!.color,
        colorScheme.error,
      );
    });

    testWidgets('a short title leaves the row at 56 dp, with no counter line', (
      tester,
    ) async {
      await tester.pumpWidget(host(titleRow(controllerOf('Leg day'))));
      expect(
        tester.getSize(find.byType(FormTitleRow)).height,
        FormMetrics.titleRowMinHeight,
      );
      expect(find.text('7/60'), findsNothing);
    });

    testWidgets('a warning is a line of the row\'s own under the field, in '
        'the error colour at the caption size, and shares its line with the '
        'counter near the limit', (tester) async {
      const text = 'A category named "Legs" already exists';
      final controller = controllerOf('Legs');
      await tester.pumpWidget(host(titleRow(controller, warning: text)));
      final field = find.byType(TextField);
      final colorScheme = Theme.of(tester.element(field)).colorScheme;

      final warning = find.text(text);
      expect(warning, findsOneWidget);
      final style = tester.widget<Text>(warning).style!;
      expect(style.color, colorScheme.error);
      expect(style.fontSize, FormMetrics.captionSize);
      expect(find.text('4/60'), findsNothing);
      // Under the field, starting where it starts.
      expect(
        tester.getTopLeft(warning).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(field).dy),
      );
      expect(tester.getTopLeft(warning).dx, tester.getTopLeft(field).dx);
      final alone = tester.getSize(find.byType(FormTitleRow)).height;
      expect(alone, greaterThan(FormMetrics.titleRowMinHeight));

      // Near the limit the counter joins the warning on its line, keeping
      // the end it has on every title row, and the row grows by no second
      // line. A title that long wraps the field in the test font, so the
      // height is compared with the same title under no warning.
      final long = 'a' * 55;
      await tester.pumpWidget(host(titleRow(controllerOf(long))));
      final counterOnly = tester.getSize(find.byType(FormTitleRow)).height;
      await tester.pumpWidget(
        host(titleRow(controllerOf(long), warning: text)),
      );
      final counter = find.text('55/60');
      expect(counter, findsOneWidget);
      expect(
        tester.getTopLeft(counter).dy,
        closeTo(tester.getTopLeft(warning).dy, 2),
      );
      expect(
        tester.getRect(counter).right,
        moreOrLessEquals(tester.getRect(field).right, epsilon: 0.01),
      );
      expect(
        tester.getRect(warning).right,
        lessThanOrEqualTo(
          tester.getRect(counter).left - FormMetrics.gap + 0.01,
        ),
      );
      // The warning's caption line stands in for the counter's; a line of
      // its own would add at least the counter's 16 px again.
      final both = tester.getSize(find.byType(FormTitleRow)).height;
      expect(both - counterOnly, inInclusiveRange(0, 16 - 0.01));

      // Without a warning the row is what it always was.
      await tester.pumpWidget(host(titleRow(controllerOf('Legs'))));
      expect(find.text(text), findsNothing);
      expect(
        tester.getSize(find.byType(FormTitleRow)).height,
        FormMetrics.titleRowMinHeight,
      );
    });

    testWidgets('the title is one field that wraps and refuses a line break', (
      tester,
    ) async {
      final controller = controllerOf();
      await tester.pumpWidget(host(titleRow(controller)));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.maxLines, isNull);
      expect(field.textInputAction, TextInputAction.done);
      expect(field.maxLength, 60);

      await tester.enterText(find.byType(TextField), 'Leg\nday');
      await tester.pump();
      expect(controller.text, 'Legday');
    });

    testWidgets('a seeded title longer than the limit is kept and counted', (
      tester,
    ) async {
      final controller = controllerOf('a' * 70);
      await tester.pumpWidget(host(titleRow(controller)));
      expect(controller.text, hasLength(70));
      final colorScheme = Theme.of(
        tester.element(find.byType(TextField)),
      ).colorScheme;
      expect(
        tester.widget<Text>(find.text('70/60')).style!.color,
        colorScheme.error,
      );
    });

    testWidgets('the id lands on the text-field node, and the field takes '
        'focus only when asked to', (tester) async {
      await tester.pumpWidget(host(titleRow(controllerOf())));
      await tester.pump();
      final data = dataOf(tester, 'template-name');
      expect(data.identifier, 'template-name');
      expect(data.flagsCollection.isTextField, isTrue);
      expect(
        tester.widget<TextField>(find.byType(TextField)).autofocus,
        isFalse,
      );
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isFalse,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(host(titleRow(controllerOf(), autofocus: true)));
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
    });

    testWidgets('a tap anywhere in the row focuses the field: its top edge, '
        'its bottom edge, its far right and the avatar', (tester) async {
      await tester.pumpWidget(host(titleRow(controllerOf())));
      bool focused() => tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode
          .hasFocus;
      final row = tester.getRect(find.byType(FormTitleRow));
      final field = tester.getRect(find.byType(TextField));
      final avatar = tester.getRect(find.byType(EventAvatar));
      for (final MapEntry(key: name, value: point) in {
        'the top edge': Offset(field.center.dx, row.top + 1),
        'the bottom edge': Offset(field.center.dx, row.bottom - 1),
        'the far right': Offset(row.right - 1, row.center.dy),
        'the avatar': avatar.center,
      }.entries) {
        // Each point on its own, from an unfocused field — and outside the
        // field's own line, which focuses itself.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        expect(focused(), isFalse, reason: 'before $name');
        expect(field.contains(point), isFalse, reason: name);
        await tester.tapAt(point);
        await tester.pump();
        expect(focused(), isTrue, reason: name);
      }
    });

    testWidgets('a tap in the row brings the keyboard back to a field that '
        'kept the focus under a dismissed one', (tester) async {
      await tester.pumpWidget(host(titleRow(controllerOf())));
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);

      tester.testTextInput.hide();
      expect(tester.testTextInput.isVisible, isFalse);
      final row = tester.getRect(find.byType(FormTitleRow));
      await tester.tapAt(Offset(row.center.dx, row.bottom - 1));
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('the field is named by its hint, empty and typed, and never '
        'twice', (tester) async {
      await tester.pumpWidget(host(titleRow(controllerOf())));
      expect(dataOf(tester, 'template-name').label, 'Template name');

      await tester.enterText(find.byType(TextField), 'Push day');
      await tester.pumpAndSettle();
      final typed = dataOf(tester, 'template-name');
      expect(typed.label, 'Template name');
      expect(typed.value, 'Push day');
      expect(typed.flagsCollection.isTextField, isTrue);

      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(dataOf(tester, 'template-name').label, 'Template name');
    });

    testWidgets('hintMaxLines clamps the drawn hint with an ellipsis, never '
        'the typed text, and the hint stays the whole name', (tester) async {
      const hint =
          'Running at least five times a week and yoga at most twice a month';
      final controller = controllerOf();
      FormTitleRow clamped({int? hintMaxLines}) => FormTitleRow(
        leading: const EventAvatar(
          icon: Icons.alarm_outlined,
          color: Colors.blue,
        ),
        controller: controller,
        hint: hint,
        hintMaxLines: hintMaxLines,
        maxLength: 200,
        counterFrom: 190,
        counterLabel: (length, max) => '$length/$max',
        identifier: 'check-name',
      );
      final line = FormMetrics.titleFontSize * FormMetrics.titleLineHeight;

      await pumpOnNarrowPhoneAtDouble(tester, clamped());
      final free = tester.getSize(find.byType(TextField)).height;
      expect(free, greaterThan(line * 2.0 * 2), reason: 'unclamped it wraps');

      await pumpOnNarrowPhoneAtDouble(tester, clamped(hintMaxLines: 2));
      expect(tester.takeException(), isNull);
      final drawn = tester.widget<Text>(find.text(hint));
      expect(drawn.maxLines, 2);
      expect(drawn.overflow, TextOverflow.ellipsis);
      expect(
        tester.getSize(find.byType(TextField)).height,
        moreOrLessEquals(line * 2.0 * 2, epsilon: 0.5),
      );
      final handle = tester.ensureSemantics();
      await tester.pump();
      final named = dataOf(tester, 'check-name');
      expect('${named.label} ${named.hint}', contains(hint));
      handle.dispose();

      await tester.enterText(find.byType(TextField), hint);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(TextField)).height,
        greaterThan(line * 2.0 * 2),
        reason: 'the typed text wraps as far as it needs',
      );
    });

    testWidgets('the focus node, the capitalization and the submit callback '
        'reach the field', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      String? submitted;
      await tester.pumpWidget(
        host(
          titleRow(
            controllerOf(),
            focusNode: focusNode,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (value) => submitted = value,
          ),
        ),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode, focusNode);
      expect(field.textCapitalization, TextCapitalization.sentences);

      focusNode.requestFocus();
      await tester.pump();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextField), 'Alarm');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(submitted, 'Alarm');
    });

    testWidgets('a long German title at 200 % on a narrow phone wraps without '
        'overflow, its counter under it', (tester) async {
      final controller = controllerOf(
        'Krankengymnastik und Rückenschule im Gesundheitszentrum',
      );
      await pumpOnNarrowPhoneAtDouble(tester, titleRow(controller));
      expect(tester.takeException(), isNull);
      expect(find.text('55/60'), findsOneWidget);
      expect(
        tester.getSize(find.byType(TextField)).height,
        greaterThan(
          FormMetrics.titleFontSize * FormMetrics.titleLineHeight * 2.0,
        ),
      );
    });

    testWidgets('a hint that wraps at 200 % does not hold its lines open '
        'under a typed title: empty the row is as tall as the hint, typed as '
        'tall as one line', (tester) async {
      final line =
          FormMetrics.titleFontSize * FormMetrics.titleLineHeight * 2.0;
      final around =
          2 * FormMetrics.titleRowVerticalPadding +
          FormMetrics.titleFieldTopInset;
      double fieldHeight() => tester.getSize(find.byType(TextField)).height;
      double rowHeight() => tester.getSize(find.byType(FormTitleRow)).height;

      await pumpOnNarrowPhoneAtDouble(tester, titleRow(controllerOf()));
      expect(tester.takeException(), isNull);
      final hintHeight = tester.getSize(find.text('Template name')).height;
      // More than one line, or the typed row below would prove nothing.
      expect(hintHeight, greaterThanOrEqualTo(2 * line - 0.01));
      expect(fieldHeight(), moreOrLessEquals(hintHeight, epsilon: 0.01));
      expect(rowHeight(), moreOrLessEquals(around + hintHeight, epsilon: 0.01));

      await tester.enterText(find.byType(TextField), 'Legs');
      await tester.pumpAndSettle();
      expect(fieldHeight(), moreOrLessEquals(line, epsilon: 0.01));
      expect(rowHeight(), moreOrLessEquals(around + line, epsilon: 0.01));

      // Emptied again, the hint is back with the room it needs.
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(fieldHeight(), moreOrLessEquals(hintHeight, epsilon: 0.01));
      expect(rowHeight(), moreOrLessEquals(around + hintHeight, epsilon: 0.01));
    });

    testWidgets('under a one-line hint the row is as tall empty as typed, at '
        '1.0, 1.3 and 2.0', (tester) async {
      // The event editor's own case: "Title" fits one line at every scale,
      // so whether the hint keeps its size cannot show there.
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);

      for (final textScale in const [1.0, 1.3, 2.0]) {
        final controller = controllerOf();
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: RowMetrics.groupInset,
                ),
                child: FormRowGroup(
                  children: [
                    FormTitleRow(
                      leading: const EventAvatar(
                        icon: Icons.event_rounded,
                        color: Colors.blue,
                      ),
                      controller: controller,
                      hint: 'Title',
                      maxLength: 120,
                      counterFrom: 100,
                      counterLabel: (length, max) => '$length/$max',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        // One line as the text engine lays it out, which rounds it: within
        // a pixel of 26 times the scale.
        final line = tester.getSize(find.text('Title')).height;
        expect(
          line,
          moreOrLessEquals(
            FormMetrics.titleFontSize * FormMetrics.titleLineHeight * textScale,
            epsilon: 1,
          ),
          reason: 'the hint is one line at $textScale',
        );
        final empty = tester.getSize(find.byType(FormTitleRow));

        await tester.enterText(find.byType(TextField), 'Legs');
        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(FormTitleRow)),
          empty,
          reason: 'at $textScale',
        );
        expect(
          tester.getSize(find.byType(TextField)).height,
          moreOrLessEquals(line, epsilon: 0.01),
          reason: 'at $textScale',
        );
      }
    });
  });

  group('read title row', () {
    const avatar = EventAvatar(icon: Icons.fitness_center, color: Colors.blue);
    final titleLine = FormMetrics.titleFontSize * FormMetrics.titleLineHeight;

    /// The line a caption sits on, at every caption in the kit.
    const captionLine = 18.0;

    Widget grouped(FormReadTitleRow row) => MaterialApp(
      home: Scaffold(
        body: FormRowGroup(
          children: [
            row,
            const FormPickerRow(label: 'Date', value: 'Sep 20', onTap: null),
          ],
        ),
      ),
    );

    testWidgets('with a caption it is the two-line row: the title over the '
        'caption, the avatar centred against both, the hairline at the '
        'title indent', (tester) async {
      const row = FormReadTitleRow(
        leading: avatar,
        title: 'Leg day',
        caption: 'Gym',
      );
      await tester.pumpWidget(grouped(row));

      final rect = tester.getRect(find.byType(FormReadTitleRow));
      // 9 above, the 26 px title line, 2, the 18 px caption line, 9 below:
      // two over the two-line floor, as the detail sheet has always drawn it.
      expect(
        rect.height,
        moreOrLessEquals(
          RowMetrics.twoLinePadding.vertical +
              titleLine +
              RowMetrics.lineGap +
              captionLine,
          epsilon: 0.01,
        ),
      );
      expect(rect.height, greaterThan(FormMetrics.twoLineRowMinHeight));
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentTitle);
      expect(
        tester.widget<Divider>(find.byType(Divider)).indent,
        FormMetrics.dividerIndentTitle,
      );
      final avatarRect = tester.getRect(find.byType(EventAvatar));
      expect(avatarRect.left, RowMetrics.groupInset);
      expect(avatarRect.size, Size.square(FormMetrics.rowLeadingSize));
      expect(avatarRect.center.dy, moreOrLessEquals(rect.center.dy));
      final title = tester.getRect(find.text('Leg day'));
      final caption = tester.getRect(find.text('Gym'));
      expect(title.left, FormMetrics.dividerIndentTitle);
      expect(caption.left, title.left);
      expect(caption.top, title.bottom + RowMetrics.lineGap);
      final style = tester.widget<Text>(find.text('Leg day')).style!;
      expect(style.fontSize, FormMetrics.titleFontSize);
      expect(style.fontWeight, FontWeight.w500);
      expect(
        tester.widget<Text>(find.text('Gym')).style!.fontSize,
        FormMetrics.captionSize,
      );
    });

    testWidgets('without one it is the title row: 56 dp around the avatar, '
        'the title on its centre line', (tester) async {
      const row = FormReadTitleRow(leading: avatar, title: 'Leg day');
      await tester.pumpWidget(grouped(row));

      final rect = tester.getRect(find.byType(FormReadTitleRow));
      expect(rect.height, FormMetrics.titleRowMinHeight);
      expect(
        tester.widget<Divider>(find.byType(Divider)).indent,
        FormMetrics.dividerIndentTitle,
      );
      expect(
        tester.getCenter(find.text('Leg day')).dy,
        moreOrLessEquals(tester.getCenter(find.byType(EventAvatar)).dy),
      );
      expect(
        find.descendant(
          of: find.byType(FormReadTitleRow),
          matching: find.byType(Text),
        ),
        findsOneWidget,
      );
    });

    testWidgets('it is one node — the title, then the caption — and what '
        'leads the row is left out of it', (tester) async {
      await tester.pumpWidget(
        host(
          const FormReadTitleRow(
            // Not an avatar, which keeps itself out: a leading widget that
            // would name itself if the row let it.
            leading: Icon(Icons.star, semanticLabel: 'Starred'),
            title: 'Leg day',
            caption: '07:00 – 08:30',
          ),
        ),
      );
      final data = tester
          .getSemantics(find.byType(FormReadTitleRow))
          .getSemanticsData();
      expect(data.label, 'Leg day\n07:00 – 08:30');
      expect(find.semantics.byLabel(RegExp('Starred')), findsNothing);
      // Neither line is a stop of its own.
      expect(find.semantics.byLabel('Leg day'), findsNothing);
      expect(find.semantics.byLabel('07:00 – 08:30'), findsNothing);
      // A read row: nothing to tap.
      expect(data.hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('a long German title at 200 % on a narrow phone wraps without '
        'overflow, its caption under it', (tester) async {
      const title = 'Krankengymnastik und Rückenschule im Gesundheitszentrum';
      await pumpOnNarrowPhoneAtDouble(
        tester,
        const FormReadTitleRow(
          leading: avatar,
          title: title,
          caption: '18:00 – 19:30',
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text(title));
      expect(text.maxLines, isNull);
      final titleRect = tester.getRect(find.text(title));
      expect(titleRect.height, greaterThan(titleLine * 2.0 * 2));
      final row = tester.getRect(find.byType(FormReadTitleRow));
      expect(titleRect.right, lessThanOrEqualTo(row.right));
      final caption = tester.getRect(find.text('18:00 – 19:30'));
      expect(caption.top, greaterThanOrEqualTo(titleRect.bottom));
      expect(caption.bottom, lessThanOrEqualTo(row.bottom));
      // The avatar does not scale with the text and stays on the row's
      // centre line.
      final avatarRect = tester.getRect(find.byType(EventAvatar));
      expect(avatarRect.size, Size.square(FormMetrics.rowLeadingSize));
      expect(avatarRect.center.dy, moreOrLessEquals(row.center.dy));
    });

    testWidgets('a glyph-sized leading gives the title the 18 dp it frees, '
        'the hairline at the glyph rows\' indent', (tester) async {
      final row = FormReadTitleRow(
        leading: Icon(Icons.star, size: FormMetrics.glyphSize),
        leadingSize: FormMetrics.glyphSize,
        title: 'Leg day',
        caption: 'Gym',
      );
      await tester.pumpWidget(grouped(row));

      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentGlyph);
      expect(
        tester.widget<Divider>(find.byType(Divider)).indent,
        FormMetrics.dividerIndentGlyph,
      );
      expect(
        tester.getTopLeft(find.text('Leg day')).dx,
        FormMetrics.dividerIndentGlyph,
      );
      expect(
        tester.getRect(find.byIcon(Icons.star)).left,
        RowMetrics.groupInset,
      );
      expect(
        FormMetrics.dividerIndentTitle - FormMetrics.dividerIndentGlyph,
        FormMetrics.rowLeadingSize - FormMetrics.glyphSize,
      );
    });
  });

  group('hero row', () {
    FormHeroRow hero({
      String value = '7:15',
      String caption = 'Today',
      VoidCallback? onTap,
    }) => FormHeroRow(
      glyph: Icons.alarm_outlined,
      value: value,
      caption: caption,
      tooltip: 'Pick a time',
      identifier: 'quick-alarm-time',
      onTap: onTap ?? () {},
    );

    testWidgets('the row is one button node reading "value, caption" with '
        'the tooltip as its hint', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(hero(onTap: () => taps++)));
      final data = dataOf(tester, 'quick-alarm-time');
      expect(data.identifier, 'quick-alarm-time');
      expect(data.label, '7:15, Today');
      expect(data.hint, 'Pick a time');
      expect(data.tooltip, isEmpty);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      // The two texts are drawn and belong to the row's node, not to nodes
      // of their own.
      expect(find.text('7:15'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.semantics.byLabel('7:15'), findsNothing);
      expect(find.semantics.byLabel('Today'), findsNothing);
      expect(find.semantics.byLabel(RegExp('7:15')), findsOne);
      // Said, never drawn: a `Tooltip` would take the row's long press.
      expect(find.byType(Tooltip), findsNothing);

      await tester.tap(find.bySemanticsIdentifier('quick-alarm-time'));
      expect(taps, 1);
      // One ink well, so a tap on the caption or the chevron is the same tap.
      expect(
        find.descendant(
          of: find.byType(FormHeroRow),
          matching: find.byType(InkWell),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Today'));
      await tester.tap(find.byType(FormChevron));
      expect(taps, 3);
    });

    testWidgets('a row without an id is still one node', (tester) async {
      await tester.pumpWidget(
        host(
          FormHeroRow(
            glyph: Icons.alarm_outlined,
            value: '7:15',
            caption: 'Today',
            tooltip: 'Pick a time',
            onTap: () {},
          ),
        ),
      );
      expect(find.semantics.byLabel('7:15, Today'), findsOne);
      expect(find.semantics.byLabel('Today'), findsNothing);
    });

    testWidgets('the row is 84 dp: the value at 40 on a 46 px line over a '
        'caption line, a plain hairline under it', (tester) async {
      final row = hero();
      await tester.pumpWidget(host(row));
      final rect = tester.getRect(find.byType(FormHeroRow));
      expect(
        rect.height,
        moreOrLessEquals(FormMetrics.heroRowMinHeight, epsilon: 0.01),
      );
      expect(FormRowGroup.indentOf(row), FormMetrics.dividerIndentPlain);
      final value = tester.widget<Text>(find.text('7:15'));
      expect(value.style!.fontSize, FormMetrics.heroValueSize);
      expect(value.style!.fontWeight, FontWeight.w400);
      expect(value.style!.fontFeatures, const [FontFeature.tabularFigures()]);
      expect(
        tester.getSize(find.text('7:15')).height,
        moreOrLessEquals(FormMetrics.heroValueLineHeight, epsilon: 0.01),
      );
      final caption = tester.widget<Text>(find.text('Today'));
      expect(caption.style!.fontSize, FormMetrics.captionSize);
      // Glyph, then the value and the caption in one column, then the
      // chevron at the row's end padding.
      final glyph = tester.getRect(find.byIcon(Icons.alarm_outlined));
      expect(glyph.left, RowMetrics.groupInset);
      expect(glyph.center.dy, moreOrLessEquals(rect.center.dy, epsilon: 0.01));
      final valueRect = tester.getRect(find.text('7:15'));
      final captionRect = tester.getRect(find.text('Today'));
      expect(valueRect.left, glyph.right + FormMetrics.gap);
      expect(captionRect.left, valueRect.left);
      expect(
        captionRect.top,
        moreOrLessEquals(valueRect.bottom + RowMetrics.lineGap, epsilon: 0.01),
      );
      expect(
        tester.getRect(find.byType(FormChevron)).right,
        rect.right - FormMetrics.rowEndPadding,
      );
    });

    testWidgets('the value stays on one line at 200 % on a narrow phone', (
      tester,
    ) async {
      await pumpOnNarrowPhoneAtDouble(
        tester,
        hero(value: '12:45 PM', caption: 'Morgen'),
      );
      expect(tester.takeException(), isNull);
      final value = tester.widget<Text>(find.text('12:45 PM'));
      expect(value.maxLines, 1);
      expect(value.softWrap, isFalse);
      // Laid out at its full size on one 92 px line, then fitted into the
      // column: the painted box ends before the chevron.
      expect(
        tester.getSize(find.text('12:45 PM')).height,
        moreOrLessEquals(FormMetrics.heroValueLineHeight * 2.0, epsilon: 0.01),
      );
      final painted = tester.getRect(find.text('12:45 PM'));
      final chevron = tester.getRect(find.byType(FormChevron));
      expect(
        painted.right,
        lessThanOrEqualTo(chevron.left - FormMetrics.gap + 0.01),
      );
      expect(painted.height, lessThan(FormMetrics.heroValueLineHeight * 2.0));
      expect(
        tester.getSize(find.byType(FormHeroRow)).height,
        greaterThanOrEqualTo(FormMetrics.heroRowMinHeight),
      );
      // The caption is not fitted: it scales with the text and may wrap.
      expect(
        tester.getSize(find.text('Morgen')).height,
        greaterThanOrEqualTo(18 * 2.0),
      );
    });

    testWidgets('the row is as tall for a long value as for a short one at '
        '1.0, 1.3 and 2.0: the fit shrinks the value, never the row', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      const values = ['7:15', '9:30 AM', '10:20 AM'];

      for (final textScale in const [1.0, 1.3, 2.0]) {
        final heights = <String, double>{};
        for (final value in values) {
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: RowMetrics.groupInset,
                  ),
                  child: FormRowGroup(children: [hero(value: value)]),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: '$value, $textScale');
          heights[value] = tester.getSize(find.byType(FormHeroRow)).height;
        }

        // The longest value is fitted at every one of these scales, or equal
        // heights would prove nothing: it is drawn narrower than it was laid
        // out. (Still on screen: the last value pumped.)
        final long = find.text(values.last);
        expect(
          tester.getRect(long).width,
          lessThan(tester.getSize(long).width),
          reason: 'at $textScale',
        );

        expect(
          heights.values.toSet(),
          hasLength(1),
          reason: 'at $textScale: $heights',
        );
        // And that one height is the text scale's: the row's padding around
        // the value's whole line as the text engine lays it out unfitted
        // (which rounds it, so within a pixel of 46 times the scale), the
        // gap and the caption.
        final line = tester.getSize(long).height;
        expect(
          line,
          moreOrLessEquals(
            FormMetrics.heroValueLineHeight * textScale,
            epsilon: 1,
          ),
          reason: 'at $textScale',
        );
        expect(
          heights.values.first,
          moreOrLessEquals(
            RowMetrics.twoLinePadding.vertical +
                line +
                RowMetrics.lineGap +
                tester.getSize(find.text('Today')).height,
            epsilon: 0.01,
          ),
          reason: 'at $textScale',
        );
      }
    });

    testWidgets('a value that fits is drawn at its full size, where it was '
        'before the line was reserved', (tester) async {
      // Reserving the line must not touch the common case: no scale, and the
      // value's box starting at the column's start and top.
      await tester.pumpWidget(host(hero(value: '7:15')));
      final value = find.text('7:15');
      expect(tester.getRect(value).size, tester.getSize(value));
      final glyph = tester.getRect(find.byIcon(Icons.alarm_outlined));
      final row = tester.getRect(find.byType(FormHeroRow));
      expect(tester.getRect(value).left, glyph.right + FormMetrics.gap);
      expect(
        tester.getRect(value).top,
        moreOrLessEquals(
          row.top + RowMetrics.twoLinePadding.top,
          epsilon: 0.01,
        ),
      );
      // The digit that holds the line open is never drawn.
      expect(
        tester
            .widget<Opacity>(
              find.ancestor(of: find.text('0'), matching: find.byType(Opacity)),
            )
            .opacity,
        0,
      );
      expect(find.semantics.byLabel('0'), findsNothing);
    });
  });

  group('caption slot', () {
    Widget boxed(Widget child) => MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 200, child: child),
        ),
      ),
    );

    const captions = [
      FormCaption(text: 'Short'),
      FormCaption(text: 'A hint that runs on to more than one line'),
      FormCaption(
        text:
            'A warning that arrives late and is long enough to need more '
            'lines than either hint at this width',
        error: true,
      ),
    ];

    testWidgets('the slot is as tall as its tallest candidate, whichever one '
        'it shows', (tester) async {
      final heights = <double>[];
      for (final caption in captions) {
        await tester.pumpWidget(boxed(caption));
        heights.add(tester.getSize(find.byType(FormCaption)).height);
      }
      expect(heights[0], lessThan(heights[1]));
      expect(heights[1], lessThan(heights[2]));

      for (final shown in captions) {
        await tester.pumpWidget(
          boxed(FormCaptionSlot(candidates: captions, child: shown)),
        );
        expect(
          tester.getSize(find.byType(FormCaptionSlot)).height,
          heights[2],
          reason: 'showing "${shown.text}"',
        );
        // The shown caption starts at the slot's top, as a bare one would.
        expect(
          tester.getTopLeft(find.text(shown.text).hitTestable()),
          tester.getTopLeft(find.byType(FormCaptionSlot)),
        );
      }
    });

    testWidgets('a slot told to centre puts a caption shorter than itself on '
        'its middle line, and is no taller for it', (tester) async {
      // A caption that is a row's own line, beside a glyph and a button
      // centred on that row: at the top of a taller slot it would hang above
      // both.
      await tester.pumpWidget(
        boxed(FormCaptionSlot(candidates: captions, child: captions[2])),
      );
      final tallest = tester.getSize(find.byType(FormCaptionSlot));

      await tester.pumpWidget(
        boxed(
          FormCaptionSlot(
            alignment: AlignmentDirectional.centerStart,
            candidates: captions,
            child: captions[0],
          ),
        ),
      );
      final slot = tester.getRect(find.byType(FormCaptionSlot));
      final shown = tester.getRect(find.text('Short').hitTestable());
      expect(slot.size, tallest);
      expect(shown.height, lessThan(slot.height));
      expect(shown.left, slot.left);
      expect(shown.center.dy, moreOrLessEquals(slot.center.dy));
    });

    testWidgets('only the shown caption is drawn, announced and hit', (
      tester,
    ) async {
      await tester.pumpWidget(
        boxed(FormCaptionSlot(candidates: captions, child: captions[0])),
      );
      expect(find.semantics.byLabel('Short'), findsOne);
      expect(find.semantics.byLabel(RegExp('A hint that')), findsNothing);
      expect(find.semantics.byLabel(RegExp('A warning')), findsNothing);
      // Every candidate is in the tree, which is what sizes the slot, and
      // none of them is on screen.
      expect(find.text('Short'), findsNWidgets(2));
      expect(find.text('Short').hitTestable(), findsOneWidget);
      expect(find.text(captions[1].text), findsOneWidget);
      expect(find.text(captions[1].text).hitTestable(), findsNothing);
      expect(find.text(captions[2].text).hitTestable(), findsNothing);
      for (final opacity in tester.widgetList<Opacity>(
        find.descendant(
          of: find.byType(FormCaptionSlot),
          matching: find.byType(Opacity),
        ),
      )) {
        expect(opacity.opacity, 0);
      }
    });

    testWidgets("a chip row keeps its height across the choice when its "
        'caption is a slot', (tester) async {
      const reminder =
          'Sits in the shade with Snooze and Done. Silent mode and Focus '
          'apply.';
      const alarm = 'Plays on the alarm stream until you stop or snooze it.';
      Widget row(Widget caption) => host(
        FormChipRow(
          glyph: Icons.notifications_outlined,
          label: 'Type',
          chips: [
            FormChip(label: 'Reminder', selected: true, onTap: () {}),
            FormChip(label: 'Alarm', selected: false, onTap: () {}),
          ],
          caption: caption,
        ),
      );
      double rowHeight() => tester.getSize(find.byType(FormChipRow)).height;

      // Bare, the two hints take a different number of lines, so the row
      // under the chips would move with the tier.
      await tester.pumpWidget(row(const FormCaption(text: reminder)));
      final tall = rowHeight();
      await tester.pumpWidget(row(const FormCaption(text: alarm)));
      expect(rowHeight(), lessThan(tall));

      const candidates = [
        FormCaption(text: reminder),
        FormCaption(text: alarm),
      ];
      for (final shown in candidates) {
        await tester.pumpWidget(
          row(FormCaptionSlot(candidates: candidates, child: shown)),
        );
        expect(rowHeight(), tall, reason: 'showing "${shown.text}"');
      }
    });
  });

  group('disabled chip', () {
    Widget presets({required VoidCallback? onTonight, bool selected = false}) =>
        host(
          FormChipRow(
            chips: [
              FormChip(label: 'In 20 min', selected: false, onTap: () {}),
              FormChip(
                label: 'Tonight',
                selected: selected,
                identifier: 'quick-alarm-preset-tonight',
                onTap: onTonight,
              ),
              FormChip(label: 'In 1 hour', selected: false, onTap: () {}),
            ],
          ),
        );

    Finder chip(String label) => find.widgetWithText(FormChip, label);

    testWidgets('an enabled chip carries no enabled state and no opacity '
        'layer', (tester) async {
      await tester.pumpWidget(presets(onTonight: () {}));
      final data = dataOf(tester, 'quick-alarm-preset-tonight');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.none);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(
        find.descendant(of: chip('Tonight'), matching: find.byType(Opacity)),
        findsNothing,
      );
    });

    testWidgets('a disabled chip keeps its place and its 48 dp target, '
        'faded, inert and announced disabled', (tester) async {
      var taps = 0;
      await tester.pumpWidget(presets(onTonight: () => taps++));
      final enabledRect = tester.getRect(chip('Tonight'));
      final nextRect = tester.getRect(chip('In 1 hour'));

      await tester.pumpWidget(presets(onTonight: null));
      // In place: neither the chip nor the one after it has moved.
      expect(tester.getRect(chip('Tonight')), enabledRect);
      expect(tester.getRect(chip('In 1 hour')), nextRect);
      expect(tester.getSize(chip('Tonight')).height, FormMetrics.chipTapTarget);
      final opacity = tester.widget<Opacity>(
        find.descendant(of: chip('Tonight'), matching: find.byType(Opacity)),
      );
      expect(opacity.opacity, FormMetrics.disabledOpacity);
      final well = tester.widget<InkWell>(
        find.descendant(of: chip('Tonight'), matching: find.byType(InkWell)),
      );
      expect(well.onTap, isNull);

      final data = dataOf(tester, 'quick-alarm-preset-tonight');
      expect(data.label, 'Tonight');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.flagsCollection.isSelected, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);

      await tester.tap(chip('Tonight'), warnIfMissed: false);
      // The padded target outside the 32 dp chip is inert too.
      await tester.tapAt(
        tester.getRect(chip('Tonight')).topCenter + const Offset(0, 2),
      );
      expect(taps, 0);
      // The chips either side still work.
      expect(
        tester
            .widget<InkWell>(
              find.descendant(
                of: chip('In 20 min'),
                matching: find.byType(InkWell),
              ),
            )
            .onTap,
        isNotNull,
      );
    });

    testWidgets('a disabled chip that is the selected one still says so', (
      tester,
    ) async {
      await tester.pumpWidget(presets(onTonight: null, selected: true));
      final data = dataOf(tester, 'quick-alarm-preset-tonight');
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    });
  });

  group('a chip at a large text scale', () {
    FormChip tage() => FormChip(label: 'Tage', selected: true, onTap: () {});

    /// The three shapes a chip row has in the app: standing alone (a custom
    /// offset's units), under a switch (the editor's count-style and assume
    /// pairs) and beside a label (the detail sheet's presence pair, an
    /// alert's Type).
    final shapes = <String, FormChipRow Function()>{
      'standing alone': () => FormChipRow(indented: false, chips: [tage()]),
      'under a switch': () => FormChipRow(chips: [tage()]),
      'beside a label': () => FormChipRow(
        glyph: Icons.how_to_reg_outlined,
        label: 'Art',
        chips: [tage()],
      ),
    };

    Future<void> pumpAt(
      WidgetTester tester,
      double scale,
      FormChipRow row,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(body: FormRowGroup(children: [row])),
        ),
      );
    }

    RenderParagraph labelOf(WidgetTester tester) =>
        tester.renderObject<RenderParagraph>(find.text('Tage'));

    /// The height the label's one line needs, whatever box it was given.
    double lineOf(RenderParagraph label) =>
        label.getMaxIntrinsicHeight(label.size.width);

    /// The chip's own box — the filled or outlined shape — and not the
    /// 48 dp target around it.
    double boxHeightOf(WidgetTester tester) => tester
        .getSize(
          find.descendant(
            of: find.byType(FormChip),
            matching: find.byType(Material),
          ),
        )
        .height;

    double targetHeightOf(WidgetTester tester) =>
        tester.getSize(find.byType(FormChip)).height;

    testWidgets('up to 160 % the chip is its 32 dp with its label whole, '
        'inside its 48 dp target', (tester) async {
      for (final shape in shapes.entries) {
        for (final scale in [1.0, 1.3]) {
          final reason = '${shape.key} at $scale';
          await pumpAt(tester, scale, shape.value());
          final label = labelOf(tester);
          expect(boxHeightOf(tester), FormMetrics.chipHeight, reason: reason);
          expect(label.size.height, lineOf(label), reason: reason);
          expect(
            targetHeightOf(tester),
            FormMetrics.chipTapTarget,
            reason: reason,
          );
        }
        // At 160 % the label's line is the chip's 32 dp to a rounding error.
        await pumpAt(tester, 1.6, shape.value());
        final label = labelOf(tester);
        expect(
          boxHeightOf(tester),
          moreOrLessEquals(FormMetrics.chipHeight, epsilon: 0.01),
          reason: shape.key,
        );
        expect(
          label.size.height,
          moreOrLessEquals(lineOf(label), epsilon: 0.01),
          reason: shape.key,
        );
      }
    });

    testWidgets('at 200 % the chip grows with its label and cuts nothing, '
        'still inside its 48 dp target', (tester) async {
      // A 14 px label takes a 40 px line here. The chip used to stay 32 dp
      // and clip it, a descender losing its tail (found 2026-10-02 on the
      // alert sheet's Type chips drawn with a phone's font); the 32 dp is a
      // minimum since.
      for (final shape in shapes.entries) {
        await pumpAt(tester, 2.0, shape.value());
        final label = labelOf(tester);
        expect(
          lineOf(label),
          greaterThan(FormMetrics.chipHeight),
          reason: shape.key,
        );
        expect(
          label.size.height,
          moreOrLessEquals(lineOf(label), epsilon: 0.01),
          reason: shape.key,
        );
        expect(
          boxHeightOf(tester),
          moreOrLessEquals(lineOf(label), epsilon: 0.01),
          reason: shape.key,
        );
        expect(
          targetHeightOf(tester),
          FormMetrics.chipTapTarget,
          reason: shape.key,
        );
      }
    });

    testWidgets('a chip row under a switch and one standing alone are as '
        'tall at 200 % as at 100 %', (tester) async {
      // The taller chip lives inside the target it already had, so the rows
      // the editor and the Custom sub-sheet draw do not move.
      for (final shape in ['standing alone', 'under a switch']) {
        await pumpAt(tester, 1.0, shapes[shape]!());
        final height = tester.getSize(find.byType(FormChipRow)).height;
        await pumpAt(tester, 2.0, shapes[shape]!());
        expect(
          tester.getSize(find.byType(FormChipRow)).height,
          height,
          reason: shape,
        );
      }
    });
  });

  group('form sheet frame', () {
    var leaves = 0;
    var dismisses = 0;
    var clean = true;

    setUp(() {
      leaves = 0;
      dismisses = 0;
      clean = true;
    });

    /// The editor's route, shape for shape: the frame inside the fixed box,
    /// on a transparent route that does not drag itself.
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: false,
                  enableDrag: false,
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  builder: (sheetContext) => FractionallySizedBox(
                    heightFactor: FormMetrics.sheetHeightFactor,
                    child: FormSheetFrame(
                      onLeave: () async {
                        leaves++;
                      },
                      isClean: () => clean,
                      onDismiss: () {
                        dismisses++;
                        Navigator.of(sheetContext).pop();
                      },
                      chrome: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const FormSheetHandle(),
                          FormSheetHeader(
                            leadingIcon: Icons.close_rounded,
                            leadingTooltip: 'Cancel',
                            onLeading: () {},
                            title: 'Add event',
                            trailing: const SizedBox.shrink(),
                          ),
                        ],
                      ),
                      body: const [Expanded(child: SizedBox.expand())],
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(FormSheetFrame), findsOneWidget);
    }

    testWidgets('a fling on the chrome pops a clean sheet through onDismiss', (
      tester,
    ) async {
      await open(tester);
      await tester.fling(
        find.byType(FormSheetHandle),
        const Offset(0, 400),
        2000,
      );
      await tester.pumpAndSettle();

      expect(dismisses, 1);
      expect(leaves, 0);
      expect(find.byType(FormSheetFrame), findsNothing);
    });

    testWidgets('a fling on a dirty sheet snaps back and asks once through '
        'onLeave', (tester) async {
      clean = false;
      await open(tester);
      final before = tester.getTopLeft(find.byType(FormSheetHandle));
      await tester.fling(
        find.byType(FormSheetHandle),
        const Offset(0, 400),
        2000,
      );
      await tester.pumpAndSettle();

      expect(leaves, 1);
      expect(dismisses, 0);
      expect(find.byType(FormSheetFrame), findsOneWidget);
      expect(tester.getTopLeft(find.byType(FormSheetHandle)), before);
    });

    testWidgets('a short drag snaps back and calls nothing', (tester) async {
      clean = false;
      await open(tester);
      final before = tester.getTopLeft(find.byType(FormSheetHandle));
      await tester.timedDrag(
        find.byType(FormSheetHandle),
        const Offset(0, 40),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();

      expect(leaves, 0);
      expect(dismisses, 0);
      expect(find.byType(FormSheetFrame), findsOneWidget);
      expect(tester.getTopLeft(find.byType(FormSheetHandle)), before);
    });

    testWidgets('the system back gesture asks through onLeave and the route '
        'stays', (tester) async {
      clean = false;
      await open(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(leaves, 1);
      expect(dismisses, 0);
      expect(find.byType(FormSheetFrame), findsOneWidget);
    });

    testWidgets('the barrier asks through onLeave and the route stays', (
      tester,
    ) async {
      clean = false;
      await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(leaves, 1);
      expect(dismisses, 0);
      expect(find.byType(FormSheetFrame), findsOneWidget);
    });

    testWidgets('MainAxisSize.min makes the sheet as tall as its content; '
        'the default fills its box', (tester) async {
      const content = Key('content');
      const box = 500.0;
      Future<Rect> frameIn(MainAxisSize? size) async {
        final chrome = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FormSheetHandle(),
            FormSheetHeader(
              leadingIcon: Icons.close_rounded,
              leadingTooltip: 'Cancel',
              onLeading: () {},
              title: 'New category',
              trailing: const SizedBox.shrink(),
            ),
          ],
        );
        const body = [Flexible(child: SizedBox(key: content, height: 120))];
        await tester.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: box),
                child: size == null
                    ? FormSheetFrame(
                        chrome: chrome,
                        body: body,
                        onLeave: () async {},
                        isClean: () => true,
                        onDismiss: () {},
                      )
                    : FormSheetFrame(
                        mainAxisSize: size,
                        chrome: chrome,
                        body: body,
                        onLeave: () async {},
                        isClean: () => true,
                        onDismiss: () {},
                      ),
              ),
            ),
          ),
        );
        return tester.getRect(find.byType(FormSheetFrame));
      }

      final tall = await frameIn(MainAxisSize.min);
      expect(tall.bottom, tester.getRect(find.byKey(content)).bottom);
      expect(tall.height, lessThan(box));

      final filled = await frameIn(null);
      expect(filled.height, box);
      expect(
        tester.getRect(find.byKey(content)).bottom,
        lessThan(filled.bottom),
      );
    });
  });

  group('header layout', () {
    // The test font draws every glyph a full em wide, so "Add event" fits
    // beside the controls at 1.0 on 360 and the German pair never does; the
    // real font's fit is pinned by the editor's goldens.
    const german = 'Ereignis hinzufügen';

    Future<void> pumpHeader(
      WidgetTester tester,
      double textScale, {
      bool stack = true,
      String title = 'Add event',
      String action = 'Save',
      double width = 360,
      bool leadingEnabled = true,
      bool heading = false,
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(width, 780);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Material(
            child: Align(
              alignment: Alignment.topCenter,
              child: FormSheetHeader(
                leadingIcon: Icons.close_rounded,
                leadingTooltip: 'Cancel',
                onLeading: leadingEnabled ? () {} : null,
                title: title,
                stackTitleAtLargeText: stack,
                titleIsHeading: heading,
                trailing: FilledButton(onPressed: () {}, child: Text(action)),
              ),
            ),
          ),
        ),
      );
    }

    for (final stack in [false, true]) {
      testWidgets('the title is no heading unless the sheet opts in, and a '
          'level-1 heading when it does (stack: $stack)', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpHeader(tester, 1.0, stack: stack);
        final plain = tester.getSemantics(find.text('Add event'));
        expect(plain, isSemantics(isHeader: false));
        expect(plain.getSemanticsData().headingLevel, 0);

        await pumpHeader(tester, 1.0, stack: stack, heading: true);
        final heading = tester.getSemantics(find.text('Add event'));
        expect(heading, isSemantics(isHeader: true, label: 'Add event'));
        expect(heading.getSemanticsData().headingLevel, 1);
        handle.dispose();
      });
    }

    for (final stack in [false, true]) {
      testWidgets('a null onLeading disables the ✕ in place, a 48 dp target '
          'still (stack: $stack)', (tester) async {
        await pumpHeader(tester, 2.0, stack: stack, leadingEnabled: false);

        final close = find.widgetWithIcon(IconButton, Icons.close_rounded);
        expect(close, findsOneWidget);
        expect(tester.widget<IconButton>(close).onPressed, isNull);
        expect(tester.getSize(close).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
      });
    }

    testWidgets('the ✕ and its tints are onSurfaceVariant, and 38 % of '
        'onSurface where it is disabled', (tester) async {
      final close = find.byIcon(Icons.close_rounded);
      Color ink() => IconTheme.of(tester.element(close)).color!;
      final scheme = ThemeData().colorScheme;

      await pumpHeader(tester, 1.0);
      expect(ink(), scheme.onSurfaceVariant);
      final overlay = tester
          .widget<InkWell>(
            find.ancestor(of: close, matching: find.byType(InkWell)),
          )
          .overlayColor!;
      for (final (state, alpha) in [
        (WidgetState.pressed, 0.1),
        (WidgetState.hovered, 0.08),
        (WidgetState.focused, 0.1),
      ]) {
        expect(
          overlay.resolve({state}),
          isSameColorAs(scheme.onSurfaceVariant.withValues(alpha: alpha)),
          reason: state.name,
        );
      }

      await pumpHeader(tester, 1.0, leadingEnabled: false);
      await tester.pumpAndSettle();
      expect(ink(), isSameColorAs(scheme.onSurface.withValues(alpha: 0.38)));
    });

    testWidgets('a header that does not opt in stays one 48 dp row at 2.0', (
      tester,
    ) async {
      await pumpHeader(tester, 2.0, stack: false);

      expect(
        tester.getSize(find.byType(FormSheetHeader)).height,
        FormMetrics.headerHeight,
      );
      expect(tester.widget<Text>(find.text('Add event')).maxLines, 1);
    });

    Finder titleText(String title) => find.descendant(
      of: find.byType(FormSheetHeader),
      matching: find.text(title),
    );

    void expectWhole(WidgetTester tester, String title) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: titleText(title), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    }

    testWidgets('a title that fits beside the controls keeps one 48 dp row', (
      tester,
    ) async {
      await pumpHeader(tester, 1.0);

      expect(
        tester.getSize(find.byType(FormSheetHeader)).height,
        FormMetrics.headerHeight,
      );
      final close = tester.getRect(find.byType(IconButton));
      final title = tester.getRect(titleText('Add event'));
      expect(title.left, greaterThan(close.right));
      expect(title.bottom, lessThanOrEqualTo(FormMetrics.headerHeight));
      expectWhole(tester, 'Add event');
    });

    for (final scale in const [1.0, 1.3, 1.5]) {
      testWidgets('a title that does not fit takes its own line under the '
          'controls at $scale', (tester) async {
        await pumpHeader(tester, scale, title: german, action: 'Speichern');

        final close = tester.getRect(find.byType(IconButton));
        final save = tester.getRect(find.byType(FilledButton));
        final title = tester.getRect(titleText(german));
        // The controls keep their row; the title starts at the form's inset
        // under both and the header grows to hold it.
        expect(close.height, FormMetrics.headerHeight);
        expect(title.top, greaterThanOrEqualTo(close.bottom));
        expect(title.top, greaterThanOrEqualTo(save.bottom));
        expect(title.left, RowMetrics.groupInset);
        expect(
          tester.getSize(find.byType(FormSheetHeader)).height,
          FormMetrics.headerHeight +
              title.height +
              FormMetrics.headerStackedTitleBottomPadding,
        );
        expectWhole(tester, german);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the fit decides, not the scale: a wide sheet keeps the same '
        'title beside the controls', (tester) async {
      await pumpHeader(
        tester,
        1.3,
        title: german,
        action: 'Speichern',
        width: 800,
      );

      expect(
        tester.getSize(find.byType(FormSheetHeader)).height,
        FormMetrics.headerHeight,
      );
      expectWhole(tester, german);
    });

    testWidgets('on the Mac the title stacks too when it would end closer '
        'than the gap to the action', (tester) async {
      useMacLayout(tester);
      await pumpHeader(tester, 1.0, width: 800);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: titleText('Add event'),
          matching: find.byType(RichText),
        ),
      );
      final fits =
          800 -
          tester.getSize(titleText('Add event')).width +
          paragraph.getMaxIntrinsicWidth(double.infinity) +
          FormMetrics.headerTitleActionGap;
      double height() => tester.getSize(find.byType(FormSheetHeader)).height;

      await pumpHeader(tester, 1.0, width: fits);
      expect(height(), FormMetrics.headerHeight);
      await pumpHeader(tester, 1.0, width: fits - 1);
      expect(height(), greaterThan(FormMetrics.headerHeight));
      expectWhole(tester, 'Add event');
    });

    testWidgets('a stacked header still reads ✕, title, action', (
      tester,
    ) async {
      await pumpHeader(tester, 1.5, title: german, action: 'Speichern');

      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (node.getSemanticsData() case final data)
            data.label.isNotEmpty ? data.label : data.tooltip,
      ].where({'Cancel', german, 'Speichern'}.contains).toList();
      expect(read, ['Cancel', german, 'Speichern']);
    });
  });

  group('header hairline', () {
    Future<void> pumpSheet(
      WidgetTester tester,
      Widget body, {
      Axis scrollDirection = Axis.vertical,
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: _HairlineSheet(scrollDirection: scrollDirection, body: body),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final body = find.byType(SingleChildScrollView);

    bool scrolled(WidgetTester tester) => tester
        .widget<FormSheetHeader>(find.byType(FormSheetHeader))
        .scrolled!
        .value;

    /// The 1 px line itself, as the header paints it.
    Color? lineColor(WidgetTester tester) => tester
        .widget<Container>(
          find.descendant(
            of: find.byType(FormSheetHeader),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container && widget.constraints?.maxHeight == 1,
            ),
          ),
        )
        .color;

    Color dividerColor(WidgetTester tester) => Theme.of(
      tester.element(find.byType(FormSheetHeader)),
    ).colorScheme.rowDivider;

    double offsetOf(WidgetTester tester, Finder scrollView) => tester
        .state<ScrollableState>(
          find
              .descendant(of: scrollView, matching: find.byType(Scrollable))
              .first,
        )
        .position
        .pixels;

    testWidgets('off over a body at rest, on once it has scrolled, off again '
        'back at the top', (tester) async {
      await pumpSheet(tester, const SizedBox(height: 1500));
      expect(scrolled(tester), isFalse);
      expect(lineColor(tester), Colors.transparent);

      await tester.drag(body, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, body), greaterThan(0));
      expect(scrolled(tester), isTrue);
      expect(lineColor(tester), dividerColor(tester));

      await tester.drag(body, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, body), 0);
      expect(scrolled(tester), isFalse);
      expect(lineColor(tester), Colors.transparent);
    });

    testWidgets('it follows a body that gets shorter under it: the keyboard '
        'goes down over content that no longer scrolls, and the hairline '
        'goes with it', (tester) async {
      // 600 dp of rows fit under the header on their own and scroll only
      // while the keyboard's inset pads them.
      await pumpSheet(tester, const SizedBox(height: 600));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(scrolled(tester), isFalse);

      await tester.drag(body, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, body), greaterThan(0));
      expect(scrolled(tester), isTrue);

      // The scroll view puts itself back at its top without a scroll: no
      // scroll controller's listener hears of it.
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(offsetOf(tester, body), 0);
      expect(scrolled(tester), isFalse);
      expect(lineColor(tester), Colors.transparent);
    });

    testWidgets('a scrollable inside the body does not draw it: a list of its '
        'own, a strip that scrolls sideways', (tester) async {
      await pumpSheet(
        tester,
        Column(
          children: [
            SizedBox(
              height: 120,
              child: ListView(
                key: const ValueKey('inner'),
                children: const [SizedBox(height: 600)],
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                key: const ValueKey('strip'),
                scrollDirection: Axis.horizontal,
                children: const [SizedBox(width: 900)],
              ),
            ),
          ],
        ),
      );
      final inner = find.byKey(const ValueKey('inner'));
      final strip = find.byKey(const ValueKey('strip'));

      await tester.drag(inner, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, inner), greaterThan(0));
      expect(scrolled(tester), isFalse);

      await tester.drag(strip, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, strip), greaterThan(0));
      expect(scrolled(tester), isFalse);
      expect(lineColor(tester), Colors.transparent);
    });

    testWidgets('nor does a scroll view that runs sideways, watched '
        'directly: nothing has gone under the header', (tester) async {
      await pumpSheet(
        tester,
        const SizedBox(width: 900, height: 48),
        scrollDirection: Axis.horizontal,
      );

      await tester.drag(body, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(offsetOf(tester, body), greaterThan(0));
      expect(scrolled(tester), isFalse);
    });
  });

  group('meter row', () {
    const fill = Color(0xFF2E7D32);

    FormMeterRow meterRow({
      String caption = '14 · 13.2 h · 2 missed',
      double? fraction = 0.5,
      bool? expanded,
      VoidCallback? onTap,
    }) => FormMeterRow(
      leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
      label: 'Gym',
      caption: caption,
      fraction: fraction,
      meterColor: fill,
      trailing: const Icon(Icons.expand_more_rounded),
      onTap: onTap,
      semanticsLabel: 'Gym, 14 events, 13.2 hours, 2 missed',
      expanded: expanded,
      identifier: 'meter-row',
    );

    Future<void> pump(
      WidgetTester tester,
      Widget row, {
      double textScale = 1.0,
      ThemeData? theme,
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                FormRowGroup(trailingGap: false, children: [row]),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    Finder meterBox(Color color) => find.descendant(
      of: find.byType(FormMeterRow),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == color,
      ),
    );

    Color trackColor(WidgetTester tester) => Theme.of(
      tester.element(find.byType(FormMeterRow)),
    ).colorScheme.rowDivider;

    testWidgets('the label: two lines by default, cut there; no limit takes '
        'every line it needs', (tester) async {
      const words =
          'A label long enough to need more lines than two at this scale, '
          'so the cap shows whether it holds';
      RenderParagraph label() =>
          tester.renderObject<RenderParagraph>(find.text(words));
      int linesOf(RenderParagraph paragraph) => paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: words.length),
          )
          .map((box) => box.top)
          .toSet()
          .length;

      await pump(
        tester,
        const FormMeterRow(label: words, fraction: 0.5, onTap: null),
        textScale: 2.0,
      );
      expect(FormMetrics.meterLabelMaxLines, 2);
      expect(label().didExceedMaxLines, isTrue);
      expect(linesOf(label()), FormMetrics.meterLabelMaxLines);
      final capped = tester.getSize(find.byType(FormMeterRow)).height;

      await pump(
        tester,
        const FormMeterRow(
          label: words,
          labelMaxLines: null,
          fraction: 0.5,
          onTap: null,
        ),
        textScale: 2.0,
      );
      expect(label().didExceedMaxLines, isFalse);
      expect(linesOf(label()), greaterThan(FormMetrics.meterLabelMaxLines));
      expect(
        tester.getSize(find.byType(FormMeterRow)).height,
        greaterThan(capped),
      );
    });

    testWidgets('one node carries the label, the expanded flag, the id and '
        'the tap', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      for (final expanded in [false, true]) {
        await pump(tester, meterRow(expanded: expanded, onTap: () => taps++));
        final node = tester.getSemantics(
          find.bySemanticsIdentifier('meter-row'),
        );
        final data = node.getSemanticsData();
        expect(node.childrenCount, 0, reason: 'the row is one node');
        expect(data.identifier, 'meter-row');
        expect(data.label, 'Gym, 14 events, 13.2 hours, 2 missed');
        expect(data.flagsCollection.isButton, isTrue);
        expect(
          data.flagsCollection.isExpanded,
          expanded ? Tristate.isTrue : Tristate.isFalse,
        );
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }
      await tester.tap(find.bySemanticsIdentifier('meter-row'));
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('the label stands in when there is no spoken label, and a '
        'row with no tap is no button', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        FormMeterRow(
          leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
          label: 'Gym',
          onTap: null,
          identifier: 'meter-row',
        ),
      );
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('meter-row'))
          .getSemanticsData();
      expect(data.label, 'Gym');
      expect(data.flagsCollection.isButton, isFalse);
      handle.dispose();
    });

    testWidgets('the caption shrinks inside one caption line at German 2.0', (
      tester,
    ) async {
      const caption =
          '14 Ereignisse · 13,2 Std. · 2 verpasst · eine lange Zeile';
      await pump(tester, meterRow(caption: caption), textScale: 2.0);
      final box = find
          .ancestor(of: find.text(caption), matching: find.byType(SizedBox))
          .first;
      expect(
        tester.getSize(box).height,
        lessThanOrEqualTo(2.0 * FormMetrics.captionLineHeight + 0.01),
      );
      expect(
        tester.getSize(find.text(caption)).height,
        closeTo(2.0 * FormMetrics.captionLineHeight, 0.01),
        reason: 'one line, never wrapped',
      );
      expect(
        tester.getRect(find.text(caption)).right,
        lessThanOrEqualTo(tester.getRect(box).right + 0.01),
        reason: 'shrunk to the box, never cut',
      );
    });

    testWidgets('a tiny share fills at least the track height, zero fills '
        'nothing', (tester) async {
      await pump(tester, meterRow(fraction: 0.001));
      expect(tester.getSize(meterBox(fill)).width, FormMetrics.meterHeight);
      expect(meterBox(trackColor(tester)), findsOneWidget);

      await pump(tester, meterRow(fraction: 0));
      expect(meterBox(fill), findsNothing);
      expect(meterBox(trackColor(tester)), findsOneWidget);

      await pump(tester, meterRow(fraction: 1));
      expect(
        tester.getSize(meterBox(fill)).width,
        tester.getSize(meterBox(trackColor(tester))).width,
      );
    });

    testWidgets('a share of an empty total (NaN) fills nothing, past one '
        'fills the track', (tester) async {
      await pump(tester, meterRow(fraction: double.nan));
      expect(tester.takeException(), isNull);
      expect(meterBox(fill), findsNothing);
      expect(meterBox(trackColor(tester)), findsOneWidget);

      await pump(tester, meterRow(fraction: 1.5));
      expect(
        tester.getSize(meterBox(fill)).width,
        tester.getSize(meterBox(trackColor(tester))).width,
      );
    });

    testWidgets('no colour fills in primary', (tester) async {
      await pump(
        tester,
        FormMeterRow(
          leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
          label: 'Gym',
          fraction: 0.5,
          onTap: null,
        ),
      );
      final primary = Theme.of(
        tester.element(find.byType(FormMeterRow)),
      ).colorScheme.primary;
      expect(meterBox(primary), findsOneWidget);
    });

    testWidgets('a long label takes two lines and ellipsizes at German 2.0', (
      tester,
    ) async {
      const label =
          'Krafttraining im Fitnessstudio mit Aufwärmen, Dehnen und einer '
          'langen Abkühlphase danach';
      await pump(
        tester,
        FormMeterRow(
          leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
          label: label,
          caption: '14 · 13,2 Std. · 2 verpasst',
          fraction: 0.5,
          onTap: null,
        ),
        textScale: 2.0,
      );
      final text = tester.widget<Text>(find.text(label));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isTrue);
      expect(
        tester.getSize(find.text(label)).height,
        closeTo(2 * 2.0 * FormMetrics.labelLineHeight, 0.01),
      );
    });

    testWidgets('no fraction draws no meter', (tester) async {
      await pump(tester, meterRow(fraction: null));
      expect(meterBox(fill), findsNothing);
      expect(meterBox(trackColor(tester)), findsNothing);
    });

    for (final (scale, height) in [(1.0, 66.0), (1.3, 77.4), (2.0, 104.0)]) {
      testWidgets('with a meter the row is $height high at $scale', (
        tester,
      ) async {
        await pump(tester, meterRow(), textScale: scale);
        expect(
          tester.getSize(find.byType(FormMeterRow)).height,
          closeTo(height, 1),
        );
      });
    }

    FormMeterRow plainRow({Color? labelColor}) => FormMeterRow(
      label: 'October',
      caption: '18 · 1 missed',
      fraction: 0.5,
      meterColor: fill,
      labelColor: labelColor,
      onTap: null,
    );

    for (final (scale, height) in [(1.0, 66.0), (1.3, 77.4), (2.0, 104.0)]) {
      testWidgets('a row with no leading is as high as one with it at '
          '$scale', (tester) async {
        await pump(tester, plainRow(), textScale: scale);
        expect(
          tester.getSize(find.byType(FormMeterRow)).height,
          closeTo(height, 1),
        );
      });
    }

    testWidgets('a row with no leading starts its label at the group inset '
        'and indents its hairline as a plain row', (tester) async {
      await pump(tester, plainRow());
      final row = tester.getRect(find.byType(FormMeterRow));
      expect(
        tester.getRect(find.text('October')).left - row.left,
        closeTo(RowMetrics.groupInset, 0.01),
      );
      final element = tester.element(find.byType(FormMeterRow));
      final widget = tester.widget<FormMeterRow>(find.byType(FormMeterRow));
      expect(widget.dividerIndent, RowMetrics.dividerIndentPlain);
      expect(widget.dividerIndentIn(element), RowMetrics.dividerIndentPlain);

      // A row with its leading keeps the title row's text start and indent.
      await pump(tester, meterRow());
      final led = tester.getRect(find.byType(FormMeterRow));
      expect(
        tester.getRect(find.text('Gym')).left - led.left,
        closeTo(
          RowMetrics.groupInset + FormMetrics.rowLeadingSize + FormMetrics.gap,
          0.01,
        ),
      );
      expect(
        tester.widget<FormMeterRow>(find.byType(FormMeterRow)).dividerIndent,
        FormMetrics.dividerIndentTitle,
      );
    });

    testWidgets('the label colour paints the label; none paints onSurface', (
      tester,
    ) async {
      const today = Color(0xFF1565C0);
      await pump(tester, plainRow(labelColor: today));
      expect(tester.widget<Text>(find.text('October')).style?.color, today);

      await pump(tester, plainRow());
      final onSurface = Theme.of(
        tester.element(find.byType(FormMeterRow)),
      ).colorScheme.onSurface;
      expect(tester.widget<Text>(find.text('October')).style?.color, onSurface);
    });

    testWidgets('the caption colour paints the caption, on one line or on '
        'its lines, and nothing else; none paints onSurfaceVariant', (
      tester,
    ) async {
      const caption = '18 · 1 missed';
      final error = AppTheme.light().colorScheme.error;
      for (final lines in [null, 2]) {
        FormMeterRow row({Color? captionColor}) => FormMeterRow(
          label: 'October',
          caption: caption,
          captionLines: lines,
          captionColor: captionColor,
          onTap: null,
        );
        await pump(tester, row(captionColor: error));
        expect(tester.widget<Text>(find.text(caption)).style?.color, error);
        final painted = tester.getSize(find.byType(FormMeterRow));
        final onSurface = Theme.of(
          tester.element(find.byType(FormMeterRow)),
        ).colorScheme.onSurface;
        expect(
          tester.widget<Text>(find.text('October')).style?.color,
          onSurface,
        );

        await pump(tester, row());
        final scheme = Theme.of(
          tester.element(find.byType(FormMeterRow)),
        ).colorScheme;
        expect(
          tester.widget<Text>(find.text(caption)).style?.color,
          scheme.onSurfaceVariant,
          reason: '$lines',
        );
        expect(tester.getSize(find.byType(FormMeterRow)), painted);
      }
    });

    testWidgets('the hint rides the row\'s one node', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        FormMeterRow(
          label: 'October',
          onTap: () {},
          semanticsHint: 'Opens details',
          identifier: 'meter-row',
        ),
      );
      final node = tester.getSemantics(find.bySemanticsIdentifier('meter-row'));
      expect(node.childrenCount, 0);
      expect(node.getSemanticsData().hint, 'Opens details');
      handle.dispose();
    });

    test('a compact leading with no leading asserts', () {
      expect(
        () => FormMeterRow(
          label: 'October',
          compactLeading: const SizedBox(),
          onTap: null,
        ),
        throwsAssertionError,
      );
    });

    testWidgets('without a meter the row is the two-line minimum at 1.0', (
      tester,
    ) async {
      await pump(tester, meterRow(fraction: null));
      expect(
        tester.getSize(find.byType(FormMeterRow)).height,
        closeTo(FormMetrics.twoLineRowMinHeight, 1),
      );
    });

    test('the divider indents to the text, past the leading box', () {
      expect(meterRow().dividerIndent, FormMetrics.dividerIndentTitle);
    });

    const sentence =
        '31 h of 40 · 9 h left this week · 4 in a row · and a little more '
        'so the sentence runs past one line';

    FormMeterRow sentenceRow({
      String caption = sentence,
      int? captionLines = 2,
      Widget? labelTrailing,
      Widget? compactLeading,
    }) => FormMeterRow(
      leading: SizedBox.square(
        key: const ValueKey('avatar'),
        dimension: FormMetrics.rowLeadingSize,
      ),
      label: 'Gym',
      caption: caption,
      fraction: 0.5,
      meterColor: fill,
      onTap: () {},
      semanticsLabel: 'Gym, 31 hours of 40',
      identifier: 'meter-row',
      captionLines: captionLines,
      labelTrailing: labelTrailing,
      compactLeading: compactLeading,
    );

    for (final (scale, one, two) in [
      (1.0, 66.0, 84.0),
      (1.3, 77.4, 100.8),
      (2.0, 104.0, 140.0),
    ]) {
      testWidgets('captionLines wraps the caption and holds its lines at '
          '$scale', (tester) async {
        await pump(tester, sentenceRow(), textScale: scale);
        expect(
          tester.getSize(find.byType(FormMeterRow)).height,
          closeTo(two, 1),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(sentence),
            matching: find.byType(RichText),
          ),
        );
        expect(
          tester.getSize(find.text(sentence)).height,
          closeTo(2 * scale * FormMetrics.captionLineHeight, 1),
          reason: 'two lines, never shrunk',
        );
        expect(paragraph.maxLines, 2);

        // A caption that fits one line keeps the two-line height: the spare
        // line is air, centred.
        await pump(tester, sentenceRow(caption: '2 of 3'), textScale: scale);
        final row = tester.getRect(find.byType(FormMeterRow));
        expect(row.height, closeTo(two, 1));
        final label = tester.getRect(find.text('Gym'));
        final meter = tester.getRect(meterBox(fill).first);
        expect(
          label.top - row.top,
          closeTo(row.bottom - meter.bottom, 1),
          reason: 'the content is centred in the reserved height',
        );

        await pump(
          tester,
          sentenceRow(caption: '2 of 3', captionLines: 1),
          textScale: scale,
        );
        expect(
          tester.getSize(find.byType(FormMeterRow)).height,
          closeTo(one, 1),
        );
      });
    }

    testWidgets('captionLines cuts a caption past its lines with an ellipsis', (
      tester,
    ) async {
      await pump(tester, sentenceRow(captionLines: 1));
      final text = tester.widget<Text>(find.text(sentence));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(
        tester.getSize(find.text(sentence)).height,
        closeTo(FormMetrics.captionLineHeight, 0.01),
      );
      expect(tester.getSize(find.byType(FormMeterRow)).height, closeTo(66, 1));
    });

    testWidgets('labelTrailing sits at the label line\'s end and the row '
        'stays one node', (tester) async {
      final handle = tester.ensureSemantics();
      const glyph = ValueKey('state');
      for (final scale in [1.0, 2.0]) {
        await pump(
          tester,
          sentenceRow(
            labelTrailing: const FormTrailingGlyph(
              key: glyph,
              icon: Icons.check_circle_rounded,
            ),
          ),
          textScale: scale,
        );
        final node = tester.getSemantics(
          find.bySemanticsIdentifier('meter-row'),
        );
        expect(node.childrenCount, 0, reason: 'the row is one node');
        expect(node.getSemanticsData().label, 'Gym, 31 hours of 40');

        final icon = tester.getRect(find.byKey(glyph));
        final label = tester.getRect(find.text('Gym'));
        final row = tester.getRect(find.byType(FormMeterRow));
        expect(
          icon.center.dy,
          closeTo(label.top + scale * FormMetrics.labelLineHeight / 2, 0.5),
          reason: 'centred on the label line',
        );
        expect(
          icon.right,
          closeTo(row.right - FormMetrics.rowEndPadding, 0.5),
          reason: 'at the end of the text column',
        );
        expect(
          icon.left - label.right,
          greaterThanOrEqualTo(FormMetrics.gap - 0.01),
        );
      }
      handle.dispose();
    });

    testWidgets('compactLeading takes over from '
        '${RowMetrics.compactLeadingTextScale} and moves the divider to '
        '${RowMetrics.dividerIndentWithGlyph}', (tester) async {
      const glyph = ValueKey('glyph');
      final row = sentenceRow(
        compactLeading: const FormGlyph(key: glyph, icon: Icons.fitness_center),
      );
      Widget group() =>
          FormRowGroup(trailingGap: false, children: [row, meterRow()]);
      double dividerIndent(WidgetTester tester) =>
          tester.widget<Divider>(find.byType(Divider)).indent!;

      for (final scale in [1.0, 1.3, 1.5]) {
        await pump(tester, group(), textScale: scale);
        expect(find.byKey(const ValueKey('avatar')), findsOneWidget);
        expect(find.byKey(glyph), findsNothing);
        expect(dividerIndent(tester), FormMetrics.dividerIndentTitle);
        expect(
          FormRowGroup.indentOf(
            row,
            tester.element(find.byType(FormMeterRow).first),
          ),
          FormMetrics.dividerIndentTitle,
        );
      }
      for (final scale in [RowMetrics.compactLeadingTextScale, 2.0]) {
        await pump(tester, group(), textScale: scale);
        expect(find.byKey(glyph), findsOneWidget);
        expect(find.byKey(const ValueKey('avatar')), findsNothing);
        expect(
          tester.getSize(
            find
                .ancestor(
                  of: find.byKey(glyph),
                  matching: find.byType(SizedBox),
                )
                .first,
          ),
          Size.square(RowMetrics.glyphSize),
        );
        expect(dividerIndent(tester), RowMetrics.dividerIndentWithGlyph);
        final first = tester.getRect(find.byType(FormMeterRow).first);
        expect(
          tester.getRect(find.text('Gym').first).left - first.left,
          closeTo(RowMetrics.dividerIndentWithGlyph, 0.01),
          reason: 'the text starts where the hairline does',
        );
      }
      // Context-free, the indent is the avatar's.
      expect(row.dividerIndent, FormMetrics.dividerIndentTitle);
    });

    testWidgets('a row without compactLeading keeps its avatar and its '
        'indent at 2.0', (tester) async {
      await pump(
        tester,
        FormRowGroup(trailingGap: false, children: [meterRow(), meterRow()]),
        textScale: 2.0,
      );
      expect(
        tester.widget<Divider>(find.byType(Divider)).indent,
        FormMetrics.dividerIndentTitle,
      );
    });

    const span = 'Jan 2 – Dec 30';
    const chartKey = ValueKey('chart');

    FormMeterRow chartRow({String caption = span, int? captionLines}) =>
        FormMeterRow(
          leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
          label: 'Gym',
          caption: caption,
          chart: const SizedBox(key: chartKey, height: 16),
          onTap: () {},
          identifier: 'meter-row',
          captionLines: captionLines,
        );

    testWidgets('a chart takes the meter\'s place at the text column\'s '
        'width', (tester) async {
      await pump(tester, chartRow());
      final row = tester.getRect(find.byType(FormMeterRow));
      final label = tester.getRect(find.text('Gym'));
      final caption = tester.getRect(find.text(span));
      final chart = tester.getRect(find.byKey(chartKey));
      expect(chart.top, closeTo(caption.bottom + FormMetrics.meterGap, 0.01));
      expect(chart.left, closeTo(label.left, 0.01));
      expect(
        chart.width,
        closeTo(row.right - FormMetrics.rowEndPadding - label.left, 0.01),
        reason: 'the text column\'s width, as a meter\'s track',
      );
      expect(chart.height, 16);
      expect(meterBox(trackColor(tester)), findsNothing);
    });

    for (final (scale, height) in [(1.0, 78.0), (1.3, 89.4), (2.0, 116.0)]) {
      testWidgets('a 16 dp chart row is $height high at $scale', (
        tester,
      ) async {
        await pump(tester, chartRow(), textScale: scale);
        expect(
          tester.getSize(find.byType(FormMeterRow)).height,
          closeTo(height, 1),
        );
      });
    }

    testWidgets('over a chart, captionLines still holds the row\'s height '
        'whatever the caption', (tester) async {
      await pump(tester, chartRow(caption: sentence, captionLines: 2));
      final full = tester.getSize(find.byType(FormMeterRow)).height;
      expect(full, closeTo(96, 1));
      await pump(tester, chartRow(captionLines: 2));
      expect(tester.getSize(find.byType(FormMeterRow)).height, full);
    });

    FormMeterRow markerRow(double? marker) => FormMeterRow(
      leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
      label: 'Gym',
      caption: '14 · 13.2 h · 2 missed',
      fraction: 0.5,
      marker: marker,
      onTap: () {},
      identifier: 'meter-row',
    );

    testWidgets('a marker keeps the row\'s height', (tester) async {
      for (final scale in [1.0, 2.0]) {
        await pump(tester, markerRow(null), textScale: scale);
        final without = tester.getSize(find.byType(FormMeterRow)).height;
        await pump(tester, markerRow(0.5), textScale: scale);
        expect(tester.getSize(find.byType(FormMeterRow)).height, without);
      }
    });

    for (final (name, theme) in [
      ('light', AppTheme.light()),
      ('dark', AppTheme.dark()),
    ]) {
      testWidgets('the marker is an onSurfaceVariant bar in a rowGroup ring, '
          'the ring inside the track at both ends, in $name', (tester) async {
        final scheme = theme.colorScheme;
        for (final (marker, end) in [
          (0.0, 'start'),
          (1.0, 'end'),
          (double.nan, 'start'),
          (1.5, 'end'),
          (0.5, 'middle'),
        ]) {
          await pump(tester, markerRow(marker), theme: theme);
          final track = tester.getRect(meterBox(scheme.rowDivider));
          final bar = tester.getRect(meterBox(scheme.onSurfaceVariant));
          final ring = tester.getRect(meterBox(scheme.rowGroup));
          expect(
            bar.size,
            const Size(
              FormMetrics.meterMarkerWidth,
              FormMetrics.meterHeight + 2 * FormMetrics.meterMarkerOverhang,
            ),
          );
          expect(bar.center.dy, closeTo(track.center.dy, 0.01));
          expect(ring, bar.inflate(FormMetrics.meterMarkerRing));
          // Neither the bar nor its ring reaches past the track's ends.
          expect(ring.left, greaterThanOrEqualTo(track.left - 0.01));
          expect(ring.right, lessThanOrEqualTo(track.right + 0.01));
          switch (end) {
            case 'start':
              expect(ring.left, closeTo(track.left, 0.01), reason: '$marker');
            case 'end':
              expect(ring.right, closeTo(track.right, 0.01), reason: '$marker');
            default:
              expect(bar.center.dx, closeTo(track.center.dx, 0.01));
          }
        }
      });
    }

    test('a meter and a chart together assert, as does a marker without '
        'a meter', () {
      expect(
        () => FormMeterRow(
          leading: const SizedBox(),
          label: 'Gym',
          fraction: 0.5,
          chart: const SizedBox(),
          onTap: null,
        ),
        throwsAssertionError,
      );
      expect(
        () => FormMeterRow(
          leading: const SizedBox(),
          label: 'Gym',
          marker: 0.5,
          onTap: null,
        ),
        throwsAssertionError,
      );
    });
  });

  group('meter row reserving under its label', () {
    setUpAll(loadGoldenFonts);

    const oneLine = 'Gym';
    // Two lines at 360 dp from 1.0 up, cut at two at 2.0.
    const twoLines =
        'Cardio, running and swimming at least five times every single week';
    // Wraps past three lines at every scale, so it fills captionLines.
    final full = List.filled(40, 'kept').join(' ');
    final chartHeight = FormMetrics.rowLeadingSize;

    FormMeterRow row({
      required String label,
      required String caption,
      required int lines,
      required bool chart,
      bool reserve = true,
    }) => FormMeterRow(
      label: label,
      caption: caption,
      captionLines: lines,
      fraction: chart ? null : 0.5,
      chart: chart
          ? SizedBox(height: chartHeight, width: double.infinity)
          : null,
      reserveUnderLabel: reserve,
      onTap: () {},
      semanticsLabel: 'spoken',
      identifier: 'reserving-row',
    );

    Future<double> heightOf(
      WidgetTester tester,
      FormMeterRow of, {
      required double scale,
    }) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [
                FormRowGroup(trailingGap: false, children: [of]),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(FormMeterRow)).height;
    }

    testWidgets('the row is as tall as its label as laid out plus its '
        'caption lines and its meter or chart, whatever the caption says', (
      tester,
    ) async {
      for (final scale in const [1.0, 1.3, 2.0]) {
        final scaler = TextScaler.linear(scale);
        for (final (label, labelLines) in const [(oneLine, 1), (twoLines, 2)]) {
          for (final chart in const [false, true]) {
            for (var lines = 1; lines <= 3; lines++) {
              final at =
                  '$scale, $labelLines-line label, chart $chart, '
                  '$lines lines';
              final short = await heightOf(
                tester,
                row(label: label, caption: 'Kept', lines: lines, chart: chart),
                scale: scale,
              );
              expect(
                tester.getSize(find.text(label)).height,
                closeTo(
                  labelLines * scaler.scale(FormMetrics.labelLineHeight),
                  0.01,
                ),
                reason: at,
              );
              final whole = await heightOf(
                tester,
                row(label: label, caption: full, lines: lines, chart: chart),
                scale: scale,
              );
              expect(whole, closeTo(short, 0.01), reason: at);
              final expected =
                  RowMetrics.twoLinePadding.vertical +
                  labelLines * scaler.scale(FormMetrics.labelLineHeight) +
                  lines * scaler.scale(FormMetrics.captionLineHeight) +
                  FormMetrics.meterGap +
                  (chart ? chartHeight : FormMetrics.meterHeight);
              expect(
                short,
                closeTo(
                  expected < FormMetrics.twoLineRowMinHeight
                      ? FormMetrics.twoLineRowMinHeight
                      : expected,
                  0.01,
                ),
                reason: at,
              );
            }
          }
        }
      }
    });

    testWidgets('one node: the reserve adds none', (tester) async {
      final handle = tester.ensureSemantics();
      await heightOf(
        tester,
        row(label: twoLines, caption: 'Kept', lines: 3, chart: false),
        scale: 1.3,
      );
      final node = tester.getSemantics(
        find.bySemanticsIdentifier('reserving-row'),
      );
      expect(node.childrenCount, 0, reason: 'the row is one node');
      expect(node.getSemanticsData().label, 'spoken');
      handle.dispose();
    });

    testWidgets('without the flag the row keeps the heights it shipped '
        'with', (tester) async {
      final measured = <String>[];
      for (final scale in const [1.0, 1.3, 2.0]) {
        for (final label in const [oneLine, twoLines]) {
          for (final chart in const [false, true]) {
            for (final caption in ['Kept', full]) {
              for (var lines = 1; lines <= 3; lines++) {
                final height = await heightOf(
                  tester,
                  row(
                    label: label,
                    caption: caption,
                    lines: lines,
                    chart: chart,
                    reserve: false,
                  ),
                  scale: scale,
                );
                measured.add(height.toStringAsFixed(1));
              }
            }
          }
        }
      }
      // Measured on the tree before the flag existed: scale × label × meter
      // or chart × a short or a full caption × captionLines 1 to 3.
      const shipped = [
        '66.0', '84.0', '102.0', '66.0', '84.0', '102.0', //
        '102.0', '120.0', '138.0', '102.0', '120.0', '138.0', //
        '86.0', '86.0', '102.0', '86.0', '104.0', '122.0', //
        '122.0', '122.0', '138.0', '122.0', '140.0', '158.0', //
        '77.4', '100.8', '124.2', '77.4', '100.8', '124.2', //
        '113.4', '136.8', '160.2', '113.4', '136.8', '160.2', //
        '103.0', '103.0', '124.2', '103.0', '126.0', '149.0', //
        '139.0', '139.0', '160.2', '139.0', '162.0', '185.0', //
        '104.0', '140.0', '176.0', '104.0', '140.0', '176.0', //
        '140.0', '176.0', '212.0', '140.0', '176.0', '212.0', //
        '144.0', '144.0', '176.0', '144.0', '180.0', '216.0', //
        '180.0', '180.0', '212.0', '180.0', '216.0', '252.0', //
      ];
      expect(measured, shipped);
    });
  });

  group('meter row giving back a bound run\'s breaks (EA)', () {
    setUpAll(loadGoldenFonts);

    const nb = ' ';
    // At 2.0 the run is wider than the 200 dp row's label; "150 Min." alone
    // is not.
    const tooWide = 'mindestens${nb}150${nb}Min.';
    const fitting = 'Gym$nb· 5${nb}Mal';

    Future<void> pumpRow(
      WidgetTester tester,
      String label, {
      required bool unbind,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: FormRowGroup(
                  trailingGap: false,
                  children: [
                    FormMeterRow(
                      label: label,
                      unbindLabelToFit: unbind,
                      labelMaxLines: null,
                      onTap: null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    String drawn(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(FormMeterRow),
            matching: find.byType(Text),
          ),
        )
        .data!;

    testWidgets('off — every Report row — draws the label as given, with no '
        'measuring builder', (tester) async {
      await pumpRow(tester, tooWide, unbind: false);
      expect(identical(drawn(tester), tooWide), isTrue);
      expect(
        find.descendant(
          of: find.byType(FormMeterRow),
          matching: find.byType(LayoutBuilder),
        ),
        findsNothing,
      );
    });

    testWidgets('on, a run too wide for the label breaks at its binds, the '
        'word\'s first', (tester) async {
      await pumpRow(tester, tooWide, unbind: true);
      expect(drawn(tester), 'mindestens 150${nb}Min.');
    });

    testWidgets('on, a run that fits stays bound', (tester) async {
      await pumpRow(tester, fitting, unbind: true);
      expect(identical(drawn(tester), fitting), isTrue);
    });
  });

  group('a pair sized by its templates (BO)', () {
    setUpAll(loadGoldenFonts);

    const label = 'Count';
    const short = 'Times';
    const shortToo = 'Days';
    const long = 'Times and days together';
    // Set per test: where the long template drops under the label and still
    // takes one line, while both short ones stand beside it.
    var width = 0.0;

    Future<void> measure(WidgetTester tester) async {
      late double labelWidth;
      late double longWidth;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          // Under the Scaffold's Material, whose text style the rows inherit.
          home: Scaffold(
            body: Builder(
              builder: (context) {
                double widthOf(String text) {
                  final painter = measureFormText(
                    context,
                    text,
                    FormLabelValue.labelStyle(Colors.black),
                  );
                  final width = painter.width;
                  painter.dispose();
                  return width;
                }

                labelWidth = widthOf(label);
                longWidth = widthOf(long);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      width = longWidth + (labelWidth + FormMetrics.gap) / 2;
    }

    /// [child] at [width], plus [chrome] — what a row takes around its pair.
    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      double chrome = 0,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width + chrome, child: child),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    Rect rectOf(WidgetTester tester, String text) =>
        tester.getRect(find.text(text));

    testWidgets('one template that drops stacks a value that fits, as tall '
        'as the row showing that template', (tester) async {
      await measure(tester);
      await pump(
        tester,
        const FormLabelValue(
          label: label,
          value: short,
          valueTemplates: [short, long],
        ),
      );
      expect(
        rectOf(tester, short).top,
        greaterThanOrEqualTo(rectOf(tester, label).bottom),
      );
      final stacked = tester.getSize(find.byType(FormLabelValue)).height;
      final valueTop = rectOf(tester, short).top;
      await pump(
        tester,
        const FormLabelValue(
          label: label,
          value: long,
          valueTemplates: [short, long],
        ),
      );
      expect(tester.getSize(find.byType(FormLabelValue)).height, stacked);
      // The wrap's own drop, without templates: the same geometry.
      await pump(tester, const FormLabelValue(label: label, value: long));
      expect(tester.getSize(find.byType(FormLabelValue)).height, stacked);
      expect(rectOf(tester, long).top, valueTop);

      // The same through the row, its pair given the same width.
      FormPickerRow row(String value) => FormPickerRow(
        glyph: Icons.functions_rounded,
        label: label,
        value: value,
        valueTemplates: const [short, long],
        onTap: () {},
      );
      await pump(tester, row(short));
      final chrome = width - tester.getSize(find.byType(FormLabelValue)).width;
      await pump(tester, row(short), chrome: chrome);
      expect(tester.getSize(find.byType(FormLabelValue)).width, width);
      expect(
        rectOf(tester, short).top,
        greaterThanOrEqualTo(rectOf(tester, label).bottom),
      );
      final rowHeight = tester.getSize(find.byType(FormPickerRow)).height;
      await pump(tester, row(long), chrome: chrome);
      expect(tester.getSize(find.byType(FormPickerRow)).height, rowHeight);
    });

    testWidgets('a template that takes two lines once stacked holds a '
        'one-line value two lines tall, the value where it stood', (
      tester,
    ) async {
      await measure(tester);
      const twoLines = '$long $long';
      double height() => tester.getSize(find.byType(FormLabelValue)).height;
      await pump(tester, const FormLabelValue(label: label, value: twoLines));
      final tall = height();
      await pump(tester, const FormLabelValue(label: label, value: long));
      final oneLine = height();
      final valueRect = rectOf(tester, long);
      expect(tall, greaterThan(oneLine));

      await pump(
        tester,
        const FormLabelValue(
          label: label,
          value: long,
          valueTemplates: [short, long, twoLines],
        ),
      );
      expect(height(), tall);
      expect(rectOf(tester, long).topLeft, valueRect.topLeft);
      expect(find.text(long), findsOneWidget, reason: 'nothing else is drawn');

      // All one line once stacked: the row it is without templates.
      await pump(
        tester,
        const FormLabelValue(
          label: label,
          value: long,
          valueTemplates: [short, long],
        ),
      );
      expect(height(), oneLine);
      expect(rectOf(tester, long), valueRect);
    });

    testWidgets('every template beside the label: the wrap, one line, the '
        'geometry it has without templates', (tester) async {
      await measure(tester);
      await pump(tester, const FormLabelValue(label: label, value: short));
      final labelRect = rectOf(tester, label);
      final valueRect = rectOf(tester, short);
      final height = tester.getSize(find.byType(FormLabelValue)).height;
      expect(valueRect.top, labelRect.top);
      expect(find.byType(Wrap), findsOneWidget);
      await pump(
        tester,
        const FormLabelValue(
          label: label,
          value: short,
          valueTemplates: [short, shortToo],
        ),
      );
      expect(find.byType(Wrap), findsOneWidget);
      expect(rectOf(tester, label), labelRect);
      expect(rectOf(tester, short), valueRect);
      expect(tester.getSize(find.byType(FormLabelValue)).height, height);
    });

    testWidgets('a single-line pair ignores its templates', (tester) async {
      await measure(tester);
      await pump(
        tester,
        FormPickerRow(
          label: label,
          value: short,
          singleLine: true,
          valueTemplates: const [short, long],
          onTap: () {},
        ),
      );
      expect(rectOf(tester, short).top, rectOf(tester, label).top);
      expect(
        tester.getSize(find.byType(FormPickerRow)).height,
        FormMetrics.rowMinHeight,
      );
    });

    group('labelTemplates', () {
      const longLabel = 'Count of every kind';

      /// Sets [width] so [short] fits beside [label] and drops beside
      /// [longLabel].
      Future<void> measureLabels(WidgetTester tester) async {
        late double labelWidth;
        late double longLabelWidth;
        late double valueWidth;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  double widthOf(String text) {
                    final painter = measureFormText(
                      context,
                      text,
                      FormLabelValue.labelStyle(Colors.black),
                    );
                    final width = painter.width;
                    painter.dispose();
                    return width;
                  }

                  labelWidth = widthOf(label);
                  longLabelWidth = widthOf(longLabel);
                  valueWidth = widthOf(short);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        width =
            valueWidth + FormMetrics.gap + (labelWidth + longLabelWidth) / 2;
      }

      bool stacked(WidgetTester tester, String label) =>
          rectOf(tester, short).top >= rectOf(tester, label).bottom;

      testWidgets('null keeps the tree and the form the label alone gives', (
        tester,
      ) async {
        await measureLabels(tester);
        await pump(
          tester,
          const FormLabelValue(
            label: label,
            value: short,
            valueTemplates: [short],
          ),
        );
        expect(find.byType(Wrap), findsOneWidget);
        expect(stacked(tester, label), isFalse);
        final labelRect = rectOf(tester, label);
        final valueRect = rectOf(tester, short);
        await pump(tester, const FormLabelValue(label: label, value: short));
        expect(find.byType(Wrap), findsOneWidget);
        expect(rectOf(tester, label), labelRect);
        expect(rectOf(tester, short), valueRect);

        await pump(
          tester,
          const FormLabelValue(
            label: longLabel,
            value: short,
            valueTemplates: [short],
          ),
        );
        expect(stacked(tester, longLabel), isTrue);
      });

      testWidgets('two rows with a short and a long label take one form, '
          'through the picker row too', (tester) async {
        await measureLabels(tester);
        for (final each in [label, longLabel]) {
          await pump(
            tester,
            FormLabelValue(
              label: each,
              value: short,
              valueTemplates: const [short],
              labelTemplates: const [label, longLabel],
            ),
          );
          expect(find.byType(Wrap), findsNothing, reason: each);
          expect(stacked(tester, each), isTrue, reason: each);
        }
        // Without value templates the pair's own value is judged.
        await pump(
          tester,
          const FormLabelValue(
            label: label,
            value: short,
            labelTemplates: [label, longLabel],
          ),
        );
        expect(stacked(tester, label), isTrue);

        FormPickerRow row(String text) => FormPickerRow(
          glyph: Icons.functions_rounded,
          label: text,
          value: short,
          valueTemplates: const [short],
          labelTemplates: const [label, longLabel],
          onTap: () {},
        );
        await pump(tester, row(label));
        final chrome =
            width - tester.getSize(find.byType(FormLabelValue)).width;
        final heights = <double>[];
        for (final each in [label, longLabel]) {
          await pump(tester, row(each), chrome: chrome);
          expect(stacked(tester, each), isTrue, reason: each);
          heights.add(tester.getSize(find.byType(FormPickerRow)).height);
        }
        expect(heights.first, heights.last);
      });
    });

    testWidgets('the picker row and the menu row pass them through', (
      tester,
    ) async {
      await measure(tester);
      await pump(
        tester,
        FormMenuRow<int>(
          glyph: Icons.functions_rounded,
          label: label,
          value: short,
          selected: 0,
          items: const [FormMenuItem(value: 0, label: short)],
          onSelected: (_) {},
          menuWidth: FormMetrics.menuWidth,
          valueTemplates: const [short, long],
        ),
      );
      expect(
        tester.widget<FormPickerRow>(find.byType(FormPickerRow)).valueTemplates,
        const [short, long],
      );
      expect(
        tester
            .widget<FormLabelValue>(find.byType(FormLabelValue))
            .valueTemplates,
        const [short, long],
      );
    });
  });

  group('what the Generator asked of the shared rows', () {
    testWidgets('a chip cuts its label and never its suffix', (tester) async {
      Future<double> pump(String label) async {
        await tester.pumpWidget(
          host(
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 160,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FormChip(
                    label: label,
                    labelSuffix: '{c1}',
                    selected: false,
                    singleLine: true,
                    identifier: 'chip',
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final chip = tester.getRect(find.byType(FormChip));
        final suffix = tester.getRect(find.text(' {c1}'));
        expect(suffix.right, lessThanOrEqualTo(chip.right));
        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(
                  of: find.text(' {c1}'),
                  matching: find.byType(RichText),
                ),
              )
              .didExceedMaxLines,
          isFalse,
        );
        return chip.width;
      }

      expect(await pump('A'), lessThan(160));
      expect(await pump('A counter with a very long name'), 160);
      expect(
        tester
            .getSemantics(find.bySemanticsIdentifier('chip'))
            .getSemanticsData()
            .label,
        'A counter with a very long name\n{c1}',
      );
    });

    testWidgets('a section count can wear an ink of its own', (tester) async {
      Color? inkOf(String text) =>
          tester.widget<Text>(find.text(text)).style?.color;
      for (final singleLine in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FormSectionLabel(
                text: 'a',
                trailing: 'b',
                trailingColor: Colors.red,
                singleLine: singleLine,
              ),
            ),
          ),
        );
        expect(inkOf('B'), Colors.red);
        expect(inkOf('A'), isNot(Colors.red));
      }
    });

    testWidgets('a stepper whose label says the value carries its id there', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          FormStepperRow(
            label: 'Each value',
            value: '3 times',
            valueInLabelNode: true,
            fieldIdentifier: 'each',
            decrementTooltip: 'Less',
            incrementTooltip: 'More',
            onDecrement: () {},
            onIncrement: () {},
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsIdentifier('each')).label,
        'Each value\n3 times',
      );
    });
  });

  group('weekday row', () {
    Widget row({
      Set<int> weekdays = const {DateTime.monday, DateTime.friday},
      ValueChanged<int>? onToggle,
      bool enabled = true,
      Widget? caption,
    }) => host(
      FormWeekdayRow(
        weekdays: weekdays,
        localeName: 'en',
        enabled: enabled,
        caption: caption,
        identifierOf: (weekday) => 'day-$weekday',
        onToggle: onToggle,
      ),
    );

    SemanticsData day(WidgetTester tester, int weekday) => tester
        .getSemantics(find.bySemanticsIdentifier('day-$weekday'))
        .getSemanticsData();

    /// The opacity the circles are drawn at; none is whole.
    double drawnAt(WidgetTester tester) {
      final opacity = find.descendant(
        of: find.byType(FormWeekdayRow),
        matching: find.byType(Opacity),
      );
      return opacity.evaluate().isEmpty
          ? 1
          : tester.widget<Opacity>(opacity).opacity;
    }

    testWidgets('seven named buttons, Monday first, the chosen ones '
        'selected, each telling its day', (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(row(onToggle: tapped.add));
      expect(day(tester, 1).label, 'Monday');
      expect(day(tester, 7).label, 'Sunday');
      for (var weekday = 1; weekday <= 7; weekday++) {
        final data = day(tester, weekday);
        expect(data.flagsCollection.isButton, isTrue);
        expect(
          data.flagsCollection.isSelected,
          weekday == 1 || weekday == 5 ? Tristate.isTrue : Tristate.isFalse,
        );
        await tester.tap(find.bySemanticsIdentifier('day-$weekday'));
      }
      expect(tapped, [1, 2, 3, 4, 5, 6, 7]);
      expect(drawnAt(tester), 1);
      expect(
        tester.getSize(find.byType(FormWeekdayRow)).height,
        FormMetrics.weekdayCellHeight,
      );
    });

    testWidgets('off, the circles dim and take no tap where they stand, and '
        'the caption that says why stays whole', (tester) async {
      const caption = FormCaption(
        text: 'Only with a step in days',
        padding: FormMetrics.weekdayCaptionPadding,
      );
      final tapped = <int>[];
      await tester.pumpWidget(row(onToggle: tapped.add, caption: caption));
      final size = tester.getSize(find.byType(FormWeekdayRow));

      await tester.pumpWidget(
        row(onToggle: tapped.add, caption: caption, enabled: false),
      );
      expect(tester.getSize(find.byType(FormWeekdayRow)), size);
      expect(drawnAt(tester), FormMetrics.disabledOpacity);
      expect(
        find.ancestor(
          of: find.text('Only with a step in days'),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(day(tester, 1).flagsCollection.isEnabled, Tristate.isFalse);
      expect(day(tester, 1).flagsCollection.isSelected, Tristate.isTrue);
      expect(day(tester, 1).hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(
        find.bySemanticsIdentifier('day-1'),
        warnIfMissed: false,
      );
      expect(tapped, isEmpty);
    });

    testWidgets('a copy without a tap is drawn whole', (tester) async {
      await tester.pumpWidget(row());
      expect(drawnAt(tester), 1);
    });
  });

  group('the text of a window\'s top line', () {
    setUpAll(loadGoldenFonts);

    Future<void> pump(
      WidgetTester tester,
      FormSheetHeader header, {
      double zoom = 1,
      double width = 320,
    }) {
      final theme = AppTheme.light();
      return tester.pumpWidget(
        MaterialApp(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(zoom)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: header),
            ),
          ),
        ),
      );
    }

    FormSheetHeader header({
      String title = 'Repeat',
      Widget? trailing,
      bool stack = false,
      Widget? bar,
    }) => FormSheetHeader(
      leadingIcon: Icons.close_rounded,
      leadingTooltip: 'Cancel',
      onLeading: () {},
      title: title,
      trailingInset: FormMetrics.headerActionInset,
      stackTitleAtLargeText: stack,
      bar: bar,
      trailing:
          trailing ?? FormHeaderTextButton(label: 'Done', onPressed: () {}),
    );

    RenderParagraph drawn(WidgetTester tester, String text) =>
        tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        );

    for (final stack in [false, true]) {
      testWidgets('stops growing at 1.34 on the Mac, and the tooltip of its ✕ '
          'does not (stack: $stack)', (tester) async {
        useMacLayout(tester);
        for (final (zoom, drawnAt) in [(1.0, 1.0), (1.3, 1.3), (2.0, 1.34)]) {
          await pump(tester, header(stack: stack), zoom: zoom);
          for (final text in ['Repeat', 'Done']) {
            expect(drawn(tester, text).textScaler.scale(1), drawnAt);
          }
          final close = find.byType(IconButton);
          expect(MediaQuery.textScalerOf(tester.element(close)).scale(1), zoom);
        }
      });

      testWidgets('grows all the way on the phone (stack: $stack)', (
        tester,
      ) async {
        await pump(tester, header(stack: stack), zoom: 2);
        for (final text in ['Repeat', 'Done']) {
          expect(drawn(tester, text).textScaler.scale(1), 2);
        }
      });
    }

    testWidgets('has an action of 28 on the Mac, a filled one too, at every '
        'zoom', (tester) async {
      useMacLayout(tester);
      final save = FilledButton(onPressed: () {}, child: const Text('Done'));
      for (final zoom in [1.0, 2.0]) {
        await pump(tester, header(), zoom: zoom);
        expect(tester.getSize(find.byType(TextButton)).height, 28);
        var style = drawn(tester, 'Done').text.style!;
        expect((style.fontSize, style.fontWeight), (13, FontWeight.w600));

        await pump(tester, header(trailing: save), zoom: zoom);
        final button = tester.getRect(find.byType(FilledButton));
        expect(button.height, 28);
        expect(tester.getRect(find.text('Done')).left - button.left, 14);
        style = drawn(tester, 'Done').text.style!;
        expect((style.fontSize, style.fontWeight), (13, FontWeight.w600));
      }
    });

    testWidgets('is the phone\'s on the Mac too where its button stands in no '
        'header', (tester) async {
      useMacLayout(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Center(
            child: FormHeaderTextButton(label: 'Keep', onPressed: () {}),
          ),
        ),
      );
      expect(tester.getSize(find.byType(TextButton)).height, 48);
      expect(drawn(tester, 'Keep').text.style!.fontWeight, FontWeight.w500);

      await pump(tester, header());
      expect(tester.getSize(find.byType(TextButton)).height, 28);
      expect(drawn(tester, 'Done').text.style!.fontWeight, FontWeight.w600);
    });

    testWidgets('has an action of 48 on the phone', (tester) async {
      await pump(tester, header());
      expect(tester.getSize(find.byType(TextButton)).height, 48);
      final style = drawn(tester, 'Done').text.style!;
      expect((style.fontSize, style.fontWeight), (14, FontWeight.w500));
    });

    for (final isMac in const [false, true]) {
      testWidgets('has its button\'s size where another header says it is one, '
          'and a body\'s button the phone\'s (Mac: $isMac)', (tester) async {
        if (isMac) useMacLayout(tester);
        final button = FormHeaderTextButton(label: 'Save', onPressed: () {});
        Future<(double, double?, FontWeight?)> sizesOf(Widget child) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: Center(child: child),
            ),
          );
          final style = drawn(tester, 'Save').text.style!;
          return (
            tester.getSize(find.byType(TextButton)).height,
            style.fontSize,
            style.fontWeight,
          );
        }

        final fontSize = isMac ? 13.0 : 14.0;
        final body = (48.0, fontSize, FontWeight.w500);
        expect(await sizesOf(button), body);
        expect(
          await sizesOf(FormHeaderActions(child: button)),
          isMac ? (28.0, fontSize, FontWeight.w600) : body,
        );
      });
    }

    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('stands on one line of a popover at 2.0 in '
          '${locale.languageCode}', (tester) async {
        useMacLayout(tester);
        final l10n = lookupAppLocalizations(locale);
        for (final (title, action) in [
          (l10n.eventAppearance, l10n.eventDescriptionDone),
          (l10n.eventRepeat, l10n.eventDescriptionDone),
          (l10n.calendarFiltersTitle, l10n.apply),
          (l10n.calendarCategories, l10n.eventDescriptionDone),
          (l10n.datePickerMultiTitle, l10n.save),
          (l10n.monthYearPickerTitle, l10n.apply),
          (l10n.eventStartTime, l10n.timePadDone),
          (l10n.eventEndTime, l10n.timePadDone),
          (l10n.eventDetailsTitle, l10n.edit),
        ]) {
          await pump(
            tester,
            header(
              title: title,
              trailing: FormHeaderTextButton(label: action, onPressed: () {}),
            ),
            zoom: 2,
          );
          expect(tester.takeException(), isNull, reason: title);
          for (final text in [title, action]) {
            expect(
              drawn(tester, text).didExceedMaxLines,
              isFalse,
              reason: text,
            );
          }
        }
      });
    }

    testWidgets('cuts a title too long for a popover\'s line on the Mac, and '
        'neither its ✕ nor its action', (tester) async {
      useMacLayout(tester);
      const title = 'Every second Wednesday and the last Friday of the month';
      for (final zoom in [1.0, 2.0]) {
        await pump(tester, header(), zoom: zoom);
        final close = tester.getRect(find.byType(IconButton));
        final action = tester.getRect(find.byType(TextButton));

        await pump(tester, header(title: title), zoom: zoom);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(FormSheetHeader)).height, 52);
        expect(drawn(tester, title).didExceedMaxLines, isTrue);
        expect(tester.getRect(find.text(title)).right, action.left);
        expect(tester.getRect(find.byType(IconButton)), close);
        expect(tester.getRect(find.byType(TextButton)), action);
        expect(drawn(tester, 'Done').didExceedMaxLines, isFalse);
      }
    });

    for (final stack in [false, true]) {
      testWidgets('gives the title\'s place to a bar, and keeps the title as '
          'a heading (stack: $stack)', (tester) async {
        useMacLayout(tester);
        final handle = tester.ensureSemantics();
        final save = StatefulBuilder(
          builder: (_, _) =>
              FilledButton(onPressed: () {}, child: const Text('Save')),
        );
        // Wider than any header: it scrolls, and sets no title on a line of
        // its own.
        final bar = SizedBox(
          height: 28,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < 40; i++)
                IconButton(
                  tooltip: 'Bold $i',
                  onPressed: () {},
                  icon: const Icon(Icons.format_bold),
                ),
            ],
          ),
        );
        const title = 'Edit event';
        await pump(
          tester,
          header(title: title, trailing: save, stack: stack),
          width: 480,
        );
        final close = find.widgetWithIcon(IconButton, Icons.close_rounded);
        final closeAt = tester.getRect(close);
        final saveAt = tester.getRect(find.byType(FilledButton));
        final saveState = tester.state(find.byType(StatefulBuilder));

        await pump(
          tester,
          header(title: title, trailing: save, stack: stack, bar: bar),
          width: 480,
        );
        expect(find.text(title), findsNothing);
        expect(
          tester.getRect(find.byType(ListView)),
          Rect.fromLTRB(closeAt.right + 8, 12, saveAt.left - 8, 40),
        );
        expect(tester.getSize(find.byType(FormSheetHeader)).height, 52);
        expect(tester.getRect(close), closeAt);
        expect(tester.getRect(find.byType(FilledButton)), saveAt);
        expect(
          tester.state(find.byType(StatefulBuilder)),
          same(saveState),
          reason: 'the action is not built anew, or its focus would be lost',
        );

        final read = [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.getSemanticsData() case final data)
              (
                data.label.isNotEmpty ? data.label : data.tooltip,
                data.headingLevel,
              ),
        ];
        expect(read.take(3), [('Cancel', 0), (title, 1), ('Bold 0', 0)]);
        expect(read.last, ('Save', 0));

        await pump(
          tester,
          header(title: title, trailing: save, stack: stack),
          width: 480,
        );
        expect(find.text(title), findsOneWidget);
        handle.dispose();
      });
    }
  });

  group('a row that opens something', () {
    BuildContext? given;
    void open(BuildContext anchor) => given = anchor;
    setUp(() => given = null);

    Rect rectOf(BuildContext context) {
      final box = context.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    FormPickerSwitchRow switchRow({
      VoidCallback? onTap,
      FormRowOpener? onOpen,
    }) => FormPickerSwitchRow(
      glyph: Icons.summarize_rounded,
      label: 'Opens',
      caption: '09:00',
      value: true,
      onTap: onTap,
      onOpen: onOpen,
      onChanged: (_) {},
    );

    testWidgets('gives its whole self as the anchor', (tester) async {
      for (final row in [
        FormPickerRow(
          glyph: Icons.repeat,
          label: 'Opens',
          onOpen: open,
          trailingButton: FormTrailingButton(
            icon: Icons.close,
            tooltip: 'Clear',
            onPressed: () {},
          ),
        ),
        FormActionRow(glyph: Icons.add, label: 'Opens', onOpen: open),
        switchRow(onOpen: open),
      ]) {
        given = null;
        await tester.pumpWidget(host(row));
        await tester.tap(find.text('Opens'));
        expect(
          rectOf(given!),
          tester.getRect(find.byWidget(row)),
          reason: '${row.runtimeType}',
        );
      }
      expect(
        find.byType(Switch),
        findsOneWidget,
        reason: 'the switch stays a second target',
      );
    });

    testWidgets('gives its whole self as the anchor at 2.0 too, on the Mac', (
      tester,
    ) async {
      useMacLayout(tester);
      final row = FormPickerRow(
        glyph: Icons.repeat,
        label: 'Opens',
        value: 'Every second Wednesday and the last Friday of the month',
        onOpen: open,
      );
      Future<Size> pumpAt(double zoom) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery.withClampedTextScaling(
              minScaleFactor: zoom,
              maxScaleFactor: zoom,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(width: 288, child: row),
                ),
              ),
            ),
          ),
        );
        return tester.getSize(find.byWidget(row));
      }

      final size = await pumpAt(1);
      expect((await pumpAt(2)).height, greaterThan(size.height));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Opens'));
      expect(rectOf(given!), tester.getRect(find.byWidget(row)));
    });

    testWidgets('opens nothing while it is off', (tester) async {
      await tester.pumpWidget(
        host(FormPickerRow(label: 'Opens', enabled: false, onOpen: open)),
      );
      await tester.tap(find.text('Opens'), warnIfMissed: false);
      expect(given, isNull);
    });

    test('has the one tap', () {
      expect(
        () => FormPickerRow(label: 'Opens', onTap: () {}, onOpen: open),
        throwsAssertionError,
      );
      expect(
        () => FormActionRow(
          glyph: Icons.add,
          label: 'Opens',
          onTap: () {},
          onOpen: open,
        ),
        throwsAssertionError,
      );
      expect(() => switchRow(onTap: () {}, onOpen: open), throwsAssertionError);
    });

    late FocusNode field;

    Future<void> pumpForm(WidgetTester tester) async {
      field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: field),
                FormRowGroup(
                  children: [
                    FormPickerRow(label: 'Opens', onOpen: open),
                    FormMenuRow<int>(
                      glyph: Icons.flag_rounded,
                      label: 'Priority',
                      value: 'Normal',
                      selected: 0,
                      items: const [
                        FormMenuItem(value: 0, label: 'Normal'),
                        FormMenuItem(value: 1, label: 'High'),
                      ],
                      onSelected: (_) {},
                      menuWidth: FormMetrics.menuWidth,
                    ),
                    FormPickerRow(label: 'After', onTap: () {}),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      field.requestFocus();
      await tester.pump();
      expect(field.hasFocus, isTrue);
    }

    bool hasKeys(WidgetTester tester, String label) => Focus.of(
      tester.element(find.text(label)),
      createDependency: false,
    ).hasPrimaryFocus;

    testWidgets('drops the focus on the phone', (tester) async {
      await pumpForm(tester);
      await tester.tap(find.text('Opens'));
      await tester.pump();
      expect(given, isNotNull);
      expect(field.hasFocus, isFalse);
      expect(hasKeys(tester, 'Opens'), isFalse);
    });

    testWidgets('has the keys itself on the Mac, before it opens', (
      tester,
    ) async {
      useMacLayout(tester);
      await pumpForm(tester);
      await tester.tap(find.text('Opens'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(given, isNotNull);
      expect(hasKeys(tester, 'Opens'), isTrue);
    });

    testWidgets('has the keys again on the Mac once its menu has closed, and '
        'Tab goes on from there', (tester) async {
      useMacLayout(tester);
      await pumpForm(tester);
      await tester.tap(find.text('Priority'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(hasKeys(tester, 'Priority'), isFalse, reason: 'the menu has them');

      await tester.tap(find.text('High'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('High'), findsNothing);
      expect(hasKeys(tester, 'Priority'), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(hasKeys(tester, 'After'), isTrue);
    });

    /// A row that is built anew by [change] and then pressed: on its own, and
    /// with a small window beside it that is left again.
    Future<void> expectKeysOnRow(
      WidgetTester tester, {
      required Widget Function(FormRowOpener onOpen, {required bool isBefore})
      row,
      Future<void> Function()? change,
    }) async {
      useMacLayout(tester);
      FormRowOpener onOpen = open;
      var isBefore = true;
      late StateSetter set;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 360,
                    child: row(onOpen, isBefore: isBefore),
                  ),
                );
              },
            ),
          ),
        ),
      );
      set(() => isBefore = false);
      await tester.pump();
      set(() => isBefore = true);
      await tester.pump();
      await change?.call();

      await tester.tap(find.text('Opens'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(given, isNotNull);
      expect(hasKeys(tester, 'Opens'), isTrue);

      FocusManager.instance.primaryFocus!.unfocus();
      set(
        () => onOpen = (anchor) => showFormSheet<void>(
          anchor,
          kind: FormSheetKind.subSheet,
          anchor: anchor,
          builder: (_) => const SizedBox(height: 120, child: Text('window')),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Opens'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('window'), findsOneWidget);
      expect(hasKeys(tester, 'Opens'), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('window'), findsNothing);
      expect(hasKeys(tester, 'Opens'), isTrue);
    }

    testWidgets('has the keys on the Mac and not its switch, which was there '
        'before it', (tester) async {
      var isOn = true;
      await expectKeysOnRow(
        tester,
        row: (onOpen, {required isBefore}) => StatefulBuilder(
          builder: (context, setState) => FormPickerSwitchRow(
            glyph: Icons.summarize_rounded,
            label: 'Opens',
            caption: '09:00',
            value: isOn,
            dimOff: true,
            onOpen: onOpen,
            onChanged: (value) => setState(() => isOn = value),
          ),
        ),
        change: () async {
          await tester.tap(find.byType(Switch), kind: PointerDeviceKind.mouse);
          await tester.pumpAndSettle();
        },
      );
      expect(isOn, isFalse);
    });

    testWidgets('has the keys on the Mac and not its Clear, which was there '
        'before it', (tester) async {
      await expectKeysOnRow(
        tester,
        row: (onOpen, {required isBefore}) => FormPickerRow(
          label: 'Opens',
          value: 'Never',
          enabled: isBefore,
          onOpen: onOpen,
          trailingButton: FormTrailingButton(
            icon: Icons.close_rounded,
            tooltip: 'Clear',
            onPressed: () {},
          ),
        ),
      );
    });

    testWidgets('has the keys on the Mac as an action too', (tester) async {
      await expectKeysOnRow(
        tester,
        row: (onOpen, {required isBefore}) =>
            FormActionRow(glyph: Icons.add, label: 'Opens', onOpen: onOpen),
      );
    });

    group('settleFormFocus on the Mac', () {
      /// A field that has the keys, over [control].
      Future<void> pumpUnderField(WidgetTester tester, Widget control) async {
        useMacLayout(tester);
        field = FocusNode();
        addTearDown(field.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  TextField(focusNode: field),
                  control,
                ],
              ),
            ),
          ),
        );
        field.requestFocus();
        await tester.pump();
      }

      testWidgets('finds the control round a context inside it', (
        tester,
      ) async {
        late BuildContext inside;
        await pumpUnderField(
          tester,
          TextButton(
            onPressed: () {},
            child: Builder(
              builder: (context) {
                inside = context;
                return const Text('Opens');
              },
            ),
          ),
        );
        settleFormFocus(inside);
        await tester.pump();
        expect(hasKeys(tester, 'Opens'), isTrue);
      });

      testWidgets('finds the control that is all there is at a context round '
          'it', (tester) async {
        late BuildContext round;
        await pumpUnderField(
          tester,
          Builder(
            builder: (context) {
              round = context;
              return TextButton(onPressed: () {}, child: const Text('Opens'));
            },
          ),
        );
        settleFormFocus(round);
        await tester.pump();
        expect(hasKeys(tester, 'Opens'), isTrue);
      });

      testWidgets('finds the only control of a context, whatever it is drawn '
          'among', (tester) async {
        late BuildContext round;
        await pumpUnderField(
          tester,
          Builder(
            builder: (context) {
              round = context;
              return Stack(
                children: [
                  TextButton(onPressed: () {}, child: const Text('Opens')),
                  const Text('3'),
                  const TextButton(onPressed: null, child: Text('Off')),
                ],
              );
            },
          ),
        );
        settleFormFocus(round);
        await tester.pump();
        expect(hasKeys(tester, 'Opens'), isTrue);
      });

      testWidgets('leaves them where they are for a row with a button and no '
          'well of its own', (tester) async {
        late BuildContext row;
        await pumpUnderField(
          tester,
          Builder(
            builder: (context) {
              row = context;
              return ListTile(
                title: const Text('Opens'),
                onTap: () {},
                trailing: TextButton(
                  onPressed: () {},
                  child: const Text('Clear'),
                ),
              );
            },
          ),
        );
        settleFormFocus(row);
        await tester.pump();
        expect(field.hasFocus, isTrue);
      });

      testWidgets('takes them from a button within the well that opened', (
        tester,
      ) async {
        var cleared = 0;
        var opened = 0;
        await pumpUnderField(
          tester,
          FocusRing(
            child: Builder(
              builder: (well) => InkWell(
                onTap: () {
                  opened++;
                  showFormSheet<void>(
                    well,
                    anchor: well,
                    kind: FormSheetKind.subSheet,
                    builder: (_) => const Text('A window'),
                  );
                },
                child: Row(
                  children: [
                    const Expanded(child: Text('Opens')),
                    TextButton(
                      onPressed: () => cleared++,
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        Focus.of(tester.element(find.text('Clear'))).requestFocus();
        await tester.pump();
        expect(hasKeys(tester, 'Clear'), isTrue);

        await tester.tap(find.text('Opens'), kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(find.text('A window'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('A window'), findsNothing);
        expect(hasKeys(tester, 'Opens'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect((opened, cleared), (2, 0));
      });
    });
  });

  group('a weekday\'s circle', () {
    /// In a popover's row: 320 less the insets of its group.
    Future<void> pump(
      WidgetTester tester, {
      double zoom = 1,
      double width = 288,
      bool enabled = true,
      String localeName = 'en',
    }) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(zoom)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: FormWeekdayRow(
                weekdays: const {DateTime.monday},
                localeName: localeName,
                enabled: enabled,
                identifierOf: (weekday) => 'day-$weekday',
                onToggle: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    Finder cell(int weekday) => find.bySemanticsIdentifier('day-$weekday');
    Finder inCell(int weekday, Type type) =>
        find.descendant(of: cell(weekday), matching: find.byType(type));
    Container circle(WidgetTester tester, int weekday) =>
        tester.widget<Container>(inCell(weekday, Container));
    BoxDecoration? mark(WidgetTester tester, int weekday) =>
        circle(tester, weekday).foregroundDecoration as BoxDecoration?;
    RenderParagraph letter(WidgetTester tester, int weekday) =>
        tester.renderObject<RenderParagraph>(inCell(weekday, RichText));

    testWidgets('is 40 in a cell of 64 on the phone, and its letter of 15 '
        'grows with the text', (tester) async {
      await pump(tester, zoom: 2, width: 328);
      expect(tester.getSize(cell(1)).height, 64);
      expect(tester.getSize(inCell(1, Container)), const Size.square(40));
      expect(letter(tester, 1).text.style!.fontSize, 15);
      expect(letter(tester, 1).textScaler.scale(1), 2);
      expect(mark(tester, 1), isNull);
    });

    for (final localeName in ['en', 'de', 'ro']) {
      testWidgets('is 28 in a cell of 40 on the Mac, and its letter of 12 '
          'stops growing at 1.34 ($localeName)', (tester) async {
        useMacLayout(tester);
        await initializeDateFormatting(localeName);
        await pump(tester, zoom: 2, localeName: localeName);
        expect(tester.takeException(), isNull);
        expect(tester.getSize(cell(1)).height, 40);
        expect(tester.getSize(cell(1)).width, closeTo(38.9, 0.1));
        expect(tester.getSize(inCell(1, Container)), const Size.square(28));
        expect(letter(tester, 1).text.style!.fontSize, 12);
        expect(letter(tester, 1).textScaler.scale(1), 1.34);
        for (var weekday = 1; weekday <= 7; weekday++) {
          final drawn = letter(tester, weekday);
          expect(
            drawn.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(28),
          );
          expect(drawn.getMaxIntrinsicHeight(28), lessThanOrEqualTo(28));
        }
      });
    }

    testWidgets('has the pointer\'s tint on the Mac, and the cell has none', (
      tester,
    ) async {
      useMacLayout(tester);
      await pump(tester);
      final scheme = AppTheme.lightScheme;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      for (final (weekday, tint) in [
        (1, scheme.onPrimary),
        (2, scheme.onSurface),
      ]) {
        // At the cell's corner: all of it is the target.
        await mouse.moveTo(
          tester.getTopLeft(cell(weekday)) + const Offset(1, 1),
        );
        await tester.pump();
        expect(
          mark(tester, weekday)!.color,
          isSameColorAs(tint.withValues(alpha: 0.08)),
        );
        await mouse.down(tester.getCenter(cell(weekday)));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          mark(tester, weekday)!.color,
          isSameColorAs(tint.withValues(alpha: 0.1)),
        );
        await mouse.up();
        await tester.pump(const Duration(milliseconds: 200));
        expect(mark(tester, weekday)!.border, isNull, reason: 'a click');
        expect(
          tester
              .widget<InkWell>(inCell(weekday, InkWell))
              .overlayColor!
              .resolve({WidgetState.hovered}),
          Colors.transparent,
        );
      }

      await pump(tester, enabled: false);
      expect(mark(tester, 2), isNull, reason: 'off under the pointer');
    });

    testWidgets('has a picker cell\'s focus line on the Mac', (tester) async {
      useMacLayout(tester);
      await pump(tester);
      final scheme = AppTheme.lightScheme;
      for (final (weekday, color, align) in [
        (1, scheme.onSurface, 3.0),
        (2, scheme.primary, BorderSide.strokeAlignInside),
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          mark(tester, weekday)!.border,
          Border.all(color: color, width: 2, strokeAlign: align),
        );
      }
      expect(mark(tester, 1)!.border, isNull);
    });
  });

  group('disclosure action row', () {
    Future<void> pump(WidgetTester tester, Widget row) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                FormRowGroup(trailingGap: false, children: [row]),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    testWidgets('the label at the title column, the glyph at the row end in '
        'primary, one node with the spoken label and the fold state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      for (final expanded in [false, true]) {
        await pump(
          tester,
          FormActionRow.disclosure(
            glyph: Icons.expand_more_rounded,
            label: '2 more',
            onTap: () => taps++,
            expanded: expanded,
            semanticsLabel: '2 more in Gym',
            identifier: 'more-row',
          ),
        );
        final row = find.byType(FormActionRow);
        expect(
          tester.getTopLeft(find.text('2 more')).dx,
          FormMetrics.dividerIndentTitle,
        );
        final glyph = find.byIcon(Icons.expand_more_rounded);
        expect(tester.getSize(glyph).width, FormMetrics.trailingIconSize);
        expect(
          tester.getTopRight(glyph).dx,
          tester.getTopRight(row).dx - FormMetrics.rowEndPadding,
        );
        final scheme = Theme.of(tester.element(row)).colorScheme;
        expect(tester.widget<Icon>(glyph).color, scheme.primary);
        expect(
          tester.getSize(row).height,
          greaterThanOrEqualTo(FormMetrics.rowMinHeight),
        );
        final node = tester.getSemantics(
          find.bySemanticsIdentifier('more-row'),
        );
        final data = node.getSemanticsData();
        expect(node.childrenCount, 0, reason: 'the row is one node');
        expect(data.label, '2 more in Gym');
        expect(data.flagsCollection.isButton, isTrue);
        expect(
          data.flagsCollection.isExpanded,
          expanded ? Tristate.isTrue : Tristate.isFalse,
        );
      }
      await tester.tap(find.bySemanticsIdentifier('more-row'));
      expect(taps, 1);
      handle.dispose();
    });

    test('a disclosure row indents to the title; an action keeps its '
        'glyph indent', () {
      expect(
        const FormActionRow.disclosure(
          glyph: Icons.expand_more_rounded,
          label: '2 more',
          onTap: null,
        ).dividerIndent,
        FormMetrics.dividerIndentTitle,
      );
      expect(
        const FormActionRow(
          glyph: Icons.add,
          label: 'Add',
          onTap: null,
        ).dividerIndent,
        FormMetrics.dividerIndentGlyph,
      );
    });

    testWidgets('labelIndent moves the label and the hairline under it', (
      tester,
    ) async {
      final row = FormActionRow.disclosure(
        glyph: Icons.expand_more_rounded,
        label: 'More options',
        labelIndent: FormMetrics.dividerIndentGlyph,
        onTap: null,
      );
      await pump(tester, row);
      expect(
        tester.getTopLeft(find.text('More options')).dx,
        FormMetrics.dividerIndentGlyph,
      );
      expect(row.dividerIndent, FormMetrics.dividerIndentGlyph);
    });

    testWidgets('the trailing glyph is the named part: trailingIconSize, '
        'onSurfaceVariant unless told (D44)', (tester) async {
      await pump(
        tester,
        const FormActionRow.disclosure(
          glyph: Icons.expand_more_rounded,
          label: '2 more',
          onTap: null,
        ),
      );
      final part = find.byType(FormTrailingGlyph);
      expect(part, findsOneWidget);
      expect(tester.getSize(part).width, FormMetrics.trailingIconSize);
      expect(tester.getSize(part).height, FormMetrics.trailingIconSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: FormTrailingGlyph(icon: Icons.expand_less)),
        ),
      );
      final scheme = Theme.of(
        tester.element(find.byType(FormTrailingGlyph)),
      ).colorScheme;
      final icon = tester.widget<Icon>(find.byIcon(Icons.expand_less));
      expect(icon.size, FormMetrics.trailingIconSize);
      expect(icon.color, scheme.onSurfaceVariant);
    });
  });

  // The share surfaces' opt-in extensions (slice C §0, slice D §1). The
  // heights the specs measured with Roboto hold here wherever a text keeps
  // to one line: every line height is set, so the test font's lines are the
  // real ones; a label that wraps in the test font's wide glyphs is kept
  // short for that reason.
  group('share extensions', () {
    /// A 360 × 780 phone at [scale], the group inset from the edges as a
    /// sheet's body holds it — a 328 dp row.
    Future<void> pumpRows(
      WidgetTester tester,
      List<Widget> rows, {
      double scale = 1.0,
      ThemeData? theme,
    }) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: RowMetrics.groupInset,
              ),
              child: FormRowGroup(children: rows),
            ),
          ),
        ),
      );
    }

    Finder dimmedBy(double opacity) => find.byWidgetPredicate(
      (widget) => widget is Opacity && widget.opacity == opacity,
    );

    bool dimmed(Finder finder, double opacity) => find
        .ancestor(of: finder, matching: dimmedBy(opacity))
        .evaluate()
        .isNotEmpty;

    group('switch row subtitle templates and onDisabledTap', () {
      const off = 'Only you see these events';
      const on = 'All 12 events, and new ones';
      const newOnly = 'New events are shared';
      const needsSync = 'Turn on sync to share';
      const templates = [off, on, newOnly, needsSync];

      Widget share({
        required String subtitle,
        bool value = false,
        ValueChanged<bool>? onChanged,
        VoidCallback? onDisabledTap,
        String label = 'Share with Maria',
        List<String> subtitleTemplates = templates,
      }) => FormSwitchRow(
        glyph: Icons.group_rounded,
        label: label,
        subtitle: subtitle,
        subtitleTemplates: subtitleTemplates,
        value: value,
        identifier: 'category-editor-share',
        onChanged: onChanged,
        onDisabledTap: onDisabledTap,
      );

      for (final scale in const [1.0, 1.3, 2.0]) {
        testWidgets('one height in all four states at $scale', (tester) async {
          final heights = <double>[];
          for (final row in [
            share(subtitle: off, onChanged: (_) {}),
            share(subtitle: on, value: true, onChanged: (_) {}),
            share(subtitle: newOnly, value: true, onChanged: (_) {}),
            share(subtitle: needsSync, onDisabledTap: () {}),
          ]) {
            await pumpRows(tester, [row], scale: scale);
            expect(tester.takeException(), isNull);
            heights.add(tester.getSize(find.byType(FormSwitchRow)).height);
          }
          expect(heights.toSet(), hasLength(1), reason: '$heights');
        });
      }

      testWidgets('62 dp at 1.0 while the label and every template keep to '
          'one line, as the spec measured in all four states', (tester) async {
        for (final subtitle in const ['Off', 'On', 'Sync']) {
          await pumpRows(tester, [
            share(
              label: 'Share',
              subtitle: subtitle,
              subtitleTemplates: const ['Off', 'On', 'Sync'],
              onChanged: subtitle == 'Sync' ? null : (_) {},
              onDisabledTap: () {},
            ),
          ]);
          expect(
            tester.getSize(find.byType(FormSwitchRow)).height,
            FormMetrics.twoLineRowMinHeight,
          );
        }
      });

      testWidgets('disabled, the glyph and the label dim to 38 %, the switch '
          'keeps its own disabled colours undimmed and the subtitle stays '
          'whole; a tap runs onDisabledTap', (tester) async {
        var opened = 0;
        await pumpRows(tester, [
          share(subtitle: needsSync, onDisabledTap: () => opened++),
        ]);
        const dim = FormMetrics.disabledOpacity;
        expect(dimmed(find.byIcon(Icons.group_rounded), dim), isTrue);
        expect(dimmed(find.text('Share with Maria'), dim), isTrue);
        expect(dimmed(find.byType(Switch), dim), isFalse);
        // The shown subtitle, not its invisible twin among the templates.
        final shown = find.text(needsSync).last;
        expect(dimmed(shown, dim), isFalse);
        expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);

        await tester.tap(find.bySemanticsIdentifier('category-editor-share'));
        expect(opened, 1);
      });

      testWidgets('enabled, nothing dims and a tap toggles, never '
          'onDisabledTap', (tester) async {
        bool? received;
        var opened = 0;
        await pumpRows(tester, [
          share(
            subtitle: off,
            onChanged: (value) => received = value,
            onDisabledTap: () => opened++,
          ),
        ]);
        expect(dimmedBy(FormMetrics.disabledOpacity), findsNothing);
        await tester.tap(find.bySemanticsIdentifier('category-editor-share'));
        expect((received, opened), (true, 0));
      });

      testWidgets('one node: the id, the label, the shown subtitle alone and '
          'the toggled state', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpRows(tester, [
          share(subtitle: on, value: true, onChanged: (_) {}),
        ]);
        final data = tester
            .getSemantics(find.bySemanticsIdentifier('category-editor-share'))
            .getSemanticsData();
        expect(data.label, contains('Share with Maria'));
        expect(data.label, contains(on));
        for (final other in const [off, newOnly, needsSync]) {
          expect(data.label, isNot(contains(other)));
        }
        expect(data.flagsCollection.isToggled, Tristate.isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        handle.dispose();
      });

      /// Every opacity under 1 between [finder] and the app.
      List<double> opacitiesOver(WidgetTester tester, Finder finder) => [
        for (final element
            in find
                .ancestor(of: finder, matching: find.byType(Opacity))
                .evaluate())
          if ((element.widget as Opacity).opacity < 1)
            (element.widget as Opacity).opacity,
      ];

      for (final (name, theme) in [
        ('light', AppTheme.light()),
        ('dark', AppTheme.dark()),
      ]) {
        testWidgets('a disabled "on" still reads on in $name: the switch '
            'paints Material\'s disabled-selected track and thumb with no '
            'opacity over them', (tester) async {
          await pumpRows(tester, [
            share(subtitle: on, value: true, onDisabledTap: () {}),
          ], theme: theme);
          final scheme = theme.colorScheme;
          expect(opacitiesOver(tester, find.byType(Switch)), isEmpty);
          // Material 3's own disabled-selected colours: the track at 12 %
          // of onSurface, its outline, the thumb in surface at full
          // strength.
          expect(
            find.byType(Switch),
            paints
              ..rrect(color: scheme.onSurface.withValues(alpha: 0.12))
              ..rrect()
              ..rrect(color: scheme.surface),
          );
        });
      }

      testWidgets('a disabled row that passes neither still draws its switch '
          'under the row\'s one 38 % opacity, as before', (tester) async {
        await pumpRows(tester, [
          const FormSwitchRow(
            label: 'All day',
            subtitle: 'Hours hidden',
            value: true,
            onChanged: null,
          ),
        ]);
        expect(opacitiesOver(tester, find.byType(Switch)), [
          FormMetrics.disabledOpacity,
        ]);
      });

      testWidgets('disabled with onDisabledTap, the row is one enabled '
          'button saying its label and its reason, with the hint, and no '
          'switch state; its tap runs onDisabledTap', (tester) async {
        final handle = tester.ensureSemantics();
        var opened = 0;
        await pumpRows(tester, [
          FormSwitchRow(
            glyph: Icons.group_rounded,
            label: 'Share with Maria',
            subtitle: needsSync,
            subtitleTemplates: templates,
            value: false,
            identifier: 'category-editor-share',
            onChanged: null,
            onDisabledTap: () => opened++,
            onDisabledTapHint: 'Opens Sync & sharing',
          ),
        ]);
        final node = tester.getSemantics(
          find.bySemanticsIdentifier('category-editor-share'),
        );
        final data = node.getSemanticsData();
        expect(data.label, 'Share with Maria\n$needsSync');
        expect(data.hint, 'Opens Sync & sharing');
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isTrue);
        expect(data.flagsCollection.isToggled, Tristate.none);
        expect(data.hasAction(SemanticsAction.tap), isTrue);

        node.owner!.performAction(node.id, SemanticsAction.tap);
        expect(opened, 1);
        handle.dispose();
      });

      testWidgets('disabled without onDisabledTap, the row is still a '
          'disabled switch', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpRows(tester, [share(subtitle: on, value: true)]);
        final data = tester
            .getSemantics(find.bySemanticsIdentifier('category-editor-share'))
            .getSemanticsData();
        expect(data.flagsCollection.isToggled, Tristate.isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.flagsCollection.isButton, isFalse);
        handle.dispose();
      });

      testWidgets('semanticsHint lands on the row\'s one node beside its '
          'label and its state; left out, the node has no hint', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        SemanticsData node() => tester
            .getSemantics(find.bySemanticsIdentifier('category-editor-share'))
            .getSemanticsData();
        await pumpRows(tester, [
          const FormSwitchRow(
            glyph: Icons.group_rounded,
            label: 'Share with Maria',
            subtitle: needsSync,
            subtitleTemplates: templates,
            value: false,
            identifier: 'category-editor-share',
            onChanged: null,
            semanticsHint: 'Ten already share',
          ),
        ]);
        expect(node().hint, 'Ten already share');
        expect(node().label, 'Share with Maria\n$needsSync');
        expect(node().flagsCollection.isEnabled, Tristate.isFalse);
        expect(node().flagsCollection.isToggled, Tristate.isFalse);

        for (final onChanged in [null, (bool _) {}]) {
          await pumpRows(tester, [
            share(subtitle: needsSync, onChanged: onChanged),
          ]);
          expect(node().hint, isEmpty);
          expect(node().label, 'Share with Maria\n$needsSync');
        }
        handle.dispose();
      });

      testWidgets('leading stands in the glyph\'s place and box, at any text '
          'scale, unspoken and dimmed with the row; the two are never both', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        const mark = Key('mark');
        FormSwitchRow row({
          IconData? glyph,
          Widget? leading,
          bool enabled = true,
        }) => FormSwitchRow(
          glyph: glyph,
          leading: leading,
          label: 'Trend',
          subtitle: 'On',
          subtitleTemplates: const ['On', 'Off'],
          value: false,
          identifier: 'chart-setup-average',
          onChanged: enabled ? (_) {} : null,
        );
        const drawn = Text('stroke', key: mark);
        for (final scale in const [1.0, 2.0]) {
          await pumpRows(tester, [
            row(glyph: Icons.tune_rounded),
          ], scale: scale);
          final glyph = tester.getRect(find.byIcon(Icons.tune_rounded));
          final label = tester.getRect(find.text('Trend'));
          await pumpRows(tester, [row(leading: drawn)], scale: scale);
          expect(tester.getRect(find.byKey(mark)), glyph);
          expect(glyph.size, Size.square(FormMetrics.glyphSize));
          expect(tester.getRect(find.text('Trend')), label);
        }
        expect(dimmed(find.byKey(mark), FormMetrics.disabledOpacity), isFalse);
        expect(
          tester
              .getSemantics(find.bySemanticsIdentifier('chart-setup-average'))
              .getSemanticsData()
              .label,
          'Trend\nOn',
        );

        await pumpRows(tester, [row(leading: drawn, enabled: false)]);
        expect(dimmed(find.byKey(mark), FormMetrics.disabledOpacity), isTrue);
        expect(
          () => row(glyph: Icons.tune_rounded, leading: drawn),
          throwsAssertionError,
        );
        handle.dispose();
      });

      testWidgets('a row that passes neither keeps today\'s shape: no slot, '
          'and disabled it dims whole, subtitle included', (tester) async {
        await pumpRows(tester, [
          const FormSwitchRow(
            glyph: Icons.schedule_outlined,
            label: 'All day',
            subtitle: 'Hours hidden',
            value: false,
            onChanged: null,
          ),
          FormSwitchRow(label: 'Plain', value: true, onChanged: (_) {}),
        ]);
        expect(find.byType(FormCaptionSlot), findsNothing);
        expect(
          dimmed(find.text('Hours hidden'), FormMetrics.disabledOpacity),
          isTrue,
        );
        expect(
          tester.getSize(find.byType(FormSwitchRow).first).height,
          FormMetrics.twoLineRowMinHeight,
        );
        expect(
          tester.getSize(find.byType(FormSwitchRow).last).height,
          FormMetrics.rowMinHeight,
        );
      });
    });

    group('picker switch row leading, onTap null, enabled', () {
      Widget avatar() => SizedBox.square(
        dimension: FormMetrics.rowLeadingSize,
        child: const ColoredBox(color: Color(0xFF6750A4)),
      );

      FormPickerSwitchRow received({
        VoidCallback? onTap,
        ValueChanged<bool>? onChanged,
        bool value = true,
        bool enabled = true,
        String? switchSemanticsLabel,
        String caption = 'Nine',
      }) => FormPickerSwitchRow(
        leading: avatar(),
        label: 'Gym',
        caption: caption,
        captionMaxLines: FormMetrics.receivedCaptionMaxLines,
        value: value,
        onTap: onTap,
        onChanged: onChanged ?? (_) {},
        enabled: enabled,
        switchSemanticsLabel: switchSemanticsLabel,
        identifier: 'shared-category-row-c1',
        switchIdentifier: 'shared-category-show-c1',
      );

      for (final (scale, height) in const [
        (1.0, 62.0),
        (1.3, 67.0),
        (2.0, 94.0),
      ]) {
        testWidgets('a leading avatar and a one-line caption make a $height dp '
            'row at $scale; disabled keeps it', (tester) async {
          await pumpRows(tester, [received(onTap: () {})], scale: scale);
          expect(tester.takeException(), isNull);
          final row = find.byType(FormPickerSwitchRow);
          expect(tester.getSize(row).height, moreOrLessEquals(height));

          await pumpRows(tester, [
            received(onTap: () {}, enabled: false),
          ], scale: scale);
          expect(tester.getSize(row).height, moreOrLessEquals(height));
        });
      }

      testWidgets('two 48 dp targets side by side: the row\'s and the '
          'switch\'s, the switch 60 × 48 before the end padding', (
        tester,
      ) async {
        await pumpRows(tester, [received(onTap: () {})]);
        final rowRect = tester.getRect(find.byType(FormPickerSwitchRow));
        final well = tester.getRect(
          find.descendant(
            of: find.byType(FormPickerRow),
            matching: find.byType(InkWell),
          ),
        );
        final toggle = tester.getRect(find.byType(Switch));
        expect(rowRect.width, 328);
        expect(toggle.size, const Size(60, 48));
        expect(toggle.right, rowRect.right - FormMetrics.rowEndPadding);
        expect(well.left, rowRect.left);
        expect(well.right, toggle.left);
        expect(well.height, greaterThanOrEqualTo(48));
        expect(well.width, 256);
      });

      testWidgets('with onTap, two nodes; the switch takes '
          'switchSemanticsLabel', (tester) async {
        final handle = tester.ensureSemantics();
        var taps = 0;
        bool? switched;
        await pumpRows(tester, [
          received(
            onTap: () => taps++,
            onChanged: (value) => switched = value,
            switchSemanticsLabel: 'Show Gym on my calendar',
          ),
        ]);
        final row = dataOf(tester, 'shared-category-row-c1');
        final toggle = dataOf(tester, 'shared-category-show-c1');
        expect(row.label, contains('Gym'));
        expect(row.label, contains('Nine'));
        expect(toggle.label, 'Show Gym on my calendar');
        expect(toggle.flagsCollection.isToggled, Tristate.isTrue);

        await tester.tap(find.bySemanticsIdentifier('shared-category-row-c1'));
        expect((taps, switched), (1, null));
        await tester.tap(find.bySemanticsIdentifier('shared-category-show-c1'));
        expect((taps, switched), (1, false));
        handle.dispose();
      });

      testWidgets('with a null onTap the row toggles and is one node under '
          'the switch id: label, caption, toggled state', (tester) async {
        final handle = tester.ensureSemantics();
        final received0 = <bool>[];
        await pumpRows(tester, [
          received(value: false, onChanged: received0.add),
        ]);
        expect(
          find.bySemanticsIdentifier('shared-category-row-c1'),
          findsNothing,
        );
        final node = dataOf(tester, 'shared-category-show-c1');
        expect(node.label, contains('Gym'));
        expect(node.label, contains('Nine'));
        expect(node.flagsCollection.isToggled, Tristate.isFalse);
        expect(node.hasAction(SemanticsAction.tap), isTrue);

        await tester.tap(find.text('Gym'));
        await tester.tap(find.byType(Switch));
        expect(received0, [true, true]);
        handle.dispose();
      });

      testWidgets('enabled false dims the text part, caption included, never '
          'the switch, which is disabled; the row is inert and says so', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        var taps = 0;
        await pumpRows(tester, [received(onTap: () => taps++, enabled: false)]);
        const dim = FormMetrics.disabledOpacity;
        expect(dimmed(find.text('Gym'), dim), isTrue);
        expect(dimmed(find.text('Nine'), dim), isTrue);
        expect(dimmed(find.byType(Switch), dim), isFalse);
        expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
        final row = dataOf(tester, 'shared-category-row-c1');
        expect(row.flagsCollection.isEnabled, Tristate.isFalse);
        expect(row.hasAction(SemanticsAction.tap), isFalse);
        await tester.tap(find.text('Gym'));
        expect(taps, 0);
        handle.dispose();
      });

      testWidgets('the hairline takes the title indent under a leading '
          'widget and the glyph indent otherwise', (tester) async {
        expect(
          received(onTap: () {}).dividerIndent,
          FormMetrics.dividerIndentTitle,
        );
        expect(
          FormPickerSwitchRow(
            glyph: Icons.summarize_rounded,
            label: 'Birthdays',
            caption: 'Monthly',
            value: true,
            onTap: () {},
            onChanged: (_) {},
          ).dividerIndent,
          FormMetrics.dividerIndentGlyph,
        );
        expect(RowMetrics.avatarTextInset, FormMetrics.dividerIndentTitle);
      });

      testWidgets('a glyph row with a tap — every caller today — is the '
          'picker row it was built from beside the switch', (tester) async {
        await pumpRows(tester, [
          FormPickerSwitchRow(
            glyph: Icons.summarize_rounded,
            label: 'Birthdays',
            caption: 'Monthly',
            value: true,
            onTap: () {},
            onChanged: (_) {},
          ),
          FormPickerRow(
            glyph: Icons.summarize_rounded,
            label: 'Birthdays',
            caption: 'Monthly',
            showChevron: false,
            onTap: () {},
          ),
        ]);
        final rows = find.byType(FormPickerRow);
        expect(
          tester.getSize(rows.first).height,
          tester.getSize(rows.last).height,
        );
        expect(dimmedBy(FormMetrics.disabledOpacity), findsNothing);
      });
    });

    testWidgets('a picker row under a leading widget clamps its caption at '
        'two lines, and with captionWraps wraps it whole', (tester) async {
      const long =
          'Tomorrow · 7:00 PM – 8:00 PM\nOn for everything in a category '
          'whose name runs on and on past two lines of a phone';
      Widget row({required bool wraps}) => FormPickerRow(
        leading: SizedBox.square(dimension: FormMetrics.rowLeadingSize),
        label: 'Dinner',
        caption: long,
        captionWraps: wraps,
        showChevron: false,
        onTap: null,
      );
      await pumpRows(tester, [row(wraps: false)]);
      final clamped = tester.renderObject<RenderParagraph>(find.text(long));
      expect(clamped.maxLines, 2);
      expect(clamped.didExceedMaxLines, isTrue);

      await pumpRows(tester, [row(wraps: true)]);
      final whole = tester.renderObject<RenderParagraph>(find.text(long));
      expect(whole.maxLines, isNull);
      expect(
        tester.getRect(find.text(long)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(FormPickerRow)).bottom),
      );
    });

    group('menu item caption', () {
      Future<void> openAlerts(
        WidgetTester tester, {
        double anchorTop = 0,
        double scale = 1.0,
        ThemeData? theme,
      }) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: EdgeInsets.only(top: anchorTop),
                child: Align(
                  alignment: Alignment.topRight,
                  child: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showFormMenu<int>(
                        context,
                        selected: 1,
                        menuWidth: FormMetrics.menuMaxWidth,
                        items: const [
                          FormMenuItem(
                            value: 0,
                            label: 'Off',
                            caption: 'Rings for none',
                            identifier: 'sharing-alerts-off',
                          ),
                          FormMenuItem(
                            value: 1,
                            label: 'Mine',
                            caption: 'From its sheet',
                            identifier: 'sharing-alerts-own',
                          ),
                          FormMenuItem(
                            value: 2,
                            label: 'Too',
                            caption:
                                'Shared events follow your category '
                                'alerts, alarms included',
                            identifier: 'sharing-alerts-category',
                            enabled: false,
                          ),
                        ],
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }

      testWidgets('the label and the caption are one node, the item the '
          'two lines with 10 dp above and below, 280 wide', (tester) async {
        final handle = tester.ensureSemantics();
        await openAlerts(tester);
        final off = dataOf(tester, 'sharing-alerts-off');
        expect(off.label, contains('Off'));
        expect(off.label, contains('Rings for none'));
        expect(off.role, SemanticsRole.menuItemRadio);
        final own = dataOf(tester, 'sharing-alerts-own');
        expect(own.flagsCollection.isChecked, CheckedState.isTrue);

        final item = tester.getRect(find.byType(FormMenuChoiceItem<int>).first);
        final label = tester.getRect(find.text('Off'));
        final caption = tester.getRect(find.text('Rings for none'));
        expect(item.width, FormMetrics.menuMaxWidth);
        expect(caption.top, label.bottom);
        expect(caption.left, label.left);
        expect(caption.height, FormMetrics.captionLineHeight);
        expect(
          item.height,
          label.height +
              caption.height +
              2 * FormMetrics.menuCaptionRowVerticalPadding,
        );
        expect(item.height, greaterThanOrEqualTo(FormMetrics.menuRowHeight));
        handle.dispose();
      });

      for (final (name, theme) in [
        ('light', AppTheme.light()),
        ('dark', AppTheme.dark()),
      ]) {
        testWidgets('in $name the caption wraps freely and a disabled item '
            'keeps it at full strength while its label dims', (tester) async {
          await openAlerts(tester, theme: theme);
          final long = find.textContaining('alarms included');
          expect(
            tester.getSize(long).height,
            greaterThan(FormMetrics.captionLineHeight),
          );
          final style = tester.widget<Text>(long).style!;
          final scheme = theme.colorScheme;
          expect(style.fontSize, FormMetrics.captionSize);
          expect(style.color, scheme.onSurfaceVariant);
          expect(
            find.ancestor(
              of: long,
              matching: find.byWidgetPredicate(
                (widget) => widget is Opacity && widget.opacity < 1,
              ),
            ),
            findsNothing,
          );
          expect(
            tester.widget<Text>(find.text('Too')).style!.color,
            scheme.onSurface.withValues(alpha: FormMetrics.disabledOpacity),
          );
          expect(
            tester.widget<Text>(find.text('From its sheet')).style!.color,
            scheme.onSurfaceVariant,
          );
        });
      }

      testWidgets('the menu decides its side from the two-line estimate: '
          'opened 180 dp above the bottom, where three one-line rows would '
          'fit, it opens above', (tester) async {
        await openAlerts(tester, anchorTop: 780 - 180 - 48);
        final anchor = tester.getRect(find.text('Open'));
        final first = tester.getRect(
          find.byType(FormMenuChoiceItem<int>).first,
        );
        expect(formMenuHeight(3), lessThan(180));
        expect(first.top, lessThan(anchor.top));
      });

      testWidgets('at 2.0 the items grow with their words and nothing '
          'overflows', (tester) async {
        await openAlerts(tester, scale: 2.0);
        expect(tester.takeException(), isNull);
        final item = tester.getRect(find.byType(FormMenuChoiceItem<int>).last);
        expect(item.height, greaterThan(FormMetrics.menuCaptionRowHeight));
      });
    });
  });
}

/// A sub-sheet's shape around a [FormHeaderHairline]: the header over a
/// scroll view as tall as its content, its bottom padded by the keyboard's
/// inset.
class _HairlineSheet extends StatefulWidget {
  final Axis scrollDirection;
  final Widget body;

  const _HairlineSheet({required this.scrollDirection, required this.body});

  @override
  State<_HairlineSheet> createState() => _HairlineSheetState();
}

class _HairlineSheetState extends State<_HairlineSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: 'Cancel',
          onLeading: () {},
          title: 'Sheet',
          trailing: const SizedBox.shrink(),
          scrolled: _hairline.scrolled,
        ),
        Flexible(
          child: _hairline.watch(
            child: SingleChildScrollView(
              scrollDirection: widget.scrollDirection,
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: widget.body,
            ),
          ),
        ),
      ],
    );
  }
}
