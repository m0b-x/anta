# ANTA for macOS — W7, Alerts on a Mac that does not ring: the visual spec (2026-12-26)

The Alerts page, the digest's form, the alert sheets and the Alert settings pane, for P1, P11, P15 and P19 of `docs/macos-program.md`, from real-font renders of the surfaces as the Mac shows them today and of a prototype on the app's own tokens. It builds on W5's spec (the panel, the popover, the pickers) and W9's (the Settings panel and the kit's rows) and repeats neither. Everything here holds while `MacLayout.active` is true and for nothing else: a constant that has a phone value becomes a getter that answers by layout. Lengths are logical pixels. Tolerance is ±1 unless a line says otherwise; text widths are ±10 % (the system font is up to 10 % wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "clamped" means the text's scale stops at `ShellMetrics.toolbarMaxTextScale`, 1.34. New constants are written **bold**, with their file. There is no new shared primitive: the page's two card widgets become one private row on `ContentRowShell`.

The Mac arms, posts and plays nothing. It reads the plan the scheduler lists for a device that cannot deliver, and writes alerts and digests, which sync.

## 1. The toolbar

| Element | Token | Value | Constant |
| --- | --- | --- | --- |
| Bar | `pageGround`; a line `rowDivider` once the list has scrolled | 52 | `AppBarMetrics.toolbarHeight`, `ListColumnBody` |
| Title, subtitle | `ToolbarTitle` | the name; "6 upcoming" | as built, clamped |
| Alert settings | `settings_rounded`, `onSurfaceVariant`, 12 from the end | 28 × 28, glyph 18 | `toolbarDetailPadding`, `AppBarMetrics.glyphSize` |

- The subtitle counts what is listed under the days and switched on: alerts and digest sendings, a partner's included. With none it says "0 upcoming"; while loading it is empty and keeps its line.
- The gear keeps its id and tooltip and opens the Settings panel at Alert settings. There is no ⋮ menu: it would hold one entry.
- Nothing is added from the toolbar. An event's alert is added in the event; a digest by the last row of its group.
- `SettingsAppBar` gets an optional `subtitle`. With one it draws `ToolbarTitle` on the Mac and sets `excludeHeaderSemantics`; the phone ignores it.

## 2. The column and the notice

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Column | at the content area's start | 640; under that the area's width | **`ShellMetrics.pageColumnWidth`** 640 (`shell_metrics.dart`) |
| Group's edge | rounded group on `rowGroup` | 18 from the area's start, 16 from the column's end: 606 wide | **`ShellMetrics.pageColumnInset`** 18 (`shell_metrics.dart`); `RowMetrics.groupInset` |
| Text outside a group: notice, DIGESTS, days | in line with the toolbar's title | 22 | `pageColumnInset` + `RowMetrics.sectionLabelInset` |
| Under the toolbar; at the end | — | 6; 8 | — |
| Notice, glyph | `info_outline_rounded`, `onSurfaceVariant`, centred on the first line | 16, starts at 22 | **`alertNoticeGlyph`** 16 (`shell_metrics.dart`) |
| Notice, text | 13 / w400 `onSurfaceVariant`, wraps, never cut | 8 after the glyph; 14 under it | `RowMetrics.titleFontSize`, `groupGap` |

The scroll view takes the whole area, so the wheel works everywhere and the scroll bar stands at the window's edge; only the rows keep to the column.

The notice is the first thing in the list and scrolls with it. It has no box and no ✕, and it stores nothing. It has two forms:

| When | Text | At its end |
| --- | --- | --- |
| This database syncs, or that is not known yet | "Alerts ring on your phone. This Mac shows and edits them." | — |
| Signed out, or a read status without a binding | "Alerts ring on your phone once sync is on." | text button **Sync & sharing**, 13 / w600 `primary`, 28 high, opens that pane |
| Sync cannot run on this Mac (`SyncUnavailable`) | the second text | — |

It reads the state the sidebar's sync row reads. A paused sync keeps the first form: the sidebar says why.

## 3. The rows

One row for a digest, an alert and a digest's sending. The days' rows and the digests stand in rounded groups, radius 10, one group per day, 14 between groups; no `Card`, no elevation.

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Row | on `rowGroup` | at least 50 high, padding 6 above and below, 16 at the start, 12 at the end; grows with the zoom (59 at 1.3, 84 at 2.0) | `RowMetrics.twoLineMinHeight`; **`alertRowEnd`** 12 (`row_metrics.dart`) |
| Time (days only) | 13 / w600 `onSurface`, tabular figures, never wraps | a slot as wide as the widest time of the day in this locale, clock and zoom: 59 for "11:00 AM", 45 for `de` at 1.3 | measured once per build of the list |
| Leading glyph | event: the category's bare tinted icon; digest: `summarize_rounded` `primary` | 18, centred in a slot of 20; gap 10 on both sides | `RowMetrics.glyphSize`, `gap`; **`alertGlyphSlot`** 20 (`row_metrics.dart`) |
| Title | 13 / w500 `onSurface`, one line, ellipsis | — | `titleFontSize` |
| Second line | 11.5 / w400 `onSurfaceVariant`, one line, ellipsis | 2 under the title | `secondLineFontSize` |
| Kind, before the second line of an alert | `alarm_rounded` `primary` for an alarm, `notifications_active_rounded` `onSurfaceVariant` for a reminder | 12, gap 4 | **`alertKindGlyph`** 12 (`row_metrics.dart`) |
| Switch | the stock `Switch` at 0.75, target 36 high | 39 × 24 | `FormMetrics.switchScale` |
| Divider | `rowDivider` | from 46 between digests (their title), from 16 between a day's rows | **`dividerIndentWithSlot`** 46 (`row_metrics.dart`); `dividerIndentPlain` |
| Day | 13 / w600 `primary` | at 22, 6 under it | `titleFontSize`, `sectionLabelBottomPadding` |
| Add digest | `add_rounded` 18 and label 13 / w500, `primary` | 40 high, the last row of the group; absent at ten digests | `FormMetrics.rowMinHeight` |

**What the second line says**

| Row | Text |
| --- | --- |
| Digest, on | its schedule · its next day ("Weekly on Sunday, 6:00 PM · next Mon, Dec 28") |
| Digest, off or unreadable | its schedule; as on the phone |
| Alert | when; "· From {category}" for an inherited one |
| Alert of an event that is removed | when · "removed after it rings" |
| Digest's sending, under its day | what it holds ("6 events next week"); no kind, no switch |

**What a click opens**: a digest and its sending the digest's form; an alert its day in the Calendar with the details open (`AppNavigator.toCalendarOccurrence`). The switch is a target of its own.

**States**

| State | Drawn |
| --- | --- |
| Hovered | `hoverColor` over the whole row, clipped by the group's corners |
| Focused | `FocusRing` 2 `primary` inside the row's edge, radius 10 at the group's ends, square between |
| Pressed | the ink, as today |
| Off: a digest or an alert | time, title, second line and kind glyph `onSurface` at 0.72 (`FormMetrics.switchedOffTextAlpha`); the leading glyph at 0.5; the switch full. On and off have one height |
| A partner's alert | the same row; the icon 11 inside a ring of 20, line 1.5, both in the category's colour through `MarkerContrast.atLeast`, or the partner's avatar at 20 by the setting. An inherited one keeps its read-only switch |

Off text is `onSurface`, not `onSurfaceVariant`: at 0.72 the second falls to 4.2 : 1 on the light group.

## 4. Cancelling an alarm whose event is removed

- The row shows a button before its switch: `alarm_off_rounded`, `onSurfaceVariant`, 28 × 28, glyph 18, 6 from the switch, tooltip "Cancel alarm". It is there at rest, not on hover.
- A right-click on that row opens a menu with the one entry *Cancel alarm*, destructive. No other row has a context menu.
- Both open the phone's confirmation with its sentence, then delete the event with the phone's Undo. There is no long press on the Mac.
- A partner's event has neither.
- It is not a command of the menu bar: it belongs to one row and there is no selection. This is a declared exception to §5.5 of the program.

## 5. The page's states

| State | Drawn |
| --- | --- |
| Loading | the toolbar at once; a ring in the middle of the area; no notice yet |
| No alerts, no digests | notice, DIGESTS with *Add digest* alone, under it `ColumnEmptyState` (`notifications_none_rounded`, `alertsEmptyDesc`) centred in the column |
| No digests | the group holds *Add digest* alone |
| Only digests | their sendings under the days; no empty state |
| Several weeks | the same list; days do not pin |
| Error | as built: a list that cannot be read shows as empty. The page has no way to tell the two apart on either device, and none is added here |

Never on the Mac: Missed, Recent, the banners, a snoozed row, the test alarm, the quick alarm. Their entries are not read. Saving a digest skips the permission check.

## 6. The digest's form

| Element | Value |
| --- | --- |
| Container | W5's panel, 480, which hugs its content and grows downwards, the top fixed; `form` gets this as `contentForm` has it. Today it fills 720 |
| Height | 515 at 1.0 with every row; 528 at 1.3 (`de`), 677 at 2.0 (`ro`); at a window of 480 it is 400 and scrolls |
| Header | ✕, the title, **Save** as the phone's text button, ⌘↩; the guard is the phone's |
| Rows | the phone's, in its order; the name is not focused at opening |
| Categories | the category picker as a popover beside its row |
| Shows, Every, On, Covers | the phone's menus at the row |
| At | the time popover beside its row |
| Delete digest | the phone's dialog |

*On* comes and goes with *Every*, under the row that was clicked: the panel's bottom moves by one row, nothing above does.

## 7. The alert sheets

| Sheet | Container | Height at 1.0 · 1.3 · 2.0 |
| --- | --- | --- |
| Alert of an event, with *Remove after it rings* | popover, 320, beside its row | 339 · 446 · 650 |
| — without it | the same | 264 · 314 · 434 |
| Alert of a category, two *When* rows and a time | the same | 346 · 432 · 632 |
| Custom | second step in its place, ← | 188 · 193 · 209; all-day 147 · 152 · 168 |
| Time of day | the time pad as a second step, ← | W5's |
| A default alert, from Settings | W9's panel, 480 | — |

- **Rows on a Mac**: Type, When (or its two and the time), Remove after it rings, Remove alert. Type and When stay whole: the alert rings on the phone.
- **Alarm sound is absent**, in every alert sheet. The sound is a file of the phone; the Mac can neither name it nor play it. `AlertSoundSheet` never opens here.
- **What the sheet does not show it does not change.** Done writes the alert with the sound it came with, also after a change from alarm to reminder and back; a new alert names none and rings with the sound set on the phone.
- The line about the full-screen permission is absent and no room is kept for it (`alarmWarning: null`). The type's caption keeps the height of the longer of its two texts, so a change of type moves nothing.
- After Done nothing counts down and no permission is asked.

## 8. The Alert settings pane

These settings are this device's own. The pane stays, with what still does something here:

| Row | On the Mac |
| --- | --- |
| Timed events, All-day events | stay: they decide the alert a new event made on this Mac starts with |
| Alarm sound, Snooze length, Upcoming alarm notice, Silence after | absent, with their group: only a ringing device reads them |
| Permissions, Test alarm, the note on force stopping | absent, with their group |
| Alerts per category | absent: Categories is in the sidebar (W9's rule) |
| Get reminded | stays, without its caption, which names permissions and the quick alarm |

An absent row takes its search keywords with it, in the Settings search and in Calendar settings. The values stored are not touched. Rows 50 and 40 high, as W9's kit.

## 9. Semantics

- Notice: one node, its text; the button beside it a node of its own, new id `alerts-notice-sync`.
- Row: one button node: time, title, kind, second line, "From {name}" for a partner; the switch and the cancel button are nodes after it. The cancel button: role button, label *Cancel alarm*, new id `alerts-cancel-<event id>`.
- DIGESTS and each day: headings of level 2. The toolbar's title is the page's heading, the subtitle a node after it.
- Tab order: gear, notice's button, then each row, its cancel button, its switch. Enter and Space act on what has the ring.
- Every id of the phone stays on the same control.

## 10. Strings

New keys, or keys of their own beside the phone's (`Mac` at the end); the phone's strings do not change.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `alertsUpcomingCount` | {count} upcoming | {count} anstehend | {count} viitoare |
| `alertsMacNotice` | Alerts ring on your phone. This Mac shows and edits them. | Erinnerungen klingeln auf deinem Telefon. Dieser Mac zeigt und bearbeitet sie. | Alertele sună pe telefon. Acest Mac le arată și le editează. |
| `alertsMacNoticeNoSync` | Alerts ring on your phone once sync is on. | Erinnerungen klingeln auf deinem Telefon, sobald die Synchronisierung an ist. | Alertele sună pe telefon după ce activezi sincronizarea. |
| `alertsRemovedAfter` | removed after it rings | wird nach dem Klingeln entfernt | se elimină după ce sună |
| `eventAlertNotifyHintMac` | A notification on your phone, with Snooze and Done. Silent mode and Focus apply. | Eine Mitteilung auf deinem Telefon, mit Schlummern und Erledigt. Lautlos und Fokus gelten. | O notificare pe telefon, cu Amână și Gata. Modul silențios și Focus se aplică. |
| `eventAlertRingHintMac` | Rings on your phone until you stop or snooze it. | Klingelt auf deinem Telefon, bis du stoppst oder schlummerst. | Sună pe telefon până o oprești sau o amâni. |
| `eventAlertRemoveAfterHintMac` | The event is deleted once you stop the alarm on your phone. | Der Termin wird gelöscht, sobald du den Alarm auf dem Telefon stoppst. | Evenimentul se șterge când oprești alarma pe telefon. |

Absent on the Mac: `eventAlertFullScreenOff`, `alertsForceStopNote`, `alertsTestAlarm*`, `alertSound*`, `alertsSound*`, `alertsSnooze*`, `alertsNoticeLead*`, `alertsSilenceAfter*`, `alerts…OffBanner`, Recent and its outcomes, `quickAlarm*`, `calendarGuidePageAlertsCaption` on this pane. W9's Mac forms of `alertSoundPhoneDefault` and `alertSoundUnavailable` are not needed. Unchanged: `alertsCancelAlarm`, `alertsCancelAlarmConfirm`, `alertsEmptyDesc`, `categoryAlertsHint`, the digest's strings, the two defaults' captions.

## 11. What stays

The phone at every size: its cards, its banners, its long press, its sheets, every string and route. What the hub lists and in which order, the horizon of the plan, the cap of ten digests. What a switch writes. The rows inside each sheet and their order. The palette, `SurfaceRoles`, every identifier. No setting is added.

## 12. Lettered defaults

| | Taken | The alternative |
| --- | --- | --- |
| A | One rounded group per day, rows 50 high | a card per alert, as on the phone; or flat rows with lines |
| B | The gear stays and opens Settings at Alert settings | no gear, only ⌘, |
| C | Without sync the notice says so and leads to Sync & sharing | the one sentence always |
| D | A button in the row cancels an alarm whose event is removed; a right-click too | the words "Cancel alarm" in place of the glyph |
| E | The alarm's sound is not shown | a row, not clickable: "Sound: chosen on the phone" |
| F | The settings pane stays with two defaults and the guide | no pane; the two rows in Calendar settings |
| G | Alerts per category is not in the pane | it stays and opens Categories |
| H | The subtitle counts what is still to come and is on | the next alert's day and time |
| I | The notice always stands, and scrolls away with the list | a ✕ that puts it away for good |
| J | A digest is added by the row in its group only | a + in the toolbar too |
| K | An alert opens as a popover beside its row; a default one, in Settings, as a panel | a panel everywhere |
| L | The digest's panel is as tall as its form | 720 always |
| M | Off rows are dimmed by 28 %, the text stays readable | 50 %, as on the phone |
| N | The time column is as wide as the widest time | a fixed 64 |
