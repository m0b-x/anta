import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/controllers/note_chart_door.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/flat_row.dart';
import 'package:anta/widgets/folder_overflow_menu.dart' show FolderShareEntry;
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/selection_app_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';

/// The menus a right-click opens on the rows of the Mac's list column (N5 of
/// `docs/macos-notes.md`): what they offer, whom they speak for, and what each
/// entry comes to. That the sheet's own entries are what they were is the
/// phone's suites' to say.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double textScale = 1,
    void Function(NotesLibrary library)? library,
  }) async {
    final seated = SeatedListHarness();
    library?.call(seated.library);
    await seated.pump(tester, locale: locale, textScale: textScale);
    return seated;
  }

  _RecordingDoor recordCharts() {
    final before = NoteRow.chartDoor;
    addTearDown(() => NoteRow.chartDoor = before);
    return NoteRow.chartDoor = _RecordingDoor();
  }

  group('the menu', () {
    testWidgets('has the sheet\'s actions in its order, with Label, and a line '
        'before Delete', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');

      await SeatedListHarness.openRowMenu(tester, _row('week'));
      expect(_entries(tester), [
        SemanticsIds.rowActionSelect,
        SemanticsIds.rowActionRename,
        SemanticsIds.rowActionLabel,
        SemanticsIds.rowActionMove,
        SemanticsIds.rowActionSendCopy,
        '-',
        SemanticsIds.rowActionDelete,
      ]);
      expect(_words(tester), [
        l10n.select,
        l10n.rename,
        l10n.labelAction,
        l10n.moveToFolder,
        l10n.shareFolder,
        l10n.delete,
      ]);
      await _escape(tester);

      await SeatedListHarness.openRowMenu(tester, _row('w1'));
      expect(_entries(tester), [
        SemanticsIds.rowActionSelect,
        SemanticsIds.rowActionRename,
        SemanticsIds.rowActionLabel,
        SemanticsIds.rowActionMove,
        SemanticsIds.rowActionSendCopy,
        SemanticsIds.noteRowChart,
        '-',
        SemanticsIds.rowActionDelete,
      ]);
      expect(_words(tester), [
        l10n.select,
        l10n.rename,
        l10n.labelAction,
        l10n.moveToFolder,
        l10n.shareNote,
        l10n.chart,
        l10n.delete,
      ]);
      await _escape(tester);

      // All notes selects nothing, so there is nothing to start.
      await seated.openAllNotes(tester);
      await SeatedListHarness.openRowMenu(tester, _row('m1'));
      expect(_entries(tester), [
        SemanticsIds.rowActionRename,
        SemanticsIds.rowActionLabel,
        SemanticsIds.rowActionMove,
        SemanticsIds.rowActionSendCopy,
        SemanticsIds.noteRowChart,
        '-',
        SemanticsIds.rowActionDelete,
      ]);
    });

    testWidgets('has the partner\'s share entry after Move, where the phone '
        'has it on', (tester) async {
      useMacLayout(tester);
      final rings = RingedRows();
      addTearDown(rings.dispose);
      final folder = NotesLibrary().folders['winter']!;
      var shares = 0;
      late BuildContext page;
      Future<void> show(FolderShareEntry? entry) => tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                page = context;
                return FolderRow(
                  folder: folder,
                  groupPosition: RowGroupPosition.single,
                  onReturn: () {},
                  partnerShare: () => entry,
                  onPartnerShare: () => shares++,
                  flat: FlatRow(id: folder.id, rings: rings),
                  onMenu: (at, actions) => showRowActionMenu(
                    page,
                    at: at,
                    actions: actions(page, () => true),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await show(const FolderShareEntry(label: 'Share with Ana'));
      await SeatedListHarness.openRowMenu(tester, find.byType(FolderRow));
      final entries = _entries(tester);
      expect(
        entries.indexOf(SemanticsIds.rowActionShare),
        entries.indexOf(SemanticsIds.rowActionMove) + 1,
      );
      await _choose(tester, SemanticsIds.rowActionShare);
      expect(shares, 1);

      for (final entry in [
        null,
        const FolderShareEntry(label: 'Shared with Ana', enabled: false),
      ]) {
        await show(entry);
        await SeatedListHarness.openRowMenu(tester, find.byType(FolderRow));
        expect(_entries(tester), isNot(contains(SemanticsIds.rowActionShare)));
        await _escape(tester);
      }
    });

    testWidgets('leaves a partner\'s note its copy, and says why a partner\'s '
        'folder has nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      final seated = await pump(
        tester,
        library: (library) => library
          ..holdsShared = true
          ..addFolder('hers', 'Hers', fromPartner: true)
          ..addFolder('plan', 'Plan', parentId: 'hers', fromPartner: true)
          ..addNote('h1', 'Her note', folderId: 'hers', fromPartner: true),
      );
      Future<void> expectReason(String folder) async {
        await SeatedListHarness.openRowMenu(tester, _row(folder));
        final why = l10n.shareOnlyPartnerChanges(l10n.sharePartnerFallback);
        expect(_entries(tester), [SemanticsIds.rowActionReason]);
        expect(_words(tester), [why]);
        expect(_ringed(tester), [folder]);
        expect(
          tester.getSemantics(_id(SemanticsIds.rowActionReason)),
          isSemantics(label: why, hasEnabledState: true, isEnabled: false),
        );
        // At full strength, for it says why.
        final words = find.text(why);
        expect(
          tester.widget<Text>(words).style!.color,
          Theme.of(tester.element(words)).colorScheme.onSurfaceVariant,
        );
        await _choose(tester, SemanticsIds.rowActionReason);
        expect(_words(tester), [why]);
        for (final key in [
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.enter,
        ]) {
          await tester.sendKeyEvent(key);
          await SeatedListHarness.settle(tester);
        }
        expect(_words(tester), [why]);
        await _escape(tester);
        expect(_ringed(tester), isEmpty);
      }

      Future<void> expectCopy() async {
        await SeatedListHarness.openRowMenu(tester, _row('h1'));
        expect(_entries(tester), [SemanticsIds.rowActionCopyToMine]);
        await _escape(tester);
      }

      await seated.openRoot(tester);
      await expectReason('hers');
      await seated.openFolder(tester, 'hers');
      await expectReason('plan');
      await expectCopy();
      await seated.openAllNotes(tester);
      await expectCopy();

      await SeatedListHarness.openRowMenu(tester, _row('h1'));
      await _choose(tester, SemanticsIds.rowActionCopyToMine);
      expect(_id(SemanticsIds.folderPickerConfirm), findsOneWidget);
      semantics.dispose();
    });

    for (final zoom in [1.0, 2.0]) {
      testWidgets('keeps air around the words of an entry, as the list\'s '
          'other menus do, at $zoom', (tester) async {
        final seated = await pump(tester, textScale: zoom);
        final entries = find.byWidgetPredicate(
          (widget) => widget is PopupMenuItem,
        );
        Future<void> expectAir(int atLeast) async {
          expect(entries, findsAtLeastNWidgets(atLeast));
          final words = find.descendant(
            of: entries,
            matching: find.byType(Text),
          );
          for (var i = 0; i < words.evaluate().length; i++) {
            final text = words.at(i);
            final box = tester.getRect(text);
            final entry = tester.getRect(
              find.ancestor(of: text, matching: entries),
            );
            final reason = tester.widget<Text>(text).data;
            expect(
              box.top - entry.top,
              greaterThanOrEqualTo(4),
              reason: reason,
            );
            expect(
              entry.bottom - box.bottom,
              greaterThanOrEqualTo(4),
              reason: reason,
            );
          }
          await _escape(tester);
        }

        await seated.openFolder(tester, 'week');
        await SeatedListHarness.openRowMenu(tester, _row('d1'));
        await expectAir(7);
        await _choose(tester, SemanticsIds.folderMore);
        await expectAir(6);
        await _choose(tester, SemanticsIds.shellListPath);
        await expectAir(3);
      });
    }

    testWidgets('rings its row and leaves it as it was: not open, not '
        'selected, without the keys', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      final keys = FocusManager.instance.primaryFocus;
      for (final id in ['week', 'w1']) {
        await SeatedListHarness.openRowMenu(tester, _row(id));
        expect(_ringed(tester), [id]);

        await _choose(tester, SemanticsIds.rowActionLabel);
        expect(_entries(tester), hasLength(ItemLabel.values.length));
        expect(_ringed(tester), [id]);

        await _escape(tester);
        expect(_ringed(tester), isEmpty);
        expect(FocusManager.instance.primaryFocus, same(keys));
        expect(seated.controller.stackOf(ShellColumn.detail), isEmpty);
        expect(seated.controller.stackOf(ShellColumn.list), hasLength(1));
        expect(find.byType(SelectionAppBar), findsNothing);
      }
      expect(seated.library.acts, isEmpty);
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('breaks no line and no box at 2.0, in $locale', (
        tester,
      ) async {
        final errors = await layoutErrorsDuring(() async {
          final seated = await pump(tester, locale: locale, textScale: 2);
          await seated.openFolder(tester, 'winter');
          await SeatedListHarness.openRowMenu(tester, _row('w1'));
          expect(_entries(tester), hasLength(8));
          await _choose(tester, SemanticsIds.rowActionLabel);
          expect(_entries(tester), hasLength(8));
        });
        expect(errors, isEmpty);
      });
    }
  });

  group('an entry', () {
    for (final (kind, id, title, share) in [
      ('folder', 'week', 'Week 1', 'send week json'),
      ('note', 'w1', 'Warm-up', 'send w1 markdown'),
    ]) {
      Future<SeatedListHarness> open(WidgetTester tester, String entry) async {
        final seated = await pump(tester);
        await seated.openFolder(tester, 'winter');
        await SeatedListHarness.openRowMenu(tester, _row(id));
        await _choose(tester, entry);
        return seated;
      }

      testWidgets('selects the $kind', (tester) async {
        await open(tester, SemanticsIds.rowActionSelect);
        expect(_count(tester), 1);
        expect(_inRow(id, find.byIcon(Icons.drag_handle)), findsOneWidget);
      });

      testWidgets('renames the $kind, after its name was asked for', (
        tester,
      ) async {
        final seated = await open(tester, SemanticsIds.rowActionRename);
        expect(find.widgetWithText(TextField, title), findsOneWidget);
        await _type(tester, 'Peak');
        expect(seated.library.acts, ['rename $id Peak']);
        expect(_inRow(id, find.text('Peak')), findsOneWidget);
      });

      testWidgets('labels the $kind from a menu at the same point, with the '
          'colour it has marked', (tester) async {
        final seated = await open(tester, SemanticsIds.rowActionLabel);
        expect(_entries(tester), [
          for (final label in ItemLabel.values)
            SemanticsIds.labelSwatch(label.storageName),
        ]);
        expect(_words(tester), [
          for (final label in ItemLabel.values) label.displayName(l10n),
        ]);
        expect(_dots(tester), ItemLabel.assignable.toList());
        expect(_marked(tester), [l10n.labelNone]);
        final menu = tester.getRect(find.byType(FormMenuItemRow).first);
        final row = tester.getRect(_row(id));
        expect((menu.left - row.center.dx).abs(), lessThan(24));

        await _choose(tester, SemanticsIds.labelSwatch('teal'));
        expect(seated.library.acts, ['label $id teal']);
        expect(
          tester.widget<LabelDot>(_inRow(id, find.byType(LabelDot))).label,
          ItemLabel.teal,
        );

        await SeatedListHarness.openRowMenu(tester, _row(id));
        await _choose(tester, SemanticsIds.rowActionLabel);
        expect(_marked(tester), [ItemLabel.teal.displayName(l10n)]);
        // The one it has is no write.
        await _choose(tester, SemanticsIds.labelSwatch('teal'));
        expect(seated.library.acts, hasLength(1));

        await SeatedListHarness.openRowMenu(tester, _row(id));
        await _choose(tester, SemanticsIds.rowActionLabel);
        await _choose(tester, SemanticsIds.labelSwatch('none'));
        expect(seated.library.acts.last, 'label $id none');
      });

      testWidgets(
        'moves the $kind to the folder that is picked, with an Undo',
        (tester) async {
          final seated = await open(tester, SemanticsIds.rowActionMove);
          await _pickMoney(tester);
          expect(seated.library.acts, ['move $id money']);
          expect(_row(id), findsNothing);
          expect(find.text(l10n.undo), findsOneWidget);
        },
      );

      testWidgets('sends a copy of the $kind', (tester) async {
        final seated = await open(tester, SemanticsIds.rowActionSendCopy);
        if (kind == 'note') {
          await tester.tap(find.text(l10n.exportAsMarkdown));
          await settle(tester);
        }
        expect(seated.library.acts, [share]);
      });

      testWidgets('deletes the $kind, after it was asked', (tester) async {
        final seated = await open(tester, SemanticsIds.rowActionDelete);
        expect(seated.library.acts, isEmpty);
        await tester.tap(_id(SemanticsIds.sheetConfirm));
        await settle(tester);
        expect(seated.library.acts, ['delete $id']);
        expect(_row(id), findsNothing);
      });
    }

    testWidgets('opens the note\'s chart', (tester) async {
      final door = recordCharts();
      final seated = await pump(tester);
      await seated.openAllNotes(tester);
      await SeatedListHarness.openRowMenu(tester, _row('m1'));
      await _choose(tester, SemanticsIds.noteRowChart);
      expect(door.opened, ['m1 January']);
    });
  });

  group('on a selected row the menu', () {
    Future<SeatedListHarness> selectTwo(WidgetTester tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          library.notes['s45'] = library.notes['s45']!.copyWith(
            label: ItemLabel.red,
          );
        },
      );
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.selectRow(tester, _row('winter'));
      await SeatedListHarness.selectRow(tester, _row('s45'));
      expect(_count(tester), 2);
      return seated;
    }

    testWidgets('has the selection\'s four, for all that is picked', (
      tester,
    ) async {
      await selectTwo(tester);
      for (final id in ['winter', 's45']) {
        await SeatedListHarness.openRowMenu(tester, _row(id));
        expect(_entries(tester), [
          SemanticsIds.rowActionMove,
          SemanticsIds.rowActionLabel,
          SemanticsIds.rowActionSendCopy,
          '-',
          SemanticsIds.rowActionDelete,
        ]);
        expect(_ringed(tester), [id]);
        await _escape(tester);
        expect(_count(tester), 2);
      }
    });

    testWidgets('moves them', (tester) async {
      final seated = await selectTwo(tester);
      await SeatedListHarness.openRowMenu(tester, _row('s45'));
      await _choose(tester, SemanticsIds.rowActionMove);
      await _pickMoney(tester);
      expect(seated.library.acts, ['move winter money', 'move s45 money']);
      expect(find.byType(SelectionAppBar), findsNothing);
      expect(find.text(l10n.undo), findsOneWidget);
    });

    testWidgets('labels them, and marks a colour only where all have it', (
      tester,
    ) async {
      final seated = await selectTwo(tester);
      await SeatedListHarness.openRowMenu(tester, _row('winter'));
      await _choose(tester, SemanticsIds.rowActionLabel);
      expect(_marked(tester), isEmpty);
      expect(_ringed(tester), ['winter']);
      await _choose(tester, SemanticsIds.labelSwatch('blue'));
      expect(seated.library.acts, ['label winter blue', 'label s45 blue']);
      expect(find.byType(SelectionAppBar), findsNothing);
      expect(_ringed(tester), isEmpty);

      await SeatedListHarness.selectRow(tester, _row('winter'));
      await SeatedListHarness.selectRow(tester, _row('s45'));
      await SeatedListHarness.openRowMenu(tester, _row('s45'));
      await _choose(tester, SemanticsIds.rowActionLabel);
      expect(_marked(tester), [ItemLabel.blue.displayName(l10n)]);
      await _escape(tester);
      expect(_count(tester), 2);
    });

    testWidgets('sends them as one copy', (tester) async {
      final seated = await selectTwo(tester);
      await SeatedListHarness.openRowMenu(tester, _row('s45'));
      await _choose(tester, SemanticsIds.rowActionSendCopy);
      await tester.tap(find.text(l10n.exportAsText));
      await settle(tester);
      expect(seated.library.acts, ['send winter+s45 text']);
    });

    testWidgets('deletes them, after it was asked how many', (tester) async {
      final seated = await selectTwo(tester);
      await SeatedListHarness.openRowMenu(tester, _row('s45'));
      await _choose(tester, SemanticsIds.rowActionDelete);
      expect(find.text(l10n.deleteSelectedConfirm(2)), findsOneWidget);
      await tester.tap(_id(SemanticsIds.sheetConfirm));
      await settle(tester);
      expect(seated.library.acts, ['delete winter', 'delete s45']);
      expect(find.byType(SelectionAppBar), findsNothing);
    });

    testWidgets('is the row\'s own beside them, and leaves them picked', (
      tester,
    ) async {
      final seated = await selectTwo(tester);
      await SeatedListHarness.openRowMenu(tester, _row('s44'));
      expect(_entries(tester).first, SemanticsIds.rowActionSelect);
      await _choose(tester, SemanticsIds.rowActionRename);
      await _type(tester, 'Peak');
      expect(seated.library.acts, ['rename s44 Peak']);

      await SeatedListHarness.openRowMenu(tester, _row('s43'));
      await _choose(tester, SemanticsIds.rowActionDelete);
      await tester.tap(_id(SemanticsIds.sheetConfirm));
      await settle(tester);
      expect(seated.library.acts.last, 'delete s43');
      expect(_count(tester), 2);
      for (final id in ['winter', 's45']) {
        expect(_inRow(id, find.byIcon(Icons.drag_handle)), findsOneWidget);
      }
    });
  });

  group('under the open menu', () {
    for (final (place, id) in [('a folder', 's45'), ('All notes', 'm1')]) {
      Future<SeatedListHarness> open(WidgetTester tester) async {
        final seated = await pump(tester);
        await (place == 'a folder'
            ? seated.openFolder(tester, 'training')
            : seated.openAllNotes(tester));
        await SeatedListHarness.openRowMenu(tester, _row(id));
        return seated;
      }

      testWidgets('a row of $place that is scrolled away is still acted on', (
        tester,
      ) async {
        final seated = await open(tester);
        final list = tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!;
        list.jumpTo(list.position.maxScrollExtent);
        await settle(tester);
        expect(
          find.byWidgetPredicate(_isRowOf(id), skipOffstage: false),
          findsNothing,
        );

        await _choose(tester, SemanticsIds.rowActionLabel);
        await _choose(tester, SemanticsIds.labelSwatch('green'));
        expect(seated.library.acts, ['label $id green']);
      });

      testWidgets('a row of $place that another device takes is acted on no '
          'more', (tester) async {
        final seated = await open(tester);
        seated.library.removeNote(id);
        await settle(tester);
        expect(_row(id), findsNothing);
        await _choose(tester, SemanticsIds.rowActionMove);
        expect(_id(SemanticsIds.folderPickerConfirm), findsNothing);
        expect(seated.library.acts, isEmpty);
      });
    }

    testWidgets('a row that is taken under what the menu opened is acted on '
        'no more', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      for (final (id, entry, answer) in [
        (
          's45',
          SemanticsIds.rowActionLabel,
          () => _choose(tester, SemanticsIds.labelSwatch('red')),
        ),
        ('s44', SemanticsIds.rowActionRename, () => _type(tester, 'Peak')),
        (
          's43',
          SemanticsIds.rowActionDelete,
          () => _choose(tester, SemanticsIds.sheetConfirm),
        ),
        (
          's42',
          SemanticsIds.rowActionSendCopy,
          () async {
            await tester.tap(find.text(l10n.exportAsText));
            await settle(tester);
          },
        ),
        ('s41', SemanticsIds.rowActionMove, () => _pickMoney(tester)),
      ]) {
        await SeatedListHarness.openRowMenu(tester, _row(id));
        await _choose(tester, entry);
        seated.library.removeNote(id);
        await settle(tester);
        await answer();
        expect(seated.library.acts, isEmpty, reason: entry);
        expect(_ringed(tester), isEmpty, reason: entry);
        expect(find.text(l10n.noteMoveFailed), findsNothing);
      }

      // Another device's move is not one to undo by the one that was asked for
      // before it was seen.
      await SeatedListHarness.openRowMenu(tester, _row('s40'));
      await _choose(tester, SemanticsIds.rowActionMove);
      seated.library.moveNote('s40', to: 'week');
      await settle(tester);
      await _pickMoney(tester);
      expect(seated.library.acts, isEmpty);
      expect(seated.library.notes['s40']!.folderId, 'week');

      for (final (id, entry, answer) in [
        (
          'winter',
          SemanticsIds.rowActionLabel,
          () => _choose(tester, SemanticsIds.labelSwatch('red')),
        ),
        ('spring', SemanticsIds.rowActionRename, () => _type(tester, 'Peak')),
        (
          'summer',
          SemanticsIds.rowActionDelete,
          () => _choose(tester, SemanticsIds.sheetConfirm),
        ),
        ('autumn', SemanticsIds.rowActionMove, () => _pickMoney(tester)),
      ]) {
        if (id != 'winter') {
          seated.library.addFolder(id, id, parentId: 'training');
          seated.library.renameFolder(id, id);
          await settle(tester);
        }
        await SeatedListHarness.openRowMenu(tester, _row(id));
        await _choose(tester, entry);
        seated.library.partnerTakesBack(id);
        await settle(tester);
        await answer();
        expect(seated.library.acts, isEmpty, reason: entry);
        expect(find.text(l10n.folderMoveFailed), findsNothing);
      }
    });

    testWidgets('a partner\'s note that is taken back while a folder is '
        'picked for its copy is not copied', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..holdsShared = true
          ..addFolder('hers', 'Hers', fromPartner: true)
          ..addNote('h1', 'Her note', folderId: 'hers', fromPartner: true)
          ..addNote('h2', 'Her plan', folderId: 'hers', fromPartner: true),
      );
      await seated.openFolder(tester, 'hers');
      for (final (id, isTaken) in [('h1', true), ('h2', false)]) {
        await SeatedListHarness.openRowMenu(tester, _row(id));
        await _choose(tester, SemanticsIds.rowActionCopyToMine);
        if (isTaken) seated.library.removeNote(id);
        await settle(tester);
        await _pickMoney(tester);
        expect(seated.library.acts, isTaken ? isEmpty : ['copy h2 money']);
      }
    });

    testWidgets('a list that leaves by itself acts no more', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..holdsShared = true
          ..addFolder('hers', 'Hers', fromPartner: true)
          ..addNote('h1', 'Her note', folderId: 'hers', fromPartner: true),
      );
      await seated.openFolder(tester, 'hers');
      await SeatedListHarness.openRowMenu(tester, _row('h1'));
      seated.library.partnerTakesBack('hers');
      await settle(tester);
      expect(_row('h1'), findsNothing);
      await _choose(tester, SemanticsIds.rowActionCopyToMine);
      expect(_id(SemanticsIds.folderPickerConfirm), findsNothing);
      expect(seated.library.acts, isEmpty);
    });

    testWidgets('a click beside it closes it and does nothing else', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      await SeatedListHarness.openRowMenu(tester, _row('s45'));
      await tester.tapAt(
        tester.getCenter(_row('s40')) + const Offset(-100, 0),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(_entries(tester), isEmpty);
      expect(_ringed(tester), isEmpty);
      expect(seated.controller.stackOf(ShellColumn.detail), isEmpty);
    });
  });
}

