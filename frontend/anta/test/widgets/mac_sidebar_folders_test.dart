import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/seated_list_harness.dart';

/// The folders in the Mac's sidebar (§4 of `docs/macos-notes-spec.md`) in the
/// real shell, over a [NotesLibrary] and in the app's own font: Training with
/// Winter block in it, which has Week 1 in it, and Money.
void main() {
  final l10n = AppLocalizationsEn();
  const settle = SeatedListHarness.settle;
  const small = Size(700, 480);

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  Future<SeatedListHarness> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    ThemeData? theme,
    void Function(NotesLibrary library)? library,
  }) async {
    final seated = SeatedListHarness();
    library?.call(seated.library);
    await seated.pump(
      tester,
      surface: surface,
      locale: locale,
      textScale: textScale,
      theme: theme,
    );
    return seated;
  }

  group('the rows', () {
    for (final textScale in [1.0, 1.3, 2.0]) {
      for (final (theme, brightness) in [
        (AppTheme.light(), 'light'),
        (AppTheme.dark(), 'dark'),
      ]) {
        for (final locale in AppLocalizations.supportedLocales) {
          testWidgets('stand where the spec has them at $textScale, '
              '$brightness, ${locale.languageCode}', (tester) async {
            final errors = await layoutErrorsDuring(() async {
              final seated = await pump(
                tester,
                textScale: textScale,
                theme: theme,
                locale: locale,
              );
              await seated.openFolder(tester, 'winter');
            });
            expect(errors, isEmpty);

            final words = lookupAppLocalizations(locale);
            for (final (id, glyph, label) in [
              (SemanticsIds.sidebarRoot, 8.0, words.rootFolder),
              (_folder('money'), 28.0, 'Money'),
              (_folder('training'), 28.0, 'Training'),
              (_folder('winter'), 48.0, 'Winter block'),
            ]) {
              final row = tester.getRect(_id(id));
              if (textScale == 1) expect(row.height, 28, reason: id);
              expect(row.height, greaterThanOrEqualTo(28), reason: id);
              final icon = _in(id, find.byIcon(Icons.folder_outlined));
              expect(tester.getSize(icon), const Size.square(16), reason: id);
              expect(tester.getRect(icon).left - row.left, glyph, reason: id);
              final text = tester.getRect(_in(id, find.text(label)));
              expect(text.left - row.left, glyph + 24, reason: id);
              expect(text.center.dy, closeTo(row.center.dy, 1), reason: id);
            }

            for (final (id, count) in [
              (SemanticsIds.sidebarAllNotes, 48),
              (_folder('money'), 1),
              (_folder('training'), 47),
              (_folder('winter'), 2),
            ]) {
              final drawn = _in(id, find.text('$count'));
              if (textScale < 1.3) {
                expect(
                  tester.getRect(_id(id)).right - tester.getRect(drawn).right,
                  8,
                  reason: id,
                );
              } else {
                expect(drawn, findsNothing, reason: id);
              }
              expect(
                _said(tester, id).label,
                endsWith(', ${words.noteCountLabel(count)}'),
                reason: id,
              );
            }
            expect(
              _said(tester, SemanticsIds.sidebarRoot).label,
              words.rootFolder,
            );
          });
        }
      }
    }

    testWidgets('follow Root by name, a subfolder under its own, with a '
        'chevron where the sidebar lists something below', (tester) async {
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('alps', 'Alps')
          ..addFolder('peak', 'Peak', parentId: 'alps')
          ..addFolder('autumn', 'Autumn', parentId: 'training'),
      );
      expect(_rows(tester), ['Alps', 'Money', 'Training']);
      expect(_id(_fold('alps')), findsOneWidget);
      expect(_id(_fold('money')), findsNothing);

      await seated.openFolder(tester, 'winter');
      expect(_rows(tester), [
        'Alps',
        'Money',
        'Training',
        'Autumn',
        'Winter block',
      ]);
      // It has Week 1 in it, which the sidebar does not go down to.
      expect(_id(_fold('winter')), findsNothing);

      final row = tester.getRect(_id(_folder('alps')));
      final glyph = _in(
        _folder('alps'),
        find.byIcon(Icons.chevron_right_rounded),
      );
      expect(tester.widget<Icon>(glyph).size, 16);
      expect(
        tester.getRect(glyph).center,
        row.centerLeft + const Offset(14, 0),
      );
      expect(
        tester.getRect(_id(_fold('alps'))),
        Rect.fromLTWH(row.left, row.top, 28, row.height),
      );
    });

    testWidgets('are in the colours of the spec, a selected one too', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final colors = Theme.of(tester.element(_sidebar)).colorScheme;
      for (final (id, count, onRow, onCount) in [
        (
          'training',
          '47',
          colors.onSecondaryContainer,
          colors.onSecondaryContainer,
        ),
        ('money', '1', colors.onSurface, colors.onSurfaceVariant),
      ]) {
        final name = seated.library.folders[id]!.name;
        final row = _folder(id);
        expect(
          tester
              .widget<Icon>(_in(row, find.byIcon(Icons.folder_outlined)))
              .color,
          colors.primary,
          reason: id,
        );
        expect(
          tester.widget<Text>(_in(row, find.text(name))).style!.color,
          onRow,
          reason: id,
        );
        final drawn = tester.widget<Text>(_in(row, find.text(count))).style!;
        expect(drawn.color, onCount, reason: id);
        expect(drawn.fontSize, 11, reason: id);
      }
      expect(
        tester
            .widget<Icon>(
              _in(SemanticsIds.sidebarRoot, find.byIcon(Icons.folder_outlined)),
            )
            .color,
        colors.primary,
      );
    });

    for (final (theme, brightness) in [
      (AppTheme.light(), 'light'),
      (AppTheme.dark(), 'dark'),
    ]) {
      testWidgets('can be read, $brightness', (tester) async {
        final seated = await pump(tester, theme: theme);
        for (final shown in ['winter', 'training']) {
          await seated.openFolder(tester, shown);
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(
            tester,
            meetsGuideline(
              CustomMinimumContrastGuideline(
                finder: find.descendant(
                  of: _id(SemanticsIds.sidebarList),
                  matching: find.byType(Text),
                ),
              ),
            ),
          );
        }
        // The matchers know a text's colour by its pixels, and a glyph has
        // too few whole ones: its colours are put side by side instead.
        final colors = theme.colorScheme;
        double contrast(Color a, Color b) {
          final (la, lb) = (a.computeLuminance(), b.computeLuminance());
          return (la > lb ? la + 0.05 : lb + 0.05) /
              (la > lb ? lb + 0.05 : la + 0.05);
        }

        for (final ground in [
          colors.surfaceContainer,
          colors.secondaryContainer,
        ]) {
          for (final glyph in [colors.primary, colors.onSurfaceVariant]) {
            expect(contrast(glyph, ground), greaterThanOrEqualTo(3));
          }
        }
      });
    }

    testWidgets('cut a long name short of the count and have all of it in a '
        'tooltip', (tester) async {
      const name = 'Everything that was written down in the winter of 2025';
      final seated = await pump(
        tester,
        library: (library) => library.addFolder('long', name),
      );
      await seated.openAllNotes(tester);
      final label = _in(_folder('long'), find.text(name));
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: label, matching: find.byType(RichText)),
            )
            .didExceedMaxLines,
        isTrue,
      );
      final count = tester.getRect(_in(_folder('long'), find.text('0')));
      expect(count.left - tester.getRect(label).right, 8);
      expect(tester.getSize(_id(_folder('long'))).height, 28);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(label));
      await tester.pump(ShellMetrics.tooltipWait);
      await settle(tester);
      expect(find.text(name), findsNWidgets(2));
      expect(
        _said(tester, _folder('long')).label,
        '$name, ${l10n.noteCountLabel(0)}',
      );
      expect(_said(tester, _folder('long')).tooltip, isEmpty);
    });

    testWidgets('of sixty folders have the selected one in sight, and a line '
        'at the bottom while more lie below', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 10; i < 70; i++) {
            library.addFolder('f$i', 'Folder $i');
          }
        },
      );
      final list = tester.getRect(_id(SemanticsIds.sidebarList));
      bool isWhole(String id) {
        final row = tester.getRect(_id(_folder(id)));
        return row.top >= list.top && row.bottom <= list.bottom;
      }

      final line = find.descendant(
        of: _sidebar,
        matching: find.byType(Divider),
      );
      expect(line, findsOneWidget);
      expect(tester.getRect(line).bottom, list.bottom);
      expect(isWhole('f69'), isFalse);

      await seated.openFolder(tester, 'f69');
      expect(isWhole('f69'), isTrue);
      expect(line, findsOneWidget);
      await seated.openFolder(tester, 'winter');
      expect(isWhole('winter'), isTrue);
      expect(line, findsNothing, reason: 'it is the last of them');
      await seated.openFolder(tester, 'f10');
      expect(isWhole('f10'), isTrue);
      expect(line, findsOneWidget);
    });

    testWidgets('follow what happens to the folders, an import too', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      seated.library
        ..renameFolder('winter', 'Winter')
        ..removeNote('w1');
      await settle(tester);
      expect(_said(tester, _folder('winter')).label, 'Winter, 1 note');

      await seated.library.folderStorage.deleteFolder('money');
      await settle(tester);
      expect(_rows(tester), ['Training', 'Winter']);

      _sidebar.evaluate().single.read<ImportExportBloc>().add(
        const ImportFileRequested(
          filePath: 'imported',
          targetFolderId: 'winter',
        ),
      );
      await settle(tester);
      expect(_said(tester, _folder('winter')).label, 'Winter, 2 notes');
    });

    testWidgets('of the partner stand under their name after the person\'s '
        'own, two levels of them, while there are some', (tester) async {
      final heading = l10n.shareFromPartner(l10n.sharePartnerFallback);
      final seated = await pump(
        tester,
        library: (library) => library
          ..addFolder('hers', 'Alps', fromPartner: true)
          ..addFolder('route', 'Route', parentId: 'hers', fromPartner: true)
          ..addFolder('day', 'Day 1', parentId: 'route', fromPartner: true),
      );
      expect(_rows(tester), ['Money', 'Training', 'Alps']);
      await tester.tapAt(tester.getCenter(_id(_fold('hers'))));
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Alps', 'Route']);
      final label = find.descendant(of: _sidebar, matching: find.text(heading));
      expect(
        tester.getRect(label).top,
        greaterThanOrEqualTo(tester.getRect(_id(_folder('training'))).bottom),
      );
      expect(
        tester.getRect(label).bottom,
        lessThanOrEqualTo(tester.getRect(_id(_folder('hers'))).top),
      );
      expect(
        tester.getSemantics(label).getSemanticsData().flagsCollection.isHeader,
        isTrue,
      );

      await tester.tap(_id(_folder('route')));
      await settle(tester);
      expect(seated.controller.section?.folderId, 'route');

      seated.library
        ..partnerTakesBack('day')
        ..partnerTakesBack('route')
        ..partnerTakesBack('hers');
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training']);
      expect(label, findsNothing);
    });
  });

  group('the chevron', () {
    testWidgets('is the row\'s first 28: a click there folds and unfolds and '
        'does nothing else, one past it opens the folder', (tester) async {
      final seated = await pump(tester);
      await seated.openAllNotes(tester);
      final place = seated.controller.section;
      final row = tester.getRect(_id(_folder('training')));
      for (final spot in [
        row.centerLeft + const Offset(1, 0),
        row.bottomLeft + const Offset(27, -1),
      ]) {
        await tester.tapAt(spot, kind: PointerDeviceKind.mouse);
        await settle(tester);
        expect(_rows(tester), ['Money', 'Training', 'Winter block']);
        await tester.tapAt(spot, kind: PointerDeviceKind.mouse);
        await settle(tester);
        expect(_rows(tester), ['Money', 'Training']);
        expect(seated.controller.section, place);
      }

      await tester.tapAt(
        row.centerLeft + const Offset(29, 0),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(seated.controller.section?.folderId, 'training');
      expect(_rows(tester), ['Money', 'Training'], reason: 'still folded');
    });

    testWidgets('leaves a sidebar over the content where it is, which a '
        'folder that is picked closes', (tester) async {
      final seated = await pump(tester, surface: small);
      await seated.openAllNotes(tester);
      await tester.tap(_id(SemanticsIds.shellSidebarShow));
      await settle(tester);
      await tester.ensureVisible(_id(_folder('training')));
      await settle(tester);
      await tester.tap(_id(_fold('training')));
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      expect(_id(SemanticsIds.sidebarHide).hitTestable(), findsOneWidget);

      await tester.ensureVisible(_id(_folder('winter')));
      await settle(tester);
      await tester.tap(_id(_folder('winter')));
      await settle(tester);
      expect(seated.controller.section?.folderId, 'winter');
      expect(_id(SemanticsIds.sidebarHide).hitTestable(), findsNothing);
    });

    testWidgets('has the arrows of its row for the keyboard, and is no tab '
        'stop of its own', (tester) async {
      final seated = await pump(tester);
      await seated.openAllNotes(tester);
      _focusOf(tester, 'training').requestFocus();
      await tester.pump();

      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await settle(tester);
        expect(_focusOf(tester, 'training').hasPrimaryFocus, isTrue);
      }

      for (var i = 0; i < 2; i++) {
        await press(LogicalKeyboardKey.arrowRight);
        expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      }
      for (var i = 0; i < 2; i++) {
        await press(LogicalKeyboardKey.arrowLeft);
        expect(_rows(tester), ['Money', 'Training']);
      }
      expect(seated.controller.section?.folderId, isNull);

      await press(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await settle(tester);
      expect(_focusOf(tester, 'winter').hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(seated.controller.section?.folderId, 'winter');
    });

    testWidgets('goes with the last folder it folds, and the keys stay on the '
        'row, wherever its name puts it', (tester) async {
      final seated = await pump(tester);
      final focus = _focusOf(tester, 'training')..requestFocus();
      await tester.pump();
      seated.library
        ..moveFolder('winter', to: 'money')
        ..renameFolder('training', 'Archive');
      await settle(tester);
      expect(_rows(tester), ['Archive', 'Money']);
      expect(_id(_fold('training')), findsNothing);
      expect(_id(_fold('money')), findsOneWidget);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(_focusOf(tester, 'training'), same(focus));
    });

    testWidgets('is said to a screen reader, on the row and as a button beside '
        'it', (tester) async {
      await pump(tester);
      SemanticsNode node(String id) => tester.getSemantics(_id(id));
      void act(String id, SemanticsAction action) =>
          node(id).owner!.performAction(node(id).id, action);
      const words = DefaultMaterialLocalizations();

      final money = _said(tester, _folder('money'));
      expect(money.flagsCollection.isExpanded, Tristate.none);
      expect(money.hasAction(SemanticsAction.expand), isFalse);

      var row = _said(tester, _folder('training'));
      expect(row.label, 'Training, 47 notes');
      expect(row.flagsCollection.isButton, isTrue);
      expect(row.flagsCollection.isExpanded, Tristate.isFalse);
      expect(row.hasAction(SemanticsAction.expand), isTrue);
      expect(row.hasAction(SemanticsAction.collapse), isFalse);
      var chevron = _said(tester, _fold('training'));
      expect(chevron.label, words.collapsedIconTapHint);
      expect(chevron.hint, 'Training');
      expect(chevron.flagsCollection.isButton, isTrue);

      act(_folder('training'), SemanticsAction.expand);
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      row = _said(tester, _folder('training'));
      expect(row.flagsCollection.isExpanded, Tristate.isTrue);
      expect(row.hasAction(SemanticsAction.expand), isFalse);
      expect(_said(tester, _fold('training')).label, words.expandedIconTapHint);

      act(_folder('training'), SemanticsAction.collapse);
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training']);
      act(_fold('training'), SemanticsAction.tap);
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      chevron = _said(tester, _fold('training'));
      expect(chevron.hasAction(SemanticsAction.tap), isTrue);
    });
  });

  group('the selected folder', () {
    testWidgets('unfolds the one it is in as it is picked in the list, and is '
        'let be once that is folded by hand, whose row then stands for it', (
      tester,
    ) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      expect(_rows(tester), ['Money', 'Training']);
      await tester.tap(find.widgetWithText(FolderRow, 'Winter block'));
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      expect(_selected(tester), ['Winter block']);

      await tester.tap(_id(_fold('training')));
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training']);
      expect(_selected(tester), ['Training']);
      expect(seated.controller.section?.folderId, 'winter');
      final colors = Theme.of(tester.element(_sidebar)).colorScheme;
      expect(
        tester
            .widget<Text>(_in(_folder('training'), find.text('Training')))
            .style!
            .color,
        colors.onSecondaryContainer,
      );

      seated.library.renameFolder('winter', 'Winter');
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training']);

      // One the sidebar does not list has the row of the one it came over.
      await tester.tap(find.widgetWithText(FolderRow, 'Week 1'));
      await settle(tester);
      expect(seated.controller.stackOf(ShellColumn.list), hasLength(2));
      expect(_selected(tester), ['Training']);

      // The parent's own row opens the parent.
      await tester.tap(_id(_folder('training')));
      await settle(tester);
      expect(seated.controller.section?.folderId, 'training');
      expect(_selected(tester), ['Training']);
    });

    testWidgets('has its parent unfolded where it was there before the '
        'folders were read, as at a launch', (tester) async {
      late Completer<void> gate;
      final seated = await pump(
        tester,
        library: (library) => gate = library.sidebarGate = Completer(),
      );
      await seated.openFolder(tester, 'winter');
      expect(_rows(tester), isEmpty);
      expect(_id(SemanticsIds.sidebarRoot), findsOneWidget);
      gate.complete();
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      expect(_selected(tester), ['Winter block']);
    });

    testWidgets('and what is unfolded are the same when the sidebar comes '
        'back', (tester) async {
      final seated = await pump(tester);
      await tester.tap(_id(_fold('training')));
      await settle(tester);
      seated.controller.isSidebarHidden.value = true;
      await settle(tester);
      expect(_sidebar, findsNothing);
      seated.library.renameFolder('winter', 'Winter');
      await settle(tester);
      seated.controller.isSidebarHidden.value = false;
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter']);
    });
  });
}

