@Tags(['golden'])
library;

import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_editor_harness.dart';
import 'support/golden_matrix.dart';

/// Where the window's own three buttons end, as the runner measures it.
const double _windowButtonsEnd = 79;

/// A note in the Mac's detail column beside its list: its own toolbar, the
/// markdown bar under it, and the text at its readable width. The list is a
/// stand-in, or a change to it would redraw the note's goldens.
///
/// The text of the editor is in the test font, as in `note_editor`: it names
/// no family of its own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const content =
      '# Leg day\n'
      'Warm up on the rower first and do not skip it again, then five sets.\n'
      '- Squat 5 x 5\n'
      '- Bench 3 x 8\n'
      '- [ ] Stretch\n'
      '\$= 100\n'
      '\$- 12.50\n';

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() => app.begin(notes: {'a': content}));

  for (final cell in macGoldenCells) {
    testWidgets('note editor on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await app.pump(
          tester,
          surface: cell.size,
          theme: () => cell.theme,
          locale: cell.locale,
          leadingInset: const AlwaysStoppedAnimation(_windowButtonsEnd),
          debugBanner: false,
        );
        await app.openNote(tester, id: 'a');
        await tester.pump(const Duration(milliseconds: 500));
        await SeatedEditorHarness.settle(tester);
      });

      expect(errors, isEmpty);
      await expectGolden('note_editor_mac', cell);
      await SeatedEditorHarness.unmount(tester);
    });
  }
}
