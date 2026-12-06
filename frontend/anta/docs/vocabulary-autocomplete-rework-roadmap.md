# Vocabulary autocomplete rework — record (2026-12-05)

**Status: COMMITTED `ec45777f` (2026-12-06) — every slice, each review and each fix pass is on `main`, nothing pushed; §7's rows carry the hashes. The closing gate ran on that tree in one piece: analyze with the harness, the whole suite (20,543 passed, 19 skipped), the matcher's benchmark inside its budget, and the area's device suite, 8 of 8 on `emulator-5556` (§11.12). Waiting on the owner: his look on a phone — §11.12 ends with what the emulator cannot show — and D28, which is his to overrule. Written down and open: the four items of §9.**

Asked for by the owner on 2026-12-05: review the matching algorithm and bring it to the best one for the job, give more options to tune it ("like now we can tune the order and the category of each section"), use the best widgets, and add a GUI mode to configure the lists beside the text ("markdown") mode, both kept current, the person choosing which one to use; easy to use, reactive, performant. This record is the plan, the decisions and the spec. The feature's own record is `vocabulary-autocomplete-feature.md`; its facts are in `.claude/skills/markdown-engine/references/vocabulary-autocomplete.md`.

Contents: 1 How to run this · 2 Why · 3 Decisions · 4 The spec (4.1 matcher · 4.2 line grammar · 4.3 scopes · 4.4 learning · 4.5 options · 4.6 a list offered only by name · 4.7 suggesting without the trigger · 4.8 the settings page · 4.9 the list editor and the lists page) · 5 Behaviour · 6 Facts from the tree · 7 Slices · 8 Definition of done · 9 Deferred · 10 The designer's spec (10.0 the lead's rulings · 10.1 diagnosis · 10.2 the spec: A the list editor, C the settings page, B the lists page, strings, ids, constants · 10.3 what stays · 10.4 risks · 10.5 lettered decisions · 10.6 what to re-render) · 11 Reviews (11.1 S4a · 11.2 S1 · 11.3 S2 · 11.4 S7b as built · 11.5 S3 · 11.6 S7a as built · 11.7 S5 · 11.8 S7 · 11.9 S6 as built · 11.10 S6 · 11.11 the design review · 11.12 the device pass and the closing gate)

## 1. How to run this

The owner chose "all slices, back to back" (D4): each slice is built by one `implementer`, committed by the lead at its green gate, read afterwards by one `reviewer` on that commit, and the fixes are a commit of their own. The lead is a Fable session at `high`; it writes briefs that point at sections of this record and never re-reads what an agent read.

