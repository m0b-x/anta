import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/form_metrics.dart';
import 'package:anta/constants/label_appearance.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/folder.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/label_style.dart';
import 'package:anta/models/movable_item.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/label_dot.dart';
import 'package:anta/widgets/label_swatch_strip.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/selection_action_bar.dart';

import '../support/mac_layout_variant.dart';

/// The row anatomy the navigation mock fixes, measured rather than eyeballed.
///
/// These rows only need a [Theme] and the localizations to build — the
/// database-backed paths (rename, delete, share) hang off the action sheet,
/// and the browser page suite exercises those where a real drift lives.

/// A colour no row surface paints, so a finder keyed on it can only match the
/// label stripe.
const Color stripeColor = Color(0xFF00AA88);

/// The stripe is the only *rectangular* box painted in a label colour — the
/// dot is a circle, and matching on colour alone catches it too.
Finder findStripe(Color color) => find.byWidgetPredicate(
  (widget) =>
      widget is DecoratedBox &&
      widget.decoration is BoxDecoration &&
      (widget.decoration as BoxDecoration).color == color &&
      (widget.decoration as BoxDecoration).shape == BoxShape.rectangle,
);

/// The merged data of every semantics node a screen reader actually stops on,
/// walking the whole tree [seed] belongs to.
///
/// A node merged into its parent still exists in the tree but never reaches
/// the platform, so counting *exposed* nodes is the only way to say "one stop
/// per row" rather than "one `Semantics` widget per row".
List<SemanticsData> exposedSemantics(WidgetTester tester, Finder seed) {
  var root = tester.getSemantics(seed);
  while (root.parent != null) {
    root = root.parent!;
  }
  final found = <SemanticsData>[];
  void visit(SemanticsNode node) {
    if (!node.isMergedIntoParent) found.add(node.getSemanticsData());
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return found;
}

/// Every exposed node whose merged label carries [label].
List<SemanticsData> exposedCarrying(
  WidgetTester tester,
  Finder seed,
  String label,
) => [
  for (final data in exposedSemantics(tester, seed))
    if (data.label.contains(label)) data,
];

void main() {
  final l10n = AppLocalizationsEn();

  // The facade is process-global: a test that leaves it on the stripe would
  // hand the next one a browser it never asked for.
  tearDown(() => LabelAppearance.style.value = LabelStyle.dot);

  Folder folderNamed(String name, {ItemLabel label = ItemLabel.none}) => Folder(
    id: 'f-$name',
    name: name,
    createdAt: DateTime(2026, 1, 1),
    label: label,
  );

  NoteMetadata noteNamed(
    String title, {
    String preview = '',
    ItemLabel label = ItemLabel.none,
  }) => NoteMetadata(
    id: 'n-$title',
    folderId: 'f',
    title: title,
    preview: preview,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime.now(),
    contentLength: preview.length,
    chunkCount: 1,
    isCompressed: false,
    label: label,
  );

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ListView(children: [child])),
      ),
    );
    await tester.pump();
  }

  group('the row shell', () {
    testWidgets('a middle row is not a PhysicalShape — only the ends of a '
        'group carry a clip path', (tester) async {
      await pump(
        tester,
        const Column(
          children: [
            ContentRowShell(
              position: RowGroupPosition.first,
              child: SizedBox(height: 48),
            ),
            ContentRowShell(
              position: RowGroupPosition.middle,
              child: SizedBox(height: 48, key: ValueKey('middle')),
            ),
            ContentRowShell(
              position: RowGroupPosition.last,
              child: SizedBox(height: 48),
            ),
          ],
        ),
      );

      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('middle')),
          matching: find.byType(PhysicalShape),
        ),
        findsNothing,
      );
      // The middle row still paints the group's surface and hosts ink.
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('middle')),
          matching: find.byType(ColoredBox),
        ),
        findsWidgets,
      );
      expect(find.byType(PhysicalShape), findsWidgets);
    });

    testWidgets('the divider indent comes from the row, not the shell', (
      tester,
    ) async {
      await pump(
        tester,
        Column(
          children: [
            ContentRowShell(
              position: RowGroupPosition.first,
              dividerIndent: RowMetrics.dividerIndentWithGlyph,
              child: const SizedBox(height: 48),
            ),
            const ContentRowShell(
              position: RowGroupPosition.last,
              child: SizedBox(height: 48),
            ),
          ],
        ),
      );

      final divider = tester.widget<Divider>(find.byType(Divider));
      expect(divider.indent, 52);
      expect(divider.thickness, 1);
      expect(divider.height, 1);
    });

    testWidgets('the gap between two groups is 18, carried by the last row '
        'and not doubled by the label below it', (tester) async {
      await pump(
        tester,
        Column(
          children: [
            const ContentRowShell(
              position: RowGroupPosition.single,
              child: SizedBox(height: 48, key: ValueKey('groupA')),
            ),
            ContentSectionHeader(label: l10n.notes),
            const ContentRowShell(
              position: RowGroupPosition.single,
              child: SizedBox(height: 48, key: ValueKey('groupB')),
            ),
          ],
        ),
      );

      final aBottom = tester
          .getBottomLeft(find.byKey(const ValueKey('groupA')))
          .dy;
      final labelTop = tester.getTopLeft(find.byType(ContentSectionHeader)).dy;
      expect(labelTop - aBottom, RowMetrics.groupGap);

      final labelBottom = tester
          .getBottomLeft(find.byType(ContentSectionHeader))
          .dy;
      final bTop = tester.getTopLeft(find.byKey(const ValueKey('groupB'))).dy;
      expect(bTop, labelBottom);
    });

    testWidgets('the section label is 11 / w500 / 0.88, inset 20 from the '
        'page edge', (tester) async {
      await pump(tester, ContentSectionHeader(label: l10n.folders));

      final text = tester.widget<Text>(find.text(l10n.folders.toUpperCase()));
      expect(text.style!.fontSize, 11);
      expect(text.style!.fontWeight, FontWeight.w500);
      expect(text.style!.letterSpacing, 0.88);
      expect(text.style!.color, AppTheme.lightScheme.onSurfaceVariant);
      expect(tester.getTopLeft(find.byType(Text)).dx, 20);
    });

    // Spoken as written, not in the capitals it is drawn in: TalkBack can
    // spell a short all-caps word letter by letter (a review probe heard
    // "IN USE", "ARCHIVED").
    testWidgets('a section label is one level-2 heading node with its words '
        'as written, carrying its id when it has one', (tester) async {
      await pump(
        tester,
        ContentSectionHeader(label: l10n.folders, identifier: 'section-x'),
      );
      final data = tester
          .getSemantics(find.bySemanticsIdentifier('section-x'))
          .getSemanticsData();
      expect(data.label, l10n.folders);
      expect(data.flagsCollection.isHeader, isTrue);
      expect(data.headingLevel, 2);

      await pump(tester, ContentSectionHeader(label: l10n.folders));
      final plain = tester
          .getSemantics(find.text(l10n.folders.toUpperCase()))
          .getSemanticsData();
      expect(plain.label, l10n.folders);
      expect(plain.flagsCollection.isHeader, isTrue);
      expect(plain.headingLevel, 2);
    });

    testWidgets('a shell without a stripe builds no Stack at all', (
      tester,
    ) async {
      await pump(
        tester,
        const ContentRowShell(
          position: RowGroupPosition.single,
          child: SizedBox(height: 48),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(ContentRowShell),
          matching: find.byType(Stack),
        ),
        findsNothing,
        reason: 'an unlabelled row keeps exactly the tree it always had',
      );
    });

    testWidgets('a stripe is 3 wide at the group edge, inset 8 from the row\'s '
        'top and bottom, and rounds only its right', (tester) async {
      await pump(
        tester,
        const ContentRowShell(
          position: RowGroupPosition.single,
          edgeStripe: stripeColor,
          edgeStripeSemantics: 'Teal label',
          child: SizedBox(
            height: 48,
            width: double.infinity,
            key: ValueKey('content'),
          ),
        ),
      );

      final stripe = findStripe(stripeColor);
      expect(stripe, findsOneWidget);

      final bar = tester.getRect(stripe);
      final content = tester.getRect(find.byKey(const ValueKey('content')));
      expect(bar.width, RowMetrics.labelStripeWidth);
      expect(bar.left, content.left);
      expect(bar.top - content.top, RowMetrics.labelStripeInset);
      expect(content.bottom - bar.bottom, RowMetrics.labelStripeInset);

      final decoration =
          tester.widget<DecoratedBox>(stripe).decoration as BoxDecoration;
      expect(
        decoration.borderRadius,
        const BorderRadius.horizontal(
          right: Radius.circular(RowMetrics.labelStripeRadius),
        ),
      );

      final border = decoration.border! as Border;
      expect(border.top.color, AppColors.labelRing(Brightness.light));
      expect(border.top.width, 1);
      expect(
        {border.left.color, border.right.color, border.bottom.color},
        {AppColors.labelRing(Brightness.light)},
        reason: 'the ring runs the whole way round, as the dot\'s does',
      );

      expect(find.bySemanticsLabel('Teal label'), findsOneWidget);
    });

    testWidgets('a stripe on a dark row wears the dark ring', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: ContentRowShell(
              position: RowGroupPosition.single,
              edgeStripe: stripeColor,
              child: SizedBox(height: 48, width: double.infinity),
            ),
          ),
        ),
      );
      await tester.pump();

      final decoration =
          tester.widget<DecoratedBox>(findStripe(stripeColor)).decoration
              as BoxDecoration;
      expect(
        (decoration.border! as Border).top.color,
        AppColors.labelRing(Brightness.dark),
      );
      expect(
        AppColors.labelRing(Brightness.dark),
        isNot(AppColors.labelRing(Brightness.light)),
        reason: 'the two rings differ, so the assertion above can fail',
      );
    });

    testWidgets('a selected row still shows its stripe', (tester) async {
      await pump(
        tester,
        const ContentRowShell(
          position: RowGroupPosition.single,
          isSelected: true,
          edgeStripe: stripeColor,
          child: SizedBox(height: 48, width: double.infinity),
        ),
      );

      expect(
        findStripe(stripeColor),
        findsOneWidget,
        reason: 'the stripe is a later child of the same Material as the tint',
      );
    });

    testWidgets('the stripe marks the row and not the divider under it', (
      tester,
    ) async {
      await pump(
        tester,
        const Column(
          children: [
            ContentRowShell(
              position: RowGroupPosition.first,
              edgeStripe: stripeColor,
              child: SizedBox(height: 48, width: double.infinity),
            ),
            ContentRowShell(
              position: RowGroupPosition.last,
              child: SizedBox(height: 48, width: double.infinity),
            ),
          ],
        ),
      );

      expect(
        tester.getRect(findStripe(stripeColor)).bottom,
        lessThan(tester.getRect(find.byType(Divider)).top),
      );
    });
  });

  group('a folder row', () {
    Future<void> pumpFolder(
      WidgetTester tester, {
      int? count,
      RowGroupPosition position = RowGroupPosition.single,
    }) {
      return pump(
        tester,
        FolderRow(
          folder: folderNamed('Training'),
          noteCount: count,
          groupPosition: position,
          onReturn: () {},
        ),
      );
    }

    testWidgets('is 48 tall, ends in a bare count and a chevron, and offers '
        'no per-row menu', (tester) async {
      await pumpFolder(tester, count: 23);

      expect(
        tester.getSize(find.byType(InkWell)).height,
        RowMetrics.singleLineMinHeight,
      );
      expect(find.byType(PopupMenuButton<dynamic>), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.text('23'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      // No subtitle: the count is the trailing slot, not a second line.
      expect(find.text(l10n.noteCountLabel(23)), findsNothing);
    });

    testWidgets('wears the mock glyph, sizes and colour roles', (tester) async {
      await pumpFolder(tester, count: 4);
      final scheme = AppTheme.lightScheme;

      final glyph = tester.widget<Icon>(find.byIcon(Icons.folder_outlined));
      expect(glyph.size, RowMetrics.glyphSize);
      expect(glyph.color, scheme.primary);

      final name = tester.widget<Text>(find.text('Training'));
      expect(name.style!.fontSize, 15);
      expect(name.style!.fontWeight, FontWeight.w400);
      expect(name.style!.color, scheme.onSurface);

      final count = tester.widget<Text>(find.text('4'));
      expect(count.style!.fontSize, 14);
      expect(count.style!.color, scheme.outline);
      expect(count.style!.fontFeatures, const [FontFeature.tabularFigures()]);

      final chevron = tester.widget<Icon>(find.byIcon(Icons.chevron_right));
      expect(chevron.size, RowMetrics.chevronSize);
      expect(chevron.color, scheme.outline);
    });

    testWidgets('does not resize or reflow when the count lands', (
      tester,
    ) async {
      await pumpFolder(tester);
      final withoutCount = tester.getSize(find.byType(InkWell));
      final nameLeft = tester.getTopLeft(find.text('Training')).dx;
      final chevronLeft = tester
          .getTopLeft(find.byIcon(Icons.chevron_right))
          .dx;

      await pumpFolder(tester, count: 123);

      expect(tester.getSize(find.byType(InkWell)), withoutCount);
      expect(tester.getTopLeft(find.text('Training')).dx, nameLeft);
      expect(
        tester.getTopLeft(find.byIcon(Icons.chevron_right)).dx,
        chevronLeft,
      );
    });

    testWidgets('its divider starts past the glyph, at 52', (tester) async {
      await pump(
        tester,
        Column(
          children: [
            FolderRow(
              folder: folderNamed('Training'),
              groupPosition: RowGroupPosition.first,
              onReturn: () {},
            ),
            FolderRow(
              folder: folderNamed('Money'),
              groupPosition: RowGroupPosition.last,
              onReturn: () {},
            ),
          ],
        ),
      );

      expect(tester.widget<Divider>(find.byType(Divider)).indent, 52);
    });
  });

  group('a note row', () {
    Future<void> pumpNote(
      WidgetTester tester, {
      bool showPreview = true,
      String preview = 'Progressive overload',
      RowGroupPosition position = RowGroupPosition.single,
    }) {
      return pump(
        tester,
        NoteRow(
          metadata: noteNamed('Training principles', preview: preview),
          folderId: 'f',
          groupPosition: position,
          showPreview: showPreview,
          onReturn: () {},
        ),
      );
    }

    testWidgets('is 62 tall, carries no leading glyph and no per-row menu', (
      tester,
    ) async {
      await pumpNote(tester);

      expect(
        tester.getSize(find.byType(InkWell)).height,
        RowMetrics.twoLineMinHeight,
      );
      expect(find.byIcon(Icons.description_outlined), findsNothing);
      expect(find.byType(PopupMenuButton<dynamic>), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });

    testWidgets('its second line is the date in w500 onSurface then the '
        'preview in onSurfaceVariant', (tester) async {
      await pumpNote(tester);
      final scheme = AppTheme.lightScheme;

      final title = tester.widget<Text>(find.text('Training principles'));
      expect(title.style!.fontSize, 15);
      expect(title.style!.fontWeight, FontWeight.w500);

      final second = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && w.textSpan != null,
          description: 'the rich second line',
        ),
      );
      expect(second.style!.fontSize, 13);
      expect(second.style!.color, scheme.onSurfaceVariant);

      final spans = (second.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(spans, hasLength(2));
      expect(spans.first.text, l10n.today);
      expect(spans.first.style!.fontWeight, FontWeight.w500);
      expect(spans.first.style!.color, scheme.onSurface);
      expect(spans.last.text, ' · Progressive overload');
      expect(spans.last.style, isNull);
    });

    testWidgets('with the preview setting off only the date remains', (
      tester,
    ) async {
      await pumpNote(tester, showPreview: false);

      final second = tester.widget<Text>(
        find.byWidgetPredicate((w) => w is Text && w.textSpan != null),
      );
      final spans = (second.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(spans, hasLength(1));
      expect(spans.single.text, l10n.today);
    });

    testWidgets('its divider starts at the group edge, at 16', (tester) async {
      await pump(
        tester,
        Column(
          children: [
            NoteRow(
              metadata: noteNamed('One'),
              folderId: 'f',
              groupPosition: RowGroupPosition.first,
              onReturn: () {},
            ),
            NoteRow(
              metadata: noteNamed('Two'),
              folderId: 'f',
              groupPosition: RowGroupPosition.last,
              onReturn: () {},
            ),
          ],
        ),
      );

      expect(tester.widget<Divider>(find.byType(Divider)).indent, 16);
    });
  });

  group('the selection action bar', () {
    testWidgets('sits on the row surface with a hairline and no elevation, '
        'at the create bar\'s own height', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            bottomNavigationBar: SelectionActionBar(
              count: 2,
              onLabel: () {},
              onMove: () {},
              onShare: () {},
              onDelete: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(SelectionActionBar),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.elevation, 0);
      expect(material.color, AppTheme.lightScheme.rowGroup);

      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byType(SelectionActionBar),
                matching: find.byType(Container),
              ),
            )
            .height,
        RowMetrics.bottomBarHeight,
      );

      final icon = tester.widget<Icon>(find.byIcon(Icons.delete_outline));
      expect(icon.size, RowMetrics.bottomBarGlyphSize);
      expect(icon.color, AppTheme.lightScheme.error);
    });

    testWidgets('offers four actions, Label first, and fires onLabel', (
      tester,
    ) async {
      var labelled = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            bottomNavigationBar: SelectionActionBar(
              count: 2,
              onLabel: () => labelled++,
              onMove: () {},
              onShare: () {},
              onDelete: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      final row = tester.widget<Row>(
        find
            .descendant(
              of: find.byType(SelectionActionBar),
              matching: find.byType(Row),
            )
            .first,
      );
      expect(row.children, hasLength(4));
      expect(row.mainAxisAlignment, MainAxisAlignment.spaceEvenly);

      final labelX = tester.getCenter(find.byIcon(Icons.label_outline)).dx;
      final moveX = tester
          .getCenter(find.byIcon(Icons.drive_file_move_outline))
          .dx;
      expect(labelX, lessThan(moveX), reason: 'Label sits before Move');

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pump();
      expect(labelled, 1);
    });

    testWidgets('a disabled bar does not fire onLabel', (tester) async {
      var labelled = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            bottomNavigationBar: SelectionActionBar(
              count: 0,
              onLabel: () => labelled++,
              onMove: () {},
              onShare: () {},
              onDelete: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pump();
      expect(labelled, 0);
    });

    // Four actions on a 320dp bar is the narrowest this layout ever gets, and
    // German and Romanian are the long labels. `Flexible` plus a one-line
    // ellipsis is what keeps a fourth action from overflowing the Row; the
    // matrix is here because the overflow only shows at one width and one
    // locale at a time.
    for (final localeCode in const ['de', 'ro']) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('four actions fit a 320dp bar in $localeCode at '
            '${scale}x text', (tester) async {
          addTearDown(tester.view.reset);
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: Locale(localeCode),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                bottomNavigationBar: SelectionActionBar(
                  count: 2,
                  onLabel: () {},
                  onMove: () {},
                  onShare: () {},
                  onDelete: () {},
                ),
              ),
            ),
          );
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(
            find.descendant(
              of: find.byType(SelectionActionBar),
              matching: find.byType(InkWell),
            ),
            findsNWidgets(4),
          );
        });
      }
    }
  });

  group('the colour label dot', () {
    testWidgets('an unlabelled note row draws no dot at all', (tester) async {
      await pump(
        tester,
        NoteRow(
          metadata: noteNamed('Plain'),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      expect(find.byType(LabelDot), findsNothing);
    });

    testWidgets('a labelled note row ends in a 10dp dot, past the title', (
      tester,
    ) async {
      await pump(
        tester,
        NoteRow(
          metadata: noteNamed('Labelled', label: ItemLabel.teal),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      final dot = find.descendant(
        of: find.byType(LabelDot),
        matching: find.byType(Container),
      );
      expect(dot, findsOneWidget);
      expect(
        tester.getSize(dot),
        const Size(RowMetrics.labelDotSize, RowMetrics.labelDotSize),
      );
      expect(
        tester.getTopLeft(dot).dx,
        greaterThan(tester.getBottomRight(find.text('Labelled')).dx),
      );

      final decoration =
          tester.widget<Container>(dot).decoration! as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect(
        decoration.color,
        AppColors.labelColor(ItemLabel.teal, Brightness.light),
      );
      expect(
        (decoration.border! as Border).top.color,
        AppColors.labelRing(Brightness.light),
      );
    });

    testWidgets('in reorder mode the dot sits left of the drag handle', (
      tester,
    ) async {
      await pump(
        tester,
        NoteRow(
          metadata: noteNamed('Labelled', label: ItemLabel.red),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
          isReorderMode: true,
          index: 0,
        ),
      );

      expect(
        tester.getCenter(find.byType(LabelDot)).dx,
        lessThan(tester.getCenter(find.byIcon(Icons.drag_handle)).dx),
      );
    });

    testWidgets('an unlabelled folder row draws no dot, a labelled one puts '
        'it before the count and chevron', (tester) async {
      await pump(
        tester,
        FolderRow(
          folder: folderNamed('Plain'),
          noteCount: 3,
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );
      expect(find.byType(LabelDot), findsNothing);

      await pump(
        tester,
        FolderRow(
          folder: folderNamed('Marked', label: ItemLabel.blue),
          noteCount: 3,
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      expect(find.byType(LabelDot), findsOneWidget);
      expect(
        tester.getCenter(find.byType(LabelDot)).dx,
        lessThan(tester.getCenter(find.byType(RowCountChevron)).dx),
      );
      expect(
        tester.getCenter(find.byType(LabelDot)).dx,
        greaterThan(tester.getBottomRight(find.text('Marked')).dx),
      );
      final glyph = tester.widget<Icon>(find.byIcon(Icons.folder_outlined));
      expect(
        glyph.color,
        AppTheme.lightScheme.primary,
        reason: 'a label never tints the folder glyph',
      );
    });

    testWidgets('a labelled folder row in reorder mode puts the dot left of '
        'the drag handle', (tester) async {
      await pump(
        tester,
        FolderRow(
          folder: folderNamed('Marked', label: ItemLabel.green),
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
          isReorderMode: true,
          index: 0,
        ),
      );

      expect(
        tester.getCenter(find.byType(LabelDot)).dx,
        lessThan(tester.getCenter(find.byIcon(Icons.drag_handle)).dx),
      );
    });

    testWidgets('labelling a note row rebuilds it in place', (tester) async {
      Future<void> pumpWith(ItemLabel label) => pump(
        tester,
        NoteRow(
          metadata: noteNamed('Plain', label: label),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      await pumpWith(ItemLabel.none);
      expect(find.byType(LabelDot), findsNothing);
      final shell = tester.element(find.byType(ContentRowShell));
      final ink = tester.element(find.byType(InkWell));

      await pumpWith(ItemLabel.red);

      expect(find.byType(LabelDot), findsOneWidget);
      expect(
        identical(tester.element(find.byType(ContentRowShell)), shell),
        isTrue,
        reason:
            'an unlabelled row subscribes too, so the root widget type never '
            'changes with the label and a first label cannot remount the row',
      );
      expect(identical(tester.element(find.byType(InkWell)), ink), isTrue);
    });

    testWidgets('labelling a folder row rebuilds it in place', (tester) async {
      Future<void> pumpWith(ItemLabel label) => pump(
        tester,
        FolderRow(
          folder: folderNamed('Plain', label: label),
          noteCount: 3,
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      await pumpWith(ItemLabel.none);
      expect(find.byType(LabelDot), findsNothing);
      final shell = tester.element(find.byType(ContentRowShell));
      final ink = tester.element(find.byType(InkWell));

      await pumpWith(ItemLabel.blue);

      expect(find.byType(LabelDot), findsOneWidget);
      expect(
        identical(tester.element(find.byType(ContentRowShell)), shell),
        isTrue,
        reason: 'a DragTarget remounted mid-drag drops the drag over it',
      );
      expect(identical(tester.element(find.byType(InkWell)), ink), isTrue);
    });

    testWidgets('every row subscribes, labelled or not', (tester) async {
      await pump(
        tester,
        Column(
          children: [
            NoteRow(
              metadata: noteNamed('Plain'),
              folderId: 'f',
              groupPosition: RowGroupPosition.first,
              onReturn: () {},
            ),
            FolderRow(
              folder: folderNamed('Plain'),
              groupPosition: RowGroupPosition.last,
              onReturn: () {},
            ),
          ],
        ),
      );

      expect(find.byType(ValueListenableBuilder<LabelStyle>), findsNWidgets(2));
    });

    testWidgets('in the stripe style a labelled note row trades its dot for '
        'an edge stripe', (tester) async {
      LabelAppearance.style.value = LabelStyle.stripe;
      await pump(
        tester,
        NoteRow(
          metadata: noteNamed('Labelled', label: ItemLabel.teal),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      expect(find.byType(LabelDot), findsNothing);
      final stripe = findStripe(
        AppColors.labelColor(ItemLabel.teal, Brightness.light),
      );
      expect(stripe, findsOneWidget);
      expect(tester.getSize(stripe).width, RowMetrics.labelStripeWidth);
      expect(
        tester.getTopRight(stripe).dx,
        lessThan(tester.getTopLeft(find.text('Labelled')).dx),
        reason: 'the stripe stops well short of the content',
      );
      // The row's own MergeSemantics absorbs the stripe's node, so the name
      // is read off the merged row rather than off a widget of its own.
      expect(
        exposedCarrying(
          tester,
          find.byType(ContentRowShell),
          l10n.labelSemantics(l10n.labelTeal),
        ),
        hasLength(1),
      );
    });

    testWidgets('in the dark theme the stripe wears the dark hue and the '
        'dark ring', (tester) async {
      LabelAppearance.style.value = LabelStyle.stripe;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: [
                NoteRow(
                  metadata: noteNamed('Labelled', label: ItemLabel.teal),
                  folderId: 'f',
                  groupPosition: RowGroupPosition.single,
                  onReturn: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final dark = AppColors.labelColor(ItemLabel.teal, Brightness.dark);
      expect(
        dark,
        isNot(AppColors.labelColor(ItemLabel.teal, Brightness.light)),
        reason: 'the two hues differ, so this assertion can fail',
      );
      final stripe = findStripe(dark);
      expect(stripe, findsOneWidget);
      expect(
        ((tester.widget<DecoratedBox>(stripe).decoration as BoxDecoration)
                    .border!
                as Border)
            .top
            .color,
        AppColors.labelRing(Brightness.dark),
      );
    });

    testWidgets('a stripe row is one semantics stop, and so is a dot row', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final name = l10n.labelSemantics(l10n.labelRed);

      Future<void> pumpRow() => pump(
        tester,
        NoteRow(
          metadata: noteNamed('Labelled', label: ItemLabel.red),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      LabelAppearance.style.value = LabelStyle.stripe;
      await pumpRow();

      var carrying = exposedCarrying(
        tester,
        find.byType(ContentRowShell),
        name,
      );
      expect(
        carrying,
        hasLength(1),
        reason:
            'without MergeSemantics a screen reader stops twice per stripe '
            'row — once on the bar, once on the row it marks',
      );
      expect(carrying.single.hasAction(SemanticsAction.tap), isTrue);
      expect(carrying.single.label, contains('Labelled'));

      LabelAppearance.style.value = LabelStyle.dot;
      await pumpRow();

      carrying = exposedCarrying(tester, find.byType(ContentRowShell), name);
      expect(
        carrying,
        hasLength(1),
        reason: 'the dot gets this for free by living inside the InkWell',
      );
      expect(carrying.single.hasAction(SemanticsAction.tap), isTrue);
      expect(carrying.single.label, contains('Labelled'));

      // Disposed in the body, not in `addTearDown`: the framework's
      // leaked-handle check runs before tear-downs do.
      handle.dispose();
    });

    testWidgets('in the stripe style a labelled folder row trades its dot for '
        'an edge stripe and keeps its count', (tester) async {
      LabelAppearance.style.value = LabelStyle.stripe;
      await pump(
        tester,
        FolderRow(
          folder: folderNamed('Marked', label: ItemLabel.blue),
          noteCount: 3,
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      expect(find.byType(LabelDot), findsNothing);
      expect(find.byType(RowCountChevron), findsOneWidget);
      expect(
        findStripe(AppColors.labelColor(ItemLabel.blue, Brightness.light)),
        findsOneWidget,
      );
    });

    testWidgets('flipping the setting swaps a mounted row without remounting '
        'it', (tester) async {
      await pump(
        tester,
        NoteRow(
          metadata: noteNamed('Labelled', label: ItemLabel.red),
          folderId: 'f',
          groupPosition: RowGroupPosition.single,
          onReturn: () {},
        ),
      );

      expect(find.byType(LabelDot), findsOneWidget);
      final shell = tester.element(find.byType(ContentRowShell));

      LabelAppearance.style.value = LabelStyle.stripe;
      await tester.pump();

      expect(find.byType(LabelDot), findsNothing);
      expect(
        findStripe(AppColors.labelColor(ItemLabel.red, Brightness.light)),
        findsOneWidget,
      );
      expect(
        identical(tester.element(find.byType(ContentRowShell)), shell),
        isTrue,
        reason: 'the row repaints, it does not rebuild from scratch',
      );

      LabelAppearance.style.value = LabelStyle.dot;
      await tester.pump();

      expect(find.byType(LabelDot), findsOneWidget);
      expect(
        identical(tester.element(find.byType(ContentRowShell)), shell),
        isTrue,
      );
    });
  });

  group('a search result row', () {
    Future<void> pumpResult(WidgetTester tester, ItemLabel label) => pump(
      tester,
      SearchResultRow(
        metadata: noteNamed('Found', label: label),
        groupPosition: RowGroupPosition.single,
      ),
    );

    testWidgets('draws the dot in the dot style', (tester) async {
      await pumpResult(tester, ItemLabel.orange);

      expect(find.byType(LabelDot), findsOneWidget);
      expect(
        findStripe(AppColors.labelColor(ItemLabel.orange, Brightness.light)),
        findsNothing,
      );
    });

    testWidgets('trades it for the stripe in the stripe style', (tester) async {
      LabelAppearance.style.value = LabelStyle.stripe;
      await pumpResult(tester, ItemLabel.orange);

      expect(find.byType(LabelDot), findsNothing);
      expect(
        findStripe(AppColors.labelColor(ItemLabel.orange, Brightness.light)),
        findsOneWidget,
      );
    });

    testWidgets('an unlabelled result draws neither, and still subscribes', (
      tester,
    ) async {
      await pumpResult(tester, ItemLabel.none);

      expect(find.byType(LabelDot), findsNothing);
      expect(find.byType(ValueListenableBuilder<LabelStyle>), findsOneWidget);
    });
  });

  group('the label swatch strip', () {
    final scheme = AppTheme.lightScheme;

    Future<void> pumpStrip(
      WidgetTester tester, {
      required ItemLabel value,
      required ValueChanged<ItemLabel> onChanged,
    }) {
      return pump(tester, LabelSwatchStrip(value: value, onChanged: onChanged));
    }

    testWidgets('draws a clear swatch plus the seven colours', (tester) async {
      await pumpStrip(tester, value: ItemLabel.none, onChanged: (_) {});

      expect(find.byType(InkWell), findsNWidgets(8));
      expect(find.bySemanticsLabel(l10n.labelNone), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.labelRed), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.labelPink), findsOneWidget);
    });

    testWidgets('fits a 360dp phone without overflowing, every cell at least '
        'as wide as its painted circle and wholly tappable', (tester) async {
      final picked = <ItemLabel>[];
      await pump(
        tester,
        Center(
          child: SizedBox(
            width: 360,
            child: LabelSwatchStrip(
              value: ItemLabel.none,
              onChanged: picked.add,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      for (final inkWell in find.byType(InkWell).evaluate()) {
        final cellFinder = find.ancestor(
          of: find.byWidget(inkWell.widget),
          matching: find.byType(Expanded),
        );
        final cell = tester.getSize(cellFinder);
        expect(cell.width, greaterThanOrEqualTo(LabelSwatchStrip.swatchSize));
        expect(cell.height, LabelSwatchStrip.tapTarget);
        expect(
          tester.getSize(find.byWidget(inkWell.widget)),
          cell,
          reason:
              'the ink fills the whole 48dp cell: a Center inside the InkWell '
              'shrank the target to the painted circle',
        );
      }

      // The corner of a cell a thumb reaching across the strip lands on.
      final blueCell = tester.getRect(
        find.ancestor(
          of: find.bySemanticsLabel(l10n.labelBlue),
          matching: find.byType(Expanded),
        ),
      );
      await tester.tapAt(Offset(blueCell.left + 2, blueCell.center.dy));
      await tester.pump();

      expect(picked, [ItemLabel.blue]);
      expect(
        find.bySemanticsLabel(l10n.labelRed),
        findsOneWidget,
        reason: 'the Tooltip is excluded, so it does not double the label',
      );
      expect(
        tester.getTopLeft(find.byType(InkWell).first).dx,
        greaterThan(tester.getTopLeft(find.byType(Center).first).dx),
      );
      expect(
        tester.getBottomRight(find.byType(InkWell).last).dx,
        lessThan(tester.getBottomRight(find.byType(Center).first).dx),
      );
    });

    testWidgets('tapping a swatch reports it', (tester) async {
      final picked = <ItemLabel>[];
      await pumpStrip(tester, value: ItemLabel.none, onChanged: picked.add);

      await tester.tap(find.bySemanticsLabel(l10n.labelBlue));
      await tester.pump();

      expect(picked, [ItemLabel.blue]);
    });

    testWidgets('the current value is the ringed swatch', (tester) async {
      await pumpStrip(tester, value: ItemLabel.green, onChanged: (_) {});

      BoxDecoration ringOf(String name) {
        final container = tester.widget<Container>(
          find
              .descendant(
                of: find.bySemanticsLabel(name),
                matching: find.byType(Container),
              )
              .first,
        );
        return container.decoration! as BoxDecoration;
      }

      final selected = ringOf(l10n.labelGreen);
      expect(selected.border, isNotNull);
      expect((selected.border! as Border).top.color, scheme.primary);
      expect((selected.border! as Border).top.width, 2);

      expect(
        ringOf(l10n.labelRed).border,
        isNull,
        reason: 'only the current value is ringed',
      );
    });
  });

  group('the row action sheet', () {
    Widget sheetHost({
      Widget Function(BuildContext sheetContext)? headerBuilder,
      List<RowAction>? actions,
      double scale = 1.0,
    }) {
      return MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showRowActionSheet(
                  context,
                  title: 'Leg day',
                  headerBuilder: headerBuilder,
                  actions:
                      actions ??
                      [
                        RowAction(
                          icon: Icons.edit_rounded,
                          label: l10n.rename,
                          onSelected: () {},
                        ),
                      ],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('renders its header between the title and the first action, '
        'each behind its own divider', (tester) async {
      await tester.pumpWidget(
        sheetHost(
          headerBuilder: (sheetContext) => LabelSwatchStrip(
            value: ItemLabel.none,
            onChanged: (label) => Navigator.of(sheetContext).pop(),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byType(LabelSwatchStrip), findsOneWidget);
      expect(find.byType(Divider), findsNWidgets(2));
      final stripY = tester.getTopLeft(find.byType(LabelSwatchStrip)).dy;
      expect(stripY, greaterThan(tester.getTopLeft(find.text('Leg day')).dy));
      expect(stripY, lessThan(tester.getTopLeft(find.text(l10n.rename)).dy));

      await tester.tap(find.bySemanticsLabel(l10n.labelOrange));
      await tester.pumpAndSettle();

      expect(
        find.byType(LabelSwatchStrip),
        findsNothing,
        reason: 'picking a swatch closes the sheet',
      );
    });

    // A note's own sheet holds six actions under the colour strip since the
    // Chart action: Material's default cap of 9/16 of the screen left Delete
    // under the screen's edge on a 360 × 780 phone.
    for (final scale in [1.0, 1.3]) {
      testWidgets('a note\'s six actions under the strip end on screen at '
          '$scale', (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 780);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          sheetHost(
            scale: scale,
            headerBuilder: (sheetContext) =>
                LabelSwatchStrip(value: ItemLabel.none, onChanged: (_) {}),
            actions: [
              for (final (icon, label) in [
                (Icons.check_circle_outline, l10n.select),
                (Icons.edit_rounded, l10n.rename),
                (Icons.drive_file_move_outlined, l10n.moveToFolder),
                (Icons.share_rounded, l10n.shareNote),
                (Icons.show_chart_rounded, l10n.chart),
              ])
                RowAction(icon: icon, label: label, onSelected: () {}),
              RowAction(
                icon: Icons.delete_rounded,
                label: l10n.delete,
                isDestructive: true,
                onSelected: () {},
              ),
            ],
          ),
        );

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final delete = tester.getRect(
          find.ancestor(
            of: find.text(l10n.delete),
            matching: find.byType(ListTile),
          ),
        );
        expect(delete.bottom, lessThanOrEqualTo(780));
        expect(
          tester.getTopLeft(find.byType(BottomSheet)).dy,
          greaterThanOrEqualTo(780 * (1 - FormMetrics.sheetHeightFactor)),
        );
      });
    }

    testWidgets('without a header the sheet is exactly what it was', (
      tester,
    ) async {
      await tester.pumpWidget(sheetHost());

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byType(LabelSwatchStrip), findsNothing);
      expect(find.byType(Divider), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);
    });

    // Review 12 (B7): an action that is off is its own node, announced as
    // a button that is off — with or without an identifier, alone or not.
    testWidgets('a lone disabled action with no identifier is its own node: '
        'a button, off', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        sheetHost(
          actions: [
            RowAction(
              icon: Icons.edit_rounded,
              label: l10n.rename,
              enabled: false,
              onSelected: () {},
            ),
          ],
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.text(l10n.rename)),
        matchesSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          // Every ListTile carries a selected state, off.
          hasSelectedState: true,
          label: l10n.rename,
        ),
      );
      semantics.dispose();
    });
  });

  group('a right-click on a row', () {
    late List<Offset> clicks;
    late int longPresses;
    late int taps;

    setUp(() {
      clicks = [];
      longPresses = 0;
      taps = 0;
    });

    Widget row({bool isFlat = false}) => ContentRowShell(
      position: RowGroupPosition.single,
      isFlat: isFlat,
      onSecondaryClick: clicks.add,
      child: InkWell(
        onTap: () => taps++,
        onLongPress: () => longPresses++,
        child: const SizedBox(height: 48, width: double.infinity),
      ),
    );

    Future<void> clickAt(WidgetTester tester, Offset at) => tester.tapAt(
      at,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );

    for (final isFlat in [false, true]) {
      testWidgets('hands over the pointer\'s position on the Mac, and leaves '
          'the tap and the long press to the row (flat: $isFlat)', (
        tester,
      ) async {
        useMacLayout(tester);
        await pump(tester, row(isFlat: isFlat));
        final at =
            tester.getTopLeft(find.byType(InkWell)) + const Offset(30, 12);

        await clickAt(tester, at);
        expect(clicks, [at]);
        expect((taps, longPresses), (0, 0));

        await tester.tap(find.byType(InkWell));
        await tester.longPress(find.byType(InkWell));
        await tester.pumpAndSettle();
        expect((taps, longPresses), (1, 1));
        expect(clicks, hasLength(1));
      });
    }

    testWidgets('does nothing on the phone', (tester) async {
      await pump(tester, row());

      await clickAt(tester, tester.getCenter(find.byType(InkWell)));
      expect(clicks, isEmpty);
      expect((taps, longPresses), (0, 0));

      await tester.longPress(find.byType(InkWell));
      await tester.pumpAndSettle();
      expect(longPresses, 1);
    });

    testWidgets('adds nothing to what a screen reader is offered', (
      tester,
    ) async {
      useMacLayout(tester);
      final semantics = tester.ensureSemantics();
      Future<SemanticsData> read(ValueChanged<Offset>? onSecondaryClick) async {
        await pump(
          tester,
          ContentRowShell(
            position: RowGroupPosition.single,
            onSecondaryClick: onSecondaryClick,
            child: const Text('Leg day'),
          ),
        );
        return tester.getSemantics(find.text('Leg day')).getSemanticsData();
      }

      final plain = await read(null);
      final hearing = await read(clicks.add);
      expect(hearing.hasAction(SemanticsAction.tap), isFalse);
      expect(hearing.actions, plain.actions);
      expect(hearing.flagsCollection, plain.flagsCollection);
      semantics.dispose();
    });

    testWidgets('is heard inside a row that a long press drags, and drags '
        'nothing', (tester) async {
      useMacLayout(tester);
      var drags = 0;
      await pump(
        tester,
        LongPressDraggable<int>(
          data: 1,
          onDragStarted: () => drags++,
          feedback: const SizedBox(height: 10, width: 10),
          child: ContentRowShell(
            position: RowGroupPosition.single,
            onSecondaryClick: clicks.add,
            child: InkWell(
              onTap: () => taps++,
              child: const SizedBox(height: 48, width: double.infinity),
            ),
          ),
        ),
      );
      final at = tester.getCenter(find.byType(InkWell));

      final held = await tester.startGesture(
        at,
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(seconds: 1));
      await held.moveBy(const Offset(0, 60));
      await held.up();
      await tester.pump();
      expect(clicks, [at]);
      expect((drags, taps), (0, 0));

      final dragged = await tester.startGesture(at);
      await tester.pump(const Duration(seconds: 1));
      expect(drags, 1);
      await dragged.up();
      await tester.pumpAndSettle();
      expect(clicks, hasLength(1));
    });
  });

  testWidgets('a selection is dragged by a chip that starts at its row\'s '
      'corner on the phone', (tester) async {
    await pump(
      tester,
      SelectionDraggable(
        items: {
          for (final id in ['a', 'b'])
            MovableItemRef(
              kind: MovableItemKind.note,
              id: id,
              name: id,
              currentParentId: 'f',
            ),
        },
        child: const ColoredBox(
          color: Color(0xFF000000),
          child: SizedBox(height: 62, width: double.infinity),
        ),
      ),
    );
    final row = tester.getRect(find.byType(SelectionDraggable));
    final drag = await tester.startGesture(
      row.centerRight - const Offset(40, 0),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await drag.moveBy(const Offset(-10, 100));
    await tester.pump();
    final chip = find.byType(DragFeedbackChip);
    expect(tester.widget<DragFeedbackChip>(chip).count, 2);
    expect(tester.getTopLeft(chip), row.topLeft + const Offset(-10, 100));
    await drag.up();
    await tester.pumpAndSettle();
  });

  group('a selected row', () {
    const rowKey = ValueKey('row');

    Future<Material> surfaceOf(
      WidgetTester tester, {
      required bool isFlat,
      bool isSelected = true,
      RowGroupPosition position = RowGroupPosition.single,
    }) async {
      await pump(
        tester,
        ContentRowShell(
          position: position,
          isSelected: isSelected,
          isFlat: isFlat,
          child: const SizedBox(
            key: rowKey,
            height: 48,
            width: double.infinity,
          ),
        ),
      );
      return tester.widget<Material>(
        find
            .ancestor(of: find.byKey(rowKey), matching: find.byType(Material))
            .first,
      );
    }

    final scheme = AppTheme.light().colorScheme;
    final tint = scheme.primaryContainer.withValues(alpha: 0.5);

    testWidgets('flat, on the Mac, is a rounded secondaryContainer 8 from '
        'the sides, clear of the divider', (tester) async {
      useMacLayout(tester);
      final surface = await surfaceOf(
        tester,
        isFlat: true,
        position: RowGroupPosition.first,
      );

      expect(surface.color, scheme.secondaryContainer);
      expect(surface.borderRadius, BorderRadius.circular(8));
      final row = tester.getRect(find.byKey(rowKey));
      final shell = tester.getRect(find.byType(ContentRowShell));
      expect(row.left - shell.left, 8);
      expect(shell.right - row.right, 8);
      expect(
        tester.getRect(find.byType(Divider)).top,
        greaterThanOrEqualTo(row.bottom),
      );
    });

    testWidgets('flat, on the Mac, keeps its place and its state as the '
        'selection comes and goes', (tester) async {
      useMacLayout(tester);
      final off = await surfaceOf(tester, isFlat: true, isSelected: false);
      final element = tester.element(find.byKey(rowKey));
      final rect = tester.getRect(find.byKey(rowKey));
      expect(off.color, Colors.transparent);

      await surfaceOf(tester, isFlat: true);
      expect(tester.element(find.byKey(rowKey)), same(element));
      expect(tester.getRect(find.byKey(rowKey)), rect);
    });

    testWidgets('flat, on the Mac, is ringed as a drop target in the shape of '
        'its selection', (tester) async {
      useMacLayout(tester);
      BoxDecoration? ring() =>
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.byKey(rowKey),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .foregroundDecoration
              as BoxDecoration?;
      Future<Rect> show({required bool isDropTarget}) async {
        await pump(
          tester,
          ContentRowShell(
            position: RowGroupPosition.first,
            isFlat: true,
            isDropTarget: isDropTarget,
            child: const SizedBox(
              key: rowKey,
              height: 48,
              width: double.infinity,
            ),
          ),
        );
        return tester.getRect(find.byKey(rowKey));
      }

      final rect = await show(isDropTarget: false);
      expect(ring(), isNull);

      expect(await show(isDropTarget: true), rect);
      expect(ring()?.border, Border.all(color: scheme.primary, width: 2));
      expect(ring()?.borderRadius, BorderRadius.circular(8));
    });

    testWidgets('as a card keeps the phone\'s tint on the Mac', (tester) async {
      useMacLayout(tester);
      final surface = await surfaceOf(tester, isFlat: false);

      expect(surface.color, tint);
      expect(
        surface.borderRadius,
        BorderRadius.vertical(
          top: Radius.circular(RowMetrics.groupRadius),
          bottom: Radius.circular(RowMetrics.groupRadius),
        ),
      );
    });

    testWidgets('is the tinted card on the phone, flat or not', (tester) async {
      for (final isFlat in [false, true]) {
        final surface = await surfaceOf(tester, isFlat: isFlat);
        expect(surface.color, tint);
        final row = tester.getRect(find.byKey(rowKey));
        final shell = tester.getRect(find.byType(ContentRowShell));
        expect(row.left - shell.left, RowMetrics.groupInset);
      }
    });
  });

  group('a row\'s actions at a pointer', () {
    const at = Offset(300, 200);
    late List<String> ran;

    setUp(() => ran = []);

    List<RowAction> actions({bool canRename = true}) => [
      RowAction(
        icon: Icons.edit_rounded,
        label: l10n.rename,
        enabled: canRename,
        caption: canRename ? null : 'Read only',
        onSelected: () => ran.add('rename'),
      ),
      RowAction(
        icon: Icons.share_rounded,
        label: l10n.shareNote,
        caption: 'With Bo',
        checked: true,
        onSelected: () => ran.add('share'),
      ),
      RowAction(
        icon: Icons.delete_rounded,
        label: l10n.delete,
        isDestructive: true,
        onSelected: () => ran.add('delete'),
      ),
    ];

    Future<void> open(
      WidgetTester tester, {
      required List<RowAction> actions,
      Offset? at = at,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showRowActions(
                  context,
                  title: 'Leg day',
                  actions: actions,
                  at: at,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Finder items() => find.byType(PopupMenuItem<RowAction>);

    testWidgets('open on the Mac as a menu of labels, the destructive one '
        'in the error colour', (tester) async {
      useMacLayout(tester);
      await open(tester, actions: actions());

      expect(items(), findsNWidgets(3));
      expect(find.byType(ListTile), findsNothing);
      expect(find.text('Leg day'), findsNothing);
      expect(find.text('With Bo'), findsNothing);
      expect(
        find.descendant(of: items(), matching: find.byType(Icon)),
        findsNothing,
      );
      expect(tester.getSize(items().first), const Size(208, 28));
      expect(tester.getTopLeft(items().first), at + const Offset(0, 6));
      Color? colorOf(String label) =>
          tester.widget<Text>(find.text(label)).style?.color;
      expect(colorOf(l10n.delete), AppTheme.light().colorScheme.error);
      expect(colorOf(l10n.rename), isNull);
    });

    testWidgets('set a destructive one apart on the Mac from one before it '
        'that is not', (tester) async {
      useMacLayout(tester);
      final all = actions();
      final divider = find.byType(PopupMenuDivider);
      await open(tester, actions: all);
      expect(divider, findsOneWidget);
      final line = tester.getRect(divider);
      expect(line.top, tester.getRect(items().at(1)).bottom);
      expect(line.bottom, tester.getRect(items().at(2)).top);

      for (final others in [
        [all.last],
        [all.last, all.last],
        [all.last, all.first],
        [all.first],
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await open(tester, actions: others);
        expect(items(), findsNWidgets(others.length));
        expect(divider, findsNothing);
      }
    });

    testWidgets('leave out on the Mac the one that is off', (tester) async {
      useMacLayout(tester);
      await open(tester, actions: actions(canRename: false));

      expect(find.text(l10n.rename), findsNothing);
      expect(items(), findsNWidgets(2));
    });

    testWidgets('open nothing on the Mac when there are none, or all of them '
        'are off', (tester) async {
      useMacLayout(tester);
      for (final none in [
        <RowAction>[],
        [actions(canRename: false).first],
      ]) {
        await open(tester, actions: none);

        expect(tester.takeException(), isNull);
        expect(items(), findsNothing);
        expect(find.text(l10n.rename), findsNothing);
        expect(
          ModalRoute.of(tester.element(find.text('open')))!.isCurrent,
          isTrue,
          reason: 'an empty menu\'s barrier would take the next click',
        );
      }
    });

    testWidgets('keep on the Mac the id a script takes them by', (
      tester,
    ) async {
      useMacLayout(tester);
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        actions: [
          RowAction(
            icon: Icons.edit_rounded,
            label: l10n.rename,
            identifier: 'row-rename',
            onSelected: () => ran.add('rename'),
          ),
        ],
      );

      final node = tester
          .getSemantics(find.bySemanticsIdentifier('row-rename'))
          .getSemanticsData();
      expect(node.label, l10n.rename);
      expect(node.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });

    testWidgets('run nothing on the Mac once their row has left under the '
        'open menu', (tester) async {
      useMacLayout(tester);
      final hasRow = ValueNotifier<bool>(true);
      addTearDown(hasRow.dispose);
      await pump(
        tester,
        ValueListenableBuilder<bool>(
          valueListenable: hasRow,
          builder: (context, hasRow, _) => hasRow
              ? Builder(
                  builder: (context) => ContentRowShell(
                    position: RowGroupPosition.single,
                    onSecondaryClick: (at) => showRowActions(
                      context,
                      title: 'Leg day',
                      actions: actions(),
                      at: at,
                    ),
                    child: const SizedBox(height: 48, width: double.infinity),
                  ),
                )
              : const Text('gone'),
        ),
      );
      Future<void> choose({required bool rowLeaves}) async {
        await tester.tapAt(
          tester.getCenter(find.byType(ContentRowShell)),
          buttons: kSecondaryButton,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        if (rowLeaves) {
          hasRow.value = false;
          await tester.pumpAndSettle();
          expect(find.text('gone'), findsOneWidget);
        }
        await tester.tap(find.text(l10n.delete));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(items(), findsNothing);
      }

      await choose(rowLeaves: false);
      expect(ran, ['delete']);

      ran.clear();
      await choose(rowLeaves: true);
      expect(ran, isEmpty);
    });

    testWidgets('run once when chosen, and not at all on Esc', (tester) async {
      useMacLayout(tester);
      await open(tester, actions: actions());
      await tester.tap(find.text(l10n.delete));
      await tester.pumpAndSettle();
      expect(ran, ['delete']);
      expect(items(), findsNothing);

      await open(tester, actions: actions());
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(items(), findsNothing);
      expect(ran, ['delete']);
    });

    testWidgets('are the sheet without a position on the Mac, and with one '
        'on the phone', (tester) async {
      await open(tester, actions: actions(canRename: false));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text(l10n.rename), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(3));
      expect(items(), findsNothing);
      await tester.tap(find.text(l10n.delete));
      await tester.pumpAndSettle();
      expect(ran, ['delete']);

      await tester.pumpWidget(const SizedBox.shrink());
      useMacLayout(tester);
      await open(tester, actions: actions(), at: null);
      expect(find.text('Leg day'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(3));
      expect(items(), findsNothing);
    });
  });
}
