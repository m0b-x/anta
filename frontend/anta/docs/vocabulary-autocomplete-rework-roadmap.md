# Vocabulary autocomplete rework — record (2026-12-05)

**Status: IN PROGRESS — the record is written, no slice committed yet.**

Asked for by the owner on 2026-12-05: review the matching algorithm and bring it to the best one for the job, give more options to tune it ("like now we can tune the order and the category of each section"), use the best widgets, and add a GUI mode to configure the lists beside the text ("markdown") mode, both kept current, the person choosing which one to use; easy to use, reactive, performant. This record is the plan, the decisions and the spec. The feature's own record is `vocabulary-autocomplete-feature.md`; its facts are in `.claude/skills/markdown-engine/references/vocabulary-autocomplete.md`.

Contents: 1 How to run this · 2 Why · 3 Decisions · 4 The spec (4.1 matcher · 4.2 line grammar · 4.3 scopes · 4.4 learning · 4.5 options · 4.6 a list offered only by name · 4.7 suggesting without the trigger · 4.8 the settings page · 4.9 the list editor and the lists page) · 5 Behaviour · 6 Facts from the tree · 7 Slices · 8 Definition of done · 9 Deferred

## 1. How to run this

The owner chose "all slices, back to back" (D4): each slice is built by one `implementer`, committed by the lead at its green gate, read afterwards by one `reviewer` on that commit, and the fixes are a commit of their own. The lead is a Fable session at `high`; it writes briefs that point at sections of this record and never re-reads what an agent read.

- **Skills per slice**: every implementer loads `markdown-engine` (its `references/vocabulary-autocomplete.md` whole — it is 33 lines), `flutter-principles` and `verify`; S4 adds `drift-migrations` and `anta-context` (sync and backup references by section); S6 and S7 add `ui-language`, `l10n` and `anta-context`; the device pass is a `qa-runner` on `qa-emulator`.
- **Read by section**: a slice reads its part of §4, the whole of §5 and its rows of §6 and §7. Nobody reads this file whole.
- **The gate** is `verify` §0 on the tree that gets committed: `dart analyze lib test`, the whole suite in the seven chunks of `verify` §3, `flutter gen-l10n` with an empty `untranslated.txt` when an ARB changed, §5's must-not-change list re-read against the diff. The evaluation suite (`test/utils/vocabulary_matcher_evaluation_test.dart`) is part of every engine slice's gate: its figures are quoted in the report, and a floor only ever moves up.
- **Commits**: on `main`, named paths, one plain line, by the lead after the implementer's report (`delegation`, "Commits"). The status line above carries the last committed slice and its hash.
- **Visual slices** (S6, S7) are built from the `designer`'s spec in §4.8 and §4.9 and checked after the build by one `design-reviewer`; the designer's lettered defaults stand without a further yes (D4).
- **Trap for every brief** (from the lead's memory, not in the skills' first pages): a `testWidgets` body must not do a real database write outside `runAsync`; blocs and services are built in `setUp`, never closed in tear-down under a fake clock; `dart format` only the files edited, by name; no `flutter test` in the background; a refused command is reported, not reworded.

## 2. Why

The matcher was measured on 2026-12-05 the way it is used — a person with four lists (114 terms: exercises under headings, meals, people, places; English, Romanian and German) reaching for one term with as few keys as a phone allows. The suite is `test/utils/vocabulary_matcher_evaluation_test.dart`; its floors hold these figures.

| Way of reaching the term | First pill | In the first three | Offered at all |
| --- | --- | --- | --- |
| its first letters | 1.61 letters until it is among the first three, 2.69 until it is first (terms average 11.9 letters) | | |
| the start of a later word (`pres` → Bench Press) | 0.587 | 0.880 | 1.000 |
| its initials (`bp`) | 0.250 | 0.424 | 0.696 |
| two word starts (`ben pr`) | 0.913 | 0.957 | 0.957 |
| the same, swapped (`pr ben`) | 0.000 | 0.000 | 0.000 |
| its first word without vowels (`bnch`) | 0.726 | 0.926 | 1.000 |
| one slip in its first six letters (`bnech`, `sqaut`, `benvh`, `bennch`) | 0.241 | 0.279 | 0.283 |
| a word that is no term (46 of them) | 0.109 are offered something, 0.11 pills a word | | |

