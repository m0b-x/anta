import 'dart:async';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/label_appearance.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/open_note.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/label_style.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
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
      theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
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
        'corners clip', (tester) async {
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

      testWidgets('selected has the fill to itself, no glyph of its own and '
          'the handle, in ${brightness.name}', (tester) async {
        final seated = await pump(
          tester,
          brightness: brightness,
          library: (library) => library.notes['s44'] = library.notes['s44']!
              .copyWith(label: ItemLabel.red),
        );
        final page = await seated.openFolder(tester, 'training');
        final colors = Theme.of(page).colorScheme;
        await _click(tester, 's45');
        final count = tester.getRect(_inRow('winter', find.text('2')));
        final dot = tester.getRect(_inRow('s44', find.byType(LabelDot)));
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
        expect(tester.getRect(_inRow('winter', find.text('2'))), count);
        expect(
          _inRow('winter', find.byIcon(Icons.chevron_right)),
          findsNothing,
        );
        expect(
          tester.getRect(_inRow('s44', find.byType(LabelDot))),
          dot.translate(-22, 0),
        );

        expect(find.byIcon(Icons.drag_handle), findsNWidgets(2));
        for (final id in ['winter', 's44']) {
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
        await drag.moveTo(tester.getCenter(_row('winter')));
        await settle(tester);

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

      testWidgets('of the keys is the ring alone, between lines that are not '
          'painted, in ${brightness.name}', (tester) async {
        final strategy = FocusManager.instance.highlightStrategy;
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
        final seated = await pump(tester, brightness: brightness);
        final page = await seated.openFolder(tester, 'training');
        final before = _rowRects(tester);
        void focus(String id) => Focus.of(
          tester.element(_inRow(id, find.byType(Text)).first),
        ).requestFocus();

        focus('s44');
        await settle(tester);
        expect(_ringed(tester), ['s44']);
        expect(_filled(tester), isEmpty);
        expect(_hiddenLines(tester), ['s45', 's44']);
        expect(_rowRects(tester), before);
        expect(
          Material.of(tester.element(_inRow('s44', find.byType(InkWell)))),
          isNot(paints..rect(color: Theme.of(page).focusColor)),
        );

        focus('s43');
        await settle(tester);
        expect(_ringed(tester), ['s43']);
        expect(_hiddenLines(tester), ['s44', 's43']);

        // The keys go back to the one that had them before.
        seated.library.removeNote('s43');
        await settle(tester);
        expect(_ringed(tester), ['s44']);
        expect(_hiddenLines(tester), ['s45', 's44']);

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

    testWidgets('is a drag\'s from then on', (tester) async {
      final seated = await pump(tester);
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
      final seated = await pump(tester);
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
      expect(_notes(tester).take(3), ['s44', 's45', 's43']);
    });

    testWidgets('is the folders\' too', (tester) async {
      final seated = await pump(
        tester,
        library: (library) =>
            library.addFolder('autumn', 'Autumn', parentId: 'training'),
      );
      List<String> folders() => [
        for (final row in tester.widgetList<FolderRow>(find.byType(FolderRow)))
          row.folder.name,
      ];
      await seated.openFolder(tester, 'training');
      await _click(tester, 's45');
      seated.library.renameFolder('autumn', 'Zones');
      await settle(tester);
      expect(folders(), ['Zones', 'Winter block']);
      await _click(tester, 's44');
      expect(folders(), ['Winter block', 'Zones']);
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
        expect(find.text(title), findsOneWidget);
      }
      await _click(tester, 's3');
      expect(_notes(tester).take(3), ['s1', 's3', 's4']);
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
        await tester.scrollUntilVisible(_row('s45'), 60);
        await _click(tester, 's45');
        expect(_filled(tester), contains('s45'));
      });
      // The phone's bar of a selection, until the list has the Mac's.
      expect(
        errors
            .map((error) => '$error')
            .where((error) => !error.contains('selection_action_bar.dart')),
        isEmpty,
      );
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
Future<void> _select(WidgetTester tester, String id) async {
  await tester.longPress(_row(id));
  await SeatedListHarness.settle(tester);
  final select = _id(SemanticsIds.rowActionSelect);
  await tester.ensureVisible(select);
  await tester.tap(select);
  await SeatedListHarness.settle(tester);
}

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

Future<void> _sortNotes(WidgetTester tester, String order) async {
  await tester.tap(find.byType(FolderOverflowMenu));
  await SeatedListHarness.settle(tester);
  for (final id in [
    SemanticsIds.folderMenuSort,
    SemanticsIds.browserSortOpenNotes,
    order,
  ]) {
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
