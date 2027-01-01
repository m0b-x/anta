import 'dart:async';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/label_appearance.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/open_note.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/label_style.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/flat_row.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/user_avatar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';

/// The rows of the Mac's list column (§3 of `docs/macos-notes-spec.md`), the
/// mark of the open note and the order they keep beside it (N3 of
/// `docs/macos-notes.md`), in the app's own font.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });
  tearDown(() => LabelAppearance.style.value = LabelStyle.dot);

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool seatsNotes = true,
    void Function(NotesLibrary library)? library,
  }) async {
    final seated = SeatedListHarness(seatsNotes: seatsNotes);
    library?.call(seated.library);
    await seated.pump(
      tester,
      surface: surface,
      locale: locale,
      textScale: textScale,
      brightness: brightness,
    );
    return seated;
  }

  group('a flat row', () {
    for (final zoom in [1.0, 1.3, 2.0]) {
      testWidgets('has the list\'s sizes and starts its text with the '
          'toolbar\'s title, at $zoom', (tester) async {
        final seated = await pump(
          tester,
          textScale: zoom,
          library: (library) => library
            ..addFolder('deload', 'Deload weeks', parentId: 'winter')
            ..addNote('w2', 'Cool-down', folderId: 'winter'),
        );
        await seated.openFolder(tester, 'winter');
        final column = tester.getRect(_id(SemanticsIds.shellList));
        void expectSize(String id, double min, {double? exactly}) {
          final fill = _fillRect(tester, id);
          expect(fill.left, column.left + 8, reason: id);
          expect(fill.right, column.right - 8, reason: id);
          expect(fill.height, greaterThanOrEqualTo(min), reason: id);
          if (zoom == 1) expect(fill.height, exactly ?? min, reason: id);
        }

        expectSize('week', 36);
        expectSize('w1', 50);
        for (final (id, first, air) in [
          ('week', 'Week 1', 4.0),
          ('w1', 'Warm-up', 6.0),
        ]) {
          expect(
            tester.getRect(find.text(first)).top - _fillRect(tester, id).top,
            greaterThanOrEqualTo(air),
            reason: id,
          );
        }
        final text = column.left + 18;
        for (final label in [l10n.folders, l10n.notes]) {
          expect(
            tester
                .getRect(
                  find.descendant(
                    of: find.byType(ContentSectionHeader),
                    matching: find.text(label.toUpperCase()),
                  ),
                )
                .left,
            text,
          );
        }
        expect(tester.getRect(find.text('Warm-up')).left, text);
        final glyph = tester.getRect(
          _inRow('week', find.byIcon(Icons.folder_outlined)),
        );
        expect((glyph.left, glyph.width), (text, 18));
        expect(tester.getRect(find.text('Week 1')).left, glyph.right + 10);
        final chevron = tester.getRect(
          _inRow('week', find.byIcon(Icons.chevron_right)),
        );
        expect((chevron.right, chevron.width), (column.right - 18, 12));
        expect(
          tester.getRect(_inRow('week', find.text('1'))).right,
          chevron.left - 10,
        );
        for (final (id, start) in [('deload', 38.0), ('w2', 10.0)]) {
          final line = tester.widget<Divider>(_inRow(id, find.byType(Divider)));
          expect((line.indent, line.endIndent), (start, 10.0), reason: id);
          final under = tester.getRect(_inRow(id, find.byType(Divider)));
          expect(under.left, column.left + 8);
          expect((under.top, under.height), (_fillRect(tester, id).bottom, 1));
        }

        await seated.openAllNotes(tester);
        expectSize('m1', 50, exactly: 65);
        expect(tester.getRect(_inRow('m1', find.text('Money'))).left, text);
        expect(tester.getRect(find.text('January')).left, text);
      });
    }

    for (final brightness in Brightness.values) {
      testWidgets('has the colours of the list, in ${brightness.name}', (
        tester,
      ) async {
        final seated = await pump(tester, brightness: brightness);
        final page = await seated.openFolder(tester, 'winter');
        final colors = Theme.of(page).colorScheme;
        for (final (finder, color) in [
          (find.text('Week 1'), colors.onSurface),
          (_inRow('week', find.text('1')), colors.onSurfaceVariant),
          (find.text('Warm-up'), colors.onSurface),
        ]) {
          expect(_color(tester, finder), color, reason: '$finder');
        }
        expect(_dateColor(tester, 'w1'), colors.onSurface);
        expect(
          tester
              .widget<Icon>(_inRow('week', find.byIcon(Icons.chevron_right)))
              .color,
          colors.onSurfaceVariant,
        );
        expect(_fill(tester, 'week'), Colors.transparent);
      });
    }

    testWidgets('has its label as a dot at the end, and as a stripe the row\'s '
        'corners clip and a ring is drawn over', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library.notes['w1'] = library.notes['w1']!
            .copyWith(label: ItemLabel.red),
      );
      await seated.openFolder(tester, 'winter');
      final fill = _fillRect(tester, 'w1');
      final dot = tester.getRect(_inRow('w1', find.byType(LabelDot)));
      expect((dot.right, dot.width), (fill.right - 10, 10));
      expect(dot.center.dy, closeTo(fill.center.dy, 0.5));

      LabelAppearance.style.value = LabelStyle.stripe;
      await settle(tester);
      expect(_inRow('w1', find.byType(LabelDot)), findsNothing);
      final surface = tester.widget<Material>(_surface('w1'));
      expect(surface.clipBehavior, Clip.antiAlias);
      expect(surface.borderRadius, BorderRadius.circular(8));

      await SeatedListHarness.openRowMenu(tester, _row('w1'));
      expect(_ringed(tester), ['w1']);
      final colorScheme = Theme.of(tester.element(_row('w1'))).colorScheme;
      expect(
        _row('w1'),
        paints
          ..rrect(color: AppColors.labelColor(ItemLabel.red, Brightness.light))
          // The stripe's own edge.
          ..drrect()
          ..drrect(color: colorScheme.primary),
      );
    });

    testWidgets('says in full what is cut in it, to a pointer that rests on '
        'the words', (tester) async {
      const title = 'Everything I want to remember about the last long run';
      const folder = 'Preparation for the spring half marathon and after';
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('long', folder, parentId: 'training')
          ..addFolder('deep', 'Week 1', parentId: 'long')
          ..addNote('cut', title, folderId: 'winter')
          ..addNote('below', 'Tempo', folderId: 'deep'),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      Future<void> expectSaid(String words, {required bool isCut}) async {
        await mouse.moveTo(tester.getCenter(find.text(words)));
        await settle(tester);
        await tester.pump(ShellMetrics.tooltipWait);
        await settle(tester);
        expect(
          find.text(words),
          isCut ? findsNWidgets(2) : findsOneWidget,
          reason: words,
        );
        await mouse.moveTo(Offset.zero);
        await settle(tester);
        expect(find.text(words), findsOneWidget);
      }

      await seated.openFolder(tester, 'training');
      await expectSaid(folder, isCut: true);
      await expectSaid('Winter block', isCut: false);
      await seated.openFolder(tester, 'winter');
      await expectSaid(title, isCut: true);
      await expectSaid('Warm-up', isCut: false);
      await seated.openAllNotes(tester);
      await expectSaid('Training › $folder › Week 1', isCut: true);
      await expectSaid('Tempo', isCut: false);
    });

    testWidgets('says nothing of what is cut to a pointer that drags over it, '
        'and takes a click under the words it says', (tester) async {
      const folder = 'Preparation for the spring half marathon and after';
      const title = 'Everything I want to remember about the last long run';
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('long', folder, parentId: 'training')
          ..addNote('cut', title, folderId: 'training'),
      );
      await seated.openFolder(tester, 'training');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      Future<void> restOn(String words) async {
        await mouse.moveTo(tester.getCenter(find.text(words).first));
        await settle(tester);
        await tester.pump(ShellMetrics.tooltipWait);
        await settle(tester);
      }

      await restOn(title);
      expect(find.text(title), findsNWidgets(2));
      await mouse.down(tester.getCenter(find.text(title).first));
      await mouse.up();
      await settle(tester);
      expect(_filled(tester), ['cut']);

      await _select(tester, 's45');
      await mouse.moveTo(tester.getCenter(find.text('Session 45')));
      await mouse.down(tester.getCenter(find.text('Session 45')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await restOn(folder);
      expect(_ringed(tester), ['long']);
      expect(find.text(folder), findsOneWidget);
      await mouse.moveTo(const Offset(900, 400));
      await mouse.up();
      await settle(tester);
    });

    for (final brightness in Brightness.values) {
      testWidgets('shows the partner\'s face on the open note as at rest, in '
          '${brightness.name}', (tester) async {
        useMacLayout(tester);
        final rings = RingedRows();
        addTearDown(rings.dispose);
        final note = NotesLibrary().notes['s45']!.copyWith(fromPartner: true);
        Future<Color?> discOf(FlatRow? flat) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: SeatedListHarness.themeOf(brightness),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: NoteRow(
                  metadata: note,
                  folderId: 'hers',
                  groupPosition: RowGroupPosition.single,
                  onReturn: () {},
                  partnerLook: const PartnerLook(partner: AppUser(uid: 'ana')),
                  flat: flat,
                ),
              ),
            ),
          );
          return tester
              .widget<CircleAvatar>(find.byType(CircleAvatar))
              .backgroundColor;
        }

        FlatRow flat({required bool isCurrent}) =>
            FlatRow(id: note.id, rings: rings, isCurrent: isCurrent);
        final atRest = await discOf(flat(isCurrent: false));
        final colors = Theme.of(
          tester.element(find.byType(NoteRow)),
        ).colorScheme;
        expect(atRest, colors.primaryContainer);
        expect(await discOf(null), atRest);
        final open = await discOf(flat(isCurrent: true));
        expect(open, colors.rowGroup);
        expect(open, isNot(colors.secondaryContainer));
      });
    }

    testWidgets('leaves the scrollbar the column\'s edge, and its ring the '
        'line beside it', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final list = find.byType(CustomScrollView);
      final thumb = tester
          .widgetList<CustomPaint>(
            find.descendant(of: list, matching: find.byType(CustomPaint)),
          )
          .map((paint) => paint.foregroundPainter)
          .whereType<ScrollbarPainter>()
          .single;
      expect((thumb.crossAxisMargin, thumb.thickness), (0, 7));
      expect(tester.getRect(list).right - _fillRect(tester, 's45').right, 8);
    });

    testWidgets('starts where the partner\'s line over it does', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..holdsShared = true
          ..addFolder('hers', 'Hers', fromPartner: true)
          ..addNote('h1', 'Her note', folderId: 'hers', fromPartner: true),
      );
      await seated.openFolder(tester, 'hers');
      await tester.pump(const Duration(seconds: 3));
      expect(
        tester
            .getRect(
              find.descendant(
                of: _id(SemanticsIds.browserPartnerLine),
                matching: find.byType(UserAvatar),
              ),
            )
            .left,
        tester.getRect(find.text('Her note')).left,
      );
    });
  });

  group('a state', () {
    for (final brightness in Brightness.values) {
      testWidgets('under the pointer is the theme\'s tint, and nothing over a '
          'fill, in ${brightness.name}', (tester) async {
        final seated = await pump(tester, brightness: brightness);
        final page = await seated.openFolder(tester, 'training');
        await tester.tap(_row('s45'));
        await settle(tester);
        final tint = Theme.of(page).hoverColor;
        expect(tint.a, closeTo(0.04, 0.001));

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        for (final (id, isTinted) in [
          ('s44', true),
          ('winter', true),
          ('s45', false),
        ]) {
          await mouse.moveTo(tester.getCenter(_row(id)));
          await settle(tester);
          final ink = Material.of(
            tester.element(_inRow(id, find.byType(InkWell))),
          );
          expect(
            ink,
            isTinted
                ? (paints..rect(color: tint))
                : isNot(paints..rect(color: tint)),
            reason: id,
          );
        }
      });

      testWidgets('that comes under a resting pointer has no shade over its '
          'fill, in ${brightness.name}', (tester) async {
        final seated = await pump(tester, brightness: brightness);
        await seated.openFolder(tester, 'training');
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        for (final id in ['s44', 'winter']) {
          await mouse.moveTo(tester.getCenter(_row(id)));
          await settle(tester);
          await SeatedListHarness.clickWith(
            tester,
            LogicalKeyboardKey.metaLeft,
            _row(id),
          );
          expect(_filled(tester), contains(id));
          expect(
            Material.of(tester.element(_inRow(id, find.byType(InkWell)))),
            isNot(
              paints..something((method, arguments) {
                if (method != #drawRect) return false;
                final color = (arguments[1] as Paint).color;
                return color.a > 0 &&
                    color.withValues(alpha: 0) == Colors.transparent;
              }),
            ),
            reason: id,
          );
        }
      });

      testWidgets('current is the open note\'s, filled between lines that are '
          'not painted and move nothing, in ${brightness.name}', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final seated = await pump(tester, brightness: brightness);
        final page = await seated.openFolder(tester, 'training');
        final colors = Theme.of(page).colorScheme;
        final before = _rowRects(tester);
        await _click(tester, 's44');

        expect(_filled(tester), ['s44']);
        expect(_fill(tester, 's44'), colors.secondaryContainer);
        expect(
          _color(tester, _inRow('s44', find.text('Session 44'))),
          colors.onSecondaryContainer,
        );
        expect(_dateColor(tester, 's44'), colors.onSecondaryContainer);
        expect(
          _secondLine(tester, 's44').style!.color,
          colors.onSurfaceVariant,
        );
        expect(_hiddenLines(tester), ['s45', 's44']);
        expect(_rowRects(tester), before);
        for (final (id, isSelected) in [('s44', true), ('s45', false)]) {
          expect(
            tester.getSemantics(_row(id)),
            isSemantics(
              isButton: true,
              hasSelectedState: true,
              isSelected: isSelected,
              hasTapAction: true,
            ),
            reason: id,
          );
        }
        semantics.dispose();
      });

      testWidgets('selected has the fill to itself and no glyph of its own, '
          'and nothing in it moves, in ${brightness.name}', (tester) async {
        final seated = await pump(
          tester,
          brightness: brightness,
          library: (library) {
            library.notes['s44'] = library.notes['s44']!.copyWith(
              label: ItemLabel.red,
            );
            library.sortByHand('training');
          },
        );
        final page = await seated.openFolder(tester, 'training');
        final colors = Theme.of(page).colorScheme;
        await _click(tester, 's45');
        List<Rect> places() => [
          tester.getRect(_inRow('winter', find.text('2'))),
          tester.getRect(_inRow('s44', find.byType(LabelDot))),
          for (final id in ['winter', 's45', 's44'])
            tester.getRect(_inRow(id, find.byIcon(Icons.drag_handle))),
        ];
        final before = places();
        await _select(tester, 's44');
        await _click(tester, 'winter');

        expect(_filled(tester), ['winter', 's44']);
        expect(_fill(tester, 'winter'), colors.secondaryContainer);
        for (final name in ['Winter block', 'Session 44']) {
          expect(
            _color(tester, find.text(name)),
            colors.onSecondaryContainer,
            reason: name,
          );
        }
        expect(
          _color(tester, _inRow('s45', find.text('Session 45'))),
          colors.onSurface,
        );
        expect(find.byIcon(Icons.check_circle), findsNothing);
        expect(
          tester
              .widget<Icon>(
                _inRow('winter', find.byIcon(Icons.folder_outlined)),
              )
              .color,
          colors.primary,
        );
        expect(places(), before);
        expect(
          _inRow('winter', find.byIcon(Icons.chevron_right)),
          findsNothing,
        );

        for (final id in ['winter', 's45', 's44']) {
          final glyph = _inRow(id, find.byIcon(Icons.drag_handle));
          final icon = tester.widget<Icon>(glyph);
          expect((icon.size, icon.color), (18.0, colors.onSurfaceVariant));
          final slot = tester.getRect(
            find.ancestor(of: glyph, matching: find.byType(ColoredBox)).first,
          );
          expect(slot.size, const Size.square(28));
          expect(_fillRect(tester, id).right - slot.right, 2, reason: id);
        }
      });

      testWidgets('of a drop is the ring and the fill, while it is over the '
          'folder, in ${brightness.name}', (tester) async {
        final seated = await pump(
          tester,
          brightness: brightness,
          library: (library) => library
            ..addFolder('autumn', 'Autumn block', parentId: 'training')
            ..addFolder('yoga', 'Yoga', parentId: 'training'),
        );
        final page = await seated.openFolder(tester, 'training');
        final colors = Theme.of(page).colorScheme;
        await _select(tester, 's45');
        final before = _rowRects(tester);
        final drag = await tester.startGesture(
          tester.getCenter(find.text('Session 45')),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        final folder = tester.getCenter(_row('winter'));
        await drag.moveTo(folder);
        await settle(tester);

        expect(
          tester.getRect(find.byType(DragFeedbackChip)).topLeft,
          folder + const Offset(12, 8),
        );
        expect(_ringed(tester), ['winter']);
        expect(_fill(tester, 'winter'), colors.secondaryContainer);
        expect(
          _color(tester, find.text('Winter block')),
          colors.onSecondaryContainer,
        );
        expect(_hiddenLines(tester).take(2), ['autumn', 'winter']);
        expect(_rowRects(tester), before);

        await drag.moveTo(const Offset(900, 400));
        await settle(tester);
        expect(_ringed(tester), isEmpty);
        expect(_filled(tester), ['s45']);
        expect(_hiddenLines(tester), ['s45']);
        await drag.up();
        await settle(tester);
      });

      testWidgets('of a drop goes with the drag, though its folder has left '
          'under it, in ${brightness.name}', (tester) async {
        final seated = await pump(
          tester,
          brightness: brightness,
          library: (library) => library
            ..addFolder('autumn', 'Autumn block', parentId: 'training')
            ..addFolder('yoga', 'Yoga', parentId: 'training'),
        );
        await seated.openFolder(tester, 'training');
        await _select(tester, 's45');
        final drag = await tester.startGesture(
          tester.getCenter(find.text('Session 45')),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        await drag.moveTo(tester.getCenter(_row('winter')));
        await settle(tester);
        expect(_ringed(tester), ['winter']);

        final winter = seated.library.folders['winter']!;
        seated.library.partnerTakesBack('winter');
        await settle(tester);
        await drag.moveTo(const Offset(900, 400));
        await settle(tester);
        await drag.up();
        await settle(tester);
        seated.library.folders['winter'] = winter;
        seated.library.renameFolder('winter', winter.name);
        await settle(tester);
        expect(_folders(tester), ['autumn', 'winter', 'yoga']);
        expect(_hiddenLines(tester), ['s45']);
      });

      testWidgets(
        'of a drop is no more, once the whole list has left under the '
        'drag, in ${brightness.name}',
        (tester) async {
          final seated = await pump(tester, brightness: brightness);
          await seated.openFolder(tester, 'training');
          await _select(tester, 's45');
          final drag = await tester.startGesture(
            tester.getCenter(find.text('Session 45')),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump(
            kLongPressTimeout + const Duration(milliseconds: 50),
          );
          await drag.moveTo(tester.getCenter(_row('winter')));
          await settle(tester);
          expect(_ringed(tester), ['winter']);

          seated.library.partnerTakesBack('training');
          await settle(tester);
          expect(_row('winter'), findsNothing);
          await drag.up();
          await settle(tester);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('of the keys is the ring alone, between lines that are not '
          'painted, in ${brightness.name}', (tester) async {
        final seated = await pump(tester, brightness: brightness);
        final page = await seated.openFolder(tester, 'training');
        final before = _rowRects(tester);
        Future<void> down() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await settle(tester);
        }

        await down();
        await down();
        await down();
        expect(_ringed(tester), ['s44']);
        expect(_filled(tester), isEmpty);
        expect(_hiddenLines(tester), ['s45', 's44']);
        expect(_rowRects(tester), before);
        expect(
          Material.of(tester.element(_inRow('s44', find.byType(InkWell)))),
          isNot(paints..rect(color: Theme.of(page).focusColor)),
        );

        await down();
        expect(_ringed(tester), ['s43']);
        expect(_hiddenLines(tester), ['s44', 's43']);

        seated.library.removeNote('s43');
        await settle(tester);
        expect(_ringed(tester), ['s42']);
        expect(_hiddenLines(tester), ['s44', 's42']);

        FocusManager.instance.primaryFocus!.unfocus();
        await settle(tester);
        expect(_ringed(tester), isEmpty);
        expect(_hiddenLines(tester), isEmpty);
      });
    }
  });

  group('the open note', () {
    for (final (place, open) in _places) {
      testWidgets('is marked while a page lies on it, until another opens or '
          'it is gone, in $place', (tester) async {
        final seated = await pump(tester);
        await open(seated, tester);
        expect(_filled(tester), isEmpty);
        await _click(tester, 's43');
        expect(_filled(tester), ['s43']);

        final row = tester.widget(_noteRow('s43'));
        seated.shell.cover(const StubPage('chart'), from: ShellColumn.detail);
        await settle(tester);
        expect(find.text('page chart'), findsOneWidget);
        expect(_filled(tester), ['s43']);
        expect(
          tester.widget(_noteRow('s43')),
          same(row),
          reason: 'a move elsewhere in the shell builds no list',
        );
        await _goBack(tester);

        await _click(tester, 's44');
        expect(_filled(tester), ['s44']);

        seated.library.removeNote('s44');
        await settle(tester);
        expect(_row('s44'), findsNothing);
        expect(_filled(tester), isEmpty);
      });

      testWidgets('has no mark once none is left beside $place', (
        tester,
      ) async {
        final seated = await pump(tester);
        await open(seated, tester);
        await _openStub(tester, seated, 's43');
        expect(_filled(tester), ['s43']);
        await _closeStub(tester);
        expect(seated.controller.stackOf(ShellColumn.detail), isEmpty);
        expect(_filled(tester), isEmpty);
      });
    }

    testWidgets('is told of only as it changes', (tester) async {
      final seated = await pump(tester);
      final openNote = OpenNote(seated.controller);
      addTearDown(openNote.dispose);
      final told = <String?>[];
      openNote.addListener(() => told.add(openNote.id));

      await seated.openFolder(tester, 'winter');
      await _click(tester, 'week');
      await _click(tester, 'd1');
      seated.shell.cover(const StubPage('chart'), from: ShellColumn.detail);
      await settle(tester);
      seated.shell.cover(const StubPage('over'), from: ShellColumn.list);
      await settle(tester);
      expect(told, ['d1']);
    });

    testWidgets('over the whole window marks nothing and holds nothing', (
      tester,
    ) async {
      final seated = await pump(tester, seatsNotes: false);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's43');
      seated.library.saveNote('s43');
      await settle(tester);
      seated.shell.navigator.pop();
      await settle(tester);
      expect(_filled(tester), isEmpty);
      expect(_notes(tester).take(3), ['s43', 's45', 's44']);
    });
  });

  group('the order beside an open note', () {
    for (final (place, open) in _places) {
      testWidgets('is held through a save, whose text and date the row shows, '
          'in $place', (tester) async {
        final seated = await pump(tester);
        await open(seated, tester);
        await _click(tester, 's43');
        final before = _notes(tester);
        final date = _date(tester, 's43');

        for (final text in ['one', 'two']) {
          seated.library.saveNote('s43', title: 'Now $text', preview: text);
          await settle(tester);
          expect(_notes(tester), before);
          expect(_inRow('s43', find.text('Now $text')), findsOneWidget);
          expect(
            _secondLine(tester, 's43').textSpan!.toPlainText(),
            endsWith(' · $text'),
          );
        }
        expect(_date(tester, 's43'), isNot(date));
        expect(_filled(tester), ['s43']);
      });

      testWidgets('lets a deleted note go and a new one in where it is read, '
          'in $place', (tester) async {
        final seated = await pump(tester);
        await open(seated, tester);
        await _click(tester, 's43');
        seated.library.saveNote('s43');
        await settle(tester);

        seated.library.removeNote('s44');
        await settle(tester);
        expect(_notes(tester).take(3), ['s45', 's43', 's42']);

        await seated.library.noteStorage.createNote(
          folderId: 'training',
          title: 'x',
          content: '',
        );
        seated.library.saveNote('x');
        await settle(tester);
        expect(_notes(tester).take(4), ['x', 's45', 's43', 's42']);
      });

      testWidgets('has the next page after it, in $place', (tester) async {
        final seated = await pump(tester);
        await open(seated, tester);
        await _click(tester, 's43');
        seated.library.saveNote('s43');
        await settle(tester);
        for (var i = 0; i < 8; i++) {
          await _wheel(tester, 600);
        }
        for (var i = 0; i < 8; i++) {
          await _wheel(tester, -600);
        }
        expect(_notes(tester).take(4), ['s45', 's44', 's43', 's42']);
        expect(seated.library.noteReads.last.page, greaterThan(1));
        await _wheel(tester, 1100);
        final shown = _notes(tester);
        expect(shown, contains('s25'));
        expect(shown, contains('s26'));
        expect(shown.indexOf('s25'), shown.indexOf('s26') + 1);
      });

      testWidgets('is given up by Refresh, once, in $place', (tester) async {
        final seated = await pump(tester);
        await open(seated, tester);
        await _click(tester, 's43');
        seated.library.saveNote('s43');
        await settle(tester);
        await _refresh(tester);
        expect(_notes(tester).take(3), ['s43', 's45', 's44']);

        seated.library.saveNote('s44');
        await settle(tester);
        expect(_notes(tester).take(3), ['s43', 's45', 's44']);
      });

      testWidgets('is given up as another note opens or none is left, with the '
          'list where it was, in $place', (tester) async {
        final seated = await pump(tester);
        await open(seated, tester);
        await _wheel(tester, 100);
        final offset = _offset(tester);
        expect(offset, 100);
        await _click(tester, 's41');
        seated.library.saveNote('s41');
        await settle(tester);
        expect(_notes(tester), containsAllInOrder(['s42', 's41', 's40']));

        await _click(tester, 's42');
        expect(_notes(tester), containsAllInOrder(['s41', 's45', 's44']));
        expect(_notes(tester), containsAllInOrder(['s43', 's42', 's40']));
        expect(_offset(tester), offset);

        // The last save of the note that left can come after it.
        seated.library.saveNote('s42');
        await settle(tester);
        await _openStub(tester, seated, 's40');
        seated.library.saveNote('s42');
        await settle(tester);
        expect(_notes(tester).first, 's42');

        seated.library.saveNote('s40');
        await settle(tester);
        expect(_notes(tester).first, 's42');
        await _closeStub(tester);
        expect(_notes(tester).first, 's40');
        expect(_offset(tester), offset);
      });
    }

    testWidgets('is given up for another sort', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      seated.library.saveNote('s44');
      await settle(tester);
      expect(_notes(tester).first, 's45');
      await _sortNotes(tester, SemanticsIds.browserSortNoteTitleAsc);
      expect(_notes(tester).take(3), ['s1', 's10', 's11']);

      seated.library.saveNote('s10', title: 'A');
      await settle(tester);
      expect(_notes(tester).take(3), ['s1', 's10', 's11']);
    });

    testWidgets('is given up for another sort, though a save is still being '
        'read in the one before it', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      final save = seated.library.notesGate = Completer<void>();
      seated.library.saveNote('s44');
      await settle(tester);
      final sort = seated.library.notesGate = Completer<void>();
      await _sortNotes(tester, SemanticsIds.browserSortNoteTitleAsc);
      save.complete();
      await settle(tester);
      expect(_notes(tester), isEmpty);
      sort.complete();
      await settle(tester);
      expect(_notes(tester).take(3), ['s1', 's10', 's11']);
    });

    for (final (way, step) in [('up', 1024), ('down', -1024)]) {
      testWidgets('is never held where the person made it by hand, counted '
          '$way: another device\'s drag is seen, and the next one here leaves '
          'it', (tester) async {
        final seated = await pump(
          tester,
          library: (library) {
            library.addFolder('autumn', 'Autumn', parentId: 'training');
            library.sortByHand('training', step: step);
          },
        );
        await seated.openFolder(tester, 'training');
        await _click(tester, 's44');
        expect(_folders(tester), ['autumn', 'winter']);
        expect(_notes(tester).take(4), ['s45', 's44', 's43', 's42']);

        seated.library
          ..placeNote('s41', -5 * step)
          ..placeFolder('winter', -5 * step);
        await settle(tester);
        expect(_folders(tester), ['winter', 'autumn']);
        expect(_notes(tester).take(4), ['s41', 's45', 's44', 's43']);

        await _select(tester, 's45');
        await _dragHandleOf(tester, 's45');
        expect(_notes(tester).take(4), ['s41', 's44', 's43', 's45']);
        expect(seated.library.reorders.moved, [
          {'s45'},
        ]);
      });
    }

    testWidgets('is a drag\'s from then on', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library.sortByHand('training'),
      );
      await seated.openFolder(tester, 'training');
      await _click(tester, 's44');
      seated.library.saveNote('s44');
      await settle(tester);
      await _select(tester, 's45');
      await _dragHandleOf(tester, 's45');
      const dragged = ['s44', 's43', 's45', 's42'];
      expect(_notes(tester).take(4), dragged);
      expect(seated.library.reorders.written.single.take(4), dragged);

      seated.library.saveNote('s42');
      seated.library.saveNote('s44', title: 'Later');
      await settle(tester);
      expect(_notes(tester).take(4), dragged);
      expect(find.text('Later'), findsOneWidget);
    });

    testWidgets('goes back to the stored one where a drag is not written', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.sortByHand('training'),
      );
      await seated.openFolder(tester, 'training');
      await _click(tester, 's44');
      seated.library.saveNote('s44');
      await settle(tester);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
      await _select(tester, 's45');
      final gate = seated.library.reorders.gate = Completer<void>();
      await _dragHandleOf(tester, 's45');
      expect(_notes(tester).take(3), ['s44', 's43', 's45']);
      gate.completeError(StateError('not written'));
      await settle(tester);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
    });

    testWidgets('is the folders\' too', (tester) async {
      final seated = await pump(
        tester,
        library: (library) =>
            library.addFolder('autumn', 'Autumn', parentId: 'training'),
      );
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      seated.library.renameFolder('autumn', 'Zones');
      await settle(tester);
      expect(_folders(tester), ['autumn', 'winter']);
      expect(find.text('Zones'), findsOneWidget);
      await _click(tester, 's44');
      expect(_folders(tester), ['winter', 'autumn']);
    });

    testWidgets('of the notes outlasts a drag of a folder, and is given up '
        'after it as before', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('autumn', 'Autumn', parentId: 'training')
          ..sortByHand('training', notesToo: false),
      );
      await seated.openFolder(tester, 'training');
      await _openStub(tester, seated, 's44');
      seated.library.saveNote('s44');
      await settle(tester);
      await _select(tester, 'autumn');
      await _dragHandleOf(tester, 'autumn');
      expect(_folders(tester), ['winter', 'autumn']);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);

      // Another device puts it back.
      final winter = seated.library.folders['winter']!.position;
      seated.library.placeFolder('autumn', winter - 1);
      await settle(tester);
      expect(_folders(tester), ['autumn', 'winter']);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await _closeStub(tester);
      expect(_notes(tester).take(3), ['s44', 's45', 's43']);
    });

    testWidgets('keeps the open note in the list where its sort puts it past '
        'the rows that are loaded', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await _sortNotes(tester, SemanticsIds.browserSortNoteUpdatedAsc);
      expect(_notes(tester).take(3), ['s1', 's2', 's3']);
      await _click(tester, 's2');
      for (final title in ['First', 'Second']) {
        seated.library.saveNote('s2', title: title);
        await settle(tester);
        expect(_notes(tester).take(3), ['s1', 's2', 's3']);
        expect(find.widgetWithText(NoteRow, title), findsOneWidget);
      }
      await _click(tester, 's3');
      expect(_notes(tester).take(3), ['s1', 's3', 's4']);
    });

    testWidgets('keeps a drag too, and the next one on it, while it is '
        'written', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library.sortByHand('training'),
      );
      await seated.openFolder(tester, 'training');
      await _click(tester, 's44');
      await _select(tester, 's45');
      final gate = seated.library.reorders.gate = Completer<void>();
      await _dragHandleOf(tester, 's45');
      expect(_notes(tester).take(4), ['s44', 's43', 's45', 's42']);
      seated.library.saveNote('s44');
      await settle(tester);
      expect(_notes(tester).take(4), ['s44', 's43', 's45', 's42']);
      await _dragHandleOf(tester, 's45');
      const dragged = ['s44', 's43', 's42', 's41', 's45', 's40'];
      expect(_notes(tester).take(6), dragged);

      gate.complete();
      await settle(tester);
      expect(_notes(tester).take(6), dragged);
      expect(seated.library.reorders.written.last.take(6), dragged);
    });
  });

  group('the order made by hand', () {
    testWidgets('is a choice of both sort sheets, which shows the one that is '
        'stored, writes no position and gives its rows the handle', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('autumn', 'Autumn', parentId: 'training')
          // Made earlier and left since, for the orders both begin with.
          ..sortByHand(
            'training',
            step: -1024,
            foldersToo: false,
            notesToo: false,
          ),
      );
      await seated.openFolder(tester, 'training');
      expect(_folders(tester), ['autumn', 'winter']);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);

      await _sortNotes(tester, SemanticsIds.browserSortNoteCustom);
      expect(_notes(tester).take(3), ['s1', 's2', 's3']);
      expect(_folders(tester), ['autumn', 'winter']);
      await _sortFolders(tester, SemanticsIds.browserSortFolderCustom);
      expect(_folders(tester), ['winter', 'autumn']);
      expect(seated.library.reorders.written, isEmpty);
      final folder = seated.library.folders['training']!;
      expect(folder.noteSortOrder, NotesSortOrder.positionAsc.name);
      expect(folder.subfolderSortOrder, FoldersSortOrder.positionAsc.name);

      await _select(tester, 's1');
      await _dragHandleOf(tester, 's1');
      expect(_notes(tester).take(4), ['s2', 's3', 's1', 's4']);
      expect(seated.library.reorders.moved, [
        {'s1'},
      ]);
    });

    testWidgets('is the checked choice while it is in use, and chosen again it '
        'keeps the way it counts', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('autumn', 'Autumn', parentId: 'training')
          ..sortByHand('training', step: -1024),
      );
      await seated.openFolder(tester, 'training');
      for (final (sort, choice, other) in [
        (
          _sortNotes,
          SemanticsIds.browserSortNoteCustom,
          SemanticsIds.browserSortNoteLabel,
        ),
        (
          _sortFolders,
          SemanticsIds.browserSortFolderCustom,
          SemanticsIds.browserSortFolderLabel,
        ),
      ]) {
        await sort(tester, null);
        Finder check(String id) =>
            find.descendant(of: _id(id), matching: find.byIcon(Icons.check));
        expect(check(choice), findsOneWidget);
        expect(check(other), findsNothing);
        await tester.tap(_id(choice));
        await settle(tester);
        expect(_id(choice), findsNothing);
      }
      expect(_folders(tester), ['autumn', 'winter']);
      expect(_notes(tester).take(3), ['s45', 's44', 's43']);
      final folder = seated.library.folders['training']!;
      expect(folder.noteSortOrder, NotesSortOrder.positionDesc.name);
      expect(folder.subfolderSortOrder, FoldersSortOrder.positionDesc.name);
    });

    testWidgets('is reached in the smallest window at 2.0, in German', (
      tester,
    ) async {
      final errors = await layoutErrorsDuring(() async {
        final seated = await pump(
          tester,
          surface: const Size(700, 480),
          locale: const Locale('de'),
          textScale: 2,
        );
        await seated.openFolder(tester, 'training');
        await _sortNotes(tester, null);
        final choice = _id(SemanticsIds.browserSortNoteCustom);
        await tester.ensureVisible(choice);
        await settle(tester);
        expect(choice.hitTestable(), findsOneWidget);
      });
      expect(errors, isEmpty);
    });
  });

  for (final locale in ['en', 'de', 'ro']) {
    testWidgets('no row breaks its line at 2.0, in $locale', (tester) async {
      final errors = await layoutErrorsDuring(() async {
        final seated = await pump(
          tester,
          surface: const Size(700, 480),
          locale: Locale(locale),
          textScale: 2,
          library: (library) {
            library.addFolder(
              'long',
              'Preparation for the spring half marathon and what comes after',
              parentId: 'training',
            );
            library.notes['s45'] = library.notes['s45']!.copyWith(
              title: 'Everything I want to remember about the last long run',
              label: ItemLabel.yellow,
            );
          },
        );
        await seated.openRoot(tester);
        await seated.openAllNotes(tester);
        await seated.openRecent(tester);
        await seated.openFolder(tester, 'training');
        await _select(tester, 'long');
        await tester.scrollUntilVisible(
          _row('s45'),
          60,
          scrollable: find.descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          ),
        );
        await _click(tester, 's45');
        expect(_filled(tester), contains('s45'));
      });
      expect(errors, isEmpty);
    });
  }
}