- **Skills per slice**: every implementer loads `markdown-engine` (its `references/vocabulary-autocomplete.md` whole — it is 33 lines), `flutter-principles` and `verify`; S4 adds `drift-migrations` and `anta-context` (sync and backup references by section); S6 and S7 add `ui-language`, `l10n` and `anta-context`; the device pass is a `qa-runner` on `qa-emulator`.
- **Read by section**: a slice reads its part of §4, the whole of §5 and its rows of §6 and §7. Nobody reads this file whole.
- **The gate** is `verify` §0 on the tree that gets committed: `dart analyze lib test`, the whole suite in the seven chunks of `verify` §3, `flutter gen-l10n` with an empty `untranslated.txt` when an ARB changed, §5's must-not-change list re-read against the diff. The evaluation suite (`test/utils/vocabulary_matcher_evaluation_test.dart`) is part of every engine slice's gate: its figures are quoted in the report, and a floor only ever moves up.
- **Commits**: on `main`, named paths, one plain line, by the lead after the implementer's report (`delegation`, "Commits"). The status line above carries the last committed slice and its hash.
- **Two lines at once** (from S2 on): the engine slices (S3, S5) and the settings page (S6) run in the main tree, the groundwork (F) and the list surfaces (S7) in a worktree under `%TEMP%`; a worktree slice reaches `main` as a patch the lead applies and commits by path. The lines share no file — every setting's key lands with the main line, every string with F — and each agent gates its own tree.
- **Visual slices** (S6, S7) are built from the `designer`'s spec in §10 — its part for the surface, under the rulings of §10.0 — and checked after the build by one `design-reviewer`, which is handed §10.2 and §10.6 and nothing of §10.5; the designer's lettered defaults stand without a further yes (D4).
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
| D22 | **The initials of a whole term rank right after prefix, before word starts** (amends D6; lead, after S1a's figures). | A complete abbreviation cannot be refined by typing more; a word start can. The person who types `be` for Back Extension has nothing left to type, while the one who wants Incline Bench Press types `n` and has it. Initials that leave words over (`bp` for Bench Press Close Grip) can still be extended and stay below word starts. Not taken: leaving all initials below word starts (measured: first pill 0.674, the term meant eighth for `be`); all initials above them. |
| D23 | **In Smart a near miss — one slip, scattered letters — is offered only when nothing starts with what was typed** (no candidate in classes 0–4). Loose always lists them last. | While a person types `benc`, "Bent-over Row" and "Paul Becker" are each one edit away and filled the bar behind the Bench terms; `legd` on the way to Legday offered Legpress. A slip is worth assuming when what was typed leads nowhere. Not taken: always listing near misses last (S1a's behaviour, now Loose); hiding them behind any match at all (an unrelated "inside" hit would then hide the term a slip meant). Cost, accepted: a wrong last letter that still starts another term (`squar` with "Square Stance Deadlift" in the list) shows only that term. |
| D24 | **A slip may also be the first two letters swapped** (amends D7, whose "the first letter right" otherwise stands). | Two thumbs alternate on a phone, and the first pair arrives out of order as often as any other (`ebnch`); every letter typed is still accounted for, and the check is one comparison. Not taken: any other edit on the first letter. |
| D25 | **Only a match that starts with what was typed hides the near misses — exact, prefix and the two word classes; the initials of a whole term hide nothing** (narrows D23; lead, after S1b's figures). | With whole initials counted in, three skeletons were lost on the evaluation: `psh` showed Protein Shake and hid Push-up, `cls` Client Site over Close-Grip Bench Press, `str` Ștefan Radu over Stair Climber. An abbreviation is one reading of three letters, not their start; both readings are offered. Not taken: D23 as first written with the suite's floor lowered for it — a floor only moves up. |
| D26 | **`byNameOnly` joined the wire without raising `syncSchemaVersion` (48).** | A raise pauses every build below it as outdated; what it would prevent here is D14's accepted case — a list offered everywhere again after an older build edits it, where nothing is lost and one tap restores it. The raises that were made (47, 48) each prevented a share ending unasked. Not taken: 49. The tree's precedent for a key added this way is `counter_values_binding.dart`. |
| D27 | **What was learned is written at once, over the database the pick was made on** (amends §4.4's first wording — two seconds after the last pick, and when the editor page is disposed; lead, before S3). | A pick is one tap, not a burst: there is nothing to coalesce, and a timer is one more thing to flush on pause, on dispose and at a database switch. Writing through the service's own database handle makes "never into the database that opens next" hold by construction. Not taken: the settings service's held-back write (its flush hooks exist, but it resolves the active database when it fires); a timer in the vocabulary service. |
| D28 | **The S4a review's sync finding is accepted with D14** (lead, after the review of `1b0ce983`): a device that pulled a list marked "only by name" while it was still on v57 keeps the mark off after it updates — a row at an equal stamp is never delivered again — and its next edit of that list pushes the mark off to every device; a v57 device that binds again may rewrite the cloud row at the same stamp without the field. | The same class as D14's own case: nothing is lost, the switch shows what the device holds, and one tap on it restores the mark everywhere. Not taken: an equal-stamp settle for the flag with a one-time re-read of the table (new machinery in the merge and the pull cursor, for a flag whose loss costs one tap); raising the wire (D26). It is the owner's to overrule: the final report lists it. |
| D29 | **Typographic spaces, dashes and quotes separate words as their plain twins do**: the no-break space and the general-punctuation block (U+2000–U+206F) are not word characters to the matcher (amends §4.1's word rule; lead, after the S1 review). `FuzzyRank`'s own rule is untouched (D19). | A term pasted from elsewhere, or typed on a keyboard that writes a no-break space or an en dash, read as one word: `pres` reached "Bench Press" only as letters inside. Not taken: Unicode's whole separator and punctuation classes (a table for characters no list of terms holds). |
| D30 | **A save never drops a line the list already held** (lead, after the S2 review): de-duplicating by what a line means applies to the lines typed since the list was opened; a line the list was stored with stays, even beside another that now means the same term or heading. Two lines that are equal once folded still collapse, as they always did. | S2 changed the key from the whole line to its text or label, so a list written by an older build — or pulled from a device still on one — could hold `Squat` beside `Squat ;; sq`, or `;; Legs` beside `;;Legs`, and lose the second at its next save with no edit made: a tombstone and a moved version for every line under it, on every device (§5, must not change 7). Not taken: only a clean-form check on Save (the first save after any edit would still delete lines nobody touched); merging the second line's tail into the first (it rewrites a stored line). |
| D31 | **On a heading, the semicolons that directly follow the opening marker belong to it**: `;;;; Chest ;;;;` and `;;; Chest` are the heading "Chest" (lead, after the S2 review). | People lengthen the marker to draw a rule. Read letter by letter, `;;;; Chest ;;;;` was a heading without a label carrying the flag "Chest", two such headings were one duplicate, and `;;;;OFF;;;;` switched its section off — D12's worry in another shape. Not taken: sparing only a doubled marker. |
| D32 | **Decoration around a name is not part of it**: a list or a section also answers to its name without what stands before its first letter or digit and after its last — `;; === Back ===` to `back`, a list "🏋️ Exercises" to `exer` and `{{exercise}}` (lead, with the same review). | A name is typed the way it reads, and nobody can type the emoji. Nothing shown changes. Not taken: matching the start of any word of a name (`@day:` for "Push Day" — wider than the prefix rule people were told). |
| D33 | **One term per list stands**: a term's text is de-duplicated across the whole list, whatever section it stands in (lead, after the S2 review asked whether a term may belong to two sections). | Sections were order before they were scopes, and one text is one suggestion. Not taken now: a term under "Legs" and again under "Full body" — it needs a candidate per place and a de-duplication in the matcher's result; §9 keeps it. |
| D34 | **A learned value far ahead of the day of a pick is a wrong clock's doing when few terms carry one** (lead, after the S3 review). At a pick, the terms whose `K` is more than fifteen half-lives (450 days) ahead of the pick's day are read as picked once, that day — when they are fewer than half of the learned terms. When half or more are that far ahead it is the day's clock that is behind, and nothing is touched. A pick's day is never below 1, and a stored `K` that is not above 0 is dropped. | One pick made while the clock was ten years ahead stood above a term picked a thousand times since, for years, and forgetting everything was the only way out; a restored value could carry `1e+300`. The lead of `K` over the day is `h · log2` of the decayed count, and p picks a day, every day, hold a count of about 43 · p: fifteen half-lives takes some 750 picks of one term a day, so nothing picked by hand is ever read as an artifact. Not taken: holding every `K` to the day of the pick plus a bound (the review's proposal — one pick under a clock that is *behind*, a phone before it finds the network, would flatten everything learned); ten half-lives (24 picks a day reach it — a trainer logging for clients would lose the most used term at every pick); correcting on read (the value would need a clock to be read). |
| D35 | **One pill per term: a term that two lists hold is offered once**, the better placed of the two staying (lead, after the S3 review). A scope that names one of the lists still reaches that list's own copy. | Two lists that both hold "Bench Press" put it on the bar twice — side by side before learning, apart since the remembered pick moves one copy to the front — and both pills write the same letters. Not taken: leaving out only the later copies of the remembered term (the review's proposal — the copies elsewhere on the bar stay); naming the list on each pill (a redesign of the bar). |

## 4. The spec

### 4.1 The matcher (S1)

`VocabularyMatcher.match` stays pure, synchronous and allocation-light: it runs on every keystroke of an open session.

**A candidate** is built once per publish by `VocabularyCandidate.of(...)`, which folds through `normalizeForSearch` and records where words start. Fields: `term` (shown and inserted), `foldedTerm`, `wordStarts`, `keywords` (each folded with its own word starts; empty for most), `vocabularyId`, `vocabularyName`, `vocabularySortOrder`, `itemSortOrder`, `sectionKey` (−1 before any heading) and `sectionLabel` (S2), `byNameOnly` (S4). A **word** is a maximal run of word characters of the folded text — `0-9`, `a-z`, or any code unit above `0x7F` but the no-break space and the general-punctuation block (D29); `FuzzyRank`'s rule but for that exception — so `push-up` is two words and so is `legs/quads`. With its word starts a candidate records, per term and per keyword, one integer of the letters its words start with (32 buckets): the classes that need a word starting with a given letter refuse a text that has none before they read it.

**A query** is prepared once per call: folded and trimmed (`Q`), its word tokens `q1…qn` by the same word rule, and `compact`, the tokens joined.

**Classes**, best first. `T` is the folded term.

| # | Class | Holds when | Example |
| --- | --- | --- | --- |
| 0 | exact | `T == Q` | `squat` → Squat |
| 1 | prefix | `T` starts with `Q` | `ben`, `bench p` → Bench Press |
| 2 | whole initials | one token of two letters or more that can be cut into pieces, each a non-empty start of the next word, from the first word to the last — every word of the term is used (D22) | `bp`, `benp`, `bpr` → Bench Press; `be` → Back Extension |
| 3 | words | every token starts a word, the words in the tokens' order (leftmost assignment); one token: any word | `pres` → Bench Press; `ben pr` → Incline Bench Press |
| 4 | words, any order | two tokens or more, each starting a different word, any order (longest token first, each taking the first free word it starts: the tokens' word sets are nested or disjoint, so this finds an assignment whenever one exists) | `pr ben` → Bench Press |
| 5 | initials | the same cut as class 2 from the first word on, at least two words used and at least one left over. Penalty = the term's words after the last one used, capped at 3 | `bp` → Bench Press Close Grip |
| 6 | loose initials | the same starting at a later word or skipping words; penalty = first word's index + words skipped | `bp` → Incline Bench Press |
| 7 | inside | `Q` occurs in `T`, not at a word start | `ench` → Bench Press |
| 8 | slip | `compact` has four letters or more and: one token within one edit of a stretch that starts at a word start and stays inside that word, the stretch one shorter, equal or one longer than the token; or several tokens assignable to different words where all start their word but one, which is three letters or more and within one edit of its word's start. In both, the first letter is right, or the first two are swapped and nothing else differs (D24). Penalty 0 when the slipped word is the term's first, else 1 | `bnech`, `sqaut`, `bnch`, `ebnch`, `bennch p` |
| 9 | scattered | the letters of `compact` occur in `T` in order. **Smart**: three letters or more, the first at a word start, and matching greedily from that word start spans at most `2 × letters + 2` code units. **Loose**: any ordered occurrence, its penalty the tightest span from any start. Penalty = span − letters, capped at 255 | `sqt` → Squat, `bnc` → Bench Press |

Classes 0, 1, 3 and 4 **start with what was typed**; 2 reads it as a whole abbreviation; 5–7 match it as typed, more loosely; 8 and 9 are the **near misses**. In the any-order and slip classes only a term's first 62 words can take a token (the assignment is one integer's bits); a slip is looked for in a query of at most four tokens — five words typed are not assumed to hold one; a query with no word character (`#`) can reach exact, prefix and inside only.

One edit is the optimal-string-alignment distance 1: one substitution, one insertion, one deletion, or one swap of two adjacent letters. It is checked in one pass with no allocation (walk to the first difference, then try the four continuations); a test compares it with a plain dynamic-programming distance over generated strings.

**Keywords.** Each keyword is classified like a term against its own text. The candidate's class is the better of its term's and its keywords'; at equal class a match on the term itself comes first.

**Modes** (`VocabularyMatching`): `starts` admits exact, prefix, words and words in any order (0, 1, 3, 4) — every token typed starts the term or one of its words, and nothing is read as an abbreviation; `smart` (the default) admits every class, the scattered one gated, and **keeps a near miss only when no candidate in scope started with what was typed — classes 0, 1, 3, 4** (D23, D25) — a term that is the query's whole initials and also has a word, or a keyword, that the query starts counts as started (`dodo` → Do Dodo); `loose` admits every class, scattered ungated, the near misses always listed last. `match` can be told one term to leave out before anything is classified (`exceptTerm`, compared exactly): the tag session passes the tag as typed, so that tag neither is offered nor hides a near miss (D18).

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

**Measured on S1a** (`4d7827b1`: nine classes, before D22–D24; seed 7; first pill / first three / offered): later word 0.587 / 0.880 / 1.000 · initials 0.674 / 0.902 / 1.000 · two word starts 0.989 / 1.000 / 1.000 · swapped 0.967 / 1.000 / 1.000 · without vowels 0.853 / 0.989 / 1.000 · one slip 0.849 / 0.910 / 0.910 (offered 0.895–0.921 on the other seeds) · letters 1.61 and 2.69, unchanged · a word that is no term: 0.152 offered something, 0.15 pills a word. The two initials bars were missed: for `be` the term meant, Back Extension, stood eighth behind every "… Bench …" and "… Beans" — D22 is the answer. The slips still lost swap the first two letters (`ebnch`) — D24 — or fall in a later word cut to one or two letters (`leg rp`), which stays out. Benchmark: 0.40–0.46 ms a query over 5,003 candidates (0.14 ms for `bp`), held under 1.5 ms, on the desktop test runner.

**Measured on S1b** (`e527a49a`: ten classes, D22–D25; seed 7): later word 0.576 / 0.880 / 1.000 (one case, `brow`, now reads as Barbell Row's initials) · initials 0.739 / 0.989 / 1.000 · two word starts 0.989 / 1.000 / 1.000 · swapped 0.967 / 1.000 / 1.000 · without vowels 0.853 / 0.989 / 1.000 · one slip 0.912 / 0.978 / 0.978 (offered 0.967–0.982 on the other seeds) · letters 1.61 and 2.69 · a word that is no term: 0.152 offered something, 0.15 pills a word. **The initials bar of 0.75 for the first pill is missed by one case and stands as measured**: of the 24 misses, 11 are a prefix that rightly comes first (`le`: Leg Press before Leg Extension) and 13 are two terms with the same initials, which the list's order settles and the learned order (S3) will. Benchmark: 0.38–0.47 ms a query (0.10 ms for `bp`), under 1.5 ms.

**Measured after the S1 review's fix pass** (`5951b035`; seed 7; the slip and two-word reaches no longer count a query that is a plain prefix of its term — 21 of 456 and 8 of 92 — and two reaches are new): later word 0.576 / 0.880 / 1.000 · initials 0.739 / 0.989 / 1.000 · the first two words' initials of a longer term (class 5) 0.591 / 0.773 / 0.955 · the last two words' initials (class 6) 0.455 / 0.864 / 1.000 · two word starts 0.988 / 1.000 / 1.000 · swapped 0.967 / 1.000 / 1.000 · without vowels 0.853 / 0.989 / 1.000 · one slip 0.913 / 0.977 / 0.977 (offered 0.965–0.982 on the other seeds) · a keyword's initials 0.848 / 1.000 / 1.000 · letters 1.614 and 2.693 · a word that is no term: 0.152 and 0.152. Every floor is now the measured figure rounded down to two decimals, every ceiling rounded up; none came down, and the matcher's changes moved no figure. **Benchmark**, now over 5,003 candidates with three keywords each, in the three modes, with a 64-letter word, a 64-character query of two tokens and a query that matches nothing: Starts 0.12–0.24 ms a query, Smart 0.24–0.97 ms, Loose 0.22–1.20 ms, every row under the 1.5 ms ceiling. On the tree before the pass the same benchmark read up to 2.0 ms in Smart and 4.9 ms for the long word: the refusals before the initials cut, the bounded gate and the four-token slip brought the long word to 0.67 ms, and two changes more brought the rest under the ceiling — the start-letter buckets above, and `contains` / `startsWith` as plain loops over code units (the String methods' pattern path was the largest single share of a keystroke).

**With it, in S1**: a placeholder whose text is longer than a trigger's run may be (64) opens no session — it was matched whole on every keystroke; a typed-over placeholder keeps what it named and resolves it again after every publish, so a section's key never outlives the publish it came from; the session is replaced only when what it shows changed (same range, same suggestions by identity, same scope names and flags → the instance is kept and nothing is notified); a session carries its folded query; list names are folded once per publish; `accept` adds the space only when the option says so (§4.5); the bar's strip returns to its start when the suggestions change, if S1 confirms it does not.

### 4.2 The line grammar (S2)

All of it lives in `VocabularyLine` (`lib/models/vocabulary_line.dart`): `parse` is the one reader, `format` the one writer. A `VocabularyItem` keeps the stored line untouched in `term` and its reading beside it, parsed once per item (an `Expando`: the item's constructor is `const`, which rules out a `late final`).

| Line | Means |
| --- | --- |
| `Bench Press` | a term |
| `Bench Press ;; bp, flat bench` | the term "Bench Press" with the keywords `bp` and `flat bench` |
| `;; Chest` | a heading: the lines under it, to the next heading, are its section |
| `;; Cardio ;; off` | a heading whose section is switched off |

- The split is the first `;;` that does not start the trimmed line. Left of it, trimmed, is the **text** — what is shown, inserted, counted and de-duplicated; right of it the **tail**: on a term line keywords, split at commas, trimmed, empties dropped, duplicates dropped folded; on a heading flags, split the same way, `off` in any case the only one known, the others kept in the line and ignored. A later `;;` inside a tail separates as a comma does; `off` on a term line is a keyword like any other; flags are compared in lower case, keywords folded.
- **A heading's opening run** (D31): every `;` that directly follows the opening marker belongs to it — `;;;; Chest ;;;;` and `;;; Chest` are the heading "Chest", `;;;;OFF;;;;` the heading "OFF", still on; `;;;;;;` is a heading without a label; `;; ;; off` (a space between) is the unnamed heading switched off, and the writer's form for it.
- A term's text cannot contain `;;`. That has been true of its start since v32.
- **Every line is a reading.** A `VocabularyLine` exists only as what `parse` returns: the two factories that build one from typed parts (`term`, `heading`) compose the line and read it back — a text that starts with the marker comes back as a heading, a marker inside the text starts the keywords there, a comma inside a keyword separates — and `switched(off:)` flips a heading's flag and keeps its others. So `parse(line.format()) == line` for every line, and no view can write a line that means something other than what it shows.
- **De-duplication** (`VocabularyService.parseTerms(raw, stored:)`) is by the folded text for terms and by the folded label for headings, each kind apart; among the lines typed since the list was opened the first wins, its tail with it. A line the list already held (`stored`: the lines the editor opened on) is never dropped for meaning what another line does, and a typed line that repeats one is dropped wherever it stands (D30). Two lines that are equal once folded collapse as they always did — what a merge can leave. One term per list, whatever its section (D33).
- A heading without a label is a section without a name: its lines belong to it and it can be switched off; no scope names it (§4.3).
- **A switched-off section's lines are not candidates** — not for a plain query, not by name. They stay in the list and in `termCount`.
- `Vocabulary.terms` stays the stored lines (it is what round-trips); `suggestibleItems` leaves out headings and the lines of switched-off sections; a `VocabularyItem` gives its line's `text` (a term's text, a heading's label), `keywords` and `isOff`.
- `formatTerms`: D21.
- The pills show the term's text, never a keyword.

### 4.3 Scopes (S2)

- The facade publishes, folded once: the lists' names, and every section as `(key, vocabularyId, label, foldedLabel)` — switched-off ones left out. A section's `key` is its place in that publish and holds until the next one: whoever keeps a scope across publishes — the typed-over placeholder — resolves it again (§11.2).
- **A trigger's scope token** resolves to every enabled list it names (folded prefix or the plural rule, as today) and every section it names by the same two rules. The scope is the union: a list and a section of one name are both in it. A token that names nothing still falls back to the raw run, as today.
- **`list/section`.** A token is read whole first, since a name may itself hold a slash (`Legs/Quads`); only one that names nothing whole is split at its first `/`, the list part resolved first and the section part inside those lists. An empty side names nothing on that side: `exercises/` is the list, `/legs` the section in any list.
- **A placeholder** resolves to a list by `byName` as today, else to the sections whose label matches by the same exact-or-plural rule — never a prefix; else its text is the query, as today. A list wins over a section of its name. `{{exercises/legs}}` names a section of one list (S5, `5d7f29b1`): the text is read whole first and split at its first `/` only when it names nothing whole; each side goes by the exact-or-plural rule, the section looked for only inside the list the first side names; an empty side names nothing, so `{{exercises/}}` and `{{/legs}}` stay queries.
- **The name a list or a section answers to** is its name as written, or bare — without what stands before its first letter or digit and after its last (D32); `byName`, which returns one list, tries every list as written before any bare. An empty name matches nothing, in the plural rule too: a heading without a label is no scope.
- **An empty section is still a scope**: a heading with no lines under it resolves and offers nothing. Not taken: falling back to the raw run — the name was understood, and reading it as a query would offer terms that have nothing to do with it.
- `VocabularyScope` replaces the `Set<String>` of ids: list ids and section keys, `contains(candidate)`. An empty scope still matches nothing.
- The bar's label names the scope when everything in it has one name — one list, one section, or a list and sections of the same name (the names are de-duplicated from S5 on); the "never comes and goes while typing" rule is unchanged.

### 4.4 Learning (S3)

- **What is kept**: per folded term text, one number `K`; and up to 300 pairs (folded query → folded term text), most recent last, one pair per query — picking another term for the same letters replaces it. `K` is the day (as a real number since the epoch) on which the term's decayed use would fall to one: with half-life `h` = 30 days, a pick on day `t` sets `K' = t + h · log2(2^((K − t)/h) + 1)`, and `K' = t` for a first pick. Two terms compare by `K` on any day, so nothing is recomputed while typing. At most 500 terms; the lowest `K` goes first.
- **Where**: `SettingsKeys.vocabularyLearning`, one JSON value `{"v":1,"terms":{…},"picks":[[q,t],…]}` in the database's user settings, read and written **over the database the service was opened on** through two static accessors on `SettingsService` (the shape of `shareHiddenCategoriesOf`); a pick is written at once, one write in flight at a time, the latest state winning (D27); a value that does not parse reads as empty. It is not part of `getEditorSettings`' keyed read; a backup carries it as it carries the other settings (the import already takes every key but the pairing and sync-space ones), and a restore reads it again after its commit.
- **Who**: `VocabularyService` loads it once, when it opens — never on a reload after a pull, which would read an older value over a pick still being written — and publishes it into the `Vocabularies` facade (`updateUsage`), which keeps the numbers in an array aligned with `candidates`; `VocabularyService.reset()` clears it with the rest, so the `DatabaseLifecycle` contract holds as it stands. A pick's write goes to the database the pick was made on, whatever is active by then; one that fails — the database closed under it at a switch — is dropped, and the next pick writes the whole value again.
- **When**: `VocabularySuggestionController.accept` reports (query, candidate) for a vocabulary session — never a tag — through a callback the editor page hands it (`VocabularyService.recordPick`); a controller built without one, as the settings page's try-it is, reports nothing. The clock is injected. A pick with no query — the bare trigger, a placeholder that names a list or a section — counts the term and remembers no pair. A placeholder that names nothing is its own query (§4.3), typed or not: what is picked for it is remembered for those letters, so the same template offers that term first the next time (§11.5 #6).
- **Reading it**: only when the order is "most used". "As listed" neither reorders nor promotes; picks are still recorded, so switching the order on has something to show. The remembered pick comes first whatever its class, a near miss included: the person has shown what those letters mean.
- **Reset** empties the value and the facade.
- The evaluation suite gains a replay: a person logging sessions from a skewed draw of the lists; letters to the first pill after N sessions against the same person with learning off; the floor is the measured gain.

**As built (`69408520`).** `VocabularyLearning` (`lib/models/vocabulary_learning.dart`) is the value and `VocabularyUsage` (`lib/models/vocabulary_usage.dart`) the view the matcher reads: `K` per candidate in a `Float64List` aligned with `Vocabularies.candidates` (0 for a term never picked) and the pick lookup, rebuilt by `Vocabularies.updateUsage` and by every `updateCache`; a view whose length is not the candidates' is read as nothing learned. The update is computed from the larger of `K` and `t` — `max(K, t) + h · log2(1 + 2^(−|K − t|/h))`, the same value — so a `K` far from the day neither overflows nor loses the smaller of the two. The term just picked is never the one evicted. A stored value is read part by part: a bad term or a bad pair costs only itself. In the matcher the higher `K` decides only between equal packed keys; the remembered pick is the first candidate of that folded text that is in scope and matches in a class the mode admits, is exempt from the buffer's cut and from Smart's trim, takes one of the bar's places, and counts toward Smart's "started" by its own class (a prefix pick hides near misses as any prefix would; a near-miss pick hides nothing). `accept` reports after the insert returns, so recording can never pass for typing. An instance of the service publishes to the facade and to `VocabularyService.hasLearned` only while it is the open one; one a switch replaced finishes its write over its own database. Forgetting deletes the row. A restore reloads the open instance after its commit (`reloadOpenLearning`).

**Measured** — the replay: one person, 60 sessions of 8 picks from a Zipf draw (exponent 1.1) over the suite's 114 terms, one day per session, each pick recorded with the prefix at which the term first stood among the first three pills; then the next 200 picks, against the same person with nothing learned. "Letters" counts from 0, the bare trigger included; an arrow reads nothing learned → most used.

| Seed | Learned (terms / pairs) | Letters to the first pill, nothing learned | Most used | Bare trigger: the first pill | The first three | On the bar (8) |
| --- | --- | --- | --- | --- | --- | --- |
| 7 | 85 / 65 | 2.745 | 1.495 | 0.005 → 0.285 | 0.100 → 0.435 | 0.125 → 0.620 |
| 1 | 86 / 70 | 2.360 | 1.535 | 0.000 → 0.205 | 0.010 → 0.380 | 0.060 → 0.580 |
| 2 | 79 / 59 | 2.505 | 1.760 | 0.010 → 0.220 | 0.035 → 0.405 | 0.055 → 0.580 |
| 3 | 86 / 67 | 2.550 | 1.580 | 0.005 → 0.275 | 0.005 → 0.435 | 0.015 → 0.605 |

The floors are these figures rounded: seed 7 whole; seeds 1 to 3 at least 0.74 letters gained and the bare trigger's first pill at least 0.20. The benchmark's row for Smart with a usage view, 5,003 candidates: medians of 232 to 1,010 µs against 237 to 1,013 µs without one, the bare trigger 14 µs; the ceiling stays 1,500 µs. The figures of §4.1 did not move.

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

All go through `SettingsService`; a stored value outside its set reads as the default, as `_decodeVocabularyTrigger` does — a boolean by the store's one rule for every boolean setting (anything but `true` is off). The four the typing path reads — matching, number of pills, space, order — and the while-typing switch join `_editorSettingsKeys` (the keyed read of `getEditorSettings`) and the `EditorSettings` snapshot the editor page already hands to `VocabularySuggestionController.configure`; the editor's mode and the learning value have accessors of their own.

### 4.6 A list offered only by name (S4)

- `vocabularies.by_name_only`, boolean, not null, default false; schema v58 with a migration step, the frozen DDL and the parity suite (`drift-migrations`).
- `Vocabulary.byNameOnly`; `VocabularyService.setByNameOnly(id, value)` and the create/update paths; the row is stamped like `setEnabled`.
- Sync: `byNameOnly` in the binding's data map, absent read as false; the codec suite extended. The rules validate the envelope only, so no deploy.
- Backup: `byNameOnly` beside `isEnabled` in an entry, absent — or anything but `true` — read as false, so the flag never costs a list its restore; no archive version bump.
- Either switch of a list the service no longer holds writes nothing: the upsert would take a tombstoned row for a new one and bring back, on every device, a list a pull had deleted under the page (S4a review).
- The matcher leaves a `byNameOnly` candidate out unless the scope names its list or its section (lands with S2, which brings the scope).

### 4.7 Suggesting without the trigger (S5)

- Off by default (`vocabularySuggestWhileTyping`). It is the controller's last resort: after the placeholder, the trigger, the tag and the anchor found nothing. Inside a typed-over placeholder's run it is not tried at all, whatever the placeholder's list found (§11.7 #2).
- **The word** is the run of word characters that ends at a collapsed caret, three letters or more, preceded by the line's start or a space or tab. Not on a fence line, not past `maxStyledLineLength`, not while composing — the guards every session has.
- **It opens only on typing**, by the tag session's rule and its code (`_typedInto`): never because the caret arrived, never on undo or redo, never on a write the page makes.
- **Offered**: candidates whose term or keyword the word starts (classes 0 and 1), in the §4.1 order, and the remembered pick for that word; lists offered only by name are out. Nothing fuzzy.
- **Accepting** replaces the word; **dismissing** holds for that word, as a vocabulary dismissal does today.

**As built (`5d7f29b1`).** The word is found with `VocabularyMatcher.isWordUnit` — the matcher's own word rule, on the text as written — and counted in code units, digits included (`100` is a word; only a term that starts "100" is offered). A word longer than `VocabularyTrigger.maxQueryLength` (64) opens nothing, which bounds the scan back from the caret; a word inside a placeholder's braces is the placeholder's. `_typedInto` takes a range — a tag's or a word's — and the word's state (`_wordLine`, `_wordStart`, `_wordTyped`) follows it as the tag's does. The matcher's restriction is one parameter, `prefixesOnly`: every candidate but the remembered pick is tested in the exact and prefix classes only; the remembered pick in every class the matching mode admits, and — as everywhere — only under the order "most used". The session is told apart by `isWord`, beside `isTag`; the bar reads neither and shows no label, since the session has no scope. A dismissed word stays dismissed as a trigger's query does — until a session opens elsewhere — and lets go besides once the word is erased back to its start: what is typed there next is another word. Accepting clears the word's state, so a completion written without the space (`Squat|`) does not reopen on the word it just wrote. Behind a trigger run that offers nothing (`@xyz squ`) the word session is not tried; behind a typed-over placeholder's anchor that offers nothing it was, until the review's fix pass (below). The benchmark's row for the restricted call, 5,003 candidates with a usage view: medians of 106 to 189 µs. Not verified: nothing was run on a device — whether a phone's keyboard commits its composition with the caret still at the word is the same open check as for tags (D1); no page-level test turns the switch under an open editor (the settings record's equality carries it).

**After the review's fix pass (`4a88213c`, §11.7).** A completion just written is not offered again: the controller keeps the accepted term's line, start and text, and while that term still stands there whole the word session opens nothing with the caret at its end — Backspace over the space it gained no longer reopens the bar on the terms that start with it. The mark goes when the text changes, when another session is shown, or at the next word typed on another line. While a typed-over placeholder's anchor is live — the caret inside its run — the word session is not tried: the slot belongs to its list. An accepted term gains no space before punctuation that closes onto it (`, . ; : ! ? ) ] } " ' …`), in every term session; a tag keeps its own rule. A caret the keyboard moves out of the word while it composes drops the "typed" latch, and the tag's likewise. A dismissal is for the kind of session dismissed, and for a word while the word at that place still starts with the three units it had; another word there is offered. The bar's label compares names bare (D32). And a term two lists hold is one pill (D35): the better placed stays, the remembered pick stands for its term, a scope naming one list still reaches that list's copy. Measured after it: every benchmark row under the ceiling as before (Smart 237 to 1,008 µs, the restricted call 102 to 166 µs); the restricted calls cost 0.20 of Smart's on the same data, which the benchmark now holds under 0.6.

### 4.8 The settings page (S6)

Structure, in the settings kit (`SettingsSectionList`, `settingsChoiceRow`), a page of its own under `SettingsAppBar`: the switch; the trigger; suggest while typing; matching (three choices); order (two); number of pills (four); a space after inserting; forget what was learned (disabled while nothing is); the lists, with their count; and a **try-it** field whose pills are the real bar over the real trigger rule and the real matcher with the options as they stand: a tap on a pill completes the text in that field and nowhere else, and teaches the learned order nothing. The Markdown settings' fold keeps the switch and one entry that opens the page. Exact rows, copy, keys and ids: §10.2 C, under the rulings of §10.0. As built (`35d8d073`): §11.9; its review: §11.10.

### 4.9 The list editor and the lists page (S7)

Structure:

- **One draft** (`VocabularyDraftController`, a `ChangeNotifier` under `lib/controllers/`): name, switch, only-by-name, and the lines as typed values (a term with its keywords, a heading with its flag), each with a local key for the reorder; dirty against the list it opened on. A line nobody edited keeps the text it was stored with — only an edited line is written in the canonical form (`text ;; keyword, keyword`) — so opening a list in either view and saving it writes nothing (§5, must not change 7).
- **Text view**: today's one-line-per-entry field, with headings, tails and switched-off sections drawn apart from terms by a `TextEditingController` that overrides `buildTextSpan` (the three ink tiers of `MarkdownConstants`), and the term count behind a listenable so a keystroke rebuilds one `Text`.
- **List view**: sections as groups — heading row (label, count, a menu: rename, switch off or on, move up, move down, delete the heading or the section) and term rows (drag handle, text, keywords as a caption; a tap edits the text and the keywords), an add-term affordance per section that keeps the keyboard up for the next term, and add-section. Dragging a term across a heading moves it into that section.
- **Switching views** carries the draft across (D16); the view is remembered.
- **Leaving** asks through `AppDialogs.confirmDiscard` when dirty — back, system back, the bar's leading button; **a save that fails** says so through `CustomSnackbar.showError` and re-enables Save.
- **The lists page** moves to the browser's content rows with `ReorderHandle`, a row's caption carrying its counts and its state (off, only by name), its actions in a menu of `FormMenuChoiceItem`s.
- A QA fixture and flows for the area (`tool/qa/fixtures/vocabulary.json`, `tool/qa/flows/vocabulary/`), and `SemanticsIds` for every control a flow touches.

Exact anatomy, tokens, copy and states: §10.2 A for the editor and B for the lists page, under the rulings of §10.0.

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
8. In Smart, near misses are listed only when nothing starts with what was typed (D23); the old matcher always appended its scattered tier.
9. An accepted term gains no space before punctuation that closes onto it: `did squ, then` completes to `did Squat, then` (§11.7 #3).
10. A term two lists hold is offered once (D35).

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

**To retire** when S7 lands: the `Card` + `ListTile` rows of the lists page and the literal paddings of both pages; the `OutlineInputBorder` fields and the `SwitchListTile` of the editor page. **Retired**: the lists page's with S7b (`44b427ee`), the editor page's with S7a (`cc03a313`). Checked by grep at the close (`ec45777f`): neither page holds a `Card`, a `ListTile`, an `OutlineInputBorder` or a `SwitchListTile`, and every padding reads `RowMetrics` or `FormMetrics` (a zero aside); the one `AppSpacing` value left is the lists page's `fabClearance`, which the UI language keeps. The settings page's `SwitchListTile` and `ListTile` rows are the settings kit's own.

## 7. Slices

| # | Slice | Holds | Status |
| --- | --- | --- | --- |
| S1 | The matcher, in two commits | **a** the engine alone: §4.1 to its acceptance table, the benchmark, the evaluation's floors raised, the call sites kept compiling on the defaults. **b** the refinements D22–D24, and its wiring: the three S1 options of §4.5 (keys, accessors, snapshot fields — no page yet), and the controller, facade and bar repairs of §4.1's last paragraph | a `4d7827b1` (gate: 20,053 passed, 19 skipped) · b `e527a49a` (gate: 20,084 passed, 19 skipped, with S4a in the tree; then the lead's D25 edit, re-run on the eleven suites that read the matcher: 420 passed) · review §11.2, its fix pass `5951b035` (gate: 20,169 passed, 19 skipped) · figures under §4.1's acceptance table |
| S2 | Grammar and scopes | §4.2, §4.3; S4b | `1efae414` (gate: 20,134 passed, 19 skipped) · review §11.3, its fix pass `89b38cac` (gate in its worktree, before the S1 fix pass: 20,188 passed, 19 skipped; merged onto it with no conflict, then analyze and the eleven suites that read the grammar, the facade or the term parser: 1,003 passed, 1 skipped) |
| S3 | Learning | §4.4; the order option | `69408520` (gate: 20,305 passed, 19 skipped — the first whole run over the S2 fix pass and S7b together) · figures and what was built under §4.4 · review §11.5 · fix pass A `2f9f3a82` (gate in its worktree, on `69408520`: 20,321 passed, 19 skipped; then on `30994c06` there: analyze, and the six suites that read the service, the model or the bar's controller, 232 passed) · B — D35, one pill per term — `4a88213c`, in S5's fix pass |
| S4 | Only by name | **a** the column, its migration (v58), the model, the service, sync and the backup — built beside S1b in a worktree. **b** the facade's flag and the matcher's filter (§4.6's last bullet) — with S2, which brings the scope they read | a `1b0ce983` (gated with S1b) · review §11.1, fixes `244df8b8` · b with S2 |
| S5 | Without the trigger | §4.7; a placeholder's `list/section` (§4.3); the label and the controller tests the S2 review asked for (§11.3) | `5d7f29b1` (gate: 20,330 passed, 19 skipped) · as built under §4.7 · review §11.7, its fix pass `4a88213c` (gate in its worktree, on `f9fec035`: 20,351 passed, 19 skipped; rehearsed there over S6's edits to the controller: analyze, the controller's suites, 402 passed; then on `main` over S6, with the S7 fix pass: the whole suite, 20,507 passed, 19 skipped) |
| F | The surfaces' groundwork | every string of §10.2 (c) in the three ARBs, the ids of (d), the constants of (e), `FormEntryRow` and `FormPickerRow.labelWeight` — built first and in a worktree, so that S6 and S7 read them and touch no file they share. The keys of (c)'s "Retired" line go in S8, when nothing reads them | `1bbbd1de` (gate in its worktree: 20,094 passed, 19 skipped; on `main`: analyze, the form rows suite and the flow lint) · the list editor's view setting, which S7a reads, is `91d0f086` |
| S6 | The settings page | §4.8; the guide's page | `35d8d073` (gate on `main`, over the S3 fix pass and S7a: 20,450 passed, 19 skipped) · as built §11.9 · review §11.10, its fix pass `fdca8aa8` (in its worktree: analyze, and the page's, the Markdown page's, the navigation contract's, the kit's guidelines, the guide's and the examples' suites, 454 passed; then on `main`, beside the design review's fix pass: the whole suite, 20,536 passed, 19 skipped) |
| S7 | The list editor and the lists page, in two runs | **a** the editor: `VocabularyDraftController`, the two views, the composer, the term sheet (§4.9, §10.2 A). **b** the lists page (§10.2 B); the fixture and flows. Built in a worktree beside S3, S5 and S6, which run in the main tree: the two lines share no file. **b runs first**: the editor is built on the grammar, and waits for the S2 review's fix pass (§11.3) | b `44b427ee` (gate in its worktree: 20,169 passed, 19 skipped; then merged onto `89b38cac` with the lead's two edits of §11.4: analyze with the harness, `test/pages` and `test/qa`, 1,097 passed) · as built §11.4 · a `cc03a313` (gate in its worktree, on `44b427ee`: 20,316 passed, 19 skipped; then on `4dfe07c3` there: analyze with the harness, and the draft's, the page's, the sheet's, the clearance and the `test/qa` suites with the suggestion controller's, 1,345 passed; on `main` over the S3 fix pass: analyze with the harness, and the draft's, the two pages', the sheet's, the clearance and the `test/qa` suites, 1,193 passed) · as built §11.6 · review §11.8, its fix pass `53e0edfb` (in its worktree, on `cc03a313`: analyze, and the page's, the draft's, the sheet's, the lists page's, the clearance and the form rows suites, 430 passed, `test/qa` 1,022 passed; then on `main` over S6, with the S5 fix pass: the whole suite, 20,507 passed, 19 skipped) |
| S8 | Device pass, reviews, docs | the area's suite on `emulator-5556`, then dark, `de`, 2.0; the design review; the feature record's addendum, the reference file, the skill's rule, the UI master's row | the design review §11.11, its fix pass `7e311980` (in its worktree: analyze, and the editor page's, the lists page's, the term sheet's, the form rows, the clearance, `test/l10n` and `test/qa` suites, 1,426 passed; then on `main`, beside the S6 fix pass: the whole suite, 20,536 passed, 19 skipped) · the strings of §10.2 (c)'s "Retired" line and `vocabularyNameHint` `bdb4ed2a` (gate on `main`, with the harness's Enter, its suite and the repaired flows in the tree: the whole suite, 20,541 passed, 19 skipped) · the device pass §11.12 — the harness's Enter, two flows repaired and two more `8fb74118`; the term sheet's title at large text `ec45777f` (after each: analyze with the harness and the suites the edit reaches — the flow lint, the agent's Enter, the term sheet's, the editor page's, the clearance, 193 passed) · the closing gate on `ec45777f`: analyze with the harness, the whole suite in one piece, 20,543 passed, 19 skipped |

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

**Held at the close (2026-12-06, `ec45777f`).** 1 by the evaluation suite in every whole run and by the benchmark run for the close (worst median 1,010 µs over 5,003 candidates — Smart, a slip — against its 1,500 µs ceiling). 2 on the device by `07_matcher_reach` (§11.12), beside the evaluation. 3, 4, 5, 7, 9 and 10 by the suites: the draft controller's and the editor page's (one draft under both views; leaving dirty asks, a failed save says so and enables Save again), the matcher's, the service's — which publishes the facade — and the suggestion controller's (keywords, a switched-off section, only by name), the learning model's, the service's and the controller's (a pick, the bare trigger, "As listed", Forget, a database switch), the service's backup group and the migration's (v58). 6 and 8 by the design review's renders and measurements (§11.11) and by the device walk in dark at 2.0, German and Romanian (§11.12) — their keyboard half only against faked insets, because the fleet guest never raises a keyboard. 11 by `bdb4ed2a`, `flutter gen-l10n` with `untranslated.txt` at `{}`, and a grep at the close of `lib`, `test`, `tool` and `test_driver` for the eight retired keys and of the two pages for §6's list.

## 9. Deferred

- **A term in several sections of one list** (S2 review, D33). Today the second "Squat" of a list is a duplicate wherever it stands, so `@full body:` cannot offer a term that "Legs" already holds. It needs: `VocabularyService.parseTerms` de-duplicating inside a section instead of across the list; `Vocabularies.updateCache` publishing a candidate per place; the List view's "already in the list" caption judged per section (§10.2 A). The matcher's part is done: since D35 (`4a88213c`) a term is one pill however many candidates carry it, and only the candidates inside a scope are compared, so a section's scope would reach its own copy.
- **A typed line that repeats a term is dropped without a word in the Text view.** `Squat ;; sq` typed under a stored `Squat` is gone at the next save (first wins); the List view's composer says so, the Text view does not. Intended: the Text view draws such a line in the switched-off ink as it is typed, with the count's line saying how many will not be kept — or the save adds the new tail's keywords to the line that stays.
- **A tag completed at the line's end, then Backspace, opens the bar again on the longer tags** (noticed in the S5 fix pass). A completed term is held by its own mark now (§4.7); a tag's "just accepted" mark is dropped by `_leaveTag` as soon as the caret stands past the space the completion added, so Backspace over that space reads the tag as typed again and offers the tags that continue it — `#leg` completed, then `#legs` and `#legday` in the bar. Left alone because §5 #4 holds the tag session's rules as they are. Intended: the tag's mark is held as the term's is — while the tag stands whole where it was written (`lib/controllers/vocabulary_suggestion_controller.dart`: `_leaveTag`, `_clearAccepted`, beside `_holdsAcceptedTerm`), with the tag session's accept tests extended.
- **A typed-over placeholder's anchor outlives an edit that replaces its whole line** (S6 review, an observation in the try-it field). `x {{exercises}}` with the caret inside, then the field's text set to `x #le` in one edit, still offered `Leg Press`, and `Squ` after it offered `Squat` with "Suggest without the trigger" off: the anchor is a line and an offset, and the edit kept both. A person reaches it by a paste over the selection or a keyboard's whole-line replacement; the field's ✕ and a caret that leaves the run clear it. It is §5 #3's rule meeting an edit it was not written for. Intended: an edit that removes the anchor's own start, or replaces more than the run, clears the anchor (`_anchorSession`), pinned in the controller's suite for the note editor and the try-it alike.

## 10. The designer's spec (2026-12-05)

Written by the `designer` agent from real-font renders of the three surfaces as they are (14) and of this proposal built from the real primitives (20), at 360 × 780, light and dark, text scale 1.0, 1.3 and German at 2.0. Under D4 its lettered defaults (10.5) stand, as amended by 10.0. The renders, their measurements, the scratch test that drew them and the one mock are not in the repository: on the Windows machine they are in `build/session-2026-12-05/vocab-design/` (the names below — `cur_*` the surface as it is, `p_*` the proposal — are files of its `renders` folder). What follows 10.0 is the designer's text, unchanged.

### 10.0 The lead's rulings

1. **The trigger's choices are `VocabularyTrigger.availableTriggers`** as they stand (`@ : ; \ ~`); the characters in the settings render are placeholders.
2. **The entry to the lists stays enabled while the switch is off** (row 9 of C): a person prepares the lists before switching the suggestions on. Rows 2–8 and the try-it field are disabled in place, as specified.
3. **A line the composer reads as a heading adds that section** after the one being added to and moves the composer to it — what the same line does in the Text view — unless a section of that name exists, which shows the `vocabularySectionExists` line in the caption slot (decision H). Amended by §11.11 #2: the composer shows `vocabularyTermExists` for it, the line a term that exists gets; `vocabularySectionExists` is the two name dialogs' warning.
4. **Reordering without a drag** inside a section is the Text view, and the screen reader's move up and move down; between sections it is the term sheet's Section row (decision F). No further control is added for it.
5. **A stored term longer than the sheet's 120 is shown whole and saved whole**; the cap only stops further typing (decision G).
6. **A key on the retire list goes only when a grep shows no other reader** — the notes guide's page among them.
7. **Menus are the popup route of `FormMenuChoiceItem`s** the UI language names; where the spec says `showFormMenu` or `FormMenuItem`, read the primitives of `form_menu_item.dart` as they are.

### 10.1 Diagnosis

**Editor, current** (`cur_editor_light_en_1.0`, `cur_editor_dark_de_2.0`, `cur_editor_terms_kbd`)
- **Off the UI language.** It uses outlined Material fields on `surface`: no groups, no `pageGround`, no row primitives. The bar title is about 22 dp, not `AppBarMetrics` 17/500.
- **Helper paragraphs under fields** ("A placeholder with this name suggests o…", "Turn off to keep the list…"), which the rule "a label that needs explaining is the wrong label" forbids. At de 2.0 the switch's helper alone takes four lines.
- **de 2.0 breaks.** "Speichern" overflows its 40 dp FilledButton (the glyphs are cut) and the title ellipsizes to "Liste …". The terms box shrinks to 4 visible lines, and its first line is clipped by the field's top edge.
- **Hierarchy is flat.** Headings, terms and keyword tails are one ink at one weight (`;; Chest` reads like a term). The term count is `labelMedium` beside a `titleSmall` label, two roles for one line.
- **Things move.** The details fold and unfold (`AnimatedSize`) when the terms field gains focus, which shifts the field under the finger (`cur_editor_terms_kbd`).
- **States never drawn.** There is no leave guard, and a failed save leaves Save dead (record §2).

**Lists page, current** (`cur_lists_light_en_1.0`, `cur_lists_dark_de_2.0`)
- **Off the language.** `Card` (in `surfaceContainer`, nearly invisible on the light ground) + `ListTile` + `CircleAvatar` are not the browser's rows.
- **Delete is one tap away.** An `error`-coloured delete button sits on every row.
- **Reorder is invisible.** It works only by a long press that nothing announces.
- **The caption is thin.** It carries the count only, with no off or by-name state, and the row's state is carried by a switch alone.

**Autocomplete fold, current** (`markdown_settings_page.dart:1247-1392`, read but not rendered)
- **Hand-rolled chrome.** It has its own 26 px icon, a 17/600 title and a `Transform.scale(0.8)` switch, which shrinks the switch's touch target.
- **Old-style controls.** An `OutlinedButton` "Edit lists", and descriptions at `onSurface` 0.6 alpha instead of a colour role.
- **No room.** Eight options and a try-it field do not fit a fold (D17).

### 10.2 Spec

#### A. The list editor (`vocabulary_editor_page.dart`)

**Widget inventory.**

| Element | Primitive |
| --- | --- |
| Page | `Scaffold(backgroundColor: pageGround)`, `resizeToAvoidBottomInset` true as today, so the page does no viewInsets arithmetic (the reference doc's rule stands) |
| Bar | `SettingsAppBar` with Save as a `FilledButton` action |
| Body | `CustomScrollView` |
| Details | `FormRowGroup` holding `FormTitleRow`, `FormSwitchRow` ×2 and a labelled `FormChipRow` |
| Count | `FormSectionLabel(trailing:)` |
| List view rows | one `SliverReorderableList` of `FormRowShell`s: heading = `FormPickerRow` + `FormTrailingButton` ⋮; term = `FormPickerRow(handle: FormDragHandle)`; add = `FormActionRow` |
| Add section | `FormRowGroup` + `FormActionRow` |
| Composer | `FormRowShell` + **`FormEntryRow` (the one new primitive)** |
| Text view | the description cell's shape: `FormRowGroup` + `FormIndentedRow` + a collapsed multi-line `TextField` over a `TextEditingController` whose `buildTextSpan` draws the ink tiers |
| Menus | `showFormMenu` + `FormMenuItem` |
| Prompts | `AppDialogs.textInput`, `AppDialogs.confirm`, `AppDialogs.confirmDiscard` |
| Errors | `CustomSnackbar.showError` |
| Term editor | sub-sheet on the sheet chrome: `FormSheetHandle`, `FormSheetHeader` + `FormHeaderTextButton`, `FormTitleRow`, `FormEntryRow`, `FormMenuRow`, `FormActionRow(destructive)` |

**One primitive extended (not new):** `FormPickerRow` gains `labelWeight:` (default `w400`), passed through to `FormLabelValue.labelWeight`, which already exists. The heading row needs it. `form_rows_test` must be extended in the same slice.

**The new primitive, `FormEntryRow`** (`lib/widgets/form_rows/entry_row.dart`, exported by `form_rows.dart`)
- What it is: the add row's typing twin. `[glyph] one-line collapsed field [trailing slot]`, at least `FormMetrics.rowMinHeight` (48).
- Insets: group inset 16 (`RowMetrics.groupInset`), then the glyph `FormGlyph` (22), then `FormMetrics.gap` (14). Divider indent is `dividerIndentGlyph` (52).
- Field: style `FormLabelValue.labelStyle(onSurface)` (15/20), `contentPadding: FormMetrics.searchFieldPadding` so the whole row is the field's target; hint in `onSurfaceVariant`.
- Trailing: `trailingButton:` (a `FormTrailingButton`, optional). Its 48 dp slot is always reserved, so the field never changes width. Without a trailing button the row ends at `FormMetrics.rowEndPadding`.
- Keyboard: `textInputAction`, `onSubmitted`, and `keepFocusOnSubmit: true` (an empty `onEditingComplete`, so Enter does not drop the keyboard).
- Semantics: `identifier` sits on the field node. As in `FormSearchRow`, the hint becomes the node's label while the field holds text.
- Users: the composer, the term sheet's keywords row, and the try-it field (C).

**Layout and elements, top to bottom.** "1.0 / 1.3 / de 2.0" are the measured heights at those three cells (`measure.txt`). ±1 dp.

| Element | Current | Proposed |
| --- | --- | --- |
| Bar | `UnifiedAppBar.settings`, ~22 dp title | `SettingsAppBar(title: createVocabulary / editVocabulary, identifier: vocabularyEditorTitle)`, 48 dp, 17/500 |
| Save | `FilledButton` in an 8/8 padding; clipped at de 2.0 | Stock `FilledButton` in `Center` + `Padding(end: FormMetrics.headerActionInset)`.<br>Label clamped by `MediaQuery.withClampedTextScaling(maxScaleFactor: AppBarMetrics.actionMaxTextScale)` (new, 1.3).<br>Measured width 79 / 81 / 123 dp; "Speichern" whole, the title ellipsizes "Liste bearb…" (accepted).<br>Enabled while the trimmed name is non-empty and not saving. |
| Scroll body | `Column` + expanding field | `CustomScrollView`.<br>First sliver padding: `RowMetrics.groupInset` sides, `FormMetrics.bodyTop` (8) top.<br>End of the scroll: §"Switching views" below. |
| Name | outlined `TextField`, helper and counter | `FormTitleRow`, measured 56 / 57 / 75.<br>`leading: FormGlyph(Icons.format_list_bulleted_rounded)`, `hint: vocabularyName`.<br>`maxLength: kVocabularyNameMaxLength` (40, today's literal); `counterFrom: kVocabularyNameCounterFrom` (30).<br>`autofocus` only for a new list; `TextCapitalization.sentences`.<br>The helper line is dropped. |
| Use for suggestions | `SwitchListTile` + description | `FormSwitchRow(glyph: Icons.auto_awesome_outlined, label: vocabularyEnabled)`, 48 / 48 / 132 (3 lines in German at 2.0). |
| Only by name | — | `FormSwitchRow(glyph: Icons.alternate_email_rounded, label: vocabularyByNameOnly)`.<br>`onChanged: null` (38 %, in place, value kept) while Use for suggestions is off. |
| View switch | — | `FormChipRow(glyph: Icons.view_agenda_outlined, label: vocabularyEditAs, chips: [FormChip List, FormChip Text])`, 48 / 48 / 100 (the chips drop under the label at de 2.0).<br>The last row of the details group, so it sits at the same offset in both views.<br>Selected chip `secondaryContainer`; the other outlined. |
| Count | `labelMedium` beside a `titleSmall` "Terms" | `FormSectionLabel(text: vocabularyTerms, trailing: '$termCount')`.<br>`termCount` = terms only (headings out), the de-duplicated count.<br>In the Text view it sits behind a `ValueListenableBuilder<int>`, so a keystroke rebuilds one `Text`. |

**List view.** One `SliverReorderableList` (lazy: 5 of 309 term rows built at 360×780 with 300 terms) over a flat list of entries:
- **Unheaded group:** the terms before any heading, then an add row. It is shown only while such terms exist or the list has no heading at all.
- **One group per heading:** heading row (`first`), its terms, then an add row (`last`, with `trailingGap`).
- **Undraggable rows:** headings and add rows carry no drag listener.

| Row | Spec |
| --- | --- |
| Heading | `FormPickerRow(glyph: Icons.segment_rounded, label: label, labelWeight: w500, value: '$count', showChevron: false, onTap: rename, trailingButton: FormTrailingButton(Icons.more_vert_rounded, tooltip: vocabularySectionActions))`.<br>Height 48 (+1 hairline) / 48 / 52.<br>Value: the count in tabular `onSurfaceVariant`.<br>**Off:** `labelColor` and glyph colour = `onSurface.withValues(alpha: FormMetrics.switchedOffTextAlpha)` (new, 0.72); value = `vocabularyOff` ("Off"). |
| Term, no keywords | `FormPickerRow(handle: FormDragHandle(index, label: vocabularyReorderTerm(text), identifier), label: text, showChevron: false, onTap: openTermSheet)`, inside `ReorderableDelayedDragStartListener` (a long press anywhere lifts the row).<br>48 / 48 / 52.<br>**A long term wraps and never ellipsizes:** 52 at two lines (1.0), 132 at de 2.0. |
| Term with keywords | The same row plus `caption: keywords.join(', ')`, `captionMaxLines: FormMetrics.termCaptionMaxLines` (new, 2), and `checkRowShape: true` (the 62 dp two-line shape). Measured 62 / 69 / 96.<br>Keywords sit in `onSurfaceVariant`.<br>**Off section:** the label takes `switchedOffTextAlpha` via `labelColor`; the caption stays `onSurfaceVariant`; **the handle stays full** (`outline`, still a control, the categories rule). |
| Add term | `FormActionRow(glyph: Icons.add_rounded, label: vocabularyAddTerm)`, 48 / 48 / 52, `primary`. Opens the composer for its section. |
| Add section | Its own `FormRowGroup(trailingGap: false)` after the list. `FormActionRow(glyph: Icons.playlist_add_rounded, label: vocabularyAddSection)`.<br>Opens `AppDialogs.textInput`: `title: vocabularyNewSection`, `hint: vocabularySectionName`, `allowEmpty: false`, `warningFor`: `vocabularySectionExists` when the folded label already exists.<br>On save it appends `;; label`, scrolls the new group into view and opens the composer on it. |
| Drag proxy | `proxyDecorator` = `reorderDragProxy` over `ClipRRect(reorderProxyRadius)`, the palette's `_liftedRow`. `onReorderStart` drops focus and closes the composer (committing any pending text first). |
| Drop rule | The flat index maps to the nearest heading above:<br>• between an add row and the next heading: the end of the section above<br>• right after a heading: that section's start<br>• above the first heading: unheaded (the group appears)<br>Section counts update; the moved row is never reflowed elsewhere. |
| Heading menu (⋮) | `showFormMenu(menuWidth: FormMetrics.menuWidth)` with, in order:<br>• Rename `edit_rounded`<br>• Switch off / Switch on (`toggle_off_outlined` / `toggle_on_outlined`)<br>• Move up `arrow_upward_rounded`, disabled for the first section<br>• Move down `arrow_downward_rounded`, disabled for the last<br>• Delete heading only `layers_clear_outlined`: its terms join the section above, or go unheaded; no confirmation<br>• Delete section and terms `delete_outline_rounded`, `color: error`: confirmed through `AppDialogs.confirm(isDestructive: true, content: vocabularyDeleteSectionConfirm)`<br>Move up/down moves the whole section past its neighbour. |
| Rename | `AppDialogs.textInput(selectAll: true, allowEmpty: false, warningFor: duplicate)`. Keeps an `;; off` flag. |

**Composer (adding terms with the keyboard up).**
- **Where it sits:** a strip under the scroll view, inside the resized body.
  - Ground `pageGround`, top hairline `rowDivider` (1 px).
  - Padding `RowMetrics.groupInset` sides and `FormMetrics.bodyTop` (8) top and bottom, plus `MediaQuery.paddingOf(context).bottom`. Under a resizing Scaffold that totals max(viewInsets.bottom, viewPadding.bottom).
  - Inside: `FormRowShell(first, last, trailingGap: false)` holding the `FormEntryRow`.
  - Measured 424–472 with the 300 dp keyboard top at 480, at both 1.0 and de 2.0.
- **Field:** `FormEntryRow(glyph: add_rounded, hint: vocabularyAddTermTo(section) or vocabularyNewTerm when unheaded, textInputAction: next, keepFocusOnSubmit, trailing: FormTrailingButton(check_rounded, tooltip: vocabularyDone))`.
- **Enter with text:** parses the line by the grammar (so `x ;; kw` works for someone who knows it), appends it at the section's end, clears the field and keeps focus. Then `Scrollable.ensureVisible(newRow, alignment: 1.0, duration: Duration.zero)`, so the new row sits right above the dock. **The dock never moves; the list jumps without animation.**
- **Enter on blank, or ✓:** closes the composer and drops the keyboard.
- **A duplicate (folded):** not added. The field keeps the text, and the row shows a `FormCaption(error: true)` line `vocabularyTermExists` in a `FormCaptionSlot` that is always present, so the dock's height is constant.
- **Pending text** counts toward dirty. It is committed before a view switch, before the term sheet opens, and on drag start.

**Text view.**
- **Cell:** a `FormRowGroup(trailingGap: false)` holding a `FormIndentedRow(dividerIndent: plain)` around `Padding(FormMetrics.descriptionCellPadding = 13)`.
- **Field:** a collapsed `TextField`, `maxLines: null`, `minLines: FormMetrics.textCellMinLines` (new, 8).
  - Style `descriptionFontSize` 15 / `descriptionLineHeight` 22, `onSurface`.
  - `keyboardType: multiline`, `TextCapitalization.sentences`, `hint: vocabularyTermsHint`.
  - The whole cell is the tap target; identifier `vocabularyEditorText`.
- **Ink tiers** (`buildTextSpan`, one line at a time):
  - a term: `onSurface`, w400
  - every `;;`: `onSurface` × `MarkdownConstants.syntaxMarkerAlpha` (0.64)
  - a heading's label: `onSurface` w500 (weight, not size)
  - a keyword tail and a heading flag (`off`): × `hintTextAlpha` (0.72)
  - every line of a switched-off section: × 0.72
- **Contrast on `rowGroup`:** 0.72 is about 6.3:1 light and 7:1 dark; 0.64 is about 4.9:1 light and 5.8:1 dark.
- **Blank line** before each heading but the first (D21, from `formatTerms`).
- **Caret:** the Scaffold resizes, so the scroll view keeps the caret visible.

**Switching views (the switch must not move).**
- **Normalise:** to Text = `formatTerms(draft)`; to List = `parseTerms(text)` then normalise (D16). The choice is persisted in `SettingsKeys.vocabularyEditorMode`.
- **Hold the offset.** The scroll view ends in two slivers:
  - `SliverFillRemaining(hasScrollBody: false)`, carrying the bottom padding `FormMetrics.bodyBottom` (24) + `MediaQuery.paddingOf(context).bottom`;
  - then a `SizedBox(height: _heldOffset)`, where `_heldOffset` = the scroll offset captured at the switch, reset to 0 when the offset next reaches 0.
- **Why it works:** the content is always at least a viewport plus the held offset, so the position never clamps and the chip row keeps its screen y.

**Term sheet (tap a term).**
- **Shape:** a sub-sheet, content-tall under the `sheetHeightFactor` clamp, not autofocused, drops focus first.
  - `FormSheetHeader`: ✕ (`cancel`), title `vocabularyEditTerm`, trailing `FormHeaderTextButton(vocabularyDone)`, disabled in place while the term is blank or duplicates another term (folded).
  - It joins `sheet_bottom_clearance_test` and is wrapped in `FormSheetSemanticsRefresh`, because it opens a menu that can change its rows.
- **Group 1:** `FormTitleRow(leading: FormGlyph(Icons.short_text_rounded), hint: vocabularyTermHint, maxLength: kVocabularyTermMaxLength (120), counterFrom: 100, warning: vocabularyTermExists on duplicate)`.
- **Group 2:**
  - `FormEntryRow(glyph: Icons.key_rounded, hint: vocabularyKeywordsHint)`, comma-separated, trimmed, empties and folded duplicates dropped.
  - `FormMenuRow<int>(glyph: Icons.segment_rounded, label: vocabularySectionLabel, value: the section's label or vocabularyNoSection, items: vocabularyNoSection + every heading, menuWidth: FormMetrics.menuWidth)`. Choosing a section moves the term to its end. This is the reorder path that needs no drag.
- **Group 3:** `FormActionRow(destructive, glyph: delete_outline_rounded, label: vocabularyDeleteTerm)`. No confirmation: it edits the draft, and the page's leave guard still protects it.
- **Returns:** Done returns `TermEdit(text, keywords, sectionKey)` or `TermEdit.deleted`; cancel, the barrier and back return `null`.

**Page behaviour.**
- **Leave guard:** `PopScope(canPop: !dirty)` + `AppDialogs.confirmDiscard` on back, system back and the bar's arrow. Dirty means name, switches, normalised lines or composer text differ from what the page opened on.
- **Failed save:** `CustomSnackbar.showError(vocabularySaveFailed)`, Save re-enabled, the page stays.
- **The draft:** `VocabularyDraftController` (record §4.9). The page holds no `parseTerms` call in `build`.
- **Screen-reader reorder path:** term rows carry `customSemanticsActions` `vocabularyMoveUp` / `vocabularyMoveDown`, the `_CategoryRow` shape.

**States** (each pinned by a render):

| State | How it reads |
| --- | --- |
| New, empty list | Title `createVocabulary`, name autofocused, Save disabled, `TERMS 0`, the unheaded group = Add term alone, then Add section (`p_empty_light_en_1.0`) |
| Empty section | Its heading row + Add term, value `0` |
| Switched-off section | Heading and term labels at 0.72, value "Off", handles full, keywords in `onSurfaceVariant` (`p_list_*`) |
| Term with / without keywords | 62 / 48 dp at 1.0 |
| Long term | Wraps |
| Drag across a heading | The drop rule above |
| 300 terms | Lazy |
| Keyboard up while adding | The composer (`p_composer_*`) |
| de 2.0 | Every label whole; the switch rows wrap to 2–3 lines; the chips stack under "Bearbeiten als" (`p_list_dark_de_2.0`) |

#### C. The Autocomplete settings page (new, `lib/pages/autocomplete_settings_page.dart`)

**Inventory.** `Scaffold(pageGround)` with `SettingsAppBar(title: vocabularySection "Autocomplete", identifier: autocompleteSettingsTitle)`. The body is a `Column`: `Expanded(SettingsSectionList(query: SettingsQuery.empty))`, then the try-it dock. Rows are `SettingsEntry` builders: `SwitchListTile` with `secondary: Icon(color: primary)` as the kit's pages do, `settingsChoiceRow`, and `ListTile` for actions. **No descriptions on any row.**

| # | Section / row | Control | Copy (key) | Values (choice labels) | id |
| --- | --- | --- | --- | --- | --- |
| — | SUGGESTIONS | header | `vocabularySectionSuggestions` | | |
| 1 | Suggest terms | `SwitchListTile`, `auto_awesome_outlined` | `vocabularySuggestTerms` | on/off | `autocomplete-enabled` |
| 2 | Trigger character | `settingsChoiceRow` | `vocabularyTriggerLabel` (reused) | `@ # / \ +` (`VocabularyTrigger.availableTriggers`) | `autocomplete-trigger` (+ `identifiers:` per segment `autocomplete-trigger-<n>`) |
| 3 | Suggest without @ | `SwitchListTile`, `short_text_rounded` | `vocabularySuggestWithoutTrigger(trigger)` (the live trigger) | default off | `autocomplete-without-trigger` |
| 4 | Suggestions shown | `settingsChoiceRow` | `vocabularyShownCount` | 4 · 6 · 8 · 12 (digits, not l10n) | `autocomplete-count` |
| 5 | Space after a term | `SwitchListTile`, `space_bar_rounded` | `vocabularySpaceAfter` | default on | `autocomplete-space` |
| — | RANKING | header | `vocabularySectionRanking` | | |
| 6 | Matching | `settingsChoiceRow` | `vocabularyMatching` | Word starts · Smart · Loose | `autocomplete-matching` |
| 7 | Order | `settingsChoiceRow` | `vocabularyOrder` | As listed · Most used | `autocomplete-order` |
| 8 | Forget most used | `ListTile`, `history_toggle_off_rounded`. `enabled: false` (38 %, in place) while nothing is learned. Tap → `AppDialogs.confirm(isDestructive: true)` | `vocabularyForgetUsage`, `vocabularyForgetUsageConfirm` | | `autocomplete-forget` |
| — | LISTS | header | `vocabularySectionLists` | | |
| 9 | Word lists | `ListTile`, `format_list_bulleted_rounded`, trailing the count (`onSurfaceVariant`, tabular) + `FormChevron`, opens `VocabulariesPage` | `vocabularies` (reused) | count of lists | `autocomplete-lists` |

- **While row 1 is off:** rows 2–9 are disabled in place (`enabled:`), the try-it field is disabled, and the bar slot stays empty.
- **German at 2.0** (`p_auto_dark_de_2.0`): rows 6 and 7 stack vertically through `settingsChoiceRow`'s word measure; 2 and 4 stay horizontal. The section header is "Rangfolge", not "Reihenfolge", because "Reihenfolge" collided with row 7's de label.

**The try-it dock.** It sits outside the list, at the bottom of the resizing Scaffold's body, so with the keyboard up it is directly on the keyboard and the options scroll above it. A person types, scrolls, flips an option and watches the pills change, never losing either.
- **Frame:** a `Container(decoration: AppTheme.editorBarDecoration(cs))` (surface + top hairline, the editor's bar).
- **Field:** `FormEntryRow(glyph: Icons.keyboard_outlined, hint: vocabularyTryHint(trigger), trailing: FormTrailingButton(close_rounded, tooltip: vocabularyTryClear))`. The ✕ shows only while there is text; its slot is always reserved. Identifier `autocomplete-try-field`.
- **Bar slot:** under the field, `SizedBox(height: MarkdownBar.rowHeight + 2 × MarkdownBarMetrics.verticalPadding)` (54), always reserved. It holds the real `VocabularySuggestionBar(showBackground: false)` while a session is open.
- **Bottom:** `MediaQuery.paddingOf(context).bottom`.
- **Measured:** 103 dp with the keyboard up (377–480), 127 with it down (24 of it the nav padding), 147 at de 2.0. The bar clamps its own text scale; the field does not.
- **Behaviour:**
  - The field is one line run through the real trigger, placeholder and while-typing rules and the real matcher, with the options as they stand. An option change re-runs the session at once.
  - **A pill tap writes the term into the try-it field as the editor would** (trailing space by the option) and **records no use**.
  - ✕ on the bar dismisses, as in the editor.
  - Vocabulary only; tags are not tried here.

**The Markdown settings fold** (lines 1247–1392) keeps only:
- the master switch, labelled `vocabularySuggestTerms`;
- one entry `OutlinedButton.icon` → `TextButton`… no: a `ListTile`-like row `vocabularyOptions` ("Autocomplete options" + chevron) opening the page.

The trigger row and "Edit lists" leave the fold. Its hand-rolled header stays as the fold page's own chrome: it is not the kit, and the drive-by rule applies.

#### B. The lists page (`vocabularies_page.dart`)

**Inventory.**
- **Page:** `Scaffold(pageGround)`, `SettingsAppBar(vocabularies, identifier: vocabulariesTitle)`, a `CustomScrollView` with `SliverReorderableList`.
- **Rows:** `ContentRowShell(position, dividerIndent: RowMetrics.reorderGlyphTextInset)`. It is the `_CategoryRow` anatomy without the avatar.
- **Add:** a plain FAB, `FloatingActionButton(heroTag: null, tooltip: createVocabulary, child: Icon(add_rounded))`, identifier `vocabulariesAdd` (kept), with a `SliverPadding(bottom: AppSpacing.fabClearance)`.

| Element | Spec |
| --- | --- |
| Row | 62 dp minimum (63 with the hairline, measured), `RowMetrics.twoLinePadding`.<br>`Padding(left: RowMetrics.reorderHandleLead)`, then `ReorderHandle(index, label: vocabularyReorderList(name))` wrapped in a tap-swallowing `GestureDetector`, then the glyph `Icon(format_list_bulleted_rounded, size: RowMetrics.glyphSize, color: onSurfaceVariant)`, then `RowMetrics.gap`, then the name over the caption, then `FormTrailingButton(more_vert_rounded, tooltip: vocabularyListActions)`.<br>Long press anywhere lifts the row. Tap opens the editor. |
| Name | 15/400 `onSurface` on the 20 px line (`_RowTexts`' style). |
| Caption | 13 on an 18 px line, `onSurfaceVariant`, **wraps unclamped**: at de 2.0 my two-line clamp cut "Nur über den Nam…" (`p_lists_dark_de_2.0`). The categories caption is unclamped too.<br>Parts joined with " · ": `vocabularyTermCount(n)`, then `vocabularySectionCount(k)` when k > 0, then `vocabularyOff` when the list is off, then `vocabularyByNameOnly` when it is only by name. |
| Off row | Only the glyph dims (`FormMetrics.disabledOpacity`); the text stays full (the categories rule). |
| ⋮ menu | `showFormMenu`:<br>• Edit `edit_rounded`<br>• Switch off / Switch on<br>• Only by name, a `checked:` item<br>• Move up / Move down, disabled at the ends<br>• Delete list, `color: error`, through the existing `AppDialogs.confirm` with `deleteVocabularyConfirm` |
| Semantics | One node: name, then caption, then the handle's name. `customSemanticsActions`: move up and move down. The ⋮ is a sibling node. |
| Empty state | Centred column, `RowMetrics.emptyStatePadding`.<br>A 48 dp glyph (`emptyStateGlyphSize`, `onSurfaceVariant`), then 16, then the `titleMedium` title `vocabulariesEmptyTitle`, then 8, then `bodyMedium` `onSurfaceVariant` `vocabulariesEmpty` (reused).<br>The FAB stays (`p_lists_empty_light_en_1.0`). |

The 16 and 8 dp gaps in the empty state need names: `RowMetrics.emptyStateTitleGap` (16) and `RowMetrics.emptyStateLineGap` (8), unless the folder browser already has names for them, in which case reuse those.

#### (c) l10n — new keys (en / de / ro)

| Key | en | de | ro |
| --- | --- | --- | --- |
| vocabularyByNameOnly | Only by name | Nur über den Namen | Doar după nume |
| vocabularyEditAs | Edit as | Bearbeiten als | Editează ca |
| vocabularyViewList | List | Liste | Listă |
| vocabularyViewText | Text | Text | Text |
| vocabularyAddTerm | Add term | Begriff hinzufügen | Adaugă termen |
| vocabularyAddTermTo(section) | Add to {section} | Zu {section} hinzufügen | Adaugă la {section} |
| vocabularyNewTerm | New term | Neuer Begriff | Termen nou |
| vocabularyTermExists | Already in the list | Schon in der Liste | Există deja în listă |
| vocabularyAddSection | Add section | Abschnitt hinzufügen | Adaugă secțiune |
| vocabularyNewSection | New section | Neuer Abschnitt | Secțiune nouă |
| vocabularySectionName | Section name | Abschnittsname | Numele secțiunii |
| vocabularySectionExists | A section with this name exists | Ein Abschnitt mit diesem Namen existiert | Există o secțiune cu acest nume |
| vocabularyRenameSection | Rename section | Abschnitt umbenennen | Redenumește secțiunea |
| vocabularySectionActions | Section actions | Abschnittsaktionen | Acțiuni pentru secțiune |
| vocabularyListActions | List actions | Listenaktionen | Acțiuni pentru listă |
| vocabularyOff | Off | Aus | Oprită |
| vocabularySwitchOff | Switch off | Ausschalten | Dezactivează |
| vocabularySwitchOn | Switch on | Einschalten | Activează |
| vocabularyMoveUp | Move up | Nach oben | Mută mai sus |
| vocabularyMoveDown | Move down | Nach unten | Mută mai jos |
| vocabularyDeleteHeading | Delete heading only | Nur Überschrift löschen | Șterge doar titlul |
| vocabularyDeleteSection | Delete section and terms | Abschnitt und Begriffe löschen | Șterge secțiunea și termenii |
| vocabularyDeleteSectionConfirm(name, count) | `{count, plural, =1{Delete "{name}" and its term?} other{Delete "{name}" and its {count} terms?}}` | `{count, plural, =1{„{name}“ und seinen Begriff löschen?} other{„{name}“ und seine {count} Begriffe löschen?}}` | `{count, plural, =1{Ștergi „{name}” și termenul său?} few{Ștergi „{name}” și cei {count} termeni ai săi?} other{Ștergi „{name}” și cei {count} de termeni ai săi?}}` |
| vocabularyEditTerm | Edit term | Begriff bearbeiten | Editează termenul |
| vocabularyTermHint | Term | Begriff | Termen |
| vocabularyKeywordsHint | Keywords | Suchwörter | Cuvinte-cheie |
| vocabularySectionLabel | Section | Abschnitt | Secțiune |
| vocabularyNoSection | None | Keiner | Niciuna |
| vocabularyDeleteTerm | Delete term | Begriff löschen | Șterge termenul |
| vocabularyDone | Done | Fertig | Gata |
| vocabularyReorderTerm(term) | Reorder {term} | {term} verschieben | Mută {term} |
| vocabularyReorderList(name) | Reorder {name} | {name} verschieben | Mută {name} |
| vocabularySectionCount(count) | `{count, plural, =1{1 section} other{{count} sections}}` | `{count, plural, =1{1 Abschnitt} other{{count} Abschnitte}}` | `{count, plural, =1{1 secțiune} few{{count} secțiuni} other{{count} de secțiuni}}` |
| vocabularySaveFailed | Couldn't save the list | Liste konnte nicht gespeichert werden | Lista nu a putut fi salvată |
| vocabulariesEmptyTitle | No word lists | Keine Wortlisten | Nicio listă de cuvinte |
| vocabularySuggestTerms | Suggest terms | Begriffe vorschlagen | Sugerează termeni |
| vocabularySuggestWithoutTrigger(trigger) | Suggest without {trigger} | Ohne {trigger} vorschlagen | Sugerează fără {trigger} |
| vocabularyShownCount | Suggestions shown | Angezeigte Vorschläge | Sugestii afișate |
| vocabularySpaceAfter | Space after a term | Leerzeichen danach | Spațiu după termen |
| vocabularyMatching | Matching | Abgleich | Potrivire |
| vocabularyMatchingStarts | Word starts | Wortanfänge | Început de cuvânt |
| vocabularyMatchingSmart | Smart | Intelligent | Inteligent |
| vocabularyMatchingLoose | Loose | Locker | Larg |
| vocabularyOrder | Order | Reihenfolge | Ordine |
| vocabularyOrderListed | As listed | Wie gelistet | Ca în listă |
| vocabularyOrderMostUsed | Most used | Meistgenutzt | Cele mai folosite |
| vocabularyForgetUsage | Forget most used | Meistgenutzte vergessen | Uită cele mai folosite |
| vocabularyForgetUsageConfirm | Forget which terms you pick most? The order goes back to your lists. | Vergessen, welche Begriffe du am meisten wählst? Die Reihenfolge folgt wieder deinen Listen. | Uiți ce termeni alegi cel mai des? Ordinea revine la cea din liste. |
| vocabularySectionSuggestions | Suggestions | Vorschläge | Sugestii |
| vocabularySectionRanking | Ranking | Rangfolge | Clasament |
| vocabularySectionLists | Lists | Listen | Liste |
| vocabularyTryHint(trigger) | Try it: type {trigger} and a few letters | Ausprobieren: {trigger} und ein paar Buchstaben | Încearcă: {trigger} și câteva litere |
| vocabularyTryClear | Clear | Leeren | Golește |
| vocabularyOptions | Autocomplete options | Optionen der Autovervollständigung | Opțiuni de completare automată |

- **Reused:** `vocabularySection`, `vocabularyTriggerLabel`, `vocabularies`, `createVocabulary`, `editVocabulary`, `vocabularyName`, `vocabularyEnabled`, `vocabularyTerms`, `vocabularyTermsHint`, `vocabularyTermCount`, `deleteVocabulary`, `deleteVocabularyConfirm`, `vocabularyDeleted`, `vocabulariesEmpty`, `vocabularySuggestionsDismiss`.
- **Retired:** `vocabularySuggestionsLabel`, `vocabularySuggestionsDesc`, `vocabularyTriggerDesc`, `vocabularyNameHelper`, `vocabularyEnabledDesc`, `vocabularyDetails`, `manageVocabularies`. Done in `bdb4ed2a`, with `vocabularyNameHint` (§11.6): the eight are out of the three ARBs, and nothing in `lib`, `test`, `tool` or `test_driver` names one.
- **Not reused, on purpose:** the generic `moveUp` / `moveDown` keys are title case ("Move Up"), and every existing "Done" or "Off" key is scoped to another surface.

#### (d) SemanticsIds (kebab-case; existing ones kept, none renamed)

- **Editor:**
  - `vocabulary-editor-title`, `-name`, `-enabled`, `-by-name`, `-view-list`, `-view-text`, `-save`, `-text`
  - `vocabularySection(n)` = `vocabulary-section-$n` (n = position among headings), `vocabularySectionMenu(n)`, `vocabularySectionAdd(n)`; `vocabulary-add-term` (the unheaded group's add row)
  - `vocabularyTerm(i)`, `vocabularyTermHandle(i)` (i = position among the list's lines)
  - `vocabulary-add-section`, `vocabulary-composer-field`, `vocabulary-composer-done`
  - section menu items `vocabulary-section-rename`, `-toggle`, `-up`, `-down`, `-delete-heading`, `-delete-all`
  - term sheet `vocabulary-term-text`, `-keywords`, `-section`, `-delete`, `-done`, `-cancel`
- **Settings page:** `autocomplete-settings-title`, `autocomplete-enabled`, `autocomplete-trigger`, `autocomplete-without-trigger`, `autocomplete-count`, `autocomplete-space`, `autocomplete-matching`, `autocomplete-order`, `autocomplete-forget`, `autocomplete-lists`, `autocomplete-try-field`; `markdown-autocomplete-options` (the fold's entry).
- **Lists page:**
  - kept: `vocabulariesList`, `vocabularyRow(id)`, `vocabulariesAdd`
  - new: `vocabularies-title`, `vocabularyRowMenu(id)`, `vocabularyHandle(id)`, and menu items `vocabulary-menu-edit`, `-toggle`, `-by-name`, `-up`, `-down`, `-delete`
  - `vocabularyEnabled(id)` loses its switch: its flows must move to `vocabulary-menu-toggle` in the same slice.
- **As built** (appended 2026-12-05): `vocabularyHandle(id)` was not kept — B makes the row one node that carries the handle's name, so the handle has no node for an id and a flow moves a list through the ⋮ (§11.4). An id is kept only where a node carries it: S7a applies the same rule to `vocabularyTermHandle(i)`. The term sheet's Section menu gains `vocabulary-term-section-none` and `vocabularyTermSectionChoice(n)` (n as `vocabularySection(n)` counts) with S7a: a flow could reach its choices only by their labels.

#### (e) Constants

**New:**
- `FormMetrics.switchedOffTextAlpha = 0.72`: why not `switchedOffOpacity`: 0.5 measures about 3.3:1 on light `rowGroup`, under AA for an operable row.
- `FormMetrics.termCaptionMaxLines = 2`
- `FormMetrics.textCellMinLines = 8`
- `AppBarMetrics.actionMaxTextScale = 1.3` (a text action in a 48 dp bar)
- `kVocabularyNameMaxLength = 40` and `kVocabularyNameCounterFrom = 30` (today's literal 40), and `kVocabularyTermMaxLength = 120`, all in `lib/constants/` beside `kSavedListNameMaxLength`
- `RowMetrics.emptyStateTitleGap = 16` and `RowMetrics.emptyStateLineGap = 8`, unless an existing pair is found

**Reused:** `bodyTop`, `bodyBottom`, `descriptionCellPadding` / `FontSize` / `LineHeight`, `searchFieldPadding`, `menuWidth`, `headerActionInset`, `disabledOpacity`, `dragHandleSlot`, `RowMetrics.*` (group, reorder, two-line), `MarkdownBar.rowHeight`, `MarkdownBarMetrics.verticalPadding`, `MarkdownConstants.hintTextAlpha` / `syntaxMarkerAlpha`.

### 10.3 What stays, and why

- **The page shape.** A page, not a sheet; the Scaffold resizes for the keyboard (reference doc).
- **Save.** A stock `FilledButton` in the bar.
- **Data paths.** The diff save and `snapshot: initial.terms`; `parseTerms` / `formatTerms` as the one normaliser (D16).
- **Defaults.** The name's 40 cap; a new list autofocuses the name.
- **Ids.** The lists page's ids. The delete confirmation copy.
- **The bar.** `VocabularySuggestionBar`'s metrics, used unchanged in try-it.
- **The kit.** Untouched: C only fills it.

### 10.4 Risks

- **Height budgets (measured).**
  - The details group is 200 dp at 1.0 and about 360 at de 2.0, scrolled away above the terms. This is the cost of having no fold.
  - The composer leaves 480 − 72 − 65 ≈ 343 dp of list above the keyboard at 1.0.
  - The try-it dock takes 103–147 dp; with the keyboard up about 280 dp of options stay visible at 1.0.
- **Text scale.** `FormChipRow` stacks its chips at 2.0 (100 dp). The switch rows reach 132 dp in German. Nothing clips. Save is clamped at 1.3 and the bar title ellipsizes at 2.0 (accepted).
- **Text view at 300 lines.** It is one paragraph, not lazy. Per-keystroke `buildTextSpan` and layout over about 6,600 dp of text are untested on a device; the List view is lazy.
- **Dark.** The off tiers measure about 7:1. The try-it dock in dark is `surface` on `surface`, separated by the hairline only (`p_auto_dark_en_1.0`).
- **Semantics.** The heading row is two nodes (row = rename, ⋮ = menu). The off state is spoken through the value "Off". The drag handle's label is required, never a `Tooltip`.
- **Keyboard and device-only behaviour.** The `ensureVisible` jump after each Enter and Android's IME keeping focus on `TextInputAction.next` need a device: **ask for `qa screenshot`** of the composer after 3 adds, and of the try-it with the IME up.
- **Switching views.** The held-offset spacer leaves blank ground below short content until the user scrolls to the top. That is intended.

### 10.5 Lettered decisions taken by default (each reversible; the recommended one is the one taken)

- **A. The view switch is a labelled chip row "Edit as [List] [Text]"**, the last row of the details group, held in place by the offset rule. Not taken: an app-bar toggle icon (unlabelled, and it reads as state and action at once); a pinned strip (costs 48 dp under the keyboard).
- **B. Adding docks a composer above the keyboard; Enter appends and keeps it up.** Not taken: an inline field at the section's end, which slides 48 dp per term unless the scroll is corrected a frame late.
- **C. A heading is the first row of its section's group:** glyph, label at weight 500, count, ⋮; a tap renames. Not taken: a `FormSectionLabel` above the group (it is not a target); a switch on each heading; dragging a heading (sections move only through the menu).
- **D. A switched-off section reads at `onSurface` × 0.72 with the value "Off"; its handles stay full.** Not taken: `switchedOffOpacity` 0.5 (3.3:1); hiding the off section's terms.
- **E. A long term wraps and keywords clamp at two lines.** Not taken: ellipsizing the term (a person must read what will be inserted).
- **F. Terms are edited in a sub-sheet; the no-drag reorder path is its Section row plus screen-reader Move up/down.** Not taken: Move up/down rows in the sheet (a longer sheet for a rare need); a ⋮ on every one of 300 rows.
- **G. The term field is capped at 120 characters** (`FormTitleRow` needs a cap; nothing stored is truncated). Not taken: no cap, which would mean a plain field instead of the title row.
- **H. The composer accepts the line grammar** (`x ;; kw` gives a term with keywords). Not taken: escaping `;;` in the List view.
- **I. The term sheet is unguarded; Delete term asks nothing.** The page's leave guard protects the draft. Not taken: a form sheet with `confirmDiscard`.
- **J. The try-it is a dock at the bottom of the Autocomplete page** (the editor's own arrangement: text, then the bar, then the keyboard). Not taken: a try-it section at the top of the list, which scrolls away while options are changed.
- **K. A try-it pill tap writes the term into the try-it field as the editor would and records no use.** Not taken: inert pills (the space option could not be seen); learning from try-it picks (playing would reorder the real pills).
- **L. Sections and copy.** SUGGESTIONS (switch, trigger, without-@, shown, space), RANKING (matching, order, forget), LISTS. Matching is "Word starts / Smart / Loose", order "As listed / Most used", and the without-trigger switch reads "Suggest without {trigger}". No descriptions. Not taken: one flat section; the names "Exact / Fuzzy".
- **M. Forget most used is enabled while anything is learned, whatever the order.** Not taken: disabling it under "As listed" (picks are still recorded there, §4.4).
- **N. The lists page uses the categories row:** handle, glyph, name over caption, ⋮, with the on/off and only-by-name actions in the menu and the state in the caption; a plain FAB. Not taken: keeping a per-row switch; the extended FAB.
- **O. `FormEntryRow` is the one new primitive.** Not taken: generalising `FormSearchRow` (its search action and clear-button semantics are its contract). One existing primitive is extended: `FormPickerRow.labelWeight`.

### 10.6 Renders, measurements, and what the design-reviewer should re-render

**Current:** `cur_editor_{light,dark}_{en_1.0,en_1.3,de_2.0}.png`, `cur_editor_new_kbd.png`, `cur_editor_terms_kbd.png`, `cur_lists_{light,dark}_{en_1.0,en_1.3,de_2.0}.png`.

**Proposal:** `p_list_{light,dark}_{en_1.0,en_1.3,de_2.0}.png`, `p_text_{light,dark}_en_1.0.png`, `p_empty_light_en_1.0.png`, `p_composer_light_{en_1.0,de_2.0}.png`, `p_many_light_en_1.0.png`, `p_auto_{light,dark}_en_1.0.png`, `p_auto_kbd_light_en_1.0.png`, `p_auto_dark_de_2.0.png`, `p_lists_{light,dark}_en_1.0.png`, `p_lists_dark_de_2.0.png`, `p_lists_empty_light_en_1.0.png`.

All of them, plus `measure.txt`, are in the renders folder named at the top.

**Measurements** (1.0 / 1.3 / de 2.0, ±1 dp):

| Element | Height |
| --- | --- |
| Title row | 56 / 57 / 75 |
| First switch row | 48 / 48 / 132 |
| Chip row | 48 / 48 / 100 |
| Heading | 48 (+1 hairline) / 48 / 52 |
| Term | 48 / 48 / 52 |
| Term + keywords | 62 / 69 / 96 |
| Two-line term | 52 / 64 / 132 |
| Add row | 48 / 48 / 52 |
| Save width | 79 / 81 / 123 |

- **Composer:** 424–472 against a keyboard top at 480 (en 1.0), the row 404–472 at de 2.0.
- **300 terms:** 5 term rows built.
- **Try-it dock:** 127 idle, 103 with the keyboard up, 147 at de 2.0.
- **Lists row:** 63, and 133 at de 2.0, where the caption was clamped; the spec unclamps it.

**Re-render after the build** (light and dark; en 1.0, 1.3, de 2.0; 360×780):
1. The editor's List view: stored list with an unheaded term, two sections and a switched-off section; new and empty.
2. The composer with `viewInsets` 300, after three Enters (the dock still at 424–472, the last term right above it).
3. The Text view with the tiers, and a switch from List to Text while scrolled about 120 dp: the chip row's y must not change.
4. A drag in progress across a heading (golden mid-drag).
5. The term sheet with keywords, its Section menu open, and the sheet's clearance with the keyboard up.
6. The heading ⋮ menu (with `withRobotoMenuLabels`), the Delete section confirmation, and the leave-guard dialog.
7. The Autocomplete page with the master switch off (everything at 38 %, in place); the try-it with pills, keyboard up, at the "Suggestions shown" 4 vs 12 cells.
8. The lists page: an off list, a by-name list, the empty state, de 2.0 with the caption wrapping to three lines.

**Device (`qa screenshot`):** the composer's focus kept across Enter on the IME, the try-it with the real keyboard, and the Text view at 300 lines while typing.

## 11. Reviews

One `reviewer` per slice read the commit in a worktree of its own, without this session's reasoning. Every finding is here with what was done about it.

### 11.1 S4a — the only-by-name column (`1b0ce983`)

Sound as built: the step and the chain, both directions of the wire, the service, the backup, the generated code. `test/database` whole and the four sync and service suites were green in the reviewer's tree. The fixes are `244df8b8`.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | A device that pulled a marked list while it was on v57 keeps the mark off after it updates — an equal stamp is never delivered again, and the engine's re-read for such rows is keyed by the wire version — and its next edit of the list pushes the mark off everywhere | Accepted: D28 |
| 2 | A v57 device that binds again may rewrite the cloud row at the same stamp without the field (plausible; the bind's push and pull order was not traced) | Accepted: D28 |
| 3 | `setByNameOnly`, as `setEnabled` before it, brought a deleted list back when flipped on a page a pull had emptied, and threw for an id no row has | Fixed: either switch of a list the service no longer holds writes nothing (§4.6) |
| 4 | A fresh install carries a CHECK on the column that an upgraded database lacks | Stands: `is_enabled` has had that shape since v32 and the step's comment names it; type, NOT NULL, default and position are equal and pinned |
| 5 | A `byNameOnly` that is no boolean in a backup entry dropped the whole list and its terms | Fixed: anything but `true` reads as false (§4.6) |
| 6 | A wrong type on the wire parks the row | Stands: every field of the binding does |
| 7 | The codec suite's failure text told the reader to raise the wire, which D26 decided against; the sync reference's line on the wire version was stale and named no key added without a raise | Fixed: the text; the reference's line |
| 8 | No test for: the switches on a deleted list, a mistyped flag in a backup, `setByNameOnly` leaving `changes` silent; the step on the true v32 shape with rows in it | The first three added. The last stands: the chain suite runs the true shape, the step's suite the rows |

### 11.2 S1 — the matcher and its wiring (`4d7827b1`, `e527a49a`)

No finding touches stored data, crashes or leaves a state stuck. The engine matched §4.1 on every rule probed (D23 in every arrival order and through a keyword, D24, the three modes, the packed key, the 62-word mask, limits of 0, 1 and 100, empty and odd queries), nothing is allocated per candidate, and the wiring's kept session cannot outlive a republish, a changed option or a database switch. The suspected blow-up of the initials cut does not exist: it is a two-row dynamic programme, linear in the query (4.2, 6.6 and 9.3 ms at 20, 40 and 64 letters over 5,000 terms of twelve `la`s). The fix pass is `5951b035` (gate: 20,169 passed, 19 skipped); its figures are under §4.1's acceptance table. Two things in it go beyond the rows below, both for row 2's ceiling: the start-letter buckets and the plain-loop `contains` (§4.1). The pill-count setter stores nothing for a number that is no choice; a typed-over placeholder whose list was renamed or switched off under it offers nothing after the next publish.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | A tag spelled exactly as typed is an exact match, so it hid the near misses, and was then dropped as "already written": with the typo `#legdy` in the catalog, typing `#legdy` offered nothing — not `#legday`. Against D18 | Fix pass: the matcher leaves the typed tag out before it can hide anything |
| 2 | The benchmark's query was not the worst case. Over its 5,003 candidates a 64-letter word cost 1.19 ms in Smart; with three keywords a term, 1.38 ms for its own query and 2.93 ms for the long one — over the 1.5 ms ceiling, and S2 publishes keywords. The cost is the loose-initials pass run for every term of two words or more | Fix pass: refusals that cost nothing before the cut (a token longer than the term's letters; a first letter that starts no word); the benchmark measures keywords, the long word and the three modes |
| 3 | A placeholder's text was matched whole, up to the 4,096 of a styled line, on every keystroke and caret move inside it: 17 ms for 300 words; the several-token slip is quadratic in tokens and words | Fix pass: a placeholder's query is capped as a trigger's run is; the several-token slip reads at most four tokens |
| 4 | A term that is both the whole initials of the query and one of its word starts (`dodo` → Do Dodo) did not count as starting as typed, so a near miss stayed beside it; the same through a keyword | Fix pass |
| 5 | A stored value of the space option that is neither `true` nor `false` reads as off, not as its default; the pill-count setter stored any number | The bool stands — every boolean setting is read by the store's one rule, and §4.5 now says so. The setter: fix pass |
| 6 | The evaluation: the letters ceilings (1.75, 2.85) were looser than the bar (1.61, 2.69); initials that leave words over and loose initials had no figure; the slip reach counted 25 plain prefixes among its 456 cases and the two-word reach 8 among 92; the slip floors let ten cases fall | Fix pass: the ceilings at the measured figures, two new reaches, prefixes out of the two counts, floors re-measured |
| 7 | An en dash or a no-break space joined two words into one (`Bench Press` typed with a no-break space was reachable by `pres` only as "inside") | Fix pass: D29 |
| 8 | Rules without a test: the 62-word cap, code units above `0x7F` and surrogate pairs, a query of punctuation other than `#`, a 64-letter query, the penalty caps, a republish replacing a kept session, the space option alone reaching `configure` | Fix pass |
| 9 | Small: the query folded twice a session; `models/editor_settings.dart` importing the matcher's file, and through it a service file; the default mode named in three places; the scattered gate scanning past its bound | The options and their enums move to `lib/models/` with S3, which adds the order to them; the gate's scan stops at its bound in the fix pass; the rest stands |

### 11.3 S2 — the line grammar and scopes (`1efae414`)

Sound as built: the grammar is idempotent over 200,000 fuzzed lines and `parseTerms(formatTerms(x)) == x` for every list it can produce; a stored line that is only written loosely (`Bench;;bp`, `;;Legs`) is never rewritten; the controller's hunks moved no guard of §5 #2, #3 or #5; a list offered only by name is out of both the query and the no-query path and in when its list or its section is named; a switched-off list or section resolves to nothing; `resetCache` clears everything the facade holds. The eight vocabulary suites (287 tests) and `dart analyze lib` were green in the reviewer's tree.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | Opening a list and saving it with no edit tombstoned a line and moved the version of every line under it, whenever two stored lines that the build before S2 held apart now mean one term or one heading: `Squat` and `Squat ;; sq`; `;; Legs` and `;;Legs`; `;; Legs` and `;; Legs ;; off`. Through the real DAO: `[Squat, Squat ;; sq, Lunge, Deadlift]` → the second line deleted, the two under it rewritten. A dropped heading's lines joined the section above. Against §5, must not change 7 | Fix pass: D30 |
| 2 | A heading decorated with more semicolons changed meaning: `;;;; Chest ;;;;` read as an unnamed heading with the flag "Chest", `;;;;OFF;;;;` switched its section off, `;;; Chest` had the label `; Chest`; a label behind other decoration (`;;=== Back ===`) could not be named | Fix pass: D31; D32 |
| 3 | A list or heading whose name holds a slash (`Legs/Quads`) could no longer be named in full by a trigger: every token was split at `/` | Fix pass: the token whole first (§4.3) |
| 4 | An unnamed section was a scope that `s` and `es` named by the plural rule — `@s:`, `{{s}}` — and brought out the terms of a list offered only by name | Fix pass: an empty name matches nothing |
| 5 | A line built from parts could be written to mean something else: a term text starting with `;;` stored as a heading, a keyword holding a comma read back as two, a heading built "on" with the flag `x, off` stored off. The List view builds every edited line from parts | Fix pass: every line is a reading (§4.2) |
| 6 | Flags were de-duplicated folded but `off` compared in lower case: `;; Cardio ;; öff, off` dropped the real flag and stayed on | Fix pass |
| 7 | A term can stand in one section only: the second copy in another section is a duplicate, so `@full body:` cannot offer what "Legs" holds | Stands: D33; §9 |
| 8 | A heading with no lines under it is a scope that offers nothing, rather than falling back to the raw run | Stands (§4.3) |
| 9 | The bar shows no label when the scope's members share one name — a list and its section of that name, two sections of one label | With S5 (`5d7f29b1`): the names are de-duplicated folded, the first spelling kept |
| 10 | The old editor page reads every line through the grammar on each keystroke, and its count disagreed with the lists page for the lists of #1 | The count: gone with #1. The cost: stands until S7a replaces the page |
| 11 | A zero-width space before the marker (`​;; Legs`) leaves the line a term with a keyword | Stands: it takes a paste from elsewhere, and reading a line apart from how it is stored would give the save a second key |
| 12 | The facade's comment said the first row wins; a row in a switched-off section claims nothing | Fix pass |
| 13 | §4.2 said `late final`; the parse is kept in an `Expando` | Stands; §4.2 now says why |
| 14 | The vocabulary reference predates S2 in three lines | Rewritten with the fix pass's docs commit |
| — | No test for: an untouched save over the shapes of #1; names holding `/`; an unnamed heading as a scope; decorated headings; a heading as the last line and two in a row; a line built from parts — and, in the controller, a list offered only by name reached through a placeholder and a typed-over anchor, and a `list/section` that names nothing | Fix pass, but the controller's, which S5 wrote (`5d7f29b1`) |

The fix pass is `89b38cac`. What it chose where its brief was silent, all standing: `switched(off:)` gives back the same line for a heading already in that state, and for any term, so a stored text is not rewritten; a typed line whose whole folded text equals a stored line's is that stored line (stored `Squat ;; sq`, typed `Squat` above `squat ;; SQ`: the typed `Squat` gives way and `squat ;; SQ` stays); a name's bare form is taken from its folded form and is empty for a name that is all decoration; a token is split at `/` only when, whole, it named neither a list nor a section; `VocabularyLine.term('', keywords: ['k'])` reads back as the heading "k", so a surface refuses an empty term before it composes one. Left open by it: neither factory refuses a line break inside a typed part — S7a's fields are single-line and its draft turns one into a space; #4 had no fail-first run; nothing was run on a device.

### 11.4 S7b — the lists page (`44b427ee`), as built

Built to §10.2 B. Where it departs from B, and what B left open:

| # | What | Why |
| --- | --- | --- |
| 1 | The handle carries no id; `vocabularyHandle(id)` is gone from `SemanticsIds` | B's Semantics row makes the row one node that carries the handle's name, so the handle has no node of its own; a flow moves a list through the ⋮ |
| 2 | The empty state sits in a scroll view (`SliverFillRemaining`) inside `RowMetrics.emptyStatePadding` | German at 2.0 on a short phone scrolls instead of overflowing |
| 3 | `FormMetrics.bodyTop` above the first row | as on the categories page, and as rendered |
| 4 | A drop back into its own slot writes nothing | the write would only move every row's clock |
| 5 | "Only by name" is disabled in the ⋮ while the list is off | the editor's rule in A: the flag keeps its value and means nothing until the list is on |
| 6 | The menu's glyphs: `toggle_off_outlined` / `toggle_on_outlined`, `alternate_email_rounded`, `arrow_upward_rounded` / `arrow_downward_rounded`, `delete_outline_rounded` | B named none |
| 7 | The lead's edit before the commit: the ⋮'s answer finds its row again by id, and does nothing for a list that has gone | the lists can be re-read while the menu is open (a pull, a restore); Move up from the place the menu opened on then threw a `RangeError` — pinned by a test that fails without it |

The old page suite's duplicate-term case no longer saves through the editor: that a save collapses two rows holding the very same line is the editor's, and S7a's page suite pins it.

The fixture, `tool/qa/fixtures/vocabulary.json`: "Exercises" (19 lines — one term under no heading, then the headings Legs, Push and Cardio, the last switched off; 16 terms, with and without keywords), "People" (offered only by name, five names), "Meals" (switched off), a folder "Autocomplete" with an empty note "Scratch" and a note "Workout" holding `{{exercise}}`; suggestions on, the trigger `@`. A suite `test/qa/vocabulary_fixture_test.dart` restores it through the service.

For S8, from writing the six flows of `tool/qa/flows/vocabulary/` — linted, never run: 01–05 reach the page through Settings › Editor › Autocomplete, which S6 builds, and 02–04 drive the editor S7a builds, counting sections and terms as §10.2 A numbers them; the harness has no step that moves the caret to a field's end (03 presses `pagedown` twice and `down`, unproven); the suggestion bar's pills carry no id (06 taps them by their text); the flows assert English captions.

### 11.5 S3 — learning (`69408520`)

Sound as built: the update and its overflow-safe form, the two caps and what they evict, the part-by-part read, the one-write-in-flight loop, `resetCache`, the matcher under "as listed" (the build before S3 on every case of its suites) and its hot loop, the rules of `onPick`, the read-only editor, the settings' plumbing, §5 #1 to #5. `dart analyze lib` and the seven suites the commit touched (239 tests) were green in the reviewer's tree.

Three of the ten findings have one root: `VocabularyService.getInstance()` ran one open per caller that arrived before the first had finished, and each open assigned and published what it had read, whatever had happened while it waited. That is older than S3; S3 made it harmful, because an open now also publishes what was learned and later writes it.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | A `reset()` while an open waits — a database switch — left the facade holding the closed database's use numbers and `getInstance()` answering the stale instance: every later pick was written into the closed database (reproduced against the real DAO) | Fix pass A: one open at a time, and an open a reset overtook assigns and publishes nothing — the memoized open of `SettingsService`, the generation guard of `CategoryService` |
| 2 | Two opens started together on one database were two instances with two copies of the value: a pick taken by the first was erased from the row by the second's next pick (reproduced) | Fix pass A: the same |
| 3 | `forgetLearning()` reached through an instance a later open had replaced deleted the row while the facade, `hasLearned` and the open instance kept the value; the next pick wrote it back (reproduced) | Fix pass A: forgetting is a static over the open instance, as `recordPick` is |
| 4 | One pick under a clock ahead of the day stays first in its class and on the bare trigger for years: `K` 24,446 against 21,092 after 1,000 honest picks; a stored `1e+300` is kept (reproduced) | Fix pass A: D34 |
| 5 | A restore can lose the learning it restored: a pick's write queued behind the restore's transaction lands after the commit, and the reload reads that back (plausible; not reproduced) | Fix pass A: the reload reads only when no learning write is in flight, and again if one started while it read. A pick taken during a restore may be lost; the restored value is not |
| 6 | An untouched placeholder that names no list (`{{dead}}`) is its own query, so accepting from it remembered the pair (`dead` → Deadlift) for letters nobody typed; the commit's test pinned it | Stands, and §4.4's "When" now says which placeholder it means: one that names nothing is its own query, and the term picked for it comes first the next time the same template is filled, or those letters typed. Not taken: remembering nothing for it — §4.4's first wording read to the letter; a template would never learn its term |
| 7 | A pick dated before 1970 has a `K` at or under 0, which the usage view reads as "never picked": the term ranked under the terms never picked (reproduced) | Fix pass A: D34's last sentence |
| 8 | A stored key that was never folded is kept and never read | Stands: the two caps bound it, and the model keeps no fold of its own |
| 9 | A term two lists hold stands on the bar twice, and since S3 apart: the remembered copy first, its twin lower down (pinned by a test of the commit) | Fix pass B: D35, `4a88213c` |
| 10 | Every pick encodes the whole value again — up to 500 terms and 300 pairs | Stands: one tap, some tens of kilobytes at the caps, off the typing path |
| — | No test for: the three opens of #1 to #3, a write held in flight across a reload, the clock edges, `EditorSettings` differing only by the order | Fix pass A; the last with B, in a suite S5 is editing |

Fix pass A — the service and the model — is `2f9f3a82`: gated in its worktree (20,321 passed, 19 skipped; the delete-all flake once, green alone), then moved there onto the commits made since (analyze, and the six suites that read the service, the model or the bar's controller: 232 passed). What it chose where its brief was silent, all standing: `getInstance()` takes the database through a test seam (`activeDatabase`), so a test can hand the open one database and, after a switch, another; `forTesting(db)` overtaken by a reset opens again over the same database; `createVocabulary` reads its result from the instance's own lists, since the facade may hold another database's once publishing is gated; the healing of D34 needs three learned terms (a lone term, or exactly half, is "half or more"). One departure from its brief, accepted: a restore's reload reads at once and, when a learning write is in flight, writes the value it read again behind that write — waiting for the write and then reading would read back exactly what the write carried. Left open by it: a pick's write that lands between the restore's commit and the reload's read still wins. It would take the restore holding learning writes; a restore runs from the welcome flow (and the QA bootstrap), with no editor in front to take a pick in.

B — the matcher's #9 and the settings test — is `4a88213c`, with the fixes of S5's review (§11.7), whose files those are: D35 in the matcher with eight tests of its own, and two `EditorSettings` that differ only in the order pinned unequal.

### 11.6 S7a — the list editor (`cc03a313`), as built

Built to §10.2 A, with no departure in the layout or the controls: `VocabularyDraftController` (`lib/controllers/`) is the one draft both views edit, the page (`lib/pages/vocabulary_editor_page.dart`) holds the two views, the composer and the leave guard, and `VocabularyTermSheet` (`lib/widgets/`) edits one term. The lead's rulings while it was built, and what the builder chose where §10.2 A was silent:

| # | What | Why |
| --- | --- | --- |
| 1 | Save on a draft that differs in nothing from what the page opened on writes nothing and pops that list | A save of what nobody changed would move clocks — and collapse a merge's twins, two rows that hold the very same line, without anyone asking. The old page collapsed them at every save; now the first save after a real edit does |
| 2 | The composer refuses a heading with no label (`;;`, `;; ;; off`); one that is already stored is drawn with the "Section name" hint in the hint ink, and Rename names it (amends §10.5 H) | A section nobody can name is a scope nobody can call (§4.3) |
| 3 | In the term sheet Done stays enabled while the composed line is the entry's own, and "already in the list" shows only when the text is another entry's term | An untouched sheet closes with Done. Accepted with it: a stored pair like `Squat` and `Squat ;; sq` (D30) cannot both keep that text once one of them is edited |
| 4 | `moveTerm` takes the indices of `SliverReorderableList.onReorderItem` — the gap is the new index itself | `onReorder` is deprecated in this Flutter; the lists page moved to the same callback |
| 5 | `vocabularyTermHandle` is gone from `SemanticsIds`; two ids are new, `vocabulary-term-section-none` and `vocabulary-term-section-choice-<n>` | A term row is one node (§10.2 (d), as built); flow 04 picks the section by id |
| 6 | The sheet's cap is the larger of 120 and the stored term's length; the counter shows from `kVocabularyTermCounterFrom` (100), labelled by `eventTitleCount` | Ruling 5 of §10.0: nothing stored is cut |
| 7 | A line the composer refused stays in its field; closing the composer — a view switch, the term sheet, a drag, a section's menu — drops it. ✓ with text in the field adds it first and closes only when the add is taken | Nothing typed goes without the caption having said why. The review showed it does go: the second half is reversed by §11.8 #1 |
| 8 | The body waits for the remembered view before it draws one; a failed read opens on List. The view chosen is stored without waiting for the write | No view drawn and swapped a frame later |
| 9 | The Text view reads its text once per keystroke for the count and the dirty flag (`editText`) and gives the draft its entries only when the view is left or saved (`applyText`, `linesForSave`); a line edited in the List view is written in its canonical form, one typed in the Text view as typed | One parse per keystroke, outside the build; D16 |
| 10 | A tap on a heading row opens Rename | §10.5 C |

The page suite is new (31 tests): what the old one pinned and still holds is kept — a new list opens empty with Save off, a stored list opens on its terms and its count, German at 2.0 fits; the fold's test went with the fold; "back with edits pops without a prompt" is now the leave guard, pinned on each door. "An untouched save writes nothing" is pinned in both views and after a round trip through the other, row by row with versions and clocks, for a plain list, a D30 pair, two headings of one folded label, and twins.

Keys nothing reads after it, beside §10.2 (c)'s "Retired" line: `vocabularyNameHint`. Only a device can show: the reveal of the new row after Enter on a real keyboard, the keyboard staying up on `TextInputAction.next`, the composer after three adds in dark, German and 2.0, the lift of a drag under a real touch.

### 11.7 S5 — suggesting without the trigger (`5d7f29b1`)

Sound as built: with the switch off — the default — no path differs from the commit before. The matcher's restriction admits only the exact and prefix classes, of a term or a keyword, tests the remembered pick up to what the person's mode admits, after the scope and the excepted term, and allocates nothing per candidate; its rows measured 104 to 176 µs against Smart's 832 to 938 µs in the reviewer's run. The word is the matcher's own; the session stays shut with a word character after the caret, on a fence line, past the styled length, while composing, inside a placeholder's braces, past the trigger's longest run and on a range selection; the placeholder, the trigger — also one that offers nothing — the tag and an anchor that finds something each win. Undo and redo reset the latch; a caret that arrives, a write from code, the accept's own write and switching on with the caret in a word open nothing; switching off closes only a word's session. The `_typedInto` change is equal for tags. `scopeForPlaceholder` reads the text whole first, never by prefix, the section inside the named list; a switched-off section and a disabled list give nothing; a list offered only by name is reached. §5 #1 to #5 and #15 hold. `dart analyze lib` and the four suites the commit touched (285 tests) were green in the reviewer's tree.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | Backspace over the space after an accepted term opened the bar again on the terms that start with it (`Squat ` → `Squat` offers "Squat Jump"); the same after a trigger's completion (reproduced) | Fix pass: a completion just written is not offered again — the tag session's accepted mark, for words: nothing opens while the text from where the term was written to the caret is that term |
| 2 | Over a typed-over placeholder whose list finds nothing, the word session offered the other lists' terms: `oat` over `{{exercise}}` → "Oats", from Meals (reproduced) | Fix pass: inside a typed-over placeholder's run the word session is not tried, whatever its list found — the slot belongs to its list (amends §4.7) |
| 3 | Accepting before punctuation wrote a space in front of it: `did squ, then` → `did Squat , then` (reproduced). It is the term rule of every session, rarely met after a trigger | Fix pass: no space before punctuation that attaches to the word before it — `, . ; : ! ? ) ] } " ' …` — for every term session; a tag keeps its rule. Not taken: a space only before a letter or digit (`{{exercise}}{{sets}}` and a term before a dash would lose theirs) |
| 4 | A one-line paste that ends in a word opens the bar | Stands: it is the tag session's rule, taken with its code — a paste cannot be told from a keystroke without a mark on the edit |
| 5 | The "typed" latch outlived a caret that left the word while the keyboard composed, so the caret's return opened the bar with nothing typed (reproduced in the controller; it needs a keyboard that reports the move and its composing region as one value). The tag session has had the same gap | Fix pass: a composing value whose caret has left the word clears the latch; the tag's by the same line, if it is the same line |
| 6 | A dismissed word replaced through a selection stayed shut: `x squ`, ✕, select `squ`, type `oat` (reproduced) | Fix pass: a dismissal is for the word as it began — its first three units; another word at that place is offered |
| 7 | A dismissed trigger run kept a word typed later at the same place shut (reproduced) | Fix pass: the suppression compares the kind of session |
| 8 | The bar opens on a bare word in inline code, in a link's text, in a one-line HTML comment, where — the reviewer's judgement — it should not | Stands: the trigger opens there as well, and in the editor the fence predicate the page hands over already covers code fences, `%%` blocks and front matter. Not taken: asking the inline grammar for the caret's span on each keystroke |
| 9 | A term typed in lower case is offered in the list's spelling (`run` → "Run"): in prose, a pill for every such word | Stands: one spelling per term is what the lists are for — German nouns, Romanian diacritics — and the option is off until switched on. Not taken: leaving out a term that differs from what was typed only by case |
| 10 | The label's names were compared folded, so a list "🏋 Legs" and a section "Legs" in one scope showed no label, though D32 makes them one name | Fix pass: compared bare |
| 11 | "Three letters" counts digits: `5x5` opens on a term "5x5 Program" | Stands; §4.7's as-built says units |
| 12 | `{{list/section}}` looks only in the one list `byName` finds, and a section of a list whose own name holds a slash cannot be named (`{{legs/quads/front}}`) | Stands (§4.3) |
| — | No test for: #1 to #3 and #5 to #7; a range selection closing an open session and the caret's return; the longest word; the split placeholder against a switched-off section, a disabled list and a list offered only by name; a switch reaching an open editor; a guard on the restricted call's cost beyond the shared ceiling | Fix pass. The page-level test only if the editor page's suite can change a stored setting under an open editor in a few lines |

The fix pass is `4a88213c`, with §11.5's B: gated in its worktree on `f9fec035` (20,351 passed, 19 skipped), rehearsed there over S6's edits to the controller (analyze, the controller's suites, 402 passed), then in the whole suite on `main` over S6, beside the S7 fix pass (20,507 passed, 19 skipped). One existing expectation changed, with D35: the matcher suite's "of a term two lists hold is the first in list order" expected `Bench Press, Bench Dips, Bench Press` and now expects `Bench Press, Bench Dips`. The benchmark's medians before and after, in µs: Starts 140–269 → 119–254; Smart 238–1,009 → 237–1,008; Loose 240–1,270 → 217–1,246; Smart with "most used" 236–1,023 → 239–994; the restricted call 103–174 → 102–166 — the twin is looked for only where a candidate is about to enter the result buffer, so a scan that admits nothing pays nothing for D35.

What it chose where its brief was silent, all standing: (A) the brief's case of a twin that entered the buffer before the remembered pick was found is not coded — an earlier copy that matched would itself have been the pick, and a comment at that line says so; (B) the label reads the bare names the facade folded when it published (`Vocabularies.bareNameOf`), so nothing is folded per keystroke; (C) the accepted term's mark goes whenever another session is shown, and a caret on another line clears it at the next word typed there; (D) the benchmark's new guard adds up the twelve queries' medians — the restricted calls at 0.20 of Smart's, the limit 0.6; (E) past the styled line length the composing check drops both latches without reading the line. Not written: the page-level test that the switch reaches an open editor — the editor page's suite seeds no list, and the page's settings record carries the switch in its equality. Noticed and left: a completed tag's Backspace (§9).

### 11.8 S7 — the list editor (`cc03a313`) and the lists page (`44b427ee`)

Sound as built: nothing loses or rewrites a stored line nobody touched. Opening keeps every shape the grammar allows — a D30 pair, two headings of one folded label, loose forms, nameless headings, a heading as the last line — and a name edit with a round trip through the other view leaves the lines for the save equal to the stored ones, byte for byte. `moveTerm` over every pair of indices the reorder callback can hand over (117 on a thirteen-line list) keeps every stored text once and the others in their order, and a drop into its own slot writes nothing; section moves refuse at both ends; the dirty flag comes back clean after text typed and deleted, after a view round trip and after the Text view's text typed back. The page sends what the draft holds, with the opened lines as the snapshot; a clean Save writes nothing; a double tap saves once; a failed save keeps the page and says so; the doors ask only when dirty; nothing writes after the page is gone; the remembered view is read before one is drawn; no whole-page rebuild on a typing path; the ids sit on the nodes that carry them. The term sheet returns what §10.2 A says for each way out. On the lists page a reorder writes once, the ⋮ actions find their row again after a re-read, delete asks first. `dart analyze lib`, the six suites of the two commits (173 tests) and the flow lint were green in the reviewer's tree.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | A line the composer refused — a term the list has, a section that exists — vanished with no word when the person switched views, opened a term's sheet, started a drag or pressed Save, which then saved and left (reproduced). With it: such a line made the page dirty, so an otherwise untouched Save went through the diff and collapsed twins | Fix pass: a door that commits the composer first does nothing more when the line is refused — the dock, its text and the caption stay, as after Enter; a drag, which has already begun, leaves the dock as it is. A heading with no label names nothing: at a door it is dropped like an empty field, and the door goes on. Reverses the second half of §11.6 #7. Not taken: carrying the refused text into the other view — a duplicate cannot be kept there either (§9) |
| 2 | A pending line committed by a switch to the Text view jumped that view to its end, the chips off the screen (reproduced: offset 1,284 of 1,284) | Fix pass: a commit made by a switch reveals nothing |
| 3 | A heading's menu and its confirm read the section as it was when its row was drawn: "Delete "Legs" and its 2 terms?" for three, after a pending line had joined it (reproduced) | Fix pass: the section is read again once the pending line is in |
| 4 | A `;;` typed into a section's name: the New section and Rename dialogs warned about the text as typed while the draft composed it as a line — "Legs ;; off" closed the dialog with nothing added and no word, "Pull ;; off" named a section and switched it off (reproduced) | Fix pass: a name is a label — the two dialogs never let two semicolons stand together (a run is written as one), so what the warning judges is what is stored. The composer and the Text view keep the whole grammar: there `;; Pull ;; off` is how a section is written switched off. Not taken: reading the name field as a line and warning on its label — a name would still switch a section off |
| 5 | A heading whose twin was deleted took the twin's stored text when switched off and on again (`;; Legs` beside `;;Legs`): at save its own row was tombstoned and the other's reused (reproduced) | Fix pass: an entry remembers the text it was opened with and comes back to it, never to another line's; only a new entry takes a free one, so a re-added line still resurrects its row (§5 #7) |
| 6 | Off, on and off again rewrote a heading stored with another spelling of the flag (`;; Cardio ;; OFF`): one tombstone and one insert for a round trip (reproduced) | Fix pass: the draft finds an opened text by the flags as `parse` reads them, by lower case. `VocabularyLine`'s equality stays as typed — the term parser and the save's diff read it |
| 7 | The Text view parsed the whole list again on every caret move (265 µs at 300 lines) | Fix pass: nothing is parsed while the text is the one last handed over |
| 8 | The composer's cap of 120 counted the whole line, keywords included, with no counter; a paste was cut, keywords first | Fix pass: the cap counts the entry's text — the term, or a heading's label; the tail is not capped, as in the term sheet |
| 9 | Discard during a save in flight left the page while the save went on and wrote (read from the code) | Fix pass: while a save is in flight the page is not left; it leaves when the save settles |
| 10 | Flow `03_text_view.txt` taps the view chip after typing at the text's end with the keyboard up, where the chip row has likely scrolled away; its `pagedown` keys are unproven too | S8: the device pass shows it, the lint cannot |
| 11 | The dock's hint kept a section's old name after a rename under the open composer | Fix pass: the hint follows the draft |
| — | No test for: the snapshot handed to the save; a real save after a name edit on the D30 shapes, versions kept; the pending line at each door, taken and refused; the two switches on the page; the leave guard when the page is dirty through its lines, and Discard writing nothing; the term sheet's focus before its Section menu and its clearance over the keyboard; on the lists page a drop into its own slot and the two switches for a list a pull deleted under the open menu; a blank line before a heading that is not the first line, on the page | Fix pass |

The fix pass is `53e0edfb`: in its worktree at `cc03a313` analyze and the suites its diff touches (the page's, the draft's, the term sheet's, the lists page's, the clearance and the form rows suites, 430 passed; `test/qa`, 1,022 passed), then the whole suite on `main` over S6, beside the S5 fix pass (20,507 passed, 19 skipped). Fifteen of its new tests failed against the page and the draft as they were; no existing expectation changed.

What it chose where its brief was silent, all standing: (A) `FormEntryRow` takes `inputFormatters` — the composer's cap (#8) and the name dialogs' rule (#4) are formatters, since `maxLength` can count only the whole text — with its test in the form rows suite; (B) ✓ is Enter, not a door: a refused line stays and a nameless heading stays with it; (C) moving the composer to another section keeps a nameless heading in the field; (D) a new entry that takes a free stored text owns it from then on, and an entry the Text view creates owns its raw when that raw is one of the opened lines; (E) when an entry's line reads as its stored text again, the line becomes the stored text as parsed, so the save's diff sees the row untouched; (F) a drag's start drops focus even when the pending line is refused — the dock and its text stay. Not pinned: #7, that a caret move parses nothing (the guard is one comparison in `_onTextEdited`).

### 11.9 S6 — the settings page (`35d8d073`), as built

Built to §10.2 C under rulings 1 and 2 of §10.0. `lib/pages/autocomplete_settings_page.dart` is C's nine rows in the settings kit under `SettingsAppBar`, and the try-it dock under the list. Each row writes through its typed accessor on `SettingsService` and reaches the page and the try-it in the same call. The page opens the lists service before it draws, so the count and the Forget row are right on the first frame, and reads the service again when the lists change beneath it and on the way back from the lists page. While the master switch is off, rows 2 to 8 and the try-it are disabled in place and the Word lists row stays enabled. The Markdown settings page's fold keeps the master switch and one entry that opens the page.

The try-it is the real `VocabularySuggestionController` over a `CodeLineEditingController` no editor is attached to. The field's value reaches it as one editor value — text, selection and composing region together — because the controller tells typing from a caret move by comparing that value with the one before; the line keeps its identity when only the caret moved. It is built without `onPick`, so a pill tapped there records nothing, the remembered pick included, and with the controller's one new parameter, `offersTags: false`: a `#` typed there opens nothing (pinned in the controller's suite; every other caller keeps the default). A pill's text is written into the field inside the controller's own call, as the editor's `_applyVocabularyInsertion` does. The slot under the field has the bar's height whether or not a session is open.

| # | What | Why |
| --- | --- | --- |
| a | The Forget dialog's confirm button reads `reset` | C names the dialog's title and body, not its button, and the default would say "Delete"; it is the word the other settings pages' reset dialogs carry, so no new key |
| b | `NavDestinationKind.autocompleteSettings` is appended, with `AppNavigator.toAutocompleteSettings`; a restored stack replays hub › Markdown › Autocomplete › Word lists | every settings page has a destination; destinations persist by name, so an appended kind breaks no stored stack |
| c | "The dock's y does not change" is built as: the dock sits on the keyboard's top and keeps its height, keyboard up or down | under a Scaffold that resizes for the keyboard the dock's place on the screen is the keyboard's; what must hold still is the field against the bar's slot |
| d | The guide's strings take the labels they quote as placeholders named after those labels' keys (`{vocabularyOptions}`) | as the guide's other pages do: a label reworded later is reworded in the guide with it |
| e | The guide's "Without the trigger" row quotes `VocabularyTrigger.defaultTrigger` | the guide is written with `@` throughout, and its trigger row says "@ unless you change it" |
| f | In the kit's guidelines suite the fold's rows that are gone were taken out and the switch's label renamed; the page joined the suite, without a golden | the suite reads the fold by its rows |
| g | The id `markdownVocabularyTrigger` stays in `SemanticsIds`, unread | an id is never removed |
| h | The kit suite excuses four labels from the pixel-sampled contrast check in the light 1.0 cell — ":" and "~" of the trigger row, "4" of the count row, the "Order" title — and pins each as drawn in `colorScheme.onSurface` | the sampler reads a single thin glyph's anti-aliased edge as its ink; by tokens the text is 16.2:1 on `rowGroup` in light and 12.6:1 in dark (the design review measured the same, §11.11 #12) |

Departures from C: row 9 enabled while the switch is off (ruling 2); the trigger's choices `@ : ; \ ~` (ruling 1); the fold's entry is a `ListTile` with a `FormChevron`. The guide's page on autocomplete is ten rows in `lib/models/notes_guide_content.dart`; each example it names offers the term it names under the default options, in the three languages. Keys nothing in `lib/` reads after it: `vocabularySuggestionsLabel`, `vocabularySuggestionsDesc`, `vocabularyTriggerDesc`, `manageVocabularies`. Not verified by it: nothing ran on a device; that an open editor underneath takes a changed option on return is read from the page's code (`didPopNext` reloads the settings and compares the autocomplete record).

### 11.10 S6 — the settings page (`35d8d073`)

Sound as built: the nine rows and their ids; rows 2 to 8 and the try-it disabled in place; every write through a typed accessor; an option flipped under an open editor reaches it on return, every option being in the record the editor compares; the try-it runs the real rules — composing offers nothing and the bar opens on commit, an emoji keeps the offsets right, a pasted newline is dropped, tags are off — and records no pick by either path; the bar's slot is constant; destinations persist by name; the guide's examples are true in the three languages; the three ARBs hold the same keys. `dart analyze lib` and the seven suites the commit touched were green in the reviewer's tree.

| # | Finding | Resolution |
| --- | --- | --- |
| 1 | The Markdown page's switch was stale after a restored stack: the Autocomplete page a relaunch put back above it was pushed by nobody the fold waited on, so "Suggest terms" turned off there still showed on in the fold, and the next tap wrote "off" over off (reproduced) | Fix pass: the Markdown page listens for a page above it leaving (`RouteAware`, subscribed through `RouteSubscription`) and reads the switch again each time |
| 2 | A failed open — the settings or the lists service throwing — left the page a spinner for good, with an unhandled error (plausible; read from the code) | Fix pass: the page shows on what it has — the defaults where the settings could not be read, no lists where the service could not be opened — and logs each |
| 3 | A failed write is silent: the row keeps the new value and nothing says it was not stored (plausible) | Stands: every page of the settings kit writes this way, and what a failed settings write should say is one decision for all of them |
| 4 | After Forget an open try-it bar kept the order just forgotten until the next keystroke (reproduced) | Fix pass: forgetting runs the open session again. The controller gains `refresh()` for it — it detects on an edit, a caret move or a changed option, and this is none of them |
| 5 | The guide's "Without the trigger" row names `@` to a person who changed the trigger (plausible) | Stands: decision e above |
| 6 | The dock rebuilt the field's row on every keystroke to show or hide its ✕ | Fix pass: it follows "the field holds text", which flips twice in a visit |
| 7 | The try-it was first built in `dispose` when the page closed while still loading | Fix pass: built with the state |
| — | Observed, not this slice's: a typed-over placeholder's anchor outlives an edit that replaces its whole line | §9 |
| — | No test for: the fold after a restored stack; a failed open; a pick in the try-it when something is learned; an option flipped under an open session, beside the number of pills; composing in the try-it; `#` in the try-it; the Forget dialog's button; the dock over the navigation bar; the guide's examples against the matcher | Fix pass |

The fix pass is `fdca8aa8`: in its worktree analyze and the six suites its diff touches (454 passed), then on `main` the whole suite, beside the design review's fix pass (20,536 passed, 19 skipped). Four of its tests failed against the two pages as they were — the failed open, the forgotten order, the ✕, the restored stack. The guide's examples are a suite of their own (`test/models/notes_guide_autocomplete_examples_test.dart`): the `@…` runs of each language's trigger row must be the queries the test names, in their order, and each offers the row's term through the real matcher under the default options; the keyword line is read out of its row through `VocabularyLine.parse`, and each keyword offers the term.

What it chose where its brief was silent, all standing but B: (A) the Markdown page subscribes through `RouteSubscription`, the leaf that keeps a page pushed above from rebuilding the whole page — the brief said "as the note editor does", which reads `ModalRoute.of` itself; (B) it re-ran the session without touching the controller, by handing the options over twice, once with one pill more — **replaced by the lead before the commit** with `VocabularySuggestionController.refresh()` and a test of its own: a named way in, where the other was a side effect of `configure` that a later change to it could silence; (C) a settings service that opened but could not be read is kept, so the rows still write. The lead's second edit: the page's later reads of the lists service log a failure as the first does — after a failed open, the way back from the lists page threw again. Left as it is: the Markdown page's reads of a setting have no catch, this one like the others. Not verified: the dock's padding over the navigation bar is pinned on what Android reports with the keyboard up (`padding` 0), not measured on a phone.

### 11.11 The design review — the list editor, the lists page, the settings page (`53e0edfb`)

One `design-reviewer`, in a fresh context with §10.2, §10.6, the rulings and the accepted departures and without the designer's reasoning, drew the states of §10.6's eight re-renders with real fonts at 360 × 780 — light and dark, English at 1.0 and 1.3, German at 2.0 — measured geometry and contrast from tokens, and ran the surfaces' suites (395 passed) and the three guideline matchers on each surface. Its renders and measurements are not in the repository; on the Windows machine they are in the main tree's git-ignored `build/session-2026-12-05/design-review/`, copied there from the review's worktree.

Sound as built. The editor's row heights are within 1 dp of §10.6 at the three scales (title row 56 / 57 / 75, term 48 / 48 / 52, term with keywords 62 / 69 / 96, the chip row 48 / 48 / 100). The composer's dock is one rect across open, three Enters and a refused duplicate, in every cell; focus is kept after each Enter and the term just added sits directly above the dock. The chip row keeps its y across a switch of views. The term sheet clears the keyboard (its Delete row ends at 456 with the keyboard's top at 480), its ids are on their nodes and the three matchers pass. On the settings page, with the switch off, rows 2 to 8 and the try-it dim in place with their geometry unchanged and the Word lists row stays enabled; the try-it dock is 103 dp idle and with the keyboard up, with 4 pills or 12, the bar's slot a fixed 54; German at 2.0 stacks Matching and Order and keeps the trigger and the count horizontal. The lists page's rows are 62 dp (78 with a two-line name), one node each beside the ⋮, and an off list dims only its glyph. By tokens, on `rowGroup`, light and dark: the off label 6.58 and 7.15, the marker tier 5.03 and 5.94, the tail tier 6.58 and 7.15, `onSurfaceVariant` 8.88 and 9.56; `primary` on `pageGround` 5.60 and 10.91. Every bar title is a level-1 heading; the three new files hold no colour or number literal.

| # | Severity | Finding | Resolution |
| --- | --- | --- | --- |
| 1 | 3 | In the Text view a switched-off section's lines multiplied the off tier onto the marker's and the tail's: the `;;` at 0.64 × 0.72, keywords and the `off` flag at 0.72 × 0.72 — 2.92 and 3.44 to 1 in light, 3.76 and 4.39 in dark, on text a person edits (measured). §10.2 A checked each tier alone | Fix pass: on an off line nothing is drawn above the off tier and nothing below its own — the term and a heading's label drop to it, the marker and the tail keep theirs; each ink pinned at 4.5 to 1 in both themes |
| 2 | 2 | The composer's dock reserves its caption slot at the height of the taller refusal, and at German 2.0 "Ein Abschnitt mit diesem Namen existiert" is three lines: the dock stood 202 dp over a 300 dp keyboard, some four rows of the list left (92 dp at English 1.0) | Fix pass, by copy: the composer answers a section that exists with the line it gives a term that exists, "Already in the list" — a section that exists is in the list — and reserves for that one line. The two name dialogs keep "A section with this name exists". Amends the last clause of ruling 3 (§10.0). Not taken: a clamp on the caption's text scale — an error line is content with no alternative, and the app clamps only chrome that has one; a slot that is not reserved — the dock must not change height (§10.2 A) |
| 3 | 2 | The Text view's cell put an unlabelled tappable node around the field, and the field's node had no label once it held text: a screen reader read the content and never what the field is (the labelled-target matcher failed) | Fix pass: the cell's tap is out of semantics and the field is named "Terms" |
| 4 | 2 | The Markdown page's fold draws "Suggest terms" as a text beside a switch scaled to 0.8: a 48 × 38.4 dp target, and a switch a screen reader announces without its name (measured on a replica of the code) | Stands here: it is that page's own fold chrome — five switches drawn alike — which S6 kept by §10.2 C; it moves with the page, and the finding is on the UI master record's row for it. Not taken: one full-size labelled switch among four small ones |
| 5 | 1 | In the try-it dock the field's ✕ (clear) stands right above the bar's ✕ (dismiss): one glyph, two acts | Stands: the field's is the clear glyph of every field in the app, the bar's is the editor's bar shown as it is. For the owner's look on the phone |
| 6 | 1 | The try-it's hint is cut at German 2.0 ("Ausprobieren: @ …") | Stands: a one-line field's hint is cut at 2.0 wherever the app has one, what is left still says what to type, and the whole hint is the field's name for a screen reader. Not taken: two hint lines — the row would lose a line at the first letter; a clamp on the field — typed text is content |
| 7 | 1 | The lists page's captions break inside a phrase at German 2.0 ("8 Begriffe · 3 / Abschnitte") | Stands: a no-break space in the count strings would make every test and saved flow that reads a caption depend on a character nobody sees, and "Nur über den Namen" kept whole does not fit the column at 2.0 at all |
| 8 | 1 | During a drag the open slot shows the page's ground between the rows, the card cut in two | Stands: it is how `FormRowShell` rows reorder wherever the app has them — the palette, the saved filters, the saved views. The device pass looks at the lift |
| 9 | 1 | The name field's node is 242 × 26 dp on the editor and on the term sheet; the whole 56 dp row takes the tap | Stands: it is `FormTitleRow`'s, on every form; with the primitive's open items on the UI master record |
| 10 | 1 | The empty lists page says it twice: "No word lists", then "No lists yet. …" | Fix pass: the body drops its first sentence, in the three languages |
| 11 | 0–1 | A section's heading row is a button and no heading, so heading navigation skips the sections (plausible) | Fix pass: the row is a level-2 heading and keeps its tap |
| 12 | 0 | The pixel-sampled contrast matcher fails on single characters of the trigger and count rows | No defect: the sampler's artefact (§11.9 h) |

The fix pass is `7e311980`: in its worktree analyze and the suites its diff touches (1,426 passed), then on `main` the whole suite, beside the S6 fix pass (20,536 passed, 19 skipped). Measured by its tests, in the app's real themes on `rowGroup`: an off line's marker 5.03 to 1 in light and 5.94 in dark; its label, term, keywords and flag 6.58 and 7.15. The dock with a 300 dp keyboard: 92 dp at English 1.0 as before, 130 dp at German 2.0 where it stood 202, 130 dp at Romanian 2.0 — the caption is one line in the three. No existing expectation changed.

What it chose where its brief was silent, all standing: (A) the Text view's field is named "Terms" empty as well as full — its hint is an example, not its name; (B) `FormPickerRow` gains `headingLevel`, which puts the header flag inside the row's merge, on the node that keeps the label, the tap and the id; the heading row passes 2, written as every level-2 header in `lib/` writes it; (C) the dock's measurements sit in the page suite's large-text group, which loads the real fonts. Left by it and accepted: an off line's term and its tail are now one ink (both tiers are 0.72); the marker alone stands apart on such a line.

Not reached by the review: 412 × 915; Romanian; the leave guard's dialog (drawn, not judged); the Markdown fold in its real page; the term sheet in dark at 2.0; pressed states. The review's device-only list is S8's: the composer across the keyboard's Next key, with a refused line, in dark, German and 2.0; the try-it with the keyboard up while the number of pills changes, and a pill tapped there leaving Forget disabled; the Text view at 300 lines while typing and across a view switch while scrolled; a term dragged across a heading; TalkBack over a term row, the Text view, the fold's switch and the sections; German and Romanian at the device's own 2.0; both docks above the navigation bar with gesture and with three-button navigation.

### 11.12 The device pass and the closing gate (S8) — `emulator-5556`, 2026-12-06

Three runs by a `qa-runner` on the one fleet guest (`anta_qa_1`: 1280 × 2856 px at 3.5, some 366 × 816 dp, gesture navigation), each on a fresh build of the tree it names.

| Run | Tree | Result |
| --- | --- | --- |
| 1 | `7e311980` | settings `21/21 green in 304.8 s`; vocabulary `4/6 green in 89.6 s` — `03_text_view` and `06_suggest_in_note` red, and red again when run alone; `qa errors` clean |
| 2 | `bdb4ed2a` with what became `8fb74118` | vocabulary `8/8 green in 121.6 s`; the walks below; `qa errors` clean |
| 3 | `ec45777f` | vocabulary `8/8 green in 123.7 s`; the term sheet's header at 2.0 in German and in Romanian; `qa errors` clean |

**Both reds were the harness's and the flows', not the app's.**

- **`03_text_view`, step 26 — two causes.** The agent's `key enter` sent the focused field's action, and Flutter's `EditableText` does nothing for the newline action in a multiline field: the line break is the input method's to insert. So Enter typed nothing in the Text view, the first plain multiline field a flow has typed into (the note editor is a delta client, where the agent already typed the break itself). Fixed in the agent, not bent around in the flow — a flow line cannot carry a line break: `enterBreaksLine` (`test_driver/qa_agent.dart`) reads the client the field set and types the break when the field is multiline with the newline action; `test/qa/agent_enter_test.dart` holds it, and holds that a single-line field and a multiline field with a Done action still get their action. No other saved flow changes: the one other Enter outside the vocabulary suite is the event description's, a delta client. The second cause was the flow's own: it waited for "Add section", the last row of a lazily built list, and a row not scrolled to is not in the tree. It waits for "Add term".
- **`06_suggest_in_note`, step 11.** `text id:editor-body` reads the editor's wrapper node, which has no text — the note's lines are on the `EditText` under it. The flow reads the note with `expect "<the term>" --absent "<the run that was typed>"`, a pair a pill left on the screen cannot satisfy.

This answers §11.8 #10: the view chip's tap after typing and the `pagedown` / `down` keys work on the device as the flow wrote them.

**Two flows more** (`8fb74118`). `07_matcher_reach` is §8 #2 on a device: in a note, `@bp` and `@pr ben` offer "Bench Press", `@bnech` offers it through the slip, `@sqaut` offers "Squat" through the swap, and `@zzqx` offers neither. `08_drag_into_section` holds "Plank", the one term above every heading, and drags it past the first heading: it stands between the two headings before the save and after the list is opened again, and the lists page's caption still counts 16 terms in 3 sections. The suite is eight flows on `tool/qa/fixtures/vocabulary.json`, a fresh seed before each, two minutes: `qa pass vocabulary -d emulator-5556`.

**The walks** (run 2), in dark at text scale 2.0 through the QA override: in German the Markdown page's fold, the settings page from top to bottom, the lists page and a row's menu, the list editor in both views, the composer refusing a term the list holds, the term sheet, and the try-it empty, with pills for `@p` and `@pr ben`, and after a pill was tapped; in Romanian the settings page, the lists page, the editor and the composer's refusal. Read by the lead from the screenshots. The refusal is one caption line in both ("Schon in der Liste", "Există deja în listă") with the dock clear of the gesture bar. Beside what §11.11 lets stand — the try-it's hint cut (#6), the lists page's captions breaking inside a phrase (#7) — nothing is cut and nothing overlaps on the settings page, the lists page or in either view. At the guest's 366 dp the Order row stays horizontal where the 360 dp renders stacked it: "Meistgenutzt" is whole in its segment with some 2 dp to spare on each side, the kit's fit rule at its edge. The shot named `wA02_settings_top` caught the page's first frame, its loader, both times it was taken; the page's top rows are in `wA03`. After the pill tapped in the try-it the Forget row was still disabled in the dump (`id=autocomplete-forget … disabled`): the try-it teaches nothing (§4.8).

**One finding, fixed.** At German 2.0 the term sheet's title was cut — "Begriff bearbeit…" between ✕ and "Fertig". An ellipsis is no layout error, so the sheet's large-text test had not seen it. `ec45777f`: the header takes `stackTitleAtLargeText`, as seven other sheets do, and the suite asserts in German and in Romanian, at 2.0 on 360 × 780, that the title's paragraph is not cut (both failed first). Run 3 shows it: "Begriff bearbeiten" whole on a line of its own under ✕ and "Fertig"; "Editează termenul" whole beside ✕ and "Gata".

**One observation, not this rework's.** On the Markdown settings page the fold's heading breaks inside the word at German 2.0 — "Autovervollständigun / g". It is that page's fold chrome, as §11.11 #4 is, and is on the UI master record's §8 line for it.

**What the fleet guest cannot show**, and so is not verified on a device:

- anything coupled to the soft keyboard — the agent types through the test text input and the guest never raises a keyboard, so the composer across the keyboard's Next key and both docks above the keyboard are held by the suites' faked insets alone;
- TalkBack itself (the suites assert the semantics; the walks read them from the dump);
- the device's own font scale and language (the QA override was used), three-button navigation (the guest has the gesture bar), a 412 × 915 phone;
- the Text view at 300 lines while typing, and the look of the lift during a drag (the flow proves where the row lands).

These are the owner's look on his phone, with §11.11's #5 and #6.

**The closing gate**, on `ec45777f` after run 3: `dart analyze lib test tool test_driver` clean; the whole suite in the seven chunks of `verify` §3, 20,543 passed, 19 skipped; the matcher's benchmark (`--tags benchmark --run-skipped`) inside its ceiling. The two commits after `bdb4ed2a` had each been gated on the suites their edit reaches (§7, row S8); this run is the committed tree in one piece.

Evidence, git-ignored, on the Windows machine: `build/qa/pass/vocabulary_20261206_021048_524_emulator-5556/`, `build/qa/pass/settings_20261206_021218_267_emulator-5556/`, `build/qa/pass/vocabulary_20261206_024344_835_emulator-5556/` and `build/qa/pass/vocabulary_20261206_025325_750_emulator-5556/` — each a `report.json` with its screenshots — and the walks' screenshots in `build/qa/shots/` (`…_wA01_markdown_fold.png` to `…_wD_term_sheet.png`).
