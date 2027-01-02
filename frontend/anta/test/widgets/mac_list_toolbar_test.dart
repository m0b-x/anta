import 'dart:async';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/pages/search_results_page.dart';
import 'package:anta/services/move_history_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/list_column_body.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/toolbar_title.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';
import 'support/shell_harness.dart';
import 'support/text_cuts.dart';

/// The notes lists' toolbar in the Mac's list column, and what stands under it
/// (§1, §2, §7 and §8 of `docs/macos-notes-spec.md`), in the app's own font.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;
  const wide = Size(1280, 800);
  const small = Size(700, 480);

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    Size surface = wide,
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    void Function(NotesLibrary library)? library,
  }) async {
    // What the window's own buttons take.
    final inset = ValueNotifier(79.0);
    addTearDown(inset.dispose);
    final seated = SeatedListHarness();
    library?.call(seated.library);
    await seated.pump(
      tester,
      surface: surface,
      locale: locale,
      textScale: textScale,
      brightness: brightness,
      leadingInset: inset,
    );
    return seated;
  }

  group('the buttons', () {
    /// The tooltips of the bar's buttons in order, one that is disabled in
    /// brackets.
    List<String> buttons(WidgetTester tester) => [
      for (final button in tester.widgetList<IconButton>(
        find.descendant(of: _bar, matching: find.byType(IconButton)),
      ))
        button.onPressed == null ? '(${button.tooltip})' : button.tooltip!,
    ];
    final more = l10n.options;

    testWidgets('of each place', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('hers', 'Hers', fromPartner: true)
          ..addNote('h1', 'Her note', folderId: 'hers'),
      );
      await seated.openRoot(tester);
      expect(buttons(tester), [
        l10n.newFolder,
        '(${l10n.toolbarNewNote})',
        more,
      ]);
      await seated.openFolder(tester, 'training');
      expect(buttons(tester), [l10n.newFolder, l10n.toolbarNewNote, more]);
      for (final open in [seated.openAllNotes, seated.openRecent]) {
        await open(tester);
        expect(buttons(tester), [more]);
        expect(_id(SemanticsIds.allNotesMore), findsOneWidget);
      }

      await seated.openFolder(tester, 'hers');
      await tester.pump(const Duration(seconds: 3));
      expect(buttons(tester), [
        '(${l10n.newFolder})',
        '(${l10n.toolbarNewNote})',
        more,
      ]);
      final line = tester.getRect(_id(SemanticsIds.browserPartnerLine));
      expect(line.top, greaterThanOrEqualTo(tester.getRect(_bar).bottom));
      expect(
        tester.getRect(find.byType(NoteRow)).top,
        greaterThanOrEqualTo(line.bottom),
      );
    });

    testWidgets('stand 28 square and 2 apart, 8 from the end, with glyphs in '
        'the quiet colour', (tester) async {
      final seated = await pump(tester);
      final page = await seated.openFolder(tester, 'training');
      final column = tester.getRect(_id(SemanticsIds.shellList));
      final colors = Theme.of(page).colorScheme;

      final found = find.descendant(
        of: _bar,
        matching: find.byType(IconButton),
      );
      final rects = [for (var i = 0; i < 3; i++) tester.getRect(found.at(i))];
      for (final (i, rect) in rects.indexed) {
        expect(rect.size, const Size.square(28), reason: 'button $i');
        expect(rect.center.dy, AppBarMetrics.toolbarHeight / 2);
        if (i > 0) expect(rect.left - rects[i - 1].right, 2);
      }
      expect(column.right - rects.last.right, 8);
      for (final icon in [
        Icons.create_new_folder_outlined,
        Icons.note_add_outlined,
        Icons.more_vert,
      ]) {
        expect(_glyph(tester, icon), colors.onSurfaceVariant, reason: '$icon');
      }

      await seated.openRoot(tester);
      expect(
        _glyph(tester, Icons.note_add_outlined),
        isSameColorAs(colors.onSurface.withValues(alpha: 0.38)),
      );
    });

    testWidgets('make a folder and a note where the list is', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await tester.tap(_id(SemanticsIds.createFolder));
      await settle(tester);
      await tester.enterText(_dialogField, 'Autumn');
      await settle(tester);
      await tester.tap(find.text(l10n.create));
      await settle(tester);
      expect(seated.library.folders['Autumn']?.parentId, 'training');
      expect(find.widgetWithText(FolderRow, 'Autumn'), findsOneWidget);

      // A new note is an editor on none yet, which it makes as it is written
      // in.
      await tester.tap(_id(SemanticsIds.createNote));
      await settle(tester);
      final editor = tester.widget<OptimizedNoteEditorPage>(
        find.byType(OptimizedNoteEditorPage),
      );
      expect((editor.folderId, editor.noteId), ('training', null));
    });

    testWidgets('keep the number of recent moves on More', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final count = find.descendant(
        of: find.byType(FolderOverflowMenu),
        matching: find.byType(Badge),
      );
      expect(tester.widget<Badge>(count).isLabelVisible, isFalse);
      GetIt.I<MoveHistoryService>().addMove(
        itemType: MoveItemType.note,
        itemId: 's1',
        itemName: 'Session 1',
        sourceParentId: 'money',
        sourceParentName: 'Money',
        targetParentId: 'training',
        targetParentName: 'Training',
      );
      await settle(tester);
      expect(tester.widget<Badge>(count).isLabelVisible, isTrue);
      expect(
        find.descendant(of: count, matching: find.text('1')),
        findsOneWidget,
      );
      final said = tester
          .getSemantics(_id(SemanticsIds.folderMore))
          .getSemanticsData();
      expect((said.label, said.tooltip), ('', more));
    });

    testWidgets('leave More its three dots under that number, one figure or '
        'two', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final moves = GetIt.I<MoveHistoryService>();
      for (var i = 1; i <= 10; i++) {
        moves.addMove(
          itemType: MoveItemType.note,
          itemId: 's$i',
          itemName: 'Session $i',
          sourceParentId: 'money',
          sourceParentName: 'Money',
          targetParentId: 'training',
          targetParentName: 'Training',
        );
        if (i > 1 && i < 10) continue;
        await settle(tester);
        final pill = tester.getRect(
          find
              .ancestor(
                of: _besideSidebar('$i'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        final glyph = tester.getRect(
          find.descendant(of: _bar, matching: find.byIcon(Icons.more_vert)),
        );
        // The dots are 4 of the glyph's 24 across and 6 apart, the pill's ends
        // half circles.
        final unit = glyph.width / 24;
        final end = pill.centerLeft + Offset(pill.height / 2, 0);
        for (final at in [-6, 0, 6]) {
          final dot = glyph.center + Offset(0, at * unit);
          expect(
            (dot - end).distance - 2 * unit - pill.height / 2,
            greaterThan(0),
            reason: '$i moves, the dot at $at, the pill at $pill',
          );
        }
        expect(
          tester.getRect(_besideSidebar('$i')).right,
          lessThan(tester.getRect(_id(SemanticsIds.shellList)).right),
        );
      }
    });

    /// Each entry of the open menu down to its first divider, one that is
    /// disabled in brackets.
    List<String> firstEntries(WidgetTester tester) {
      final divider = tester.getRect(find.byType(PopupMenuDivider).first).top;
      return [
        for (final element
            in find
                .byWidgetPredicate((widget) => widget is PopupMenuItem)
                .evaluate())
          if (tester.getRect(find.byWidget(element.widget)).top < divider)
            (element.widget as PopupMenuItem<Object?>).enabled
                ? tester
                      .widget<Text>(
                        find.descendant(
                          of: find.byWidget(element.widget),
                          matching: find.byType(Text),
                        ),
                      )
                      .data!
                : '(disabled)',
      ];
    }

    testWidgets('with the sidebar away are the one that makes something and '
        'More, which has the others first', (tester) async {
      final seated = await pump(
        tester,
        surface: small,
        library: (library) =>
            library.addFolder('hers', 'Hers', fromPartner: true),
      );
      await seated.openRoot(tester);
      expect(buttons(tester), [l10n.newFolder, more]);
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(_id(SemanticsIds.listMenuNewFolder), findsNothing);
      expect(_id(SemanticsIds.listMenuSearch), findsNothing);
      await tester.tapAt(const Offset(600, 400));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.createFolder));
      await settle(tester);
      expect(_dialogField, findsOneWidget);
      await tester.tap(find.text(l10n.cancel));
      await settle(tester);

      await seated.openFolder(tester, 'training');
      expect(buttons(tester), [l10n.toolbarNewNote, more]);
      expect(tester.getRect(_title).left, 79 + ShellMetrics.sidebarShowExtent);
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(firstEntries(tester), [l10n.newFolder]);
      await tester.tap(_id(SemanticsIds.listMenuNewFolder));
      await settle(tester);
      expect(_dialogField, findsOneWidget);
      await tester.tap(find.text(l10n.cancel));
      await settle(tester);

      for (final open in [seated.openAllNotes, seated.openRecent]) {
        await open(tester);
        expect(buttons(tester), [more]);
        await tester.tap(_id(SemanticsIds.allNotesMore));
        await settle(tester);
        expect(find.byType(PopupMenuItem<void>), findsOneWidget);
        expect(_id(SemanticsIds.listMenuRefresh), findsOneWidget);
        await tester.tapAt(const Offset(600, 400));
        await settle(tester);
      }

      await seated.openFolder(tester, 'hers');
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(firstEntries(tester), ['(disabled)']);
    });

    testWidgets('with the sidebar there have none in More', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(_id(SemanticsIds.listMenuRefresh), findsOneWidget);
      expect(_id(SemanticsIds.listMenuNewFolder), findsNothing);
      expect(_id(SemanticsIds.listMenuSearch), findsNothing);
    });

    testWidgets('are filled alike under a pointer and with the keys, and so '
        'are Back and the path', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      await tester.tap(find.widgetWithText(FolderRow, 'Week 1'));
      await settle(tester);
      Set<Color?> fills(Finder of) {
        final well = tester.widget<InkResponse>(
          find.descendant(
            of: of,
            matching: find.byWidgetPredicate((widget) => widget is InkResponse),
          ),
        );
        return {
          for (final state in [
            WidgetState.hovered,
            WidgetState.focused,
            WidgetState.pressed,
          ])
            well.overlayColor!.resolve({state}),
        };
      }

      final button = fills(_id(SemanticsIds.createNote));
      expect(button, isNot(contains(null)));
      expect(fills(_id(SemanticsIds.shellListBack)), button);
      expect(fills(find.byType(FolderPathLine)), button);
    });

    testWidgets('are named at the page\'s zoom, past the bar\'s own', (
      tester,
    ) async {
      for (final (brightness, ink) in [
        (Brightness.light, Colors.white),
        (Brightness.dark, Colors.black),
      ]) {
        for (final scale in [1.0, 2.0]) {
          final seated = await pump(
            tester,
            textScale: scale,
            brightness: brightness,
            library: (library) => library.addFolder('long', _long),
          );
          await seated.openFolder(tester, 'long');
          for (final (spot, said) in [
            (_id(SemanticsIds.createNote), l10n.toolbarNewNote),
            (_title, '$_long\nNo notes'),
          ]) {
            final mouse = await _hover(tester, tester.getCenter(spot));
            final text = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.text(said),
                matching: find.byType(RichText),
              ),
            );
            final style = text.text.style!;
            expect(
              text.textScaler.scale(style.fontSize!),
              closeTo(12 * scale, 0.01),
              reason: '$said, $brightness, at $scale',
            );
            expect(style.color, isSameColorAs(ink));
            await mouse.removePointer();
            await settle(tester);
          }
          await tester.pumpWidget(const SizedBox());
          await GetIt.I.reset();
        }
      }
    });
  });

  group('the ground', () {
    for (final brightness in Brightness.values) {
      testWidgets('is one under every bar of the list, and another under the '
          'partner\'s line, in ${brightness.name}', (tester) async {
        final seated = await pump(
          tester,
          brightness: brightness,
          library: (library) => library
            ..addFolder('hers', 'Hers', fromPartner: true)
            ..addNote('h1', 'Her note', folderId: 'hers'),
        );
        final colors = SeatedListHarness.themeOf(brightness).colorScheme;
        Color? ground() => tester
            .widget<Material>(
              find
                  .descendant(
                    of: find.byType(AppBar),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color;

        await seated.openFolder(tester, 'training');
        expect(ground(), colors.rowGroup);
        await SeatedListHarness.search(tester, 'warm');
        expect(find.byType(SearchResultsPage), findsOneWidget);
        expect(ground(), colors.rowGroup);
        await seated.openFolder(tester, 'money');
        await SeatedListHarness.selectRow(
          tester,
          find.widgetWithText(NoteRow, 'January'),
        );
        expect(SeatedListHarness.pickedCount(tester), 1);
        expect(ground(), colors.rowGroup);

        await seated.openFolder(tester, 'hers');
        await tester.pump(const Duration(seconds: 3));
        final band = tester
            .widget<ColoredBox>(
              find.descendant(
                of: find.byType(SharedReadOnlyLine),
                matching: find.byType(ColoredBox),
              ),
            )
            .color;
        expect(band, colors.surfaceContainerHigh);
        expect(band, isNot(colors.rowGroup));
      });
    }
  });

  group('the title', () {
    String subtitle(WidgetTester tester) =>
        tester.widget<ToolbarTitle>(_title).subtitle;

    testWidgets('has the counts under it, 18 from the start and centred with '
        'them', (tester) async {
      final seated = await pump(tester);
      final page = await seated.openFolder(tester, 'training');
      final column = tester.getRect(_id(SemanticsIds.shellList));
      final colors = Theme.of(page).colorScheme;
      final block = tester.getRect(_title);
      expect(block.left - column.left, 18);
      expect(block.height, 32);
      expect(block.center.dy, AppBarMetrics.toolbarHeight / 2);

      final name = _text(tester, 'Training');
      expect(name.style!.fontSize, 15);
      expect(name.style!.fontWeight, FontWeight.w600);
      expect(name.style!.color, colors.onSurface);
      final counts = _text(
        tester,
        l10n.folderAndNoteCount(
          l10n.folderCountLabel(1),
          l10n.noteCountLabel(45),
        ),
      );
      expect(counts.style!.fontSize, 11);
      expect(counts.style!.fontWeight, FontWeight.w400);
      expect(counts.style!.color, colors.onSurfaceVariant);
    });

    testWidgets('counts what each place holds', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          library.addFolder('empty', 'Empty');
          for (var i = 0; i < 10; i++) {
            library.addNote('more$i', 'More $i', folderId: 'money');
          }
        },
      );
      await seated.openRoot(tester);
      expect(subtitle(tester), l10n.folderCountLabel(3));
      await seated.openFolder(tester, 'money');
      expect(subtitle(tester), l10n.noteCountLabel(11));
      await seated.openFolder(tester, 'empty');
      expect(subtitle(tester), l10n.noteCountLabel(0));
      await seated.openAllNotes(tester);
      expect(subtitle(tester), l10n.noteCountLabel(58));
      await seated.openRecent(tester);
      expect(subtitle(tester), l10n.noteCountLabel(50));
    });

    testWidgets('says no count until the list is read, and keeps it and its '
        'place while it is read again', (tester) async {
      final seated = await pump(tester);
      unawaited(
        seated.shell.open(
          SeatedListHarness.folderPlace('training'),
          page: seated.folderPage('training'),
        ),
      );
      final said = <String>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final title in tester.widgetList<ToolbarTitle>(_title)) {
          if (title.title == 'Training') said.add(title.subtitle);
        }
      }
      expect(said, {'', '1 folder, 45 notes'});

      final before = (tester.getRect(_title), subtitle(tester));
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      await tester.tap(_id(SemanticsIds.listMenuRefresh));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect((tester.getRect(_title), subtitle(tester)), before);
      }
    });

    testWidgets('is the page\'s heading, and the counts are no part of it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final name = tester
          .getSemantics(
            find.descendant(of: _title, matching: find.text('Training')),
          )
          .getSemanticsData();
      expect(name.label, 'Training');
      expect(name.headingLevel, 1);
      expect(name.flagsCollection.isHeader, isTrue);
      final counts = tester
          .getSemantics(find.text('1 folder, 45 notes'))
          .getSemanticsData();
      expect(counts.label, '1 folder, 45 notes');
      expect(counts.headingLevel, 0);

      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal(
          startNode: find.semantics.byLabel('Training').first,
        ))
          node.getSemanticsData().label,
      ];
      expect(read.take(2), ['Training', '1 folder, 45 notes']);
      semantics.dispose();
    });

    testWidgets('waits at a Root without folders for the partner\'s, and is '
        'alone over those', (tester) async {
      final gate = Completer<void>();
      final seated = await pump(
        tester,
        library: (library) => library
          ..folders.clear()
          ..notes.clear()
          ..holdsShared = true
          ..partnerGate = gate
          ..addFolder('hers', 'Hers', fromPartner: true),
      );
      expect(_title, findsOneWidget);
      expect(subtitle(tester), '');
      expect(find.text(l10n.emptyFoldersHint), findsNothing);
      // A write lets the census go, and a frame can come before the next load.
      seated.library.censusKnown = false;
      tester.view.physicalSize = small;
      await settle(tester);
      expect(subtitle(tester), '');
      expect(find.text(l10n.emptyFoldersHint), findsNothing);
      seated.library.censusKnown = true;
      tester.view.physicalSize = wide;

      gate.complete();
      await settle(tester);
      expect(find.widgetWithText(FolderRow, 'Hers'), findsOneWidget);
      expect(subtitle(tester), '');
      expect(find.text(l10n.emptyFoldersHint), findsNothing);

      seated.library.partnerTakesBack('hers');
      await settle(tester);
      expect(find.byType(FolderRow), findsNothing);
      expect(subtitle(tester), l10n.folderCountLabel(0));
      expect(find.text(l10n.emptyFoldersHint), findsOneWidget);
    });

    testWidgets('says that Root is empty where the partner\'s folders cannot '
        'be read', (tester) async {
      final gate = Completer<void>();
      await pump(
        tester,
        library: (library) => library
          ..folders.clear()
          ..notes.clear()
          ..holdsShared = true
          ..partnerGate = gate,
      );
      expect(subtitle(tester), '');
      gate.completeError(StateError('the partner\'s folders are not read'));
      await settle(tester);
      expect(subtitle(tester), l10n.folderCountLabel(0));
      expect(find.text(l10n.emptyFoldersHint), findsOneWidget);
    });

    testWidgets('is whole in the smallest window, and so is what stands under '
        'it', (tester) async {
      double room() =>
          tester.renderObject<RenderBox>(_title).constraints.maxWidth;
      final seated = await pump(tester, surface: small);
      await seated.openRoot(tester);
      expect(textCuts(tester, _bar), isEmpty);
      await seated.openFolder(tester, 'training');
      expect(textCuts(tester, _bar), isEmpty);
      expect(room(), 105);
      await seated.openFolder(tester, 'winter');
      await tester.tap(find.widgetWithText(FolderRow, 'Week 1'));
      await settle(tester);
      expect(textCuts(tester, _bar), isEmpty);
      // The way back and what parts the title from it take 34 there.
      expect(room(), 71);
    });

    testWidgets('says both lines whole where a pointer rests on it', (
      tester,
    ) async {
      final seated = await pump(
        tester,
        library: (library) => library.addFolder('long', _long),
      );
      await seated.openFolder(tester, 'long');
      await _hover(tester, tester.getCenter(_title));
      expect(find.text('$_long\nNo notes'), findsOneWidget);
    });
  });

  group('the edge under the bar', () {
    testWidgets('is drawn only while the list is scrolled, and moves nothing', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final line = _edge(tester);
      final list = tester.getRect(find.byType(CustomScrollView));
      expect(list.top, AppBarMetrics.toolbarHeight);
      expect(line, findsNothing);

      await _wheel(tester, 100);
      final column = tester.getRect(_id(SemanticsIds.shellList));
      expect(
        tester.getRect(line),
        Rect.fromLTWH(
          column.left,
          AppBarMetrics.toolbarHeight,
          ShellMetrics.listWidth,
          1,
        ),
      );
      expect(tester.getRect(find.byType(CustomScrollView)), list);

      await _wheel(tester, -400);
      expect(line, findsNothing);
    });

    for (final (cause, shrink) in [
      (
        'the window grows',
        (WidgetTester tester, NotesLibrary _) =>
            tester.view.physicalSize = const Size(1280, 1400),
      ),
      (
        'rows go',
        (WidgetTester _, NotesLibrary library) {
          for (var i = 0; i < 10; i++) {
            library.removeNote('more$i');
          }
        },
      ),
    ]) {
      testWidgets('goes with the scroll where $cause until all of the list '
          'fits', (tester) async {
        final seated = await pump(
          tester,
          library: (library) {
            for (var i = 0; i < 10; i++) {
              library.addNote('more$i', 'More $i', folderId: 'money');
            }
          },
        );
        tester.view.physicalSize = const Size(1280, 500);
        await seated.openFolder(tester, 'money');
        await _wheel(tester, 100);
        expect(_edge(tester), findsOneWidget);
        shrink(tester, seated.library);
        await settle(tester);
        expect(_edge(tester), findsNothing);
      });
    }

    testWidgets('is there for a page that is no list of notes', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ScrollEdge(
              controller: controller,
              child: SingleChildScrollView(
                controller: controller,
                child: const SizedBox(height: 2000),
              ),
            ),
          ),
        ),
      );
      final edge = find.descendant(
        of: find.byType(ScrollEdge),
        matching: find.byType(ColoredBox),
      );
      expect(edge, findsNothing);

      controller.jumpTo(100);
      await tester.pump();
      expect(tester.getRect(edge), const Rect.fromLTWH(0, 0, 1280, 1));

      controller.jumpTo(0);
      await tester.pump();
      expect(edge, findsNothing);
    }, variant: const MacLayoutVariant());

    testWidgets('is not there on the phone, and nor is the thin scrollbar', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ScrollEdge(
            controller: controller,
            child: SingleChildScrollView(
              controller: controller,
              child: const SizedBox(height: 2000),
            ),
          ),
        ),
      );
      controller.jumpTo(100);
      await tester.pump();
      for (final drawn in [ColoredBox, ScrollbarTheme, Stack]) {
        expect(
          find.descendant(
            of: find.byType(ScrollEdge),
            matching: find.byType(drawn),
          ),
          findsNothing,
          reason: '$drawn',
        );
      }
    });

    testWidgets('stands 6 above the first row and 8 below the last', (
      tester,
    ) async {
      final seated = await pump(tester);
      for (final open in [
        (WidgetTester tester) => seated.openFolder(tester, 'training'),
        seated.openAllNotes,
      ]) {
        await open(tester);
        final padding = tester.widget<SliverPadding>(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(SliverPadding),
          ),
        );
        expect(padding.padding, const EdgeInsets.only(top: 6, bottom: 8));
      }
    });
  });

  group('a folder below the sidebar\'s two levels', () {
    Future<SeatedListHarness> openDeep(
      WidgetTester tester, {
      Size surface = wide,
      Locale locale = const Locale('en'),
      double textScale = 1,
    }) async {
      final seated = await pump(
        tester,
        surface: surface,
        locale: locale,
        textScale: textScale,
      );
      await seated.openFolder(tester, 'winter');
      await tester.tap(find.widgetWithText(FolderRow, 'Week 1'));
      await settle(tester);
      return seated;
    }

    for (final (surface, start) in [(wide, 8.0), (small, 127.0)]) {
      testWidgets('has the chevron alone at $start, which says where it leads '
          'to, in a ${surface.width.toInt()} wide window', (tester) async {
        final seated = await openDeep(tester, surface: surface);
        final column = tester.getRect(_id(SemanticsIds.shellList));
        final back = tester.getRect(_id(SemanticsIds.shellListBack));
        expect(back.size, const Size(30, 28));
        expect(back.left - column.left, start);
        expect(tester.getRect(_title).left - back.right, 4);
        expect(
          find.descendant(of: _bar, matching: find.text('Winter block')),
          findsNothing,
        );
        final said = tester
            .getSemantics(_id(SemanticsIds.shellListBack))
            .getSemanticsData();
        expect(said.label, l10n.back);
        expect(said.value, 'Winter block');
        await _hover(tester, back.center);
        expect(_besideSidebar('Winter block'), findsOneWidget);

        // One short enough to stand in the bar does not either.
        seated.library.renameFolder('winter', 'W');
        await settle(tester);
        expect(tester.getSize(_id(SemanticsIds.shellListBack)), back.size);
      });
    }

    testWidgets('has its path on a line of its own, one target from side to '
        'side', (tester) async {
      final seated = await openDeep(tester);
      final column = tester.getRect(_id(SemanticsIds.shellList));
      final line = tester.getRect(find.byType(FolderPathLine));
      expect(line.top, AppBarMetrics.toolbarHeight);
      expect(line.height, 28);
      expect(line.width, column.width);
      final path = _text(tester, 'Training › Winter block');
      expect(path.style!.fontSize, 11);
      expect(
        path.style!.color,
        Theme.of(tester.element(_title)).colorScheme.onSurfaceVariant,
      );
      expect(
        tester.getRect(find.text('Training › Winter block')).left - column.left,
        18,
      );
      expect(_besideSidebar('Training'), findsNothing);

      final well = tester.getRect(
        find.descendant(
          of: find.byType(FolderPathLine),
          matching: find.byType(InkWell),
        ),
      );
      expect(well.left - column.left, ShellMetrics.listInset);
      expect(column.right - well.right, ShellMetrics.listInset);
      final said = tester
          .getSemantics(_id(SemanticsIds.shellListPath))
          .getSemanticsData();
      expect(said.label, 'Training › Winter block');
      expect(said.flagsCollection.isButton, isTrue);
      expect(said.hint, l10n.showAncestors);

      for (final spot in [
        well.centerLeft + const Offset(2, 0),
        well.centerRight - const Offset(2, 0),
      ]) {
        await tester.tapAt(spot, kind: PointerDeviceKind.mouse);
        await settle(tester);
        expect(find.text(l10n.folders), findsWidgets);
        expect(_besideSidebar('Training'), findsOneWidget);
        await tester.tapAt(const Offset(1100, 700));
        await settle(tester);
        expect(_besideSidebar('Training'), findsNothing);
      }
      await tester.tapAt(well.center);
      await settle(tester);
      await tester.tap(_besideSidebar('Training'));
      await settle(tester);
      expect(seated.controller.section?.folderId, 'training');
    });

    testWidgets('has the names nearest it where the path has no room, and all '
        'of it for a pointer and the screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final seated = await openDeep(tester);
      // The path of 'week', which the line has while its folder is shown.
      Future<String> shownFor(String training, String winter) async {
        seated.library
          ..renameFolder('training', training)
          ..renameFolder('winter', winter);
        await settle(tester);
        final line = find.byType(FolderPathLine);
        final path = '$training › $winter';
        final said = tester
            .getSemantics(_id(SemanticsIds.shellListPath))
            .getSemanticsData();
        expect(said.label, path);
        expect(
          tester
              .widget<Tooltip>(
                find.descendant(of: line, matching: find.byType(Tooltip)),
              )
              .message,
          path,
        );
        expect(tester.getSize(line).height, ShellMetrics.pathLineHeight);
        return tester
            .widget<Text>(
              find.descendant(of: line, matching: find.byType(Text)),
            )
            .data!;
      }

      expect(await shownFor('Training', 'Winter'), 'Training › Winter');
      expect(await shownFor(_long, 'Winter'), '… › Winter');
      expect(
        textCuts(tester, find.byType(FolderPathLine)),
        isEmpty,
        reason: 'the name nearest the folder is whole',
      );
      expect(await shownFor('Training', _long), '… › $_long');
      semantics.dispose();
    });

    testWidgets('drops a name of the path before the one nearest it is cut, in '
        'larger and in bold text too', (tester) async {
      for (final (textScale, isBold) in const [(2.0, false), (1.0, true)]) {
        final shown = <bool>{};
        // By a letter as narrow as this, one length lies between the width of
        // the path as it is measured and as it would be plain.
        for (var length = 1; length <= 90; length++) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: MediaQuery(
                data: MediaQueryData(
                  textScaler: TextScaler.linear(textScale),
                  boldText: isBold,
                ),
                child: Material(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: ShellMetrics.listWidth,
                      child: FolderPathLine(
                        names: ['i' * length, 'Winter block'],
                        onTap: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final line = find.byType(FolderPathLine);
          expect(
            textCuts(tester, line),
            isEmpty,
            reason: '$length letters at $textScale, bold: $isBold',
          );
          shown.add(find.text('… › Winter block').evaluate().isNotEmpty);
        }
        expect(shown, {false, true});
      }
    });

    testWidgets('has air above and below its path at any zoom', (tester) async {
      await openDeep(tester, textScale: 2);
      final line = tester.getRect(find.byType(FolderPathLine));
      final text = tester.getRect(
        find.descendant(
          of: find.byType(FolderPathLine),
          matching: find.byType(RichText),
        ),
      );
      expect(text.top - line.top, greaterThanOrEqualTo(6));
      expect(line.bottom - text.bottom, greaterThanOrEqualTo(6));
    });

    testWidgets('has its path no more while its list is searched', (
      tester,
    ) async {
      await openDeep(tester);
      await SeatedListHarness.search(tester, 'warm');
      expect(find.byType(FolderPathLine), findsNothing);
    });

    for (final surface in [wide, small]) {
      for (final locale in AppLocalizations.supportedLocales) {
        for (final scale in [1.0, 1.3, 2.0]) {
          final width = surface.width.toInt();
          testWidgets('overflows nowhere and cuts no letter at a zoom of '
              '$scale, $width wide, in $locale', (tester) async {
            final errors = await layoutErrorsDuring(() async {
              final seated = await openDeep(
                tester,
                surface: surface,
                locale: locale,
                textScale: scale,
              );
              final drawn = scale.clamp(1.0, 1.34);
              final block = tester.getRect(_title);
              expect(tester.getRect(_bar).height, AppBarMetrics.toolbarHeight);
              expect(block.height, closeTo(32 * drawn, 2));
              expect(block.top, greaterThanOrEqualTo(0));
              expect(
                block.bottom,
                lessThanOrEqualTo(AppBarMetrics.toolbarHeight),
              );
              expect(_heightCuts(tester, _bar), isEmpty);

              final path = find.byType(FolderPathLine);
              expect(_heightCuts(tester, path), isEmpty);
              expect(
                tester.getSize(path).height,
                greaterThanOrEqualTo(ShellMetrics.pathLineHeight),
              );
              expect(
                tester.getRect(find.byType(CustomScrollView)).top,
                tester.getRect(path).bottom,
              );

              await seated.openRoot(tester);
              expect(_heightCuts(tester, _bar), isEmpty);
              expect(
                tester.getRect(_title).right,
                lessThanOrEqualTo(
                  tester
                      .getRect(
                        find
                            .descendant(
                              of: _bar,
                              matching: find.byType(IconButton),
                            )
                            .first,
                      )
                      .left,
                ),
              );
              await seated.openAllNotes(tester);
              expect(_heightCuts(tester, _bar), isEmpty);
            });
            expect(errors.map((error) => error.exceptionAsString()), isEmpty);
          });
        }
      }
    }
  });

  group('where there is nothing', () {
    void expectForm(WidgetTester tester, IconData icon, String text) {
      final form = find.ancestor(
        of: find.text(text),
        matching: find.byType(ColumnEmptyState),
      );
      final colors = Theme.of(tester.element(form)).colorScheme;
      expect(tester.widget<ColumnEmptyState>(form).icon, icon);
      final glyph = tester.widget<Icon>(
        find.descendant(of: form, matching: find.byIcon(icon)),
      );
      expect((glyph.size, glyph.color), (40.0, colors.outline));
      final said = _text(tester, text);
      expect(said.style!.fontSize, RowMetrics.titleFontSize);
      expect(said.style!.color, colors.onSurfaceVariant);
      expect(find.text(l10n.createFromBarBelow), findsNothing);
    }

    testWidgets('a folder and Root say so in one form, and so does the detail '
        'beside a list', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          library.folders.clear();
          library.notes.clear();
          library.addFolder('empty', 'Empty');
        },
      );
      await seated.openFolder(tester, 'empty');
      expectForm(tester, Icons.note_add_outlined, l10n.emptyNotesHint);
      final detail = find.descendant(
        of: _id(SemanticsIds.shellDetail),
        matching: find.byType(ColumnEmptyState),
      );
      expectForm(tester, Icons.description_outlined, l10n.noNoteOpen);
      expect(
        find.descendant(of: detail, matching: find.text(l10n.noNoteOpen)),
        findsOneWidget,
      );
      expect(
        tester.getCenter(find.text(l10n.noNoteOpen)).dy,
        closeTo(tester.getCenter(find.text(l10n.emptyNotesHint)).dy, 1),
      );

      // Nothing there can make a note, so it asks for none.
      for (final open in [seated.openAllNotes, seated.openRecent]) {
        await open(tester);
        expect(find.text(l10n.emptyNotesHint), findsNothing);
        final said = find.descendant(
          of: find.byType(ListColumnBody),
          matching: find.byType(ColumnEmptyState),
        );
        final state = tester.widget<ColumnEmptyState>(said);
        expect((state.icon, state.text), (Icons.notes, l10n.noteCountLabel(0)));
      }

      seated.library.folders.clear();
      await seated.openRoot(tester);
      expectForm(tester, Icons.folder_open, l10n.emptyFoldersHint);
    });

    testWidgets('the detail says so only while it has no page', (tester) async {
      final seated = await pump(tester);
      expect(find.text(l10n.noNoteOpen), findsOneWidget);
      unawaited(
        seated.shell.open(
          SeatedListHarness.notePlace('m1', folderId: 'money'),
          page: const StubPage('note'),
        ),
      );
      await settle(tester);
      expect(seated.controller.stackOf(ShellColumn.detail), isNotEmpty);
      expect(find.text(l10n.noNoteOpen), findsNothing);
    });
  });

  group('with rows picked', () {
    Finder inDetail(Finder of) =>
        find.descendant(of: _id(SemanticsIds.shellDetail), matching: of);

    /// Picks the first [count] notes of the folder that is shown.
    Future<void> pick(WidgetTester tester, int count) async {
      final notes = find.byType(NoteRow);
      await SeatedListHarness.clickWith(
        tester,
        LogicalKeyboardKey.metaLeft,
        notes.first,
      );
      if (count == 1) return;
      await SeatedListHarness.clickWith(
        tester,
        LogicalKeyboardKey.shiftLeft,
        notes.at(count - 1),
      );
    }

    for (final locale in AppLocalizations.supportedLocales) {
      final words = lookupAppLocalizations(locale);

      testWidgets('the name and the number are whole beside a way back in the '
          'smallest window, in $locale', (tester) async {
        final seated = await pump(
          tester,
          surface: small,
          locale: locale,
          library: (library) {
            for (var i = 2; i < 5; i++) {
              library.addNote('d$i', 'Day $i', folderId: 'week');
            }
          },
        );
        await seated.openFolder(tester, 'winter');
        await tester.tap(find.widgetWithText(FolderRow, 'Week 1'));
        await settle(tester);
        await pick(tester, 3);
        final title = tester.widget<ToolbarTitle>(_title);
        expect(
          (title.title, title.subtitle),
          ('Week 1', words.selectedCount(3)),
        );
        expect(textCuts(tester, _title), isEmpty);
      });

      for (final surface in [wide, small]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets('the detail says the number whole, its glyph and words '
              'where those of an empty one are, at a zoom of $scale, '
              '${surface.width.toInt()} wide, in $locale', (tester) async {
            final seated = await pump(
              tester,
              surface: surface,
              locale: locale,
              textScale: scale,
            );
            await seated.openFolder(tester, 'training');
            final emptyGlyph = tester.getRect(
              inDetail(find.byIcon(Icons.description_outlined)),
            );
            final emptyWords = tester.getRect(
              inDetail(find.text(words.noNoteOpen)),
            );
            void expectWhole(String said, String button) {
              expect(textCuts(tester, _id(SemanticsIds.shellDetail)), isEmpty);
              expect(inDetail(find.text(button)), findsOneWidget);
              final saidAt = tester.getRect(inDetail(find.text(said)));
              final glyph = tester.getRect(
                inDetail(find.byIcon(Icons.library_books_outlined)),
              );
              // Words of two lines have both stand half a line higher.
              final rise = (saidAt.height - emptyWords.height) / 2;
              if (scale < 2 || surface == wide) expect(rise, 0);
              expect(glyph.top, closeTo(emptyGlyph.top - rise, 0.5));
              expect(saidAt.top, closeTo(emptyWords.top - rise, 0.5));
            }

            await tester.tap(find.byType(FolderOverflowMenu));
            await settle(tester);
            await tester.tap(find.text(words.select).last);
            await settle(tester);
            expectWhole(words.clickRowsToSelect, words.cancel);
            await tester.tap(
              find.byType(NoteRow).first,
              kind: PointerDeviceKind.mouse,
            );
            await settle(tester);
            expectWhole(words.selectedCount(1), words.clearSelection);

            // What the toolbar has no room for is said by its tooltip too.
            final tooltip = find.descendant(
              of: _title,
              matching: find.byType(Tooltip),
            );
            expect(
              tester.widget<Tooltip>(tooltip).message,
              'Training\n${words.selectedCount(1)}',
            );
          });
        }
      }
    }
  });

  group('for everyone', () {
    for (final brightness in Brightness.values) {
      for (final surface in [wide, small]) {
        final width = surface.width.toInt();
        testWidgets('every control is named, every text stands out and each '
            'button is 28 square while rows are picked, $width wide, in '
            '${brightness.name}', (tester) async {
          final semantics = tester.ensureSemantics();
          final seated = await pump(
            tester,
            surface: surface,
            brightness: brightness,
            library: (library) => library
              ..addFolder('hers', 'Hers', parentId: 'winter', fromPartner: true)
              ..sortByHand('winter'),
          );
          Future<void> expectClear(String state) async {
            for (final guideline in [
              labeledTapTargetGuideline,
              textContrastGuideline,
              const MinimumTapTargetGuideline(
                size: Size(28, 28),
                link: 'docs/macos-notes-spec.md',
              ),
            ]) {
              await expectLater(
                tester,
                meetsGuideline(guideline),
                reason: '$state, $width wide, ${brightness.name}',
              );
            }
          }

          await seated.openFolder(tester, 'winter');
          await SeatedListHarness.clickWith(
            tester,
            LogicalKeyboardKey.metaLeft,
            find.widgetWithText(FolderRow, 'Week 1'),
          );
          expect(SeatedListHarness.pickedCount(tester), 1);
          await expectClear('picked');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);
          await tester.tap(find.byType(FolderOverflowMenu));
          await settle(tester);
          await tester.tap(find.text(l10n.select));
          await settle(tester);
          expect(SeatedListHarness.pickedCount(tester), 0);
          await expectClear('in the mode of More');
          semantics.dispose();
        });
      }
      for (final (holds, clears) in [('notes', false), ('nothing', true)]) {
        testWidgets('every control is named and every text stands out from its '
            'ground, in lists of $holds, in ${brightness.name}', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final seated = await pump(
            tester,
            brightness: brightness,
            library: (library) {
              if (!clears) {
                library
                  ..addFolder('hers', 'Hers', fromPartner: true)
                  ..addFolder(
                    'plan',
                    'Plan',
                    parentId: 'hers',
                    fromPartner: true,
                  )
                  ..addNote('h1', 'Her note', folderId: 'hers');
                return;
              }
              library.notes.clear();
              library.folders.clear();
              library.addFolder('empty', 'Empty');
            },
          );
          Future<void> expectClear(String place) async {
            for (final guideline in [
              labeledTapTargetGuideline,
              textContrastGuideline,
            ]) {
              await expectLater(
                tester,
                meetsGuideline(guideline),
                reason: '$place, ${brightness.name}',
              );
            }
          }

          if (clears) {
            await seated.openFolder(tester, 'empty');
            await expectClear('an empty folder');
            await seated.openAllNotes(tester);
            await expectClear('All notes, empty');
            seated.library.folders.clear();
            await seated.openRoot(tester);
            await expectClear('Root, empty');
          } else {
            await seated.openRoot(tester);
            await expectClear('Root');
            await seated.openFolder(tester, 'winter');
            await expectClear('a folder');
            await tester.tap(find.widgetWithText(FolderRow, 'Week 1'));
            await settle(tester);
            await expectClear('a deep folder');
            for (final (open, place) in [
              (seated.openAllNotes, 'All notes'),
              (seated.openRecent, 'Recent'),
            ]) {
              await open(tester);
              await expectClear(place);
              unawaited(
                seated.shell.open(
                  SeatedListHarness.notePlace('m1', folderId: 'money'),
                  page: const StubPage('note'),
                ),
              );
              await settle(tester);
              await expectClear('$place, with the open note');
            }
            await seated.openFolder(tester, 'hers');
            await tester.pump(const Duration(seconds: 3));
            await expectClear('a partner\'s folder');
          }
          semantics.dispose();
        });
      }
    }
  });
}