/// The two pages whose notes stand in the order of their last save.
final List<
  (String, Future<void> Function(SeatedListHarness seated, WidgetTester tester))
>
_places = [
  ('a folder', (seated, tester) async => seated.openFolder(tester, 'training')),
  (
    'All notes',
    (seated, tester) async {
      seated.library.notes.removeWhere((id, _) => !id.startsWith('s'));
      await seated.openAllNotes(tester);
    },
  ),
];

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

Finder _row(String id) => _id(SemanticsIds.browserRow(id));

Finder _inRow(String id, Finder of) =>
    find.descendant(of: _row(id), matching: of);

Finder _noteRow(String id) => find.byWidgetPredicate(
  (widget) => widget is NoteRow && widget.metadata.id == id,
);

/// What a row's fill is painted by.
Finder _surface(String id) => _inRow(id, find.byType(Material)).first;

Color? _fill(WidgetTester tester, String id) =>
    tester.widget<Material>(_surface(id)).color;

Rect _fillRect(WidgetTester tester, String id) => tester.getRect(_surface(id));

/// The rows of the list, first to last.
List<String> _rows(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    shell.flat!.id,
];

List<String> _notes(WidgetTester tester) => [
  // Those above the window too, for as long as they are built.
  for (final row in tester.widgetList<NoteRow>(
    find.byType(NoteRow, skipOffstage: false),
  ))
    row.metadata.id,
];

