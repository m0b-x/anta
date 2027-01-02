# ANTA for macOS — W7, Alerts on a Mac that does not ring (2026-12-28)

**Status: BUILD, slices 1, 3 and 2 landed, reviewed and answered (`9b1f55db`), A18 landed (`77f4e7e8`), was reviewed twice and answered (`6b01809b`, A30 to A32), slice 4 landed (`083d5f72`), both reviewed, their answers next (A34); `main` with Settings and the calendar's forms is merged in (`65b2acdf`); slice 5 building (A33) — issue #38, branch `feature/38-macos-alerts`, cut on 2027-01-01 from the rehearsal of the notes, the editor and the Calendar page (`deb0a569`); it goes into `main` after those three (program §6).** Program: `docs/macos-program.md`, row W7, P11. Visual spec: `docs/macos-alerts-spec.md`.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Open and deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `calendar-events`, `calendar-ui`, `ui-language`, `anta-context`, `flutter-principles` and, for the seven strings, `l10n`; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md` and `calendar-events/references/surface-rules.md`, "Alerts hub, navigation, export".
- Each slice of §7 goes to one `implementer` in a worktree of its own and to one `reviewer` from its commit. One `design-reviewer` after slice 2. The device pass by a `qa-runner`.
- The strings of all slices are written at once, by the lead, before the first starts: the ARBs have one writer. So are the public seams slice 2 needs in files of W2 and of the kit (§6).

## 2. Why

The Mac arms nothing and rings nothing (P11), but its Alerts page is the phone's: a card per alert across the whole window, a long press as the only way to cancel an alarm, a sound row for a file that is on the phone, permission rows with no permission behind them. And it does not say that the phone is what rings.

## 3. Decisions

A1 to A14 are the `designer`'s recommended options (2026-12-26), taken by the lead under P26 and reversible: the owner's letter for each stands in brackets, as they were asked. A15 on settle what the audit of 2026-12-28 found open. Append-only.

