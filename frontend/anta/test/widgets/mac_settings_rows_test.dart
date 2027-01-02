import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/models/vocabulary_match_options.dart';
import 'package:anta/utils/settings_search.dart';
import 'package:anta/utils/vocabulary_trigger.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_section_list.dart';
import 'package:anta/widgets/share_settings_sections.dart';
import 'package:anta/widgets/slider_setting_row.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// The settings kit's rows on the Mac (`docs/macos-settings-spec.md` §4): each
/// kind's size, what it does under the pointer, where its focus line is and
/// what the keys do; and that the phone's are what they were.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  const mac = MacLayoutVariant();

  /// A pane of the panel in the window as it opens, and in the smallest one.
  const wide = 540.0;
  const narrow = 432.0;

  /// What the rows wrote.
  final writes = <Object>[];
  setUp(writes.clear);

  Future<void> pump(
    WidgetTester tester,
    List<SettingsEntry> entries, {
    double width = wide,
    double textScale = 1,
    Widget? intro,
    String? id,
    String query = '',
    bool isStage = false,
    List<SettingsSectionData>? sections,
  }) {
    final list = SettingsSectionList(
      query: SettingsQuery.parse(query),
      onToggleSection: id == null ? null : writes.add,
      sections:
          sections ??
          [
            SettingsSectionData(
              id: id,
              icon: Icons.tune_rounded,
              title: 'Group',
              intro: intro,
              entries: entries,
            ),
          ],
    );
    final kit = isStage ? SettingsPhoneForm.wrap(child: list) : list;
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: kit),
            ),
          ),
        ),
      ),
    );
  }

  SettingsEntry switchRow({
    String title = 'Week numbers',
    String? description,
    bool isOn = false,
    bool isEnabled = true,
    Widget? secondary,
    bool? dense,
    EdgeInsetsDirectional? contentPadding,
  }) => SettingsEntry(
    title: title,
    description: description,
    builder: (_, title, description) => settingsSwitchRow(
      title: title,
      subtitle: description,
      value: isOn,
      onChanged: isEnabled ? writes.add : null,
      secondary: secondary,
      dense: dense,
      contentPadding: contentPadding,
    ),
  );

  SettingsEntry choiceRow({
    String title = 'Today',
    String? description,
    Map<int, String> labels = const {0: 'Soft', 1: 'Ring', 2: 'Filled'},
    Map<int, IconData>? icons,
    bool isEnabled = true,
  }) => SettingsEntry(
    title: title,
    description: description,
    builder: (_, title, description) => settingsChoiceRow<int>(
      title: title,
      description: description,
      value: 0,
      labels: labels,
      icons: icons,
      enabled: isEnabled,
      onChanged: writes.add,
    ),
  );

  /// The two sliders of the kit, by the name each test gives them.
  SettingsEntry tickSlider({
    String title = 'Interval',
    String description = 'Saves after 30 seconds',
    bool isEnabled = true,
  }) => SettingsEntry(
    title: title,
    description: description,
    builder: (_, title, description) => settingsSliderRow(
      enabled: isEnabled,
      title: title,
      description: description,
      value: 30,
      min: 0,
      max: 60,
      divisions: 60,
      semanticValue: (value) => '$value seconds',
      onChanged: writes.add,
    ),
  );
  SettingsEntry draftSlider({
    String title = 'Interval',
    String description = 'Saves after 30 seconds',
  }) => SettingsEntry(
    title: title,
    description: description,
    builder: (_, title, description) => SliderSettingRow(
      title: title,
      description: description,
      value: 30,
      min: 0,
      max: 60,
      divisions: 60,
      captionStyle: const TextStyle(),
      draftCaption: (value) => 'Saves after $value seconds',
      onCommit: writes.add,
    ),
  );
  final sliders = {'every tick': tickSlider, 'a draft': draftSlider};

  SettingsEntry tile({String title = 'Colors', Color? color}) => SettingsEntry(
    title: title,
    titleStyle: TextStyle(color: color),
    builder: (_, title, description) => ListTile(
      title: title,
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => writes.add('opened'),
    ),
  );

  /// A row with a value.
  SettingsEntry valueRow() => SettingsEntry(
    title: 'Week starts on',
    builder: (_, title, _) => SettingsYieldingTile(
      title: title,
      value: 'Monday',
      trailing: (_) => const Text('Monday'),
      onTap: () => writes.add('opened'),
    ),
  );

  final card = find.byWidgetPredicate(
    (widget) =>
        widget is Material &&
        widget.borderRadius == BorderRadius.circular(RowMetrics.groupRadius),
  );
  final choice = find.byType(SegmentedButton<int>);
  Finder rich(String text) => find.text(text, findRichText: true);

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// Every focus line drawn, by its box and its corners.
  List<(Rect, BorderRadiusGeometry?)> lines(WidgetTester tester) => [
    for (final element in find.byType(DecoratedBox).evaluate())
      if (element.widget
          case DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border(:final top, isUniform: true),
              :final borderRadius,
            ),
          )
          when top.width == ShellMetrics.focusRingWidth &&
              top.color == Theme.of(element).colorScheme.primary)
        (tester.getRect(find.byWidget(element.widget)), borderRadius),
  ];

  const whole = BorderRadius.all(Radius.circular(10));

  Future<void> hover(WidgetTester tester, Offset at) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(at);
    await tester.pumpAndSettle();
  }

  /// The ink of the group [row] is in, with the hover colour over all of [row].
  PaintPattern tints(WidgetTester tester, Finder row) {
    final tint = Theme.of(tester.element(row)).hoverColor.toARGB32();
    return paints..something(
      (method, arguments) =>
          method == #drawRect &&
          arguments[0] == Offset.zero & tester.getSize(row) &&
          (arguments[1] as Paint).color.toARGB32() == tint,
    );
  }

  MaterialInkController inkOf(WidgetTester tester, Finder row) =>
      Material.of(tester.element(row));

  group('a switch row', () {
    final row = find.byType(ListTile);

    testWidgets('is 40 with a title, 50 with a line of caption and 65 with '
        'two', (tester) async {
      for (final (caption, height) in [
        (null, 40.0),
        ('Beside each week', 50.0),
        ('Beside each week of the month, ' * 3, 65.0),
      ]) {
        await pump(tester, [switchRow(description: caption)]);
        expect(tester.getSize(row).height, height, reason: '$caption');
      }
    }, variant: mac);

    testWidgets('has a switch of 45 by 30 whose track ends 12 from the edge', (
      tester,
    ) async {
      await pump(tester, [switchRow()]);
      final box = tester.getRect(find.byType(FormSwitch));
      expect(box.size, const Size(45, 30));
      // The track stands 3 within the box.
      expect(tester.getRect(row).right - (box.right - 3), 12);
    }, variant: mac);

    testWidgets(
      'is toggled by a click anywhere, by Space and by Return, and is '
      'one stop of Tab',
      (tester) async {
        await pump(tester, [switchRow(), tile()]);
        await tester.tapAt(tester.getTopLeft(row.first) + const Offset(200, 5));
        expect(writes, [true]);

        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.space);
        await key(tester, LogicalKeyboardKey.enter);
        expect(writes, [true, true, true]);

        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.enter);
        expect(writes.last, 'opened');
      },
      variant: mac,
    );

    testWidgets('is one node, a switch with its title', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, [switchRow(isOn: true)]);
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: 'Week numbers',
          isButton: false,
          hasToggledState: true,
          isToggled: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          isFocusable: true,
        ),
      );
      semantics.dispose();
    }, variant: mac);

    for (final (isEnabled, name) in [
      (true, 'has the hover colour over the whole of it'),
      (false, 'has no hover colour while it is off'),
    ]) {
      testWidgets(name, (tester) async {
        await pump(tester, [switchRow(isEnabled: isEnabled), tile()]);
        await hover(tester, tester.getCenter(rich('Week numbers')));
        final isTinted = tints(tester, row.first);
        expect(
          inkOf(tester, row.first),
          isEnabled ? isTinted : isNot(isTinted),
        );
      }, variant: mac);
    }

    testWidgets('takes no keys while it is off', (tester) async {
      await pump(tester, [switchRow(isEnabled: false), tile()]);
      await key(tester, LogicalKeyboardKey.tab);
      expect(lines(tester).single.$1, tester.getRect(row.last));
      await key(tester, LogicalKeyboardKey.space);
      expect(writes, ['opened']);
    }, variant: mac);

    testWidgets('ends its track 12 from the edge when it is dense, and under '
        'the row it depends on', (tester) async {
      await pump(tester, [
        switchRow(description: 'Beside each week', dense: true),
        switchRow(
          contentPadding: const EdgeInsetsDirectional.only(start: 44, end: 12),
        ),
      ]);
      for (final at in [0, 1]) {
        final box = tester.getRect(find.byType(FormSwitch).at(at));
        expect(tester.getRect(row.at(at)).right - (box.right - 3), 12);
      }
      expect(tester.widget<ListTile>(row.first).dense, isTrue);
      expect(
        tester.getRect(rich('Week numbers').last).left,
        tester.getRect(row.last).left + 44,
      );
    }, variant: mac);

    testWidgets('hands the phone\'s tile all it is given', (tester) async {
      const glyph = Icon(Icons.numbers_rounded);
      const inset = EdgeInsetsDirectional.only(start: 56, end: 12);
      await pump(tester, [
        switchRow(secondary: glyph, dense: true, contentPadding: inset),
      ]);
      final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(tile.secondary, glyph);
      expect(tile.dense, isTrue);
      expect(tile.contentPadding, inset);
    });

    testWidgets('is Material\'s own tile on the phone', (tester) async {
      await pump(tester, [switchRow(description: 'Beside each week')]);
      final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(tile.contentPadding, isNull);
      expect(find.byType(FormSwitch), findsNothing);
      expect(tester.getSize(find.byType(Switch)), const Size(60, 40));
      expect(tester.getSize(row).height, 62);
    });
  });

  group('a choice', () {
    testWidgets('stands at the row\'s end, 28 high and as wide as its words, '
        'its segments equal', (tester) async {
      const longest = 'Folders and';
      await pump(tester, [
        choiceRow(labels: const {0: 'Soft', 1: longest}),
      ]);
      final box = tester.getRect(choice);
      final row = tester.getRect(card);
      expect(box.height, 28);
      expect(row.height, 40);
      expect(row.right - box.right, 12);
      expect(box.center.dy, row.center.dy);
      final segments = [
        for (final button in find.byType(TextButton).evaluate())
          button.size!.width,
      ];
      expect(segments.toSet(), hasLength(1));
      // The longest and 10 at either side of it, on whole pixels.
      final least = tester.getSize(find.text(longest)).width + 20;
      expect(segments.first, inInclusiveRange(least, least + 1.5));
      expect(segments.first % 1, 0);
    }, variant: mac);

    testWidgets('of one character a segment stands beside its title, and is '
        'clicked over the whole of its height', (tester) async {
      for (final (title, labels) in [
        (
          AppLocalizationsEn().vocabularyTriggerLabel,
          VocabularyTrigger.availableTriggers,
        ),
        (
          AppLocalizationsEn().vocabularyShownCount,
          [for (final count in VocabularyMatchOptions.limitChoices) '$count'],
        ),
      ]) {
        await pump(tester, [choiceRow(title: title, labels: labels.asMap())]);
        final box = tester.getRect(choice);
        final row = tester.getRect(card);
        expect((box.height, box.center.dy), (28, row.center.dy));
        expect(row.right - box.right, 12);
        expect(box.width, lessThan(labels.length * 64));
        for (var i = 1; i < labels.length; i++) {
          final segment = tester.getRect(find.byType(TextButton).at(i));
          expect((segment.top, segment.bottom), (box.top, box.bottom));
          for (final at in [
            segment.topLeft + const Offset(1, 1),
            segment.bottomRight - const Offset(1, 1),
          ]) {
            // The corners of the last one are the outline's.
            if (i == labels.length - 1 && at.dx > segment.center.dx) continue;
            await tester.tapAt(at);
            expect(writes.removeLast(), i);
          }
        }
      }
    }, variant: mac);

    testWidgets('never cuts or wraps a label at its own width, in any language '
        'at 1.0 and at 1.3', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        for (final (title, labels, icons) in _choices(
          lookupAppLocalizations(locale),
        )) {
          for (final scale in [1.0, 1.3]) {
            await pump(
              tester,
              [
                choiceRow(
                  title: title,
                  labels: labels.asMap(),
                  icons: icons?.asMap(),
                ),
              ],
              textScale: scale,
              // Room for each at the row's end: it is as wide there as it is
              // under its text.
              width: 1200,
            );
            expect(
              tester.getRect(choice).right,
              tester.getRect(card).right - 12,
            );
            for (final label in labels) {
              final text = tester.renderObject<RenderParagraph>(
                find.descendant(of: choice, matching: find.text(label)),
              );
              final reason = '$locale $scale $label';
              expect(text.didExceedMaxLines, isFalse, reason: reason);
              expect(
                text.size.width,
                greaterThanOrEqualTo(
                  text.getMaxIntrinsicWidth(double.infinity),
                ),
                reason: reason,
              );
              expect(
                text.size.height,
                text.getMaxIntrinsicHeight(double.infinity),
                reason: reason,
              );
            }
          }
        }
      }
    }, variant: mac);

    // Where the control was taken to be narrower than it is drawn, the title
    // would wrap just before the control goes under.
    testWidgets('leaves the title its one line for as long as it is beside it, '
        'at every width', (tester) async {
      const title = 'The mark of today in the grid';
      for (final labels in [
        {0: 'Dot', 1: 'Bar', 2: 'Off'},
        {0: 'Everything', 1: 'Nothing'},
      ]) {
        final places = <bool>{};
        for (var width = 300.0; width < 600; width += 3) {
          await pump(tester, [
            choiceRow(title: title, labels: labels),
          ], width: width);
          final text = tester.getRect(rich(title));
          final box = tester.getRect(choice);
          final isBeside = box.top < text.bottom;
          places.add(isBeside);
          expect(text.height, 17, reason: '$width');
          if (!isBeside) continue;
          expect(box.left - text.left, greaterThanOrEqualTo(box.width + 12));
        }
        expect(places, {true, false});
      }
    }, variant: mac);

    testWidgets('goes under the text at its own width where the title would '
        'not keep half the row, or its one line', (tester) async {
      for (final (title, labels) in [
        ('Today', const {0: 'Folders and notes', 1: 'Everything there is'}),
        ('The mark of the day that it is today', const {0: 'Soft', 1: 'Ring'}),
      ]) {
        await pump(tester, [
          choiceRow(title: title, labels: labels),
        ], width: narrow - 90);
        final text = tester.getRect(rich(title));
        final box = tester.getRect(choice);
        final row = tester.getRect(card);
        expect(box.top - text.bottom, 8, reason: title);
        expect(row.bottom - box.bottom, 9, reason: title);
        expect(box.left, text.left, reason: title);
        expect(box.height, 28, reason: title);
        expect(box.right, lessThan(row.right - 12), reason: title);
      }
    }, variant: mac);

    testWidgets('goes under a caption with a word too long for the rest of '
        'the row', (tester) async {
      const word = 'Kalendererinnerungseinstellungen';
      await pump(tester, [choiceRow(description: word)], textScale: 1.6);
      expect(
        tester.getRect(choice).top,
        greaterThan(tester.getRect(rich(word)).bottom),
      );
      expect(tester.getSize(rich(word)).height, lessThan(30));
    }, variant: mac);

    testWidgets('wraps its labels over the whole row where they do not fit, '
        'and is stacked where a word would not', (tester) async {
      const labels = {0: 'Folders and notes', 1: 'Everything', 2: 'Neither'};
      await pump(tester, [choiceRow(labels: labels)], textScale: 2);
      final row = tester.getRect(card);
      SegmentedButton<int> button() => tester.widget(choice);
      expect(button().direction, Axis.horizontal);
      expect(tester.getRect(choice).left, row.left + 16);
      expect(tester.getRect(choice).right, row.right - 12);

      await pump(tester, [choiceRow(labels: labels)], width: 360, textScale: 2);
      expect(button().direction, Axis.vertical);
      expect(tester.getSize(choice).width, tester.getSize(card).width - 28);
      for (final label in labels.values) {
        expect(
          tester
              .renderObject<RenderParagraph>(find.text(label))
              .didExceedMaxLines,
          isFalse,
        );
      }
    }, variant: mac);

    testWidgets('keeps an end label that wraps inside its corners, with air '
        'above and below', (tester) async {
      await pump(
        tester,
        [
          choiceRow(
            labels: const {
              0: 'Început de cuvânt',
              1: 'Inteligent',
              2: 'Toate cele de la început',
            },
          ),
        ],
        width: wide + 100,
        textScale: 2,
      );
      expect(
        tester.widget<SegmentedButton<int>>(choice).direction,
        Axis.horizontal,
      );
      final box = tester.getRect(choice);
      final style = tester.widget<SegmentedButton<int>>(choice).style!;
      final outline = style.shape!.resolve({})!.getOuterPath(box);
      for (final label in ['Început de cuvânt', 'Toate cele de la început']) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        final lines = text.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length),
        );
        expect(lines.map((line) => line.top).toSet().length, greaterThan(1));
        for (final line in lines) {
          final rect = line.toRect().shift(text.localToGlobal(Offset.zero));
          expect(rect.top - box.top, greaterThanOrEqualTo(5));
          expect(box.bottom - rect.bottom, greaterThanOrEqualTo(5));
          for (final corner in [
            rect.topLeft,
            rect.topRight - const Offset(1, 0),
            rect.bottomLeft - const Offset(0, 1),
            rect.bottomRight - const Offset(1, 1),
          ]) {
            expect(outline.contains(corner), isTrue, reason: '$label $corner');
          }
        }
      }
    }, variant: mac);

    testWidgets('keeps the keys as it goes from its own width to the whole '
        'row\'s and back', (tester) async {
      const labels = {0: 'Folders and notes', 1: 'Everything', 2: 'Neither'};
      await pump(tester, [choiceRow(labels: labels)]);
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.tab);
      for (final (width, isWhole) in [(330.0, false), (wide, true)]) {
        await pump(tester, [choiceRow(labels: labels)], width: width);
        await tester.pumpAndSettle();
        final box = tester.getRect(choice);
        expect(box.width == width - 32 - 28, !isWhole);
        expect(lines(tester).single.$1, box);
        await key(tester, LogicalKeyboardKey.space);
        expect(writes.removeLast(), 1);
      }
    }, variant: mac);

    testWidgets('has the hover of the segment under the pointer alone', (
      tester,
    ) async {
      await pump(tester, [choiceRow()]);
      await hover(tester, tester.getCenter(find.text('Ring')));
      final colors = Theme.of(tester.element(choice)).colorScheme;
      final tint = colors.onSurface.withValues(alpha: 0.08).toARGB32();
      for (final label in ['Ring', 'Filled']) {
        final isTinted = paints
          ..something(
            (method, arguments) => arguments.any(
              (argument) =>
                  argument is Paint && argument.color.toARGB32() == tint,
            ),
          );
        expect(
          inkOf(tester, find.text(label)),
          label == 'Ring' ? isTinted : isNot(isTinted),
          reason: label,
        );
      }
      expect(inkOf(tester, rich('Today')), isNot(tints(tester, card)));
    }, variant: mac);

    testWidgets('keeps a glyph beside its label, with the same air', (
      tester,
    ) async {
      await pump(tester, [
        choiceRow(
          labels: {0: 'Bars', 1: 'Dots'},
          icons: {0: Icons.view_agenda_outlined, 1: Icons.more_horiz_rounded},
        ),
      ]);
      final glyph = tester.getRect(find.byIcon(Icons.view_agenda_outlined));
      final segment = tester.getRect(find.byType(TextButton).first);
      final label = tester.getRect(find.text('Bars'));
      expect(glyph.size, const Size.square(14));
      expect(label.left - glyph.right, closeTo(6, 0.01));
      expect(glyph.left - segment.left, greaterThanOrEqualTo(10));
      expect(tester.getSize(choice).height, 28);
    }, variant: mac);

    testWidgets('has one line, round the whole of it, whichever segment has '
        'the keys; Space and Return choose', (tester) async {
      await pump(tester, [choiceRow()]);
      for (final (press, chosen) in [
        (LogicalKeyboardKey.space, 1),
        (LogicalKeyboardKey.enter, 2),
      ]) {
        if (writes.isEmpty) await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.tab);
        expect(lines(tester).single.$1, tester.getRect(choice));
        await key(tester, press);
        expect(writes.last, chosen);
      }
    }, variant: mac);

    testWidgets('within another row takes the air it is given, and no more', (
      tester,
    ) async {
      await pump(tester, [
        SettingsEntry(
          title: 'Cells',
          builder: (_, _, _) => settingsChoiceRow<int>(
            title: const Text('Light'),
            description: null,
            value: 0,
            labels: const {0: 'Soft', 1: 'Ring'},
            padding: EdgeInsets.zero,
            onChanged: writes.add,
          ),
        ),
      ]);
      final row = tester.getRect(card);
      expect(tester.getRect(find.text('Light')).left, row.left);
      expect(tester.getRect(choice).right, row.right);
      expect(row.height, 28);
    }, variant: mac);

    testWidgets('chooses nothing while it is disabled, and keeps its place', (
      tester,
    ) async {
      await pump(tester, [choiceRow()]);
      final before = tester.getRect(choice);
      await pump(tester, [choiceRow(isEnabled: false)]);
      expect(tester.getRect(choice), before);
      await tester.tap(find.text('Ring'));
      await key(tester, LogicalKeyboardKey.tab);
      expect(lines(tester), isEmpty);
      expect(writes, isEmpty);
    }, variant: mac);

    testWidgets('is under the text and as wide as the row on the phone', (
      tester,
    ) async {
      await pump(tester, [choiceRow()]);
      final box = tester.getRect(choice);
      final row = tester.getRect(card);
      expect(box.left, row.left + 16);
      expect(box.right, row.right - 12);
      expect(box.height, 48);
      expect(row.height, 12 + 20 + 8 + 48 + 12);
      await key(tester, LogicalKeyboardKey.tab);
      expect(lines(tester), isEmpty);
    });
  });

  for (final MapEntry(key: name, value: sliderRow) in sliders.entries) {
    group('a slider that writes $name', () {
      final slider = find.byType(Slider);

      testWidgets('is 200 by 28 at the row\'s end', (tester) async {
        await pump(tester, [sliderRow()]);
        final box = tester.getRect(slider);
        final row = tester.getRect(card);
        expect(box.size, const Size(200, 28));
        expect(row.right - box.right, 12);
        expect(box.center.dy, row.center.dy);
        expect(row.height, 50);
      }, variant: mac);

      testWidgets('is 200 under the text in the smallest window', (
        tester,
      ) async {
        await pump(tester, [sliderRow()], width: narrow);
        final box = tester.getRect(slider);
        final caption = tester.getRect(rich('Saves after 30 seconds').first);
        expect(box.size, const Size(200, 28));
        expect(box.left, caption.left);
        expect(box.top - caption.bottom, 8);
      }, variant: mac);

      testWidgets('has the line round the row, and the arrows move it', (
        tester,
      ) async {
        await pump(tester, [sliderRow()]);
        await key(tester, LogicalKeyboardKey.tab);
        expect(lines(tester).single, (tester.getRect(card), whole));

        await key(tester, LogicalKeyboardKey.arrowRight);
        await tester.pump(const Duration(seconds: 1));
        expect(writes, hasLength(1));
        expect((writes.single as num).round(), greaterThan(30));
      }, variant: mac);

      testWidgets('has its overlay round the thumb under the pointer, and no '
          'tint of the row', (tester) async {
        await pump(tester, [sliderRow()]);
        final tint = Theme.of(
          tester.element(slider),
        ).colorScheme.primary.withValues(alpha: 0.08);
        PaintPattern overlay() => paints..circle(color: tint, radius: 14);
        expect(slider, isNot(overlay()));
        await hover(tester, tester.getCenter(slider));
        expect(slider, overlay());
        expect(inkOf(tester, rich('Interval')), isNot(tints(tester, card)));
      }, variant: mac);

      testWidgets('draws no ticks, and a thumb of 16', (tester) async {
        await pump(tester, [sliderRow()]);
        final theme = SliderTheme.of(tester.element(slider));
        expect(theme.tickMarkShape, SliderTickMarkShape.noTickMark);
        expect(theme.trackHeight, 4);
        expect(
          (theme.thumbShape! as RoundSliderThumbShape).enabledThumbRadius,
          8,
        );
      }, variant: mac);

      testWidgets('is one node, by its title and its sentence', (tester) async {
        final semantics = tester.ensureSemantics();
        await pump(tester, [sliderRow()]);
        final data = tester.getSemantics(slider).getSemanticsData();
        expect(data.label, startsWith('Interval'));
        expect(data.value, contains('30 seconds'));
        expect(data.hasAction(SemanticsAction.increase), isTrue);
        semantics.dispose();
      }, variant: mac);

      testWidgets('is under the text and as wide as the row on the phone', (
        tester,
      ) async {
        await pump(tester, [sliderRow()]);
        final box = tester.getRect(slider);
        final row = tester.getRect(card);
        expect(box.left, row.left + 16);
        expect(box.right, row.right - 12);
        expect(box.height, 48);
        expect(row.height, 12 + 20 + 18 + 48 + 12);
        expect(SliderTheme.of(tester.element(slider)).tickMarkShape, isNull);
        await key(tester, LogicalKeyboardKey.tab);
        expect(lines(tester), isEmpty);
      });
    });
  }

  testWidgets('a slider that is off takes no keys and keeps its place', (
    tester,
  ) async {
    await pump(tester, [tickSlider()]);
    final before = tester.getRect(find.byType(Slider));
    await pump(tester, [tickSlider(isEnabled: false)]);
    expect(tester.getRect(find.byType(Slider)), before);
    await key(tester, LogicalKeyboardKey.tab);
    expect(lines(tester), isEmpty);
    await key(tester, LogicalKeyboardKey.arrowRight);
    await tester.tapAt(before.centerRight - const Offset(20, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(writes, isEmpty);
  }, variant: mac);

  for (final (name, row, at) in [
    ('switch row', switchRow(), find.byType(FormSwitch)),
    ('choice', choiceRow(), find.text('Ring')),
    ('slider', draftSlider(), find.byType(Slider)),
    ('row with a value', valueRow(), rich('Monday')),
  ]) {
    testWidgets('a click leaves no line on a $name', (tester) async {
      await pump(tester, [row]);
      await tester.tapAt(
        tester.getCenter(at) + const Offset(3, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(writes, hasLength(1));
      expect(lines(tester), isEmpty);
    }, variant: mac);
  }

  // Measured in the plain weight, a title that just fits would wrap as the
  // search marks it.
  for (final (name, row, control) in [
    ('choice', choiceRow, choice),
    ('slider', draftSlider, find.byType(Slider)),
  ]) {
    testWidgets('a $name leaves a title that a search marks its one line', (
      tester,
    ) async {
      const title = 'The mark of today in the grid of the month';
      final places = <bool>{};
      for (var width = 460.0; width < 640; width += 1) {
        await pump(
          tester,
          [row(title: title)],
          width: width,
          query: title,
        );
        final text = tester.getRect(rich(title));
        places.add(tester.getRect(control).top < text.bottom);
        expect(text.height, 17, reason: '$width');
      }
      expect(places, {true, false});
    }, variant: mac);
  }

  testWidgets('a slider keeps the keys as the window grows and it goes from '
      'under the text to the row\'s end', (tester) async {
    await pump(tester, [draftSlider()], width: narrow);
    await key(tester, LogicalKeyboardKey.tab);
    await pump(tester, [draftSlider()]);
    await tester.pump();
    expect(
      tester.getRect(card).right - tester.getRect(find.byType(Slider)).right,
      12,
    );
    expect(lines(tester), hasLength(1));
  }, variant: mac);

  testWidgets('a row with a value is 40, its value 12 from the edge, with the '
      'hover and the line of a row', (tester) async {
    await pump(tester, [valueRow()]);
    final row = find.byType(ListTile);
    expect(tester.getSize(row).height, 40);
    expect(
      tester.getRect(row).right - tester.getRect(rich('Monday')).right,
      12,
    );
    await hover(tester, tester.getCenter(rich('Week starts on')));
    expect(inkOf(tester, row), tints(tester, row));

    await key(tester, LogicalKeyboardKey.tab);
    expect(lines(tester).single, (tester.getRect(row), whole));
    await key(tester, LogicalKeyboardKey.space);
    expect(writes, ['opened']);
  }, variant: mac);

  testWidgets('a radio row of the forms has one line in the kit, its own', (
    tester,
  ) async {
    final row = find.byType(FormRadioRow);
    await pump(tester, [
      for (final label in ['Left', 'Right'])
        SettingsEntry(
          title: label,
          builder: (_, _, _) => FormRadioRow(
            label: label,
            selected: label == 'Left',
            onTap: () => writes.add(label),
          ),
        ),
    ]);
    expect(tester.getSize(row.first).height, 40);
    await key(tester, LogicalKeyboardKey.tab);
    expect(lines(tester).single, (
      tester.getRect(row.first),
      const BorderRadius.vertical(top: Radius.circular(10)),
    ));
    await key(tester, LogicalKeyboardKey.space);
    expect(writes, ['Left']);
  }, variant: mac);

  testWidgets('every title and caption of a group has one letter spacing, 0', (
    tester,
  ) async {
    await pump(tester, [
      switchRow(title: 'Switch', description: 'Of a switch'),
      choiceRow(title: 'Choice', description: 'Of a choice'),
      tickSlider(title: 'Tick', description: 'Of a tick'),
      draftSlider(title: 'Draft', description: 'Of a draft'),
      tile(title: 'Tile'),
      valueRow(),
      SettingsEntry(
        title: 'Radio',
        builder: (_, _, _) =>
            FormRadioRow(label: 'Radio', selected: true, onTap: () {}),
      ),
    ], width: 700);
    for (final text in [
      'Switch',
      'Of a switch',
      'Choice',
      'Of a choice',
      'Tick',
      'Of a tick',
      'Draft',
      'Of a draft',
      'Tile',
      'Week starts on',
      'Monday',
      'Radio',
    ]) {
      expect(
        tester
            .renderObject<RenderParagraph>(rich(text).first)
            .text
            .style!
            .letterSpacing,
        0,
        reason: text,
      );
    }
  }, variant: mac);

  group('a picture of the phone', () {
    final rows = [switchRow(), choiceRow(), tickSlider()];
    final label = find.byWidgetPredicate(
      (widget) => widget is InkWell && widget.child is Container,
    );

    testWidgets('has the phone\'s switch, choice, slider and group label on '
        'the Mac', (tester) async {
      await pump(tester, rows, id: 'group', isStage: true);
      expect(find.byType(SwitchListTile), findsOneWidget);
      expect(find.byType(FormSwitch), findsNothing);
      final row = tester.getRect(card);
      final box = tester.getRect(choice);
      expect(box.height, 48);
      expect((box.left, box.right), (row.left + 16, row.right - 12));
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('Ring'))
            .text
            .style!
            .fontSize,
        14,
      );
      final slider = tester.getRect(find.byType(Slider));
      expect(slider.height, 48);
      expect((slider.left, slider.right), (row.left + 16, row.right - 12));
      expect(tester.getSize(label).height, 48);
      expect(
        tester.getSize(find.byIcon(Icons.expand_more_rounded)),
        const Size.square(22),
      );
    }, variant: mac);

    testWidgets('is the kit itself on the phone', (tester) async {
      const child = SizedBox();
      expect(SettingsPhoneForm.wrap(child: child), same(child));
    });
  });

  group('the looks of what is shared', () {
    Future<void> pumpLooks(WidgetTester tester, {required bool isRead}) => pump(
      tester,
      const [],
      sections: [
        shareLookSection(
          AppLocalizationsEn(),
          look: const ShareLook(),
          onEventLook: writes.add,
          onNoteLook: writes.add,
          onMarkMine: writes.add,
          inert: !isRead,
        ),
      ],
    );

    Future<void> check(WidgetTester tester) async {
      await pumpLooks(tester, isRead: false);
      for (var i = 0; i < 4; i++) {
        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.space);
      }
      expect(writes, isEmpty);
      expect(lines(tester), isEmpty);

      await pumpLooks(tester, isRead: true);
      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.space);
      }
      expect(writes.whereType<ShareEventLook>(), hasLength(2));
      expect(writes.whereType<ShareNoteLook>(), hasLength(1));
      expect(writes.last, !const ShareLook().markMine);
    }

    testWidgets('takes no keys until it is read, on the phone', check);

    testWidgets('takes no keys until it is read, and then has its line', (
      tester,
    ) async {
      await check(tester);
      expect(lines(tester).single.$1, tester.getRect(find.byType(ListTile)));
    }, variant: mac);
  });

  group('a row that opens something', () {
    testWidgets('has the line in its place in the group by Tab, none by a '
        'click, and Space and Return open it', (tester) async {
      await pump(tester, [tile(), tile(title: 'Fonts'), tile(title: 'Words')]);
      await tester.tap(rich('Colors'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(lines(tester), isEmpty);
      expect(writes, ['opened']);

      const round = Radius.circular(10);
      for (final (at, corners) in const [
        (0, BorderRadius.vertical(top: round)),
        (1, BorderRadius.zero),
        (2, BorderRadius.vertical(bottom: round)),
      ]) {
        await key(tester, LogicalKeyboardKey.tab);
        expect(lines(tester).single, (
          tester.getRect(find.byType(ListTile).at(at)),
          corners,
        ));
      }
      await key(tester, LogicalKeyboardKey.space);
      await key(tester, LogicalKeyboardKey.enter);
      expect(writes, hasLength(3));
    }, variant: mac);

    testWidgets('has square corners at the top under an intro', (tester) async {
      await pump(tester, [tile()], intro: const Text('About these'));
      await key(tester, LogicalKeyboardKey.tab);
      expect(
        lines(tester).single.$2,
        const BorderRadius.vertical(bottom: Radius.circular(10)),
      );
    }, variant: mac);

    testWidgets('has no line on the phone', (tester) async {
      await pump(tester, [tile()]);
      await key(tester, LogicalKeyboardKey.tab);
      expect(lines(tester), isEmpty);
      await key(tester, LogicalKeyboardKey.enter);
      expect(writes, ['opened']);
    });
  });

  testWidgets('a row of several small controls has no line for one of them', (
    tester,
  ) async {
    await pump(tester, [
      SettingsEntry(
        title: 'Color',
        builder: (_, title, _) => Row(
          children: [
            title,
            for (var i = 0; i < 3; i++)
              InkWell(
                onTap: () {},
                child: const SizedBox.square(dimension: 20),
              ),
          ],
        ),
      ),
    ]);
    await key(tester, LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus?.size, const Size.square(20));
    expect(lines(tester), isEmpty);
  }, variant: mac);

  testWidgets('a destructive row is 40 in the color of errors, with no fill', (
    tester,
  ) async {
    final error = AppTheme.light().colorScheme.error;
    await pump(tester, [tile(title: 'Reset', color: error)]);
    expect(tester.getSize(find.byType(ListTile)).height, 40);
    expect(
      tester.renderObject<RenderParagraph>(rich('Reset')).text.style!.color,
      error,
    );
    expect(tester.widget<ListTile>(find.byType(ListTile)).tileColor, isNull);
  }, variant: mac);

  group('a group\'s label', () {
    final label = find.byWidgetPredicate(
      (widget) => widget is InkWell && widget.child is Container,
    );
    final chevron = find.byIcon(Icons.expand_more_rounded);

    testWidgets('folds the group by the whole line, by Space and by Return, '
        'and has the line', (tester) async {
      await pump(tester, [tile()], id: 'group');
      final box = tester.getRect(label);
      expect(box.width, greaterThanOrEqualTo(wide - 32));
      expect(box.height, greaterThanOrEqualTo(28));
      expect(tester.getSize(chevron), const Size.square(16));
      await tester.tapAt(box.center, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(lines(tester), isEmpty);

      await key(tester, LogicalKeyboardKey.tab);
      expect(lines(tester).single, (box, whole));
      await key(tester, LogicalKeyboardKey.space);
      await key(tester, LogicalKeyboardKey.enter);
      expect(writes, ['group', 'group', 'group']);
    }, variant: mac);

    testWidgets('keeps its air above as the text grows', (tester) async {
      for (final scale in [1.0, 1.3, 2.0]) {
        await pump(tester, [tile()], id: 'group', textScale: scale);
        expect(
          tester.getRect(find.text('GROUP')).top,
          closeTo(14, 0.5),
          reason: '$scale',
        );
        if (scale == 1) expect(tester.getRect(card).top, 36);
      }
    }, variant: mac);

    testWidgets('has 8 between the line and its text and its chevron, the text '
        'in the middle, and stands where one that cannot fold does', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await pump(tester, [tile()], textScale: scale);
        final still = tester.getRect(find.text('GROUP'));
        await pump(tester, [tile()], id: 'group', textScale: scale);
        await key(tester, LogicalKeyboardKey.tab);
        final (line, _) = lines(tester).single;
        final text = tester.getRect(find.text('GROUP'));
        expect(text.left - line.left, 8, reason: '$scale');
        expect(line.right - tester.getRect(chevron).right, 8);
        expect(text.center.dy, closeTo(line.center.dy, 0.5));
        expect(text.topLeft, still.topLeft);
      }
    }, variant: mac);

    testWidgets('is 48 on the phone, 16 under the bar', (tester) async {
      await pump(tester, [tile()], id: 'group');
      expect(tester.getRect(label).top, 16);
      expect(tester.getSize(label).height, 48);
      expect(tester.getSize(chevron), const Size.square(22));
      await key(tester, LogicalKeyboardKey.tab);
      expect(lines(tester), isEmpty);
    });

    testWidgets('stands right under the bar on the Mac', (tester) async {
      await pump(tester, [tile()], id: 'group');
      expect(tester.getRect(find.byType(SettingsSectionCard)).top, 0);
    }, variant: mac);
  });
}