What the figures say: prefixes are served well; initials reach the term one time in four and lose it entirely one time in three (they read only as scattered letters, the last tier, where the list's order fills the eight pills first); a swapped word order reaches nothing; three slips in four close the bar. And nothing is learned: the bare trigger always offers the first eight lines of the first list, and a term picked fifty times ranks where its line happens to stand.

Read from the code the same day:

- **The list editor** (`vocabulary_editor_page.dart`) parses, folds and de-duplicates the whole list in `build` on every keystroke and rebuilds the whole page for it; it leaves without asking when the form is dirty; a save that throws leaves the Save button disabled for good and says nothing; it is plain Material, off the UI language (the master record's inventory row "Vocabularies + editor", MAT).
- **The lists page** (`vocabularies_page.dart`) is `Card` + `ListTile` rows, reordered by a long press nothing announces.
- **The controller** builds a new session object, and so rebuilds the bar, on every editor notification while a session is open, whether or not anything it shows changed; `Vocabularies.byName` and `idsForScopeTokens` fold every list name again on each call, on the typing path, against the facade's own "fold once per publish" rule.
- **The bar** keeps its horizontal scroll offset when the suggestions change — to be confirmed in S1: if so, a person who scrolled the strip and types another letter does not see the best pill.
- **What can be tuned today**: the switch, the trigger character, each list's switch, the order of the lists, the order of the lines, the `;;` headings. A heading organises and does nothing else.
- **The phone question the tag record left open** (`tag-system-roadmap.md`, "the one thing only a phone can show") is answered for the vocabulary trigger: D1.

## 3. Decisions

Owner's decisions are his answers of 2026-12-05; the lead's are taken under D4 and each names the option not taken.

| # | Decision | Reason, and what was not taken |
| --- | --- | --- |
| D1 | **Owner: on his phone the pills appear as each letter is typed.** No slice for "suggestions while composing". | It was the tag record's open phone check; the same guard governs the tag session, whose own check stays open there. |
| D2 | **Owner: a term line may carry search keywords after a `;;`** — `Bench Press ;; bp, flat bench`. | One marker: a whole `;;` line is a heading, a `;;` tail is never inserted. Not taken: `|` as the separator; no keywords. A line that already held a `;;` after its start changes meaning; a device on the old version inserts such a line whole. |
| D3 | **Owner: all three extras are in** — a list offered only by name (§4.6, schema v58), suggesting without the trigger as an opt-in (§4.7), a section switched off (§4.2). | |
| D4 | **Owner: all slices back to back**, the record first, a report at the end. | The designer's lettered defaults stand without a further yes; they are recorded with the spec they came with. |
| D5 | The matcher sorts by **class first, then by what was learned, then by the list's order** — never one blended score. | A pill's place must be explainable: a prefix is always ahead of an initials match, and the order never changes between two keystrokes for a reason the person cannot see. Not taken: one alignment score for everything (Smith–Waterman with boundary bonuses, as fzf and editors' fuzzy pickers use) — it is the right tool for long paths and symbols and an opaque one for a list of short terms; its gap penalty is kept where it belongs, inside the scattered class. |
| D6 | The classes and their order are §4.1's table: exact, prefix, words, words in any order, initials, loose initials, inside, slip, scattered. | Each row of §2 that fails today is one class: initials, any order, slip. |
| D7 | A slip is **one edit** (a swapped pair, another key, a dropped or doubled letter) on a stretch that starts at a word, **the first letter right, four letters or more**. | Measured need: §2's last-but-one row. Not taken: two edits (at four to six letters every term is two edits from several others); a slip on the first letter (the one key a person looks at; allowing it multiplies both the cost and the noise); a SymSpell or BK-tree index (they pay off at 10⁵ terms; a linear pass over the few thousand a person keeps costs a fraction of a frame, and the benchmark pins it). |
| D8 | Scattered letters stay, **gated in Smart**: at least three letters, the first at a word start, the span bounded (§4.1). Loose keeps today's rule. | `bnch` and `sqt` must keep working (§2: 1.000 offered); `ben` reaching "Barbell Row Negative" is the noise the gate drops. Not taken: dropping the class. |
| D9 | **Learning is on by default** ("Most used first"), kept per database in one user setting on this device and never synced; a backup carries it as it carries the other settings. | The bare trigger and a one-letter query are where it pays: the terms logged every session come first. Not taken: off by default (the option exists: "As listed"); a table (a few hundred numbers do not need a schema); syncing (two devices would trade orders back and forth, and what a thumb reaches for on the phone is not what the desktop types). |
| D10 | Use is a **decayed count, half-life 30 days**, held as one comparable number per term; and **the pick for an exact query is remembered** and comes first for that query. | Frequency with forgetting: last month's routine outranks last year's. The remembered pick turns a person's own abbreviation into a keyword without their writing one. Not taken: a plain count (never forgets); most-recent only (one stray pick reorders everything). |
| D11 | **A section is a scope**: `@legs:` and `{{legs}}` offer the lines under the heading "Legs"; `@exercises/legs:` names it inside one list. | It gives the heading a use beyond order, with no new syntax in the list. |
| D12 | A switched-off section is written **`;; Cardio ;; off`** — the flag in the tail, where keywords sit on a term line. | Not taken: a marker glued to the first `;;` (`;;- Cardio`): a decorated heading such as `;;--- Chest ---` is plausible in an existing list and would silently switch its section off. |
| D13 | Keywords and the off flag live **in the stored line** (the `term` column). No column, no change to sync or backup for them. | A list still round-trips as text, which is what makes two editor modes over one list cheap. Not taken: a `keywords` column. |
| D14 | "Only by name" is a **column, `by_name_only`, on `vocabularies`** (v58), in the synced row and additive in the backup. | It is a property of the list like its name and its switch, which are not in the text either. Not taken: a `;;` directive line; a settings value keyed by list id, which would not follow the list to another device. Known and accepted: a device still on v57 that edits the list pushes the row without the field, and the list is offered everywhere again. |
| D15 | Without the trigger, a word is completed **only by terms or keywords it starts, and by a remembered pick, from three letters**, and the bar opens **only on typing** (the tag session's rule). | Not taken: the Smart classes there — every word of a sentence is a slip or a scatter of something, and each match takes the toolbar away. |
| D16 | The editor holds **one draft and two views of it**; switching views normalises (trim, blanks, duplicates) exactly as a save does; the view last used is remembered; a first visit opens the List view. | Not taken: two live widgets kept equal on every keystroke. |
| D17 | Autocomplete's options get **their own settings page** in the settings kit, opened from Markdown settings, whose fold keeps the switch and one entry. | Eight rows and a try-it field do not fit a fold. |
| D18 | **Tags take the new classes** too, in the catalog's order, with nothing learned. | A slip in a tag is the misspelling the tag suggestions exist to prevent. |
| D19 | **`FuzzyRank` is not touched.** | The category search, the icon picker and the agenda's chip read its four tiers as numbers. |
| D20 | The number of pills is an option: 4, 6, 8 or 12, eight by default. | |
| D21 | `formatTerms` writes **a blank line before each heading** but the first. | The text view reads as sections; a blank line was never stored, so nothing round-trips differently. |

## 4. The spec

### 4.1 The matcher (S1)

`VocabularyMatcher.match` stays pure, synchronous and allocation-light: it runs on every keystroke of an open session.

**A candidate** is built once per publish by `VocabularyCandidate.of(...)`, which folds through `normalizeForSearch` and records where words start. Fields: `term` (shown and inserted), `foldedTerm`, `wordStarts`, `keywords` (each folded with its own word starts; empty for most), `vocabularyId`, `vocabularyName`, `vocabularySortOrder`, `itemSortOrder`, `sectionKey` (−1 before any heading) and `sectionLabel` (S2), `byNameOnly` (S4). A **word** is a maximal run of word characters of the folded text — `0-9`, `a-z`, or any code unit above `0x7F`, `FuzzyRank`'s own rule — so `push-up` is two words and so is `legs/quads`.

**A query** is prepared once per call: folded and trimmed (`Q`), its word tokens `q1…qn` by the same word rule, and `compact`, the tokens joined.

**Classes**, best first. `T` is the folded term.

| # | Class | Holds when | Example |
| --- | --- | --- | --- |
| 0 | exact | `T == Q` | `squat` → Squat |
| 1 | prefix | `T` starts with `Q` | `ben`, `bench p` → Bench Press |
| 2 | words | every token starts a word, the words in the tokens' order (leftmost assignment); one token: any word | `pres` → Bench Press; `ben pr` → Incline Bench Press |
| 3 | words, any order | two tokens or more, each starting a different word, any order (longest token first, each taking the first free word it starts: the tokens' word sets are nested or disjoint, so this finds an assignment whenever one exists) | `pr ben` → Bench Press |
| 4 | initials | one token of two letters or more that can be cut into pieces, each a non-empty start of the next word, from the first word on, at least two words used. Penalty = the term's words after the last one used, capped at 3: the initials of a whole term come first | `bp`, `benp`, `bpr` → Bench Press |
| 5 | loose initials | the same starting at a later word or skipping words; penalty = first word's index + words skipped | `bp` → Incline Bench Press |
| 6 | inside | `Q` occurs in `T`, not at a word start | `ench` → Bench Press |
| 7 | slip | `compact` has four letters or more and: one token within one edit of a stretch of `T` that starts at a word start, first letter equal, the stretch one shorter, equal or one longer than the token; or several tokens assignable to different words where all start their word but one, which is three letters or more, first letter equal, and within one edit of its word's start. Penalty 0 when the stretch starts the term, else 1 | `bnech`, `sqaut`, `bennch p` |
| 8 | scattered | the letters of `compact` occur in `T` in order. **Smart**: three letters or more, the first at a word start, and matching greedily from that word start spans at most `2 × letters + 2` code units. **Loose**: any ordered occurrence. Penalty = span − letters, capped | `bnch` → Bench Press |

One edit is the optimal-string-alignment distance 1: one substitution, one insertion, one deletion, or one swap of two adjacent letters. It is checked in one pass with no allocation (walk to the first difference, then try the four continuations); a test compares it with a plain dynamic-programming distance over generated strings.

**Keywords.** Each keyword is classified like a term against its own text. The candidate's class is the better of its term's and its keywords'; at equal class a match on the term itself comes first.

**Modes** (`VocabularyMatching`): `starts` admits classes 0–3; `smart` (the default) admits all, class 8 gated; `loose` admits all, class 8 ungated.

**Order of the result**: class; then term before keyword; then penalty; then — when the order is "most used" (§4.4) — the higher use; then the candidate's place in the published list, which is the lists' order and the lines' order. The remembered pick for `Q` (§4.4), if it matched in any admitted class, is first. The result is the first `limit`.

**No query** (the bare trigger, an engaged placeholder that names a list or a section): "as listed" returns the head of the scope as today; "most used" returns the used terms of the scope by use, then the head of the scope.

**The scan** is one pass over the candidates with the cheap tests first (scope, `startsWith`, word starts) and a small insertion buffer of `limit` entries; today's early exit on a full prefix tier goes, because an exact match or a more used term may stand later in the list. Budget, pinned by `test/utils/vocabulary_matcher_benchmark_test.dart` (tag `benchmark`, shape of `category_suggester_benchmark_test.dart`): a query over 5 000 candidates in well under a frame; the figure measured is written into the test and into §7.

**Acceptance on the evaluation suite** (Smart, as listed, nothing learned), every floor then set a little under what is measured:

| Way of reaching | Must reach at least |
| --- | --- |
| first letters | no more letters than today: 1.61 to the first three, 2.69 to the first |
| later word | first 0.58, offered 1.00 |
| initials | first 0.75, first three 0.92, offered 0.97 |
| two word starts | first 0.91, offered 0.99 |
| swapped | first 0.85, offered 0.97 |
| without vowels | first 0.72, offered 0.97 |
| one slip | first 0.75, first three 0.88, offered 0.90 |
| a word that is no term | at most 0.20 offered something, 0.35 pills a word |

A figure that cannot be reached is reported with the cases that miss, not tuned around.

**With it, in S1**: the session is replaced only when what it shows changed (same range, same suggestions by identity, same scope names and flags → the instance is kept and nothing is notified); a session carries its folded query; list names are folded once per publish; `accept` adds the space only when the option says so (§4.5); the bar's strip returns to its start when the suggestions change, if S1 confirms it does not.

### 4.2 The line grammar (S2)

All of it lives on `VocabularyItem`, parsed once per item (`late final`), the stored line untouched in `term`.

| Line | Means |
| --- | --- |
| `Bench Press` | a term |
| `Bench Press ;; bp, flat bench` | the term "Bench Press" with the keywords `bp` and `flat bench` |
| `;; Chest` | a heading: the lines under it, to the next heading, are its section |
| `;; Cardio ;; off` | a heading whose section is switched off |

- The split is the first `;;` that does not start the trimmed line. Left of it, trimmed, is the **text** — what is shown, inserted, counted and de-duplicated; right of it the **tail**: on a term line keywords, split at commas, trimmed, empties dropped, duplicates dropped folded; on a heading flags, split the same way, `off` in any case the only one known, the others kept in the line and ignored.
- A term's text cannot contain `;;`. That has been true of its start since v32.
- **De-duplication** (`VocabularyService.parseTerms`) is by the folded text for terms and by the folded label for headings; the first line wins, its tail with it.
- **A switched-off section's lines are not candidates** — not for a plain query, not by name. They stay in the list and in `termCount`.
- `Vocabulary.terms` stays the stored lines (it is what round-trips); `suggestibleItems` leaves out headings and the lines of switched-off sections; new getters give a line's `text`, `keywords`, a heading's `label` (today's `commentLabel`, tail stripped) and `isOff`.
- `formatTerms`: D21.
- The pills show the term's text, never a keyword.

### 4.3 Scopes (S2)

- The facade publishes, folded once: the lists' names, and every section as `(key, vocabularyId, label, foldedLabel)` — switched-off ones left out.
- **A trigger's scope token** resolves to every enabled list it names (folded prefix or the plural rule, as today) and every section it names by the same two rules; `list/section` resolves the list part first and the section part inside those lists. The scope is the union. A token that names nothing still falls back to the raw run, as today.
- **A placeholder** resolves to a list by `byName` as today, else to the sections whose label matches by the same exact-or-plural rule; else its text is the query, as today.
- `VocabularyScope` replaces the `Set<String>` of ids: list ids and section keys, `contains(candidate)`. An empty scope still matches nothing.
- The bar's label names the scope when it is one list or one section (the section's label); the "never comes and goes while typing" rule is unchanged.

### 4.4 Learning (S3)

- **What is kept**: per folded term text, one number `K`; and up to 300 pairs (folded query → folded term text), most recent last. `K` is the day (as a real number since the epoch) on which the term's decayed use would fall to one: with half-life `h` = 30 days, a pick on day `t` sets `K' = t + h · log2(2^((K − t)/h) + 1)`, and `K' = t` for a first pick. Two terms compare by `K` on any day, so nothing is recomputed while typing. At most 500 terms; the lowest `K` goes first.
- **Where**: `SettingsKeys.vocabularyLearning`, one JSON value `{"v":1,"terms":{…},"picks":[[q,t],…]}` in the database's user settings through `SettingsService`; written two seconds after the last pick and when the editor page is disposed; a value that does not parse reads as empty. It is not part of `getEditorSettings`' keyed read — the service loads it on its own; a backup carries it as it carries the other settings (the import already takes every key but the pairing and sync-space ones).
- **Who**: `VocabularyService` loads it with the lists and publishes it into the `Vocabularies` facade (`updateUsage`), which keeps the numbers in an array aligned with `candidates`; `VocabularyService.reset()` clears it with the rest, so the `DatabaseLifecycle` contract holds as it stands.
- **When**: `VocabularySuggestionController.accept` reports (query, candidate) for a vocabulary session — never a tag — through an injected callback that defaults to the service; the clock is injected.
- **Reading it**: only when the order is "most used". "As listed" neither reorders nor promotes; picks are still recorded, so switching the order on has something to show.
- **Reset** empties the value and the facade.
- The evaluation suite gains a replay: a person logging sessions from a skewed draw of the lists; letters to the first pill after N sessions against the same person with learning off; the floor is the measured gain.

### 4.5 Options (S1 the engine's, S6 their page)

| Key (`SettingsKeys`) | Values | Default | Read by | Lands in |
| --- | --- | --- | --- | --- |
| `vocabularyMatching` | `starts`, `smart`, `loose` | `smart` | the matcher | S1 |
| `vocabularyMaxSuggestions` | 4, 6, 8, 12 | 8 | the matcher | S1 |
| `vocabularySpaceAfterInsert` | bool | true | `accept` | S1 |
| `vocabularyOrder` | `listed`, `most_used` | `most_used` | the matcher | S3 |
| `vocabularyLearning` | JSON | empty | §4.4 | S3 |
| `vocabularySuggestWhileTyping` | bool | false | the controller (§4.7) | S5 |
| `vocabularyEditorMode` | `list`, `text` | `list` | the list editor (§4.9) | S7 |

All go through `SettingsService`; a stored value outside its set reads as the default, as `_decodeVocabularyTrigger` does. The four the typing path reads — matching, number of pills, space, order — and the while-typing switch join `_editorSettingsKeys` (the keyed read of `getEditorSettings`) and the `EditorSettings` snapshot the editor page already hands to `VocabularySuggestionController.configure`; the editor's mode and the learning value have accessors of their own.

### 4.6 A list offered only by name (S4)

- `vocabularies.by_name_only`, boolean, not null, default false; schema v58 with a migration step, the frozen DDL and the parity suite (`drift-migrations`).
- `Vocabulary.byNameOnly`; `VocabularyService.setByNameOnly(id, value)` and the create/update paths; the row is stamped like `setEnabled`.
- Sync: `byNameOnly` in the binding's data map, absent read as false; the codec suite extended. The rules validate the envelope only, so no deploy.
- Backup: `byNameOnly` beside `isEnabled` in an entry, absent read as false; no archive version bump.
- The matcher leaves a `byNameOnly` candidate out unless the scope names its list or its section.

### 4.7 Suggesting without the trigger (S5)

- Off by default (`vocabularySuggestWhileTyping`). It is the controller's last resort: after the placeholder, the trigger, the tag and the anchor found nothing.
- **The word** is the run of word characters that ends at a collapsed caret, three letters or more, preceded by the line's start or a space or tab. Not on a fence line, not past `maxStyledLineLength`, not while composing — the guards every session has.
- **It opens only on typing**, by the tag session's rule and its code (`_typedInto`): never because the caret arrived, never on undo or redo, never on a write the page makes.
- **Offered**: candidates whose term or keyword the word starts (classes 0 and 1), in the §4.1 order, and the remembered pick for that word; lists offered only by name are out. Nothing fuzzy.
- **Accepting** replaces the word; **dismissing** holds for that word, as a vocabulary dismissal does today.

### 4.8 The settings page (S6)

Structure, in the settings kit (`SettingsSectionList`, `settingsChoiceRow`), a page of its own under `SettingsAppBar`: the switch; the trigger; suggest while typing; matching (three choices); order (two); number of pills (four); a space after inserting; forget what was learned (disabled while nothing is); the lists, with their count; and a **try-it** field whose pills are the real bar over the real matcher with the options as they stand, inserting nothing. The Markdown settings' fold keeps the switch and one entry that opens the page. Exact rows, copy, keys and ids: the designer's spec, appended below when it arrives.

### 4.9 The list editor and the lists page (S7)

Structure:

- **One draft** (`VocabularyDraftController`, a `ChangeNotifier` under `lib/controllers/`): name, switch, only-by-name, and the lines as typed values (a term with its keywords, a heading with its flag), each with a local key for the reorder; dirty against the list it opened on.
- **Text view**: today's one-line-per-entry field, with headings, tails and switched-off sections drawn apart from terms by a `TextEditingController` that overrides `buildTextSpan` (the three ink tiers of `MarkdownConstants`), and the term count behind a listenable so a keystroke rebuilds one `Text`.
- **List view**: sections as groups — heading row (label, count, a menu: rename, switch off or on, move up, move down, delete the heading or the section) and term rows (drag handle, text, keywords as a caption; a tap edits the text and the keywords), an add-term affordance per section that keeps the keyboard up for the next term, and add-section. Dragging a term across a heading moves it into that section.
- **Switching views** carries the draft across (D16); the view is remembered.
- **Leaving** asks through `AppDialogs.confirmDiscard` when dirty — back, system back, the bar's leading button; **a save that fails** says so through `CustomSnackbar.showError` and re-enables Save.
- **The lists page** moves to the browser's content rows with `ReorderHandle`, a row's caption carrying its counts and its state (off, only by name), its actions in a menu of `FormMenuChoiceItem`s.
- A QA fixture and flows for the area (`tool/qa/fixtures/vocabulary.json`, `tool/qa/flows/vocabulary/`), and `SemanticsIds` for every control a flow touches.

Exact anatomy, tokens, copy, states and the mock: the designer's spec, appended below when it arrives.

## 5. Behaviour

**Must not change**

1. Nothing an accepted suggestion writes is new syntax: plain text, one undo step, through `_applyVocabularyInsertion`.
2. The trigger rule and its guards (`VocabularyTrigger.matchAt`): whitespace before, a non-space after, at most one space in the run, null inside a placeholder; `3x8 @ 60kg`, `5x5@100kg`, `a@b.com` open nothing.
3. Placeholders win; a typed-over placeholder keeps its anchor; a tag never costs a placeholder its session.
4. The tag session's opening, dismissal and accept rules (`references/vocabulary-autocomplete.md`, "Tag suggestions"); a tag spelled exactly as typed is not offered.
5. Nothing is offered while the input method composes.
6. The bar's height and metrics (`MarkdownBar.rowHeight`, `MarkdownBarMetrics`), its place inside the `CodeEditorTapRegion`, the pills' rendering through `MarkdownChipSpan`.
7. `VocabularyDao.saveItems` is a diff by the stored line: unchanged lines keep their row and version, removals tombstone, a re-added line resurrects its row; re-saving an untouched list writes nothing; the `snapshot` argument of `updateVocabulary`.
8. The five CRDT columns, positions (`sort_order`), soft deletes, `ownerId`; the two tables' existing columns and their frozen DDL.
9. Backup: the `vocabularies` key and its entry shape stay readable both ways; a new key is additive.
10. `VocabularyService`'s `DatabaseLifecycle` reset clears the singleton and the facade — everything the facade holds, the use numbers included.
11. `FuzzyRank` and its three other callers (D19).
12. An empty scope matches nothing; an unresolvable scope falls back to the raw run.
13. A list that is switched off resolves to nothing, by name or otherwise.
14. Every string through `AppLocalizations` in the three ARBs; settings through `SettingsService` and `SettingsKeys`.
15. The read-only editor (a partner's note) builds no bar and no session.

**Deliberately changes**

1. The order of the pills (§4.1) and which terms a query reaches; `ben` no longer reaches "Barbell Row Negative" in Smart.
2. A full prefix tier no longer ends the scan.
3. With "most used", the pills' order follows what was picked; the bare trigger offers the most used terms.
4. A `;;` after a line's start begins a tail (D2); a heading may carry `;; off` (D12).
5. A heading's label is a scope (D11).
6. The editor's text shows a blank line before a heading (D21).
7. The number of pills, the space after an insert and the matching mode are options.

## 6. Facts from the tree (2026-12-05, `f310890e`)

| What | Where |
| --- | --- |
| The matcher; its cap | `lib/utils/vocabulary_matcher.dart:64`, `:43` |
| The four tiers it reads today — not to be changed | `lib/utils/fuzzy_rank.dart` |
| The facade: `byName`, `idsForScopeTokens`, `updateCache` | `lib/constants/vocabularies.dart:40`, `:61`, `:80` |
| The controller: `configure`, `accept`, `_detect`, the four `match` calls, the tag, placeholder and anchor sessions | `lib/controllers/vocabulary_suggestion_controller.dart:204`, `:229`, `:346`, `:409` `:511` `:669` `:720`, `:453`, `:639`, `:689` |
| The line grammar today | `lib/models/vocabulary_item.dart:18–41`; `lib/models/vocabulary.dart:27–35` |
| `parseTerms`, `formatTerms`, create, update, `setEnabled`, export, import | `lib/services/vocabulary_service.dart:106`, `:119`, `:121`, `:151`, `:169`, `:230`, `:268` |
| The bar; its strip | `lib/widgets/vocabulary_suggestion_bar.dart`, `:81` |
| The list editor; the lists page | `lib/pages/vocabulary_editor_page.dart`; `lib/pages/vocabularies_page.dart` |
| The Autocomplete fold in Markdown settings | `lib/pages/markdown_settings_page.dart:1247–1392`, placed at `:2412` |
| The two settings keys, their defaults, accessors, snapshot | `lib/constants/settings_keys.dart:51–53`, `:665–666`; `lib/services/settings_service/editor.dart:36–37`, `:131–152`, `:289–294`; `lib/models/editor_settings.dart:64–69`, `:109–111` |
| The sync bindings | `lib/services/sync/tables/vocabularies_binding.dart:41–68`; `vocabulary_items_binding.dart:41–59` |
| Schema: version 57; the newest step; the two tables' frozen DDL | `lib/database/migrations/database_schema.dart:4`; `database_migrations.dart:291–295`, `:1382`, `:1398` |
| The rules validate the envelope, not the data map | `firestore.rules:386–394`, `:428–441` |
| The guide's autocomplete page | `lib/models/notes_guide_content.dart:730–772` |
| Ids a flow can target today | `lib/constants/semantics_ids.dart:276`, `:289–292` |
| The one flow that mentions the area | `tool/qa/flows/settings/05_hub_editor.txt` |
| Suites: controller 58 tests, CRDT 28, merge 3, item 8, lists page 3, editor page 6, service 28, matcher 13, trigger 25, bar 15; and the evaluation, 10 | `test/**/vocabular*`, `test/utils/vocabulary_matcher_evaluation_test.dart` |

**To retire** when S7 lands: the `Card` + `ListTile` rows of the lists page and the literal paddings of both pages; the `OutlineInputBorder` fields and the `SwitchListTile` of the editor page.

## 7. Slices

| # | Slice | Holds | Status |
| --- | --- | --- | --- |
| S1 | The matcher, in two commits | **a** the engine alone: §4.1 to its acceptance table, the benchmark, the evaluation's floors raised, the call sites kept compiling on the defaults. **b** its wiring: the three S1 options of §4.5 (keys, accessors, snapshot fields — no page yet), and the controller, facade and bar repairs of §4.1's last paragraph | |
| S2 | Grammar and scopes | §4.2, §4.3 | |
| S3 | Learning | §4.4; the order option | |
| S4 | Only by name | §4.6 (schema v58) | |
| S5 | Without the trigger | §4.7 | |
| S6 | The settings page | §4.8; the guide's page; the strings | |
| S7 | The list editor and the lists page | §4.9; the fixture and flows | |
| S8 | Device pass, reviews, docs | the area's suite on `emulator-5556`, then dark, `de`, 2.0; the design review; the feature record's addendum, the reference file, the skill's rule, the UI master's row | |

## 8. Definition of done

1. The evaluation suite holds §4.1's table and its learning replay; the benchmark holds its budget.
2. `@bp`, `@pr ben`, `@bnech`, `@sqaut` offer the term meant on a device; an unrelated word offers nothing.
3. A list written as text and the same list arranged in the List view save the same lines; switching views loses nothing but blanks and duplicates.
4. A term with keywords is reached by each keyword and inserted without them; a switched-off section's terms are offered nowhere; a list offered only by name appears for `{{its name}}` and `@name:` and not for a plain query.
5. Picking a term moves it up for the same query at once, and for the bare trigger; "As listed" restores the list's order; the reset forgets.
6. Every control of the List view and of the settings page is reachable one-handed at 360 wide with 48 dp targets; light and dark; en, de, ro; text scale 1.3 and 2.0 without a clipped label.
7. Leaving the editor dirty asks; a failed save says so and can be retried.
8. Nothing moves under the finger: the bar's height, the editor's line, the List view's rows while a term is added.
9. A database switch leaves no term and no use number of the closed database in the bar.
10. A backup written before v58 restores; a backup written after it restores on v58 with every list's "only by name" kept.
11. `untranslated.txt` is empty; nothing on §6's retire list is referenced.

## 9. Deferred

Nothing yet.