Finder _id(String identifier) => find.bySemanticsIdentifier(identifier);

Finder _row(String id) => _id(SemanticsIds.browserRow(id));

Finder _inRow(String id, Finder of) =>
    find.descendant(of: _row(id), matching: of);

bool Function(Widget) _isRowOf(String id) =>
    (widget) => widget is NoteRow && widget.metadata.id == id;

/// The open menu's entries by their ids, with `-` for a line.
List<String> _entries(WidgetTester tester) => [
  for (final widget in tester.widgetList(
    find.byWidgetPredicate(
      (widget) => widget is FormMenuItemRow || widget is PopupMenuDivider,
    ),
  ))
    widget is FormMenuItemRow ? widget.identifier! : '-',
];

List<String> _words(WidgetTester tester) => [
  for (final row in _menuRows(tester)) row.label,
];

/// The entries that are ticked, by their words.
List<String> _marked(WidgetTester tester) => [
  for (final row in _menuRows(tester))
    if (row.checked) row.label,
];

Iterable<FormMenuItemRow> _menuRows(WidgetTester tester) =>
    tester.widgetList<FormMenuItemRow>(find.byType(FormMenuItemRow));

List<ItemLabel> _dots(WidgetTester tester) => [
  for (final dot in tester.widgetList<LabelDot>(
    find.descendant(
      of: find.byType(FormMenuItemRow),
      matching: find.byType(LabelDot),
    ),
  ))
    dot.label,
];