/// Every choice of the settings pages: its title, its words and their glyphs.
List<(String, List<String>, List<IconData>?)> _choices(AppLocalizations l10n) {
  final cells = [
    l10n.calendarCellStyleSolid,
    l10n.calendarCellStyleFade,
    l10n.calendarCellStyleOutline,
  ];
  return [
    (
      l10n.calendarTodayStyleTitle,
      [l10n.todayStyleTonal, l10n.todayStyleRing, l10n.todayStyleFilled],
      null,
    ),
    (l10n.calendarCellStyleLight, cells, null),
    (l10n.calendarCellStyleDark, cells, null),
    (
      l10n.calendarTintConflictTitle,
      [
        l10n.calendarTintConflictEvent,
        l10n.calendarTintConflictFasting,
        l10n.calendarTintConflictBoth,
      ],
      null,
    ),
    (
      l10n.calendarMarkerStyleTitle,
      [l10n.markerStyleBars, l10n.markerStyleDots],
      const [Icons.view_agenda_outlined, Icons.more_horiz_rounded],
    ),
    (
      l10n.calendarMissedDisplayTitle,
      [l10n.calendarMissedDisplayFaded, l10n.calendarMissedDisplayHidden],
      const [Icons.opacity_rounded, Icons.visibility_off_outlined],
    ),
    (
      l10n.calendarDayRailStyleTitle,
      [l10n.dayRailStyleNone, l10n.dayRailStyleLine, l10n.dayRailStyleDot],
      null,
    ),
    (
      l10n.calendarDayRailBasePositionTitle,
      [l10n.dayRailBasePositionTop, l10n.dayRailBasePositionBottom],
      null,
    ),
    (
      l10n.restoreLocation,
      [
        l10n.restoreLocationOff,
        l10n.restoreLocationNotes,
        l10n.restoreLocationEverything,
      ],
      null,
    ),
    (l10n.labelStyle, [l10n.labelStyleDot, l10n.labelStyleStripe], null),
    (l10n.vocabularyTriggerLabel, VocabularyTrigger.availableTriggers, null),
    (
      l10n.vocabularyShownCount,
      [for (final count in VocabularyMatchOptions.limitChoices) '$count'],
      null,
    ),
    (
      l10n.vocabularyMatching,
      [
        l10n.vocabularyMatchingStarts,
        l10n.vocabularyMatchingSmart,
        l10n.vocabularyMatchingLoose,
      ],
      null,
    ),
    (
      l10n.vocabularyOrder,
      [l10n.vocabularyOrderListed, l10n.vocabularyOrderMostUsed],
      null,
    ),
    (
      l10n.shareEventLook,
      [l10n.shareLookOutlined, l10n.shareLookAvatar, l10n.shareLookPlain],
      null,
    ),
    (l10n.shareNoteLook, [l10n.shareLookAvatar, l10n.shareLookPlain], null),
  ];
}
