import 'dart:async';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/move_history_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/list_column_body.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/toolbar_title.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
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
    const more = 'Show menu';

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
        '(${l10n.newNote})',
        l10n.searchAll,
        more,
      ]);
      await seated.openFolder(tester, 'training');
      expect(buttons(tester), [
        l10n.newFolder,
        l10n.newNote,
        l10n.searchInFolder,
        more,
      ]);
      for (final open in [seated.openAllNotes, seated.openRecent]) {
        await open(tester);
        expect(buttons(tester), [l10n.searchAll, more]);
        expect(_id(SemanticsIds.allNotesSearch), findsOneWidget);
        expect(_id(SemanticsIds.allNotesMore), findsOneWidget);
      }

      await seated.openFolder(tester, 'hers');
      await tester.pump(const Duration(seconds: 3));
      expect(buttons(tester), [
        '(${l10n.newFolder})',
        '(${l10n.newNote})',
        l10n.searchInFolder,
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
      final rects = [for (var i = 0; i < 4; i++) tester.getRect(found.at(i))];
      for (final (i, rect) in rects.indexed) {
        expect(rect.size, const Size.square(28), reason: 'button $i');
        expect(rect.center.dy, AppBarMetrics.toolbarHeight / 2);
        if (i > 0) expect(rect.left - rects[i - 1].right, 2);
      }
      expect(column.right - rects.last.right, 8);
      for (final icon in [
        Icons.create_new_folder_outlined,
        Icons.note_add_outlined,
        Icons.search,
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
      await tester.enterText(find.byType(TextField), 'Autumn');
      await settle(tester);
      await tester.tap(find.text(l10n.create));
      await settle(tester);
      expect(seated.library.folders['Autumn']?.parentId, 'training');
      expect(find.widgetWithText(FolderRow, 'Autumn'), findsOneWidget);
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
    });

    testWidgets('with the sidebar away have New folder in More, first, and '
        'the bar starts after the window\'s own', (tester) async {
      final seated = await pump(
        tester,
        surface: small,
        library: (library) =>
            library.addFolder('hers', 'Hers', fromPartner: true),
      );
      await seated.openFolder(tester, 'training');
      expect(buttons(tester), [l10n.newNote, l10n.searchInFolder, more]);
      expect(tester.getRect(_title).left, 79 + ShellMetrics.sidebarShowExtent);

      final entries = find.byWidgetPredicate(
        (widget) => widget is PopupMenuItem,
      );
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(
        find.descendant(of: entries.first, matching: find.text(l10n.newFolder)),
        findsOneWidget,
      );
      await tester.tap(_id(SemanticsIds.listMenuNewFolder));
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget);
      await tester.tap(find.text(l10n.cancel));
      await settle(tester);

      await seated.openFolder(tester, 'hers');
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(
        tester.widget<PopupMenuItem<Object?>>(entries.first).enabled,
        isFalse,
      );
    });

    testWidgets('with the sidebar there have none in More', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await tester.tap(find.byType(FolderOverflowMenu));
      await settle(tester);
      expect(_id(SemanticsIds.listMenuRefresh), findsOneWidget);
      expect(_id(SemanticsIds.listMenuNewFolder), findsNothing);
    });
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
      semantics.dispose();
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
      final page = await seated.openFolder(tester, 'training');
      final line = find.descendant(
        of: find.byType(ListColumnBody),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is ColoredBox &&
              widget.color == Theme.of(page).colorScheme.rowDivider &&
              widget.child is SizedBox,
        ),
      );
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
        expect(find.text('Winter block'), findsOneWidget);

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
      expect(find.text('Training'), findsNothing);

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
        expect(find.text('Training'), findsOneWidget);
        await tester.tapAt(const Offset(1100, 700));
        await settle(tester);
        expect(find.text('Training'), findsNothing);
      }
      await tester.tapAt(well.center);
      await settle(tester);
      await tester.tap(find.text('Training'));
      await settle(tester);
      expect(seated.controller.section?.folderId, 'training');
    });

    testWidgets('has its path no more while its list is searched', (
      tester,
    ) async {
      await openDeep(tester);
      await tester.tap(_id(SemanticsIds.searchOpen));
      await settle(tester);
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

      await seated.openAllNotes(tester);
      expect(find.text(l10n.emptyNotesHint), findsOneWidget);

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
}

const _long = 'Preparation for the spring half marathon and what comes after';

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

final Finder _bar = find.byType(UnifiedAppBar);
final Finder _title = find.byType(ToolbarTitle);

Text _text(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text));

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
Future<void> _hover(WidgetTester tester, Offset spot) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(spot);
  await tester.pump(ShellMetrics.tooltipWait);
  await SeatedListHarness.settle(tester);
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
