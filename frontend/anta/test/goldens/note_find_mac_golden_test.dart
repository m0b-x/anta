@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_search_bar.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_editor_harness.dart';
import 'support/golden_matrix.dart';

/// Where the window's own three buttons end, as the runner measures it.
const double _windowButtonsEnd = 79;

/// Find with its replacement over a note in the Mac's detail column: both rows
/// where the markdown bar was, a query with matches, one of them current.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const content =
      '# Leg day\n'
      'Warm up with an empty squat, then five sets of squat.\n'
      '- Squat 5 x 5\n'
      '- Bench 3 x 8\n';

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() async {
    // The search is there after a real while, the caret at any point of its
    // blinking.
    EditableText.debugDeterministicCursor = true;
    await app.begin(notes: {'a': content});
  });
  tearDown(() => EditableText.debugDeterministicCursor = false);

  for (final cell in macGoldenCells) {
    testWidgets('find in a note on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final l10n = lookupAppLocalizations(cell.locale);
      final field = find.descendant(
        of: find.byType(NoteSearchBar),
        matching: find.byType(TextField),
      );
      final errors = await layoutErrorsDuring(() async {
        await app.pump(
          tester,
          surface: cell.size,
          theme: () => cell.theme,
          locale: cell.locale,
          leadingInset: const AlwaysStoppedAnimation(_windowButtonsEnd),
          debugBanner: false,
        );
        final editor = await app.openNote(tester, id: 'a');
        await editor.openFind(tester);
        await tester.enterText(field, 'squat');
        for (final target in [
          find.byTooltip(l10n.options),
          find.text(l10n.findAndReplace),
        ]) {
          await tester.tap(target);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }
        await tester.enterText(field.at(1), 'press');
        final search = tester
            .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
            .searchController;
        await SeatedEditorHarness.settleUntil(tester, () => search.hasMatches);
        await tester.pump(const Duration(milliseconds: 500));
      });

      expect(errors, isEmpty);
      await expectGolden('note_find_mac', cell);
      await SeatedEditorHarness.unmount(tester);
    });
  }
}