final Finder _sidebar = find.byType(AppSidebar);

Finder _id(String id) => find.bySemanticsIdentifier(id);

Finder _in(String id, Finder matching) =>
    find.descendant(of: _id(id), matching: matching);

String _folder(String id) => SemanticsIds.sidebarFolder(id);
String _fold(String id) => SemanticsIds.sidebarFolderFold(id);

SemanticsData _said(WidgetTester tester, String id) =>
    tester.getSemantics(_id(id)).getSemanticsData();

/// The node the keys are on when the row of [folder] has them.
FocusNode _focusOf(WidgetTester tester, String folder) => Focus.of(
  tester.element(_in(_folder(folder), find.byIcon(Icons.folder_outlined))),
);

/// The names of the folders the sidebar lists, from the top.
List<String> _rows(WidgetTester tester) => _names(tester, (_) => true);

List<String> _selected(WidgetTester tester) =>
    _names(tester, (row) => row.flagsCollection.isSelected == Tristate.isTrue);

List<String> _names(
  WidgetTester tester,
  bool Function(SemanticsData row) isMeant,
) {
  const folder = 'sidebar-folder-';
  final rows = find.byElementPredicate((element) {
    final id = switch (element.widget) {
      Semantics(:final properties) => properties.identifier,
      _ => null,
    };
    return id != null &&
        id.startsWith(folder) &&
        !id.startsWith(SemanticsIds.sidebarFolderFold(''));
  });
  return [
    for (final element in rows.evaluate())
      if (tester.getSemantics(find.byElementPredicate((e) => e == element))
          case final node when isMeant(node.getSemanticsData()))
        node.getSemanticsData().label.split(', ').first,
  ];
}