List<String> _folders(WidgetTester tester) => [
  for (final row in tester.widgetList<FolderRow>(find.byType(FolderRow)))
    row.folder.id,
];

List<Rect> _rowRects(WidgetTester tester) => [
  for (final id in _rows(tester)) tester.getRect(_row(id)),
];

List<String> _filled(WidgetTester tester) => [
  for (final id in _rows(tester))
    if (_fill(tester, id) != Colors.transparent) id,
];

/// The rows that wear a ring, the keys' or a drop's.
List<String> _ringed(WidgetTester tester) => [
  for (final id in _rows(tester))
    if (_inRow(
      id,
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.position == DecorationPosition.foreground &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).border ==
                Border.all(
                  color: Theme.of(tester.element(_row(id))).colorScheme.primary,
                  width: ShellMetrics.focusRingWidth,
                ) &&
            (widget.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(ShellMetrics.listRowRadius),
      ),
    ).evaluate().isNotEmpty)
      id,
];

/// The rows whose line under them is there and not painted.
List<String> _hiddenLines(WidgetTester tester) => [
  for (final id in _rows(tester))
    if (_inRow(id, find.byType(Divider)) case final line
        when line.evaluate().isNotEmpty)
      if (tester.widget<Divider>(line).color == Colors.transparent) id,
];