| | Decision | Why |
| --- | --- | --- |
| A1 (A) | One rounded group per day, the digests alike, in one column of 640 at the start | Rows with a switch under a heading, as in Settings |
| A2, A3 (B, C) | The gear stays. The page says "Alerts ring on your phone. This Mac shows and edits them."; without sync "Alerts ring on your phone once sync is on.", with a button to Sync & sharing | Without sync an alert made here never reaches the phone |
| A4 (D) | A crossed-out clock in the row, before the switch, cancels an alarm whose event is removed after it rings; a right-click offers the same. Both ask, both have Undo. Not in the menu bar, an exception to program §5.5: it belongs to one row and nothing is selected | The phone has a long press only |
| A5 (E) | The alarm's sound is shown nowhere, and what is stored is untouched | The Mac can neither name nor play the phone's file |
| A6, A7 (F, G) | Alert settings keeps the two default alerts and the guide; no row for alerts per category | The rest acts on a device that rings; Categories is in the sidebar |
| A8, A9 (H, I) | "6 upcoming" under the title: what is listed and on. The notice cannot be put away | It scrolls off with the list |
| A10, A11 (J, K) | A digest is added by its group's last row. An alert opens beside its row; a default one, in Settings, as a panel | As the date and the time do |
| A12 to A14 (L, M, N) | The digest's panel is as tall as its form; what is off is dimmed to 0.72; the column of times is as wide as the widest | Its small text stays readable |
| A15 | The column is `ShellMetrics.contentMaxWidth`, which exists; new is only `pageColumnInset` 18, shared with W8 | One name for one width |
| A16 | The widest time is that of the whole list, not of each day | Titles of two days stand in one line |
| A17 | A row leaves, and the count falls, as its time passes: one timer to the next time listed, while the page is shown | A window stays open for days; the count is wrong after the first ring |
| A18 | Undo of *Cancel alarm* brings back what the deletion took: marks, skips, the words of single days. Cured for the phone as well, on `main`, before slice 4 | `CreateCalendarEvent(event, alerts)` restores the event alone, and sync carries the rest away everywhere; a button in sight makes it an everyday road |
| A19 | The question whether permission was asked is not stored where nothing was asked: one gate inside `AlertPermissionCheck.afterSave` | A database that goes from a Mac to a phone would silence that phone's first prompt |
| A20 | The guide's stage keeps the phone's alert sheet on a Mac, sound row and words included | P18: the guides are pictures of the phone |
| A21 | The alert's form is told that it stands on the guide's stage by its caller (`AlertEditorSheet.show(sandbox:)`): both forms and the guide's Alerts card hand it on, and a new road from the guide must | The first build knew the guide by the demo event's id, which a new event and a category do not have: one event showed two forms, before and after its Save (the review of slices 1 and 3) |
| A22 | The note that permission was asked is never cleared. One that an earlier Mac, Windows or iPhone build stored stays, and a phone restored from such a backup skips its first prompt at a save | The launch dialog still asks, for each device; a key cleared on a device that cannot ring is a write with no reader. Only Android's two gateways are real, so "the phone rings" and "eight callers prompt" are true of Android alone |
| A23 | A18's cure is built on this branch, not on `main` first: the first commit of slice 4's builder, with its case first. Supersedes A18's "on `main`" | A fix on `main` would be merged into a slice that rewrites the same lines; one commit can be taken onto `main` alone at any time |
| A24 | The page looks again at each time listed, at midnight, and whenever the window comes back into view, active or not; never while another page covers it. A look that fails keeps the list that is shown | A17 named the next time alone: "Today" stood under "Tomorrow" until morning, and a Mac that woke behind another app kept yesterday's rows |
| A25 | The count under the title is of what is stored: it follows a switch when its write has landed, not before | Counting the pressed switch, it vouched for a write that had failed |
| A26 | A row's switch stands beside the row's button, a node after it, as §6 and the spec's §9 say; hover still fills the whole row where that can be had without a button inside a button | The first build put the switch inside the row's ink |
| A27 | With a digest listed there is no empty state, whatever the digest would send (the spec's §5) | The first build showed "Add a reminder…" under a filled group, as the phone does |
| A28 | "Removed after it rings" is told on one's own events alone | A partner's flag removes nothing here. The spec's §3 had no exception |
| A29 | Slice 2's other choices stand: a digest's sending wears the digest's glyph; a digest this build cannot read is no button; each row, then its switch, is a Tab stop, and Space and Return act; the sender and the kind are spoken, not written; *Add digest* is a row of its own; until sync's state is known, and while sync is paused, the notice keeps its first form | |
| A30 | A18 after its two reviews. The event and what hangs on it are captured and deleted in one transaction, by one service method that the page's cancel and the stopped alarm's road both use; where there is no live event of one's own, nothing is deleted. The page says "removed" only with the answer, and offers Undo only then: a cancel that did not happen keeps the row and says no such thing. The notice names its database, and a restore into another is refused | Four reads and then a delete let a pull's mark be tombstoned without being in the notice, and a cache not yet patched wrote an old title back under a fresh stamp; the sentence came before the delete and stayed when it failed, with the alarm still armed |
| A31 | On the phone a pressed switch is put back as before slice 2's answers, by the end of the load under way; on the Mac a press is held until its own write has landed or failed (A25 as written) | The answers' rule stood in the page's shared `_load`: a switch whose write failed stayed wrong longer on the phone |
| A32 | Slice 2's answers as built, their other choices standing: a return from hidden to active reads twice and the later read wins; the few points above and below a switch belong to neither button; a failed look keeps the rows the Mac shows, and the phone's empty list as before | The phone's page is untouched by them but for A31 |
| A33 | Slice 5 gives the alert its place beside its row at every caller but the category form's: that form is Counters and Charts' (W8) and is not on this branch. There the alert's form opens as it does today, until W8 sets the anchor in its small pass once this stream is in `main` | Alerts goes into `main` first and does not wait for W8 (the owner's order for what is left, 2027-01-01) |
| A34 | Slice 4 and the delete with its Undo, after their two reviews (`9fc4afba` to `083d5f72`; 22 findings, nothing stored lost on the ordinary road). **On the phone as well, named:** a cancel confirmed on a page that is then left still offers its Undo, through the Calendar's notice (since A30 the bar waited for the answer, and a page that had gone showed none); a confirmed cancel is decided by the stored row, not by what the bloc happens to hold (before its first load ended it answered "nothing to delete"); a switch's presses are written one at a time, so the last of two quick presses is what is stored; a stopped alarm removes its event only if the stored row still says so. On the Mac: the button, the menu entry and "removed after it rings" are an alarm's row's alone, never a reminder's; a landed press is dropped only by a load that really read its list; a switch whose write fails says "Couldn't save the change"; after a cancelled row has left the keys are on the row that took its place; the button has the label the spec gives it; the Settings search no longer finds Alert settings by rows the Mac's pane lacks. The builder's defaults stand: the notice holds the database's identity, not its name; a failed cancel's message replaces a standing bar, a null never; one id by event; the pass after a changed all-day default runs on the Mac alone | The second code review of what is deleted and restored. Its answers change the bloc's and the service's roads, so one more reviewer reads them. Left: §9 points 6, 8, 10 and 11 as rewritten |

## 4. The spec