const _long = 'Preparation for the spring half marathon and what comes after';

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

/// The field of the dialog that is up; the window has one of its own.
final Finder _dialogField = find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);
final Finder _bar = find.byType(UnifiedAppBar);
final Finder _title = find.byType(ToolbarTitle);

/// The line over a scrolled list.
Finder _edge(WidgetTester tester) {
  final colors = Theme.of(tester.element(_title)).colorScheme;
  return find.descendant(
    of: find.byType(ListColumnBody),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox &&
          widget.color == colors.rowDivider &&
          widget.child is SizedBox,
    ),
  );
}

Text _text(WidgetTester tester, String text) =>
    tester.widget<Text>(_besideSidebar(text));

/// [text] anywhere but in the sidebar, whose rows name the folders too.
Finder _besideSidebar(String text) => find.byElementPredicate(
  (element) => switch (element.widget) {
    Text(:final data, :final textSpan) =>
      (data ?? textSpan?.toPlainText()) == text &&
          element.findAncestorWidgetOfExactType<AppSidebar>() == null,
    _ => false,
  },
);

/// The texts under [of] whose letters are cut. A line shortened to an
/// ellipsis is the bar's own way with a long name, and is let be.
List<String> _heightCuts(WidgetTester tester, Finder of) => [
  for (final cut in textCuts(tester, of))
    if (!cut.endsWith('more lines than it may hold')) cut,
];

/// The colour the glyph [icon] is drawn in.
Color? _glyph(WidgetTester tester, IconData icon) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: find.descendant(of: _bar, matching: find.byIcon(icon)),
        matching: find.byType(RichText),
      ),
    )
    .text
    .style
    ?.color;

/// Rests a pointer at [spot] until what it says there is drawn.
Future<TestGesture> _hover(WidgetTester tester, Offset spot) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(spot);
  await tester.pump(ShellMetrics.tooltipWait);
  await SeatedListHarness.settle(tester);
  return mouse;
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