Color? _color(WidgetTester tester, Finder text) =>
    tester.widget<Text>(text).style?.color;

Text _secondLine(WidgetTester tester, String id) => tester
    .widgetList<Text>(_inRow(id, find.byType(Text)))
    .firstWhere((text) => text.textSpan != null);

TextSpan _dateSpan(WidgetTester tester, String id) =>
    (_secondLine(tester, id).textSpan! as TextSpan).children!.first as TextSpan;

Color? _dateColor(WidgetTester tester, String id) =>
    _dateSpan(tester, id).style?.color;

String _date(WidgetTester tester, String id) => _dateSpan(tester, id).text!;

double _offset(WidgetTester tester) => tester
    .widget<CustomScrollView>(find.byType(CustomScrollView))
    .controller!
    .offset;

Future<void> _click(WidgetTester tester, String id) async {
  await tester.tap(_row(id), kind: PointerDeviceKind.mouse);
  await SeatedListHarness.settle(tester);
}

/// Opens the note [id] beside the list as a page that leaves when it is asked
/// to: the editor's own waits for a save that no suite of the lists serves.
Future<void> _openStub(
  WidgetTester tester,
  SeatedListHarness seated,
  String id,
) async {
  unawaited(
    seated.shell.open(
      SeatedListHarness.notePlace(id, folderId: 'training'),
      page: const StubPage('note'),
    ),
  );
  await SeatedListHarness.settle(tester);
}

