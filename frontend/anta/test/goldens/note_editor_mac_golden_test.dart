@Tags(['golden'])
library;

import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/controllers/vocabulary_suggestion_controller.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/utils/vocabulary_matcher.dart';
import 'package:anta/widgets/markdown_bar.dart';

import '../support/fake_share_service.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_editor_harness.dart';
import 'support/golden_matrix.dart';

/// Where the window's own three buttons end, as the runner measures it.
const double _windowButtonsEnd = 79;

/// A note in the Mac's detail column beside its list: its own toolbar, the
/// markdown bar under it, and the text at its readable width; then a partner's
/// note, a note in its preview, and one with its suggestions up. The list is a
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

  /// Draws the note in every cell as [golden]: [prepare] comes before it opens,
  /// [arrange] once its text is there.
  void draw(
    String name,
    String golden, {
    Future<void> Function(WidgetTester tester)? prepare,
    Future<void> Function(WidgetTester tester, Editor editor)? arrange,
    bool fromPartner = false,
  }) {
    for (final cell in macGoldenCells) {
      testWidgets('$name on the Mac, ${cell.label}', (tester) async {
        setGoldenSurface(tester, cell);
        await prepare?.call(tester);
        final errors = await layoutErrorsDuring(() async {
          await app.pump(
            tester,
            surface: cell.size,
            theme: () => cell.theme,
            locale: cell.locale,
            leadingInset: const AlwaysStoppedAnimation(_windowButtonsEnd),
            debugBanner: false,
          );
          final note = await app.shelf.getNoteMetadata('a');
          final editor = await app.openNote(
            tester,
            id: 'a',
            row: fromPartner ? note!.copyWith(fromPartner: true) : null,
          );
          await arrange?.call(tester, editor);
          await tester.pump(const Duration(milliseconds: 500));
          await SeatedEditorHarness.settle(tester);
        });

        expect(errors, isEmpty);
        await expectGolden(golden, cell);
        await SeatedEditorHarness.unmount(tester);
      });
    }
  }

  draw('note editor', 'note_editor_mac');

  draw(
    "a partner's note",
    'note_partner_mac',
    fromPartner: true,
    prepare: (tester) async {
      OptimizedNoteEditorPage.shareService = () async => FakeShareService(
        availability: const ShareReady(
          ShareAudience(
            id: 'pair',
            displayName: 'Ana',
            members: [AppUser(uid: 'partner', displayName: 'Ana')],
          ),
        ),
      );
      addTearDown(
        () => OptimizedNoteEditorPage.shareService = ShareService.getInstance,
      );
    },
  );

  draw(
    'note preview',
    'note_preview_mac',
    prepare: (tester) async {
      Future<void> allow(bool isAllowed) async =>
          (await SettingsService.getInstance()).setPreviewModeEnabled(
            isAllowed,
          );
      await tester.runAsync(() => allow(true));
      addTearDown(() => allow(false));
    },
    arrange: (tester, editor) async {
      editor.togglePreview();
      await SeatedEditorHarness.settle(tester);
    },
  );

  draw(
    'note suggestions',
    'note_suggestions_mac',
    arrange: (tester, _) async {
      VocabularyCandidate candidate(String term, String list) =>
          VocabularyCandidate.of(
            term: term,
            vocabularyId: list,
            vocabularyName: list,
            vocabularySortOrder: 0,
            itemSortOrder: 0,
          );
      tester
          .widget<MarkdownBar>(find.byType(MarkdownBar))
          .suggestions!
          .value = VocabularySuggestionSession(
        lineIndex: 3,
        start: 2,
        end: 4,
        suggestions: [
          candidate('Bench press', 'Exercises'),
          candidate('Bent-over row', 'Back day'),
          candidate('Bent-knee raise', 'Exercises'),
          candidate('Behind-the-neck press', 'Shoulders'),
          candidate('Belt squat', 'Exercises'),
        ],
        scopeNames: const ['Exercises', 'Back day', 'Shoulders'],
      );
      await tester.pump();
    },
  );
}