`docs/macos-alerts-spec.md`: §1 the toolbar, §2 the column and the notice, §3 the rows, §4 cancelling, §5 states, §6 the digest's form, §7 the alert sheets, §8 the pane, §9 semantics, §10 strings. Where it and §3 above differ, §3 holds. Out of date in it: `pageColumnWidth` (A15); the string `alertsRemovedAfter`, which is `eventRemovedAfterAlert` word for word in the three languages, so six new keys and not seven; the ring on a switch of its own, which the Mac does not draw (D43 of the seam); the digest's heights, which count the 16 under the last group that W5 brings: 515 and 677 hold once W5 is merged in (523 and 685 until then), and German at 1.3 is 548, not 528, for its caption keeps two lines.

## 5. Behaviour

**Must not change**

- The phone at every size: its cards, banners, long press, Missed and Recent, its sheets, strings and routes; the `alerts` suite, `settings/18_alert_settings`, `calendar/04`, `13`, `16` and every widget suite of the area green and unedited.
- Nothing arms, posts or plays here. No scheduling pass opens the database on its own.
- What a switch writes and what a sheet returns. **What the Mac's sheet does not show it does not change**: an alert comes back with the sound and the kind it had, from an event and from a category.
- What is listed, its order, the plan's horizon and caps; ten digests; a partner's alert is theirs, with a read-only switch where it is inherited.
- `SemanticsIds`; `settings-bar-alerts` stays on the page's heading. No table; no setting; no string but the six.

**Deliberately changes, on the Mac only:** A1 to A17, A24 to A29. On the phone as well: A18, and A19 where nothing can ring.

## 6. Facts from the tree

Read on the merged tree of W2 to W4 (2026-12-28), nothing run. Symbols, not lines.

- **The sound is safe already** (`alert_editor_sheet.dart`, `_draft`): it is seeded from the alert and changed by `_pickSound` alone; what is missing is a case that pins it on the Mac. An alarm turned into a reminder drops the event's "remove after it rings": the phone's rule, and the row is in sight.
- **An all-day alert without a time** means "this device's default". The Mac therefore shows and lists its own 09:00 for an alert the phone rings at the phone's default, and changing the default here moves what this Mac says of every such alert (`_publishAlertDefaults`). See §9, 1.
- **The list is planned from this Mac's settings**: the all-day minute, the reach over a partner's alerts, the week's first day. It can state a time, a row or a count the phone will not send.
- **`AlertPermissionCheck.afterSave`** is called by the hub, the Report, the event flow (twice), a shared category, the category form, a check's form and a check's page: hence one gate inside it, by `AlertScheduler.deviceCanDeliver`.
- **`_cancelRemovable`** restores the row's copy of the event from the last load. `CalendarEventService.captureCascade` and `restoreCascade`, with `RestoreRemovedEvent`, are the road that brings everything back; the event is to be taken from the bloc's state at the confirm, as `_toggle` does.
- **Toolbar:** `SettingsAppBar` needs an optional subtitle and then `ToolbarTitle`, whose `AppBarHeading` has no identifier: it needs one, or five lines of the `mac` flows lose the page.
- **The line under a scrolled bar** is `_ScrollEdge` in `list_column_body.dart`, private, and `ListColumnBody` wants a list's keys: made public once, for W8 too.
- **The row's switch** of 39 × 24 in 36 is `_RowSwitch` in `form_rows/row_pieces.dart`, private: made public once, for W8 and W9 too.
- **The row** is `ContentRowShell`, not flat: ground, corners, divider, focus ring, `onSecondaryClick`, 14 after a group. The ring draws only for an `InkWell` directly under it, so the switch and the cancel button stand beside that `InkWell`.
- **The partner's mark** has values of its own here (20, icon 11): `RowMetrics.partnerAvatarRadius` also feeds the notes' and the Calendar's marks. Its contrast is walked against `rowGroup` on the Mac.
- **The notice** reads the sync state as the sidebar's row does (`SyncBloc`, `LoadSyncStatus`, guarded by `isRegistered`). The second form: signed out, unavailable, or a read status without a binding; anything else the first; the button in the first and third.
- **Not asked for on the Mac:** `recentEntriesOrEmpty` and the `PermissionsBloc`: a database that came from a phone has settled rows.
- **The digest's form can hug alone**, without W5: `contentForm`, `MainAxisSize.min` and `Flexible` on the Mac, as `category_editor_sheet.dart` does. The Report opens the same form.
- **Two lists of search words** name the absent rows: `settings_hub_page.dart` and `calendar_settings_page.dart`; both are W9's to rewrite.
- **`mac/03_pushed_page`** proves "a page over the window" by this page's gear: W9 turns it red when Settings becomes a panel, and gives it another page.
- **Nothing would notice** on the phone: a wrong gate of the first permission prompt (A19), and the Undo (A18). Both get their case first.