/// Has it take itself away, as the only page of its column does.
Future<void> _closeStub(WidgetTester tester) async {
  AppNavigator.pop(tester.element(find.text('page note')));
  await SeatedListHarness.settle(tester);
}

/// Starts a selection with the row [id].
Future<void> _select(WidgetTester tester, String id) =>
    SeatedListHarness.selectRow(tester, _row(id));

/// Drags the selected row [id] down past two others.
Future<void> _dragHandleOf(WidgetTester tester, String id) async {
  final drag = await tester.startGesture(
    tester.getCenter(_inRow(id, find.byIcon(Icons.drag_handle))),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 6; i++) {
    await drag.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await drag.up();
  await SeatedListHarness.settle(tester);
}

Future<void> _refresh(WidgetTester tester) async {
  // The first: the open note has one of its own.
  await tester.tap(
    find
        .descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.more_vert),
        )
        .first,
  );
  await SeatedListHarness.settle(tester);
  await tester.tap(_id(SemanticsIds.listMenuRefresh));
  await SeatedListHarness.settle(tester);
}

Future<void> _sortNotes(WidgetTester tester, String? order) =>
    _sort(tester, SemanticsIds.browserSortOpenNotes, order);

Future<void> _sortFolders(WidgetTester tester, String? order) =>
    _sort(tester, SemanticsIds.browserSortOpenFolders, order);

/// Opens the sort sheet behind [sheet] by the list's More, and picks [order]
/// there; null leaves the sheet open.
Future<void> _sort(WidgetTester tester, String sheet, String? order) async {
  await tester.tap(find.byType(FolderOverflowMenu));
  await SeatedListHarness.settle(tester);
  for (final id in [SemanticsIds.folderMenuSort, sheet, ?order]) {
    await tester.tap(_id(id));
    await SeatedListHarness.settle(tester);
  }
}

Future<void> _wheel(WidgetTester tester, double by) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: tester.getCenter(find.byType(CustomScrollView)),
      scrollDelta: Offset(0, by),
    ),
  );
  await SeatedListHarness.settle(tester);
}

Future<void> _goBack(WidgetTester tester) async {
  await AppNavigator.goBack();
  await SeatedListHarness.settle(tester);
}