/// The rows of the list that wear a ring.
List<String> _ringed(WidgetTester tester) => [
  for (final shell in tester.widgetList<ContentRowShell>(
    find.byType(ContentRowShell),
  ))
    if (shell.flat!.id case final id
        when _inRow(
          id,
          find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground &&
                (widget.decoration as BoxDecoration).border?.top.width ==
                    ShellMetrics.focusRingWidth,
          ),
        ).evaluate().isNotEmpty)
      id,
];

int _count(WidgetTester tester) =>
    tester.widget<SelectionAppBar>(find.byType(SelectionAppBar)).count;

Future<void> _choose(WidgetTester tester, String id) async {
  await tester.tap(_id(id), kind: PointerDeviceKind.mouse);
  await SeatedListHarness.settle(tester);
}

Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await SeatedListHarness.settle(tester);
}

/// Answers a dialog that asks for a name.
Future<void> _type(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextField), name);
  await tester.pump();
  await _choose(tester, SemanticsIds.sheetConfirm);
}

/// Picks Root's folder Money in the open picker.
Future<void> _pickMoney(WidgetTester tester) async {
  while (_id(SemanticsIds.folderPickerRow('money')).evaluate().isEmpty) {
    await _choose(tester, SemanticsIds.folderPickerUp);
  }
  await _choose(tester, SemanticsIds.folderPickerRow('money'));
  await _choose(tester, SemanticsIds.folderPickerConfirm);
}

class _RecordingDoor extends NoteChartDoor {
  final List<String> opened = [];

  @override
  Future<void> open(
    BuildContext context, {
    required String noteId,
    required String title,
  }) async => opened.add('$noteId $title');
}