## 7. Slices

| | Goal | Owns | Needs | Proofs of its own |
| --- | --- | --- | --- | --- |
| 1 | What the Mac writes and says of an alert: no sound, no permission line, the phone's words, A19 | `alert_editor_sheet.dart`, `alert_type_row.dart`, `alert_permission_check.dart` | the strings | An alarm with a `content://` sound through Done, to a reminder and back, for an event and for a category; `alert_notifications_asked` after each caller; the phone's cases as they are |
| 2 | The page: toolbar, column, notice, rows, states, A16, A17 | `alerts_page.dart`, a new file for the Mac's list and row | the seams of §6 | A Mac suite (five states of sync, the count, off, partner, inherited, no Recent read); a picture at 1280 and at 700 in `ro`; a new `mac` flow; `00`, `03`, `07`, `65` |
| 3 | The digest's form hugs | `digest_editor_sheet.dart` | — | Its height with and without *On*, the top fixed; 480 high scrolls; the quit's and the presenter's suites; `alerts/04` on the emulator |
| 4 | Cancelling, and the pane | the cancel road in `alerts_page.dart`, `alert_settings_page.dart` | 2; A18 on `main` | Marks and a skip back after Undo; none of it on a partner's row; `settings/18`, `calendar/16`; a cancel and its Undo by hand on a build |
| 5 | The alert beside its row, *Custom* and the time as steps | `event_alert_rows.dart`, `alert_offset_sheet.dart`, the anchor in `alert_editor_sheet.dart` and at its eight callers | W5's slices 1 and 5, W8's category form | ← and Esc one step back; a click outside keeps the draft and never closes the form beneath; a partner's event, three steps; `calendar/04`, `13` |

Slice 5 is best given to whoever builds W5's fifth.

## 8. Definition of done

Each slice: the gate (`verify` §0), its proofs, its review answered. At the close: the `mac` suite whole on a build; the phone's `alerts` suite and the flows of §5; a `design-reviewer` over the matrix (en, de, ro; light, dark; zoom 1.0, 1.3, 2.0; 1280 × 800 and 700 × 480); the references (`mac-shell.md`, `surface-rules.md`, `feature-areas.md`); a pull request.

## 9. Open and deferred

1. **The owner's: what the Mac says of an all-day alert without a time.** A — this Mac's default time, as built. B — "at your phone's default time", with no time in the column. A until the owner says; a time written here would change the phone.
2. **An alert clicked here shows its day in the Calendar, and Go ▸ Back does not return** (P19): the seam's, in `docs/macos-program.md`.
3. **An error is shown as an empty list, or as a ring that does not end**, on both devices: the page cannot tell the two apart.
4. **A digest switched off on the phone while its form stands open here** is switched on by Save: the form carries the state it opened with, on the phone too.
5. **The owner's: what the notice says on a Mac with no phone in its space.** It says "Alerts ring on your phone", as for any database that syncs, and nothing rings anywhere. A third wording needs new words in three languages.
6. **A switch whose write fails** stays where it was pressed until the page looks again, on the phone (found, not cured; the count no longer vouches for it, A25). On the Mac it goes back at once and says so (A31, A34).
7. **The notice's button may drop under its text in German** in the system's font, and the list then moves by a line when sync's state arrives: for the design review, at 700 wide.
8. **The all-day default changed from this page's gear** runs a pass on the Mac, so the times behind the panel follow (slice 4). On the phone it runs none: an armed all-day alert keeps its old time until the next pass (found, not cured).
9. **Undo of a cancel, what it does not bring back:** a standing snooze and the event's rows under "Missed and Recent" (their registrations are deleted for good; the planned rings are rebuilt). Older than the port, on the phone as well.
10. **Undo within its 3 seconds writes over what another device did meanwhile** (an alert added there is tombstoned, a day un-skipped there is skipped again); and a mark's status or an alert's mode that this build does not know is written back as another. Older than the port, the stopped alarm's road as well. Not cured. An Undo after the event's category was deleted meanwhile puts the event back on a dead category: it draws as Other and is not stored as Other. The notice is checked against the open database at the Undo, not when it is shown, and a backup restored into the same database within its five minutes is written over by a pending Undo.
11. **Words for the last stream:** a cancel or an Undo that could not be done says "Couldn't save the change" (`categoryChangeFailed`) until it has words of its own; a label for the cancel button that names its event; a caption for Alert settings on the Mac, whose pane has the defaults alone; the guide's intro "Tap a page". **On the phone, found and left:** a reminder's row of an event that is removed after its alarm says "removed after it rings" and cancels on a long press, as the alarm's does.
