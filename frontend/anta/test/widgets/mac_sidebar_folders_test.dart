import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/focus_ring.dart';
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
    Brightness brightness = Brightness.light,
    void Function(NotesLibrary library)? library,
  }) async {
    final seated = SeatedListHarness();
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

  /// Folder 10 to Folder 69 at the top, before Money.
  void addSixty(NotesLibrary library) {
    for (var i = 10; i < 70; i++) {
      library.addFolder('f$i', 'Folder $i');
    }
  }

  group('the rows', () {
    for (final textScale in [1.0, 1.3, 2.0]) {
      for (final brightness in Brightness.values) {
        for (final locale in AppLocalizations.supportedLocales) {
          testWidgets('stand where the spec has them at $textScale, '
              '${brightness.name}, ${locale.languageCode}', (tester) async {
            final errors = await layoutErrorsDuring(() async {
              final seated = await pump(
                tester,
                textScale: textScale,
                brightness: brightness,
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

    testWidgets('are in the colours and the type of the spec, a selected one '
        'too', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'training');
      final colors = Theme.of(tester.element(_sidebar)).colorScheme;
      for (final (id, count, onRow, onCount, weight) in [
        (
          'training',
          '47',
          colors.onSecondaryContainer,
          colors.onSecondaryContainer,
          FontWeight.w600,
        ),
        (
          'money',
          '1',
          colors.onSurface,
          colors.onSurfaceVariant,
          FontWeight.w400,
        ),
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
        final written = tester.widget<Text>(_in(row, find.text(name))).style!;
        expect(written.color, onRow, reason: id);
        expect(written.fontWeight, weight, reason: id);
        final drawn = tester.widget<Text>(_in(row, find.text(count))).style!;
        expect(drawn.color, onCount, reason: id);
        expect(drawn.fontSize, 11, reason: id);
      }
      // Material's tracking costs a name its last letter or two.
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: _id(SemanticsIds.sidebarList),
          matching: find.byType(Text),
        ),
      )) {
        expect(text.style!.letterSpacing, 0, reason: text.data);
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

    for (final brightness in Brightness.values) {
      testWidgets('can be read, ${brightness.name}', (tester) async {
        final seated = await pump(tester, brightness: brightness);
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
        final colors = SeatedListHarness.themeOf(brightness).colorScheme;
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
        'tooltip, which says nothing of one that is whole', (tester) async {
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

      final mouse = await _hover(tester, label);
      expect(find.text(name), findsNWidgets(2));
      await mouse.moveTo(
        tester.getCenter(_in(_folder('money'), find.text('Money'))),
      );
      await settle(tester);
      expect(Tooltip.dismissAllToolTips(), isFalse);
      expect(
        _said(tester, _folder('long')).label,
        '$name, ${l10n.noteCountLabel(0)}',
      );
      expect(_said(tester, _folder('long')).tooltip, isEmpty);
    });

    testWidgets('have the whole of a heading that is cut in a tooltip', (
      tester,
    ) async {
      const locale = Locale('ro');
      await pump(
        tester,
        textScale: 2,
        locale: locale,
        library: (library) =>
            library.addFolder('hers', 'Alps', fromPartner: true),
      );
      final words = lookupAppLocalizations(locale);
      final heading = words.shareFromPartner(words.sharePartnerFallback);
      final label = find.descendant(of: _sidebar, matching: find.text(heading));
      await tester.ensureVisible(label);
      await settle(tester);
      await _hover(tester, label);
      expect(label, findsNWidgets(2));
      final said = tester.getSemantics(label.first).getSemanticsData();
      expect(said.label, heading);
      expect(said.tooltip, isEmpty);
    });

    testWidgets('of sixty folders have the selected one in sight and clear of '
        'the edges, and a line at the bottom while more lie below', (
      tester,
    ) async {
      final seated = await pump(tester, library: addSixty);
      final list = tester.getRect(_id(SemanticsIds.sidebarList));
      final line = find.descendant(
        of: _sidebar,
        matching: find.byType(Divider),
      );
      expect(line, findsOneWidget);
      expect(tester.getRect(line).bottom, list.bottom);
      expect(tester.getRect(_id(SemanticsIds.sidebarSync)).top, list.bottom);
      Rect at(String id) => tester.getRect(_id(_folder(id)));
      expect(tester.getRect(line).left, at('f10').left);
      expect(tester.getRect(line).right, at('f10').right);

      await seated.openFolder(tester, 'f69');
      expect(list.bottom - at('f69').bottom, 8);
      expect(line, findsOneWidget);
      await seated.openFolder(tester, 'winter');
      expect(list.bottom - at('winter').bottom, 8);
      expect(line, findsNothing, reason: 'it is the last of them');
      await seated.openFolder(tester, 'f10');
      expect(at('f10').top - list.top, 8);
      expect(line, findsOneWidget);
    });

    testWidgets('scroll to the selected one where its name or another folder '
        'puts it, and to no other', (tester) async {
      final seated = await pump(tester, library: addSixty);
      final list = tester.getRect(_id(SemanticsIds.sidebarList));
      bool isWhole(String id) {
        final row = tester.getRect(_id(_folder(id)));
        return row.top >= list.top && row.bottom <= list.bottom;
      }

      final scroll = tester.state<ScrollableState>(_scrollable).position;
      await seated.openFolder(tester, 'f12');
      seated.library.renameFolder('f12', 'Zebra');
      await settle(tester);
      expect(isWhole('f12'), isTrue);
      scroll.jumpTo(0);
      seated.library
        ..renameFolder('f12', 'Aardvark')
        ..moveFolder('f12', to: 'training');
      await settle(tester);
      expect(_selected(tester), ['Aardvark']);
      expect(isWhole('f12'), isTrue);

      scroll.jumpTo(300);
      seated.library
        ..renameFolder('f20', 'Alps')
        ..moveFolder('f30', to: 'training')
        ..removeNote('m1');
      await settle(tester);
      expect(scroll.pixels, 300);
    });

    testWidgets('leave the scrollbar the card\'s margin, and the counts take '
        'their clicks', (tester) async {
      final seated = await pump(tester, library: addSixty);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(_scrollable),
          scrollDelta: const Offset(0, 600),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final bar = tester.getRect(_scrollable);
      final (id, row) = [
        for (var i = 10; i < 70; i++)
          ('f$i', tester.getRect(_id(_folder('f$i')))),
      ].firstWhere((folder) => folder.$2.contains(bar.center));
      expect(bar.right - row.right, 8);
      final thumb = tester
          .widgetList<CustomPaint>(
            find.descendant(of: _sidebar, matching: find.byType(CustomPaint)),
          )
          .map((paint) => paint.foregroundPainter)
          .whereType<ScrollbarPainter>()
          .single;
      expect(thumb.crossAxisMargin + thumb.thickness, 7);
      // The thumb is at this height, for the list is scrolled halfway.
      final count = tester.getRect(_in(_folder(id), find.text('0')));
      await tester.tapAt(
        count.centerRight - const Offset(1, 0),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(seated.controller.section?.folderId, id);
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
      await _clickChevron(tester, 'hers');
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

    testWidgets('has the name\'s colour while a pointer is at it, and not at '
        'the rest of the row', (tester) async {
      await pump(tester);
      final colors = Theme.of(tester.element(_sidebar)).colorScheme;
      final chevron = _in(
        _folder('training'),
        find.byIcon(Icons.chevron_right_rounded),
      );
      Color? drawn() => tester.widget<Icon>(chevron).color;
      expect(drawn(), colors.onSurfaceVariant);
      final mouse = await _hover(tester, _id(_fold('training')));
      expect(drawn(), colors.onSurface);
      await mouse.moveTo(tester.getCenter(_id(_folder('training'))));
      await settle(tester);
      expect(drawn(), colors.onSurfaceVariant);
    });

    testWidgets('has the first it unfolds in sight from the list\'s foot too', (
      tester,
    ) async {
      await pump(tester, library: addSixty);
      final list = tester.getRect(_id(SemanticsIds.sidebarList));
      final scroll = tester.state<ScrollableState>(_scrollable).position;
      scroll.jumpTo(scroll.maxScrollExtent - 8);
      await settle(tester);
      expect(tester.getRect(_id(_folder('training'))).bottom, list.bottom);
      await _clickChevron(tester, 'training');
      expect(list.bottom - tester.getRect(_id(_folder('winter'))).bottom, 8);
    });

    testWidgets('leaves a sidebar over the content where it is, which a '
        'folder that is picked closes', (tester) async {
      final seated = await pump(tester, surface: small);
      await seated.openAllNotes(tester);
      await tester.tap(_id(SemanticsIds.shellSidebarShow));
      await settle(tester);
      await tester.ensureVisible(_id(_folder('training')));
      await settle(tester);
      await _clickChevron(tester, 'training');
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
        expect(_ringed(tester), ['Training']);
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
      expect(chevron.label, l10n.showSubfolders);
      expect(chevron.hint, 'Training');
      expect(chevron.flagsCollection.isButton, isTrue);
      expect(chevron.flagsCollection.isExpanded, Tristate.isFalse);

      act(_folder('training'), SemanticsAction.expand);
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      row = _said(tester, _folder('training'));
      expect(row.flagsCollection.isExpanded, Tristate.isTrue);
      expect(row.hasAction(SemanticsAction.expand), isFalse);
      chevron = _said(tester, _fold('training'));
      expect(chevron.label, l10n.hideSubfolders);
      expect(chevron.flagsCollection.isExpanded, Tristate.isTrue);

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

  group('the keys', () {
    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle(tester);
    }

    testWidgets('stay in the sidebar with → and ←, whatever row has them, and '
        '← goes out of a folder before it folds it', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      for (final id in [
        SemanticsIds.sidebarAllNotes,
        SemanticsIds.sidebarRoot,
        _folder('money'),
        SemanticsIds.sidebarSync,
      ]) {
        final focus = _focusAt(tester, id)..requestFocus();
        await tester.pump();
        for (final key in [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowLeft,
        ]) {
          await press(tester, key);
          expect(focus.hasPrimaryFocus, isTrue, reason: '$id, $key');
        }
      }

      _focusOf(tester, 'winter').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(_ringed(tester), ['Winter block']);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_ringed(tester), ['Training']);
      expect(_rows(tester), ['Money', 'Training', 'Winter block']);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_rows(tester), ['Money', 'Training']);
      expect(_ringed(tester), ['Training']);
      expect(seated.controller.section?.folderId, 'winter');
    });

    testWidgets('have a held arrow go on, and one with a modifier fold '
        'nothing', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      _focusOf(tester, 'winter').requestFocus();
      await tester.pump();
      for (final modifier in [
        LogicalKeyboardKey.shiftLeft,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.controlLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        await press(tester, LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(modifier);
        expect(_ringed(tester), ['Winter block'], reason: '$modifier');
      }

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
        await settle(tester);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await settle(tester);
      expect(_rows(tester), ['Money', 'Training']);
      expect(_ringed(tester), ['Training']);
    });

    testWidgets('bring the row they go out to into sight', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 10; i < 70; i++) {
            library.addFolder('t$i', 'Block $i', parentId: 'training');
          }
        },
      );
      await seated.openFolder(tester, 't69');
      _focusOf(tester, 't69').requestFocus();
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(_ringed(tester), ['Training']);
      final list = tester.getRect(_id(SemanticsIds.sidebarList));
      expect(tester.getRect(_id(_folder('training'))).top - list.top, 8);
    });

    testWidgets('of a row that goes are taken by the one it was under, else by '
        'Root', (tester) async {
      final seated = await pump(tester);
      await seated.openFolder(tester, 'winter');
      _focusOf(tester, 'winter').requestFocus();
      await tester.pump();
      await _clickChevron(tester, 'training');
      expect(_focusOf(tester, 'training').hasPrimaryFocus, isTrue);

      await press(tester, LogicalKeyboardKey.arrowRight);
      _focusOf(tester, 'winter').requestFocus();
      await tester.pump();
      await seated.library.folderStorage.deleteFolder('winter');
      await settle(tester);
      expect(_focusOf(tester, 'training').hasPrimaryFocus, isTrue);

      await seated.library.folderStorage.deleteFolder('training');
      await settle(tester);
      expect(
        _focusAt(tester, SemanticsIds.sidebarRoot).hasPrimaryFocus,
        isTrue,
      );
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

      await _clickChevron(tester, 'training');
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

    testWidgets('stays out of sight as its parent is unfolded by hand, whose '
        'chevron stays under the pointer, and comes into sight by any other '
        'way', (tester) async {
      final seated = await pump(
        tester,
        library: (library) {
          for (var i = 10; i < 50; i++) {
            library.addFolder('t$i', 'Block $i', parentId: 'training');
          }
        },
      );
      final list = tester.getRect(_id(SemanticsIds.sidebarList));
      final scroll = tester.state<ScrollableState>(_scrollable).position;
      bool isWhole(String id) {
        final row = tester.getRect(_id(_folder(id)));
        return row.top >= list.top && row.bottom <= list.bottom;
      }

      Future<void> foldAndUnfold() async {
        scroll.jumpTo(0);
        await settle(tester);
        await _clickChevron(tester, 'training');
        expect(_selected(tester), ['Training']);
        final chevron = tester.getRect(_id(_fold('training')));
        await _clickChevron(tester, 'training');
        expect(tester.getRect(_id(_fold('training'))), chevron);
      }

      await seated.openFolder(tester, 't49');
      expect(isWhole('t49'), isTrue);
      await foldAndUnfold();
      expect(isWhole('t49'), isFalse);

      // The sidebar that comes back.
      seated.controller.isSidebarHidden.value = true;
      await settle(tester);
      seated.controller.isSidebarHidden.value = false;
      await settle(tester);
      expect(isWhole('t49'), isTrue);

      // Another folder in it, there already and then folded away.
      await foldAndUnfold();
      await seated.openFolder(tester, 't48');
      expect(isWhole('t48'), isTrue);
      await foldAndUnfold();
      await _clickChevron(tester, 'training');
      await seated.openFolder(tester, 't47');
      expect(isWhole('t47'), isTrue);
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
      await _clickChevron(tester, 'training');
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

final Finder _scrollable = find.descendant(
  of: _sidebar,
  matching: find.byType(Scrollable),
);

Finder _id(String id) => find.bySemanticsIdentifier(id);

Finder _in(String id, Finder matching) =>
    find.descendant(of: _id(id), matching: matching);

String _folder(String id) => SemanticsIds.sidebarFolder(id);
String _fold(String id) => SemanticsIds.sidebarFolderFold(id);

SemanticsData _said(WidgetTester tester, String id) =>
    tester.getSemantics(_id(id)).getSemanticsData();

/// Folds or unfolds [folder] by its chevron, whose semantics node lies over
/// what takes the click.
Future<void> _clickChevron(WidgetTester tester, String folder) async {
  await tester.tapAt(
    tester.getCenter(_id(_fold(folder))),
    kind: PointerDeviceKind.mouse,
  );
  await SeatedListHarness.settle(tester);
}

/// Has a mouse come to the middle of [target] and wait there for a tooltip.
Future<TestGesture> _hover(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pump(ShellMetrics.tooltipWait);
  await SeatedListHarness.settle(tester);
  return mouse;
}

/// The node the keys are on when the row of [folder] has them.
FocusNode _focusOf(WidgetTester tester, String folder) =>
    _focusAt(tester, _folder(folder));

/// As [_focusOf], for any row by its id.
FocusNode _focusAt(WidgetTester tester, String row) =>
    Focus.of(tester.element(_in(row, find.byType(Icon)).first));

/// The names of the folders the sidebar lists, from the top.
List<String> _rows(WidgetTester tester) => _names(tester, (_) => true);

List<String> _selected(WidgetTester tester) =>
    _names(tester, (row) => row.flagsCollection.isSelected == Tristate.isTrue);

/// The names of the folders with the line that says where the keys are.
List<String> _ringed(WidgetTester tester) => [
  for (final ring
      in find
          .descendant(of: _sidebar, matching: find.byType(FocusRing))
          .evaluate())
    if (tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: find.byElementPredicate((element) => element == ring),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration !=
        const BoxDecoration())
      tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byElementPredicate((element) => element == ring),
                  matching: find.byType(Text),
                )
                .first,
          )
          .data!,
];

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
