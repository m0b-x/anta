import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/pages/autocomplete_settings_page.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_section_list.dart';
import 'package:anta/widgets/vocabulary_suggestion_bar.dart';

/// Drives [AutocompleteSettingsPage] for its suite: rows by their
/// `SemanticsIds`, the try-it field and the real suggestion bar under it.
///
/// The page reads and writes its settings through Drift, whose futures
/// `FakeAsync` alone never completes, so every step interleaves real time
/// with pumped frames rather than settling.
class AutocompleteSettingsRobot {
  const AutocompleteSettingsRobot(this.tester);

  final WidgetTester tester;

  Finder row(String id) => find.bySemanticsIdentifier(id);

  Future<void> settle({int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Flips the switch of row [id], as a finger on the switch would.
  Future<void> toggle(String id) async {
    final target = find.descendant(of: row(id), matching: find.byType(Switch));
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle();
  }

  /// Taps the segment labelled [label] in the choice row [id].
  Future<void> choose(String id, String label) async {
    final target = find.descendant(of: row(id), matching: find.text(label));
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle();
  }

  /// Scrolls the options until row [id] is built and on screen: on a phone
  /// at large text the list builds only what is near the viewport.
  Future<void> reveal(String id) async {
    await tester.scrollUntilVisible(
      row(id),
      100,
      scrollable: find
          .descendant(
            of: find.byType(SettingsSectionList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump();
  }

  Future<void> tapRow(String id) async {
    await tester.ensureVisible(row(id));
    await tester.pump();
    await tester.tap(row(id));
    await settle();
  }

  SwitchListTile switchTile(String id) => tester.widget<SwitchListTile>(
    find.descendant(of: row(id), matching: find.byType(SwitchListTile)),
  );

  SegmentedButton<T> segments<T>(String id) =>
      tester.widget<SegmentedButton<T>>(
        find.descendant(of: row(id), matching: find.byType(SegmentedButton<T>)),
      );

  ListTile tile(String id) => tester.widget<ListTile>(
    find.descendant(of: row(id), matching: find.byType(ListTile)).first,
  );

  // ── The try-it dock ──────────────────────────────────────────────────

  Finder get field => find.byType(TextField);

  FormEntryRow get entryRow =>
      tester.widget<FormEntryRow>(find.byType(FormEntryRow));

  String get fieldText => tester.widget<TextField>(field).controller!.text;

  /// The dock: the nearest box above the field's row, its decoration the
  /// editor bar's.
  Finder get dock => find
      .ancestor(of: find.byType(FormEntryRow), matching: find.byType(Container))
      .first;

  /// Hands the field [text] as one edit, the caret at its end — what a
  /// keystroke does.
  Future<void> type(String text) async {
    await tester.enterText(field, text);
    await tester.pump();
  }

  Finder get bar => find.byType(VocabularySuggestionBar);

  /// The terms on the bar's pills, in order; empty while no session is open.
  List<String> get pills => bar.evaluate().isEmpty
      ? const []
      : [
          for (final candidate
              in tester
                  .widget<VocabularySuggestionBar>(bar)
                  .session
                  .suggestions)
            candidate.term,
        ];

  Future<void> tapPill(String term) async {
    await tester.tap(
      find
          .descendant(
            of: bar,
            matching: find.textContaining(term, findRichText: true),
          )
          .first,
    );
    await tester.pump();
  }

  Finder get triggerRow => row(SemanticsIds.autocompleteTrigger);
}
