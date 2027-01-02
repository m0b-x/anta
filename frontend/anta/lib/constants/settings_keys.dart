class SettingsKeys {
  // Onboarding
  static const String onboardingCompleted = 'onboarding_completed';

  // Font settings
  static const String previewFontSize = 'preview_font_size';
  static const String editorFontSize = 'editor_font_size';

  // App settings (from app_settings_bloc)
  static const String locale = 'locale';
  static const String themeMode = 'theme_mode';

  // Date settings
  static const String dateFormat = 'date_format';
  static const String defaultDateFormat = 'MMMM d, yyyy';

  // Markdown settings
  static const String markdownShortcuts = 'markdown_shortcuts';
  static const String customShortcuts = 'custom_shortcuts';

  // Control settings (migrated from SharedPreferences)
  static const String folderSwipeEnabled = 'folder_swipe_enabled';
  static const String noteSwipeEnabled = 'note_swipe_enabled';
  static const String confirmDelete = 'confirm_delete';
  static const String autoSaveEnabled = 'auto_save_enabled';
  static const String autoSaveInterval = 'auto_save_interval';
  static const String showNotePreview = 'show_note_preview';

  /// How a labelled row draws its colour (a `LabelStyle` name) — the trailing
  /// dot or the leading edge stripe. Rendering only: it changes nothing about
  /// what a label is or how it is stored.
  static const String labelStyle = 'label_style';
  static const String defaultLabelStyle = 'dot';

  static const String showStatsBar = 'show_stats_bar';
  static const String defaultNotesSortOrder = 'default_notes_sort_order';
  static const String hapticFeedback = 'haptic_feedback';

  // Editor settings
  static const String liveMarkdownRendering = 'live_markdown_rendering';
  static const String showLineNumbers = 'show_line_numbers';
  static const String wordWrap = 'word_wrap';
  static const String showCursorLine = 'show_cursor_line';
  static const String autoBreakLongLines = 'auto_break_long_lines';
  static const String previewWhenKeyboardHidden =
      'preview_when_keyboard_hidden';
  static const String scrollCursorOnKeyboard = 'scroll_cursor_on_keyboard';
  static const String previewModeEnabled = 'preview_mode_enabled';

  // Vocabulary autocomplete settings
  static const String vocabularySuggestionsEnabled =
      'vocabulary_suggestions_enabled';
  static const String vocabularyTriggerChar = 'vocabulary_trigger_char';

  /// `starts`, `smart` or `loose` — a `VocabularyMatching` name.
  static const String vocabularyMatching = 'vocabulary_matching';

  /// How many pills the bar shows: one of
  /// `VocabularyMatchOptions.limitChoices`.
  static const String vocabularyMaxSuggestions = 'vocabulary_max_suggestions';
  static const String vocabularySpaceAfterInsert =
      'vocabulary_space_after_insert';

  /// `listed` or `most_used` — a `VocabularyOrder.storedName`.
  static const String vocabularyOrder = 'vocabulary_order';

  /// Whether an ordinary word is completed as it is typed, without the
  /// trigger character.
  static const String vocabularySuggestWhileTyping =
      'vocabulary_suggest_while_typing';

  /// The learned use of each term and the remembered picks, one JSON value
  /// (`VocabularyLearning.encode`). Read and written only over the database
  /// the vocabulary service was opened on, never through the editor's keyed
  /// bundle; a backup carries it as it carries every other setting.
  static const String vocabularyLearning = 'vocabulary_learning';

  /// `list` or `text` — a `VocabularyEditorMode` name: the view the list
  /// editor was last used in.
  static const String vocabularyEditorMode = 'vocabulary_editor_mode';

  // Money ledger settings
  /// Master switch for the `$`-prefixed money ledger syntax. Off by
  /// default — the toolbar shortcuts still insert their text, but `$`
  /// lines render as plain text on both surfaces and the calendar
  /// summary stays empty until this is enabled.
  static const String moneyLedgerEnabled = 'money_ledger_enabled';
  static const String moneyStartCents = 'money_start_cents';
  static const String moneyCurrencySymbol = 'money_currency_symbol';
  static const String moneyCurrencySuffix = 'money_currency_suffix';

  /// Prefix for per-note currency overrides: `money_note_currency_<noteId>`
  /// stores `symbol` or `symbol|suffix`; absent = inherit the global
  /// currency (mirrors the `note_bar_<noteId>` override precedent).
  static const String moneyNoteCurrencyPrefix = 'money_note_currency_';

  // Markdown colour settings
  /// User-defined colours for `{name:text}` and `==name:text==`, stored
  /// as `name=aarrggbb;name=aarrggbb`. Absent/empty means presets only.
  /// Decoded by `MarkdownColorPalette.decode`.
  static const String markdownCustomColors = 'markdown_custom_colors';

  // Preview settings
  static const String showPreviewScrollbar = 'show_preview_scrollbar';

  /// Comma-separated ids of the markdown settings sections the user left
  /// folded. Stores the *collapsed* set so the empty default keeps every
  /// section open, exactly as before the state was persisted.
  static const String markdownSectionsCollapsed = 'markdown_sections_collapsed';

  // Toolbar settings
  static const String toolbarShortcutRatio = 'toolbar_shortcut_ratio';
  static const String toolbarSplitEnabled = 'toolbar_split_enabled';

  /// Whether undo and redo stand outside the utility scroller. The pinned
  /// pair costs 96 dp of a 360 dp bar; off, they are utility buttons like
  /// the rest and the pair's 96 dp go back to the strips — shared by the
  /// ratio in split mode, all of it to the single row.
  static const String toolbarUndoRedoPinned = 'toolbar_undo_redo_pinned';
  static const String toolbarUtilityConfig = 'toolbar_utility_config';

  /// The Generator's sheet as it was last left, a `GeneratorConfig` in JSON.
  static const String generatorConfig = 'generator_config';

  /// The most lines one press of the Generator writes.
  static const String generatorMaxLines = 'generator_max_lines';

  // Preview performance settings
  static const String previewLinesPerChunk = 'preview_lines_per_chunk';

  // Calendar settings
  static const String calendarMaxDayBars = 'calendar_max_day_bars';
  static const String holidayProfile = 'holiday_profile';

  /// Maximum characters allowed in an event description. Enforced by the
  /// editor sheet's save guard, not by truncation — a description is markdown
  /// the user typed, so going over blocks Save and says so rather than
  /// silently dropping the tail.
  static const String eventDescriptionLimit = 'event_description_limit';

  /// Whether the event form offers a category for a new event from its
  /// title. Read by the form and the settings page only — never part of the
  /// calendar page's one-statement load, which draws nothing from it.
  static const String eventCategorySuggestions = 'event_category_suggestions';

  /// Whether a date picked on the single-date picker's wheel answers at once,
  /// as it did before the wheel returned to the month grid. Read by the
  /// picker and the settings page only, like [eventCategorySuggestions].
  static const String datePickerWheelSetsDate = 'date_picker_wheel_sets_date';

  // Calendar appearance settings
  static const String calendarTodayStyle = 'calendar_today_style';
  static const String calendarMarkerStyle = 'calendar_marker_style';
  static const String calendarWeekStart = 'calendar_week_start';

  /// Explicit ARGB accent for today/selected highlights. Empty/absent means
  /// "follow the theme's primary color".
  static const String calendarAccentColor = 'calendar_accent_color';
  static const String calendarHighlightWeekends = 'calendar_highlight_weekends';
  static const String calendarShowWeekNumbers = 'calendar_show_week_numbers';

  /// Whether the removable filter chips row is drawn above the grid while a
  /// grid filter is active.
  static const String calendarShowFilterChips = 'calendar_show_filter_chips';

  /// How many runs of saved-filter chips the Filters sheet draws at its top.
  static const String calendarSavedFilterChipRows =
      'calendar_saved_filter_chip_rows';

  /// Recently used custom event colors (comma-separated ARGB ints,
  /// most-recent-first). **Retired** in favour of [calendarCustomColors]:
  /// `CalendarPaletteService` reads it once to fold the colors a user had
  /// already reached for into the permanent palette, then clears it. Never
  /// written again.
  static const String recentEventColors = 'recent_event_colors';

  /// The user's own calendar swatches (comma-separated ARGB ints, in the
  /// order they were added). Rendered after the built-in swatches on every
  /// colour surface; built-ins are never stored here, so a change to
  /// `CalendarColors.swatchPalette` still reaches existing installs.
  static const String calendarCustomColors = 'calendar_custom_colors';

  /// Which window the upcoming agenda covers (`AgendaPeriodMode` name):
  /// rollingDays / wholeYear / restOfYear. Parsed with a forward-compatible
  /// fallback to `rollingDays`, which is what [calendarUpcomingRangeDays]
  /// alone used to mean.
  static const String calendarUpcomingPeriodMode =
      'calendar_upcoming_period_mode';

  /// Last look-ahead window (in days) used in the upcoming events sheet.
  /// Applies only while [calendarUpcomingPeriodMode] is `rollingDays`.
  static const String calendarUpcomingRangeDays =
      'calendar_upcoming_range_days';

  /// Priorities selected in the upcoming agenda, as a sorted CSV on the
  /// 1-is-highest scale. An empty value means "all priorities"; an absent
  /// key means "never set". (A superseded `calendar_upcoming_min_priority`
  /// threshold key is folded into this one by the v18 migration.)
  static const String calendarUpcomingPriorities =
      'calendar_upcoming_priorities';

  /// Explicit agenda date range as `yyyyMMdd|yyyyMMdd`, empty when the
  /// preset look-ahead window is in use.
  static const String calendarUpcomingCustomRange =
      'calendar_upcoming_custom_range';

  /// Last search text typed in the upcoming agenda.
  static const String calendarUpcomingQuery = 'calendar_upcoming_query';

  /// Whether the upcoming agenda lists public holidays alongside events.
  static const String calendarUpcomingShowHolidays =
      'calendar_upcoming_show_holidays';

  /// Whether the upcoming agenda lists configured fasting days alongside
  /// events.
  static const String calendarUpcomingShowFasting =
      'calendar_upcoming_show_fasting';

  /// How the upcoming agenda presents events (`AgendaEventDisplay` name):
  /// everyOccurrence / perEvent / summary. Parsed with a forward-compatible
  /// fallback to `everyOccurrence`.
  static const String calendarUpcomingEventDisplay =
      'calendar_upcoming_event_display';

  /// **Legacy, read-only.** Superseded by [calendarUpcomingEventDisplay]; read
  /// only when that key is absent, mapping `true` to `perEvent` and `false` to
  /// `everyOccurrence` so nobody's configuration resets on update. Never
  /// written again.
  static const String calendarUpcomingCollapseRecurring =
      'calendar_upcoming_collapse_recurring';

  /// How the upcoming agenda presents fasting days (`AgendaFastingDisplay`
  /// name): everyDay / periods / summary. Parsed with a forward-compatible
  /// fallback to `periods`.
  static const String calendarUpcomingFastingDisplay =
      'calendar_upcoming_fasting_display';

  /// **Legacy, read-only.** Superseded by [calendarUpcomingFastingDisplay];
  /// read only when that key is absent, mapping `true` to `periods` and
  /// `false` to `everyDay` so nobody's configuration resets on update. Never
  /// written again.
  static const String calendarUpcomingCollapseFasting =
      'calendar_upcoming_collapse_fasting';

  /// How the upcoming agenda presents public holidays (`AgendaHolidayDisplay`
  /// name): everyDay / summary. Parsed with a forward-compatible fallback to
  /// `everyDay`. A new axis rather than a replacement, so unlike
  /// [calendarUpcomingFastingDisplay] it has no legacy key to fall back on.
  static const String calendarUpcomingHolidayDisplay =
      'calendar_upcoming_holiday_display';

  /// Whether the upcoming agenda's window restarts from the calendar's
  /// selected day instead of always starting today.
  static const String calendarUpcomingFollowSelectedDay =
      'calendar_upcoming_follow_selected_day';

  /// Which events the upcoming agenda lists (`AgendaEventType` name):
  /// all / recurring / oneTime / none. Parsed with a forward-compatible
  /// fallback to `all`.
  static const String calendarUpcomingEventType =
      'calendar_upcoming_event_type';

  /// Category-id allowlist for the upcoming agenda, as a sorted CSV. Empty =
  /// every category (the filter off).
  static const String calendarUpcomingCategories =
      'calendar_upcoming_categories';

  /// Which mode the calendar's bottom panel was left in (day / timeline /
  /// upcoming). Parsed with a forward-compatible fallback.
  static const String calendarPanelMode = 'calendar_panel_mode';

  /// Which presentation the agenda summary cards' drill-down sheet was left in
  /// (`AgendaDayListMode` name): list / month / year. Parsed with a
  /// forward-compatible fallback to `list`.
  static const String calendarDayListMode = 'calendar_day_list_mode';

  /// The calendar overview's category-id allowlist from before its filter
  /// row ([calendarOverviewFilters]), as a sorted CSV; empty = every
  /// category. Read only while that row is absent, for the one conversion
  /// into it; never written or deleted (§5.3 of
  /// `docs/calendar-linked-views-roadmap.md`).
  static const String calendarOverviewCategories =
      'calendar_overview_categories';

  /// The calendar overview page's own filter, in `CalendarGridFilters.encode`'s
  /// grammar: the narrowing axes alone, never Missed only (D28 of
  /// `docs/calendar-linked-views-roadmap.md`), and the literal `{}` once
  /// cleared, so the row is never empty once written. Replaces
  /// [calendarOverviewCategories], which is read once for the conversion
  /// while this is absent and never written again.
  static const String calendarOverviewFilters = 'calendar_overview_filters';

  /// Which presentation the calendar overview page was left in
  /// (`AgendaDayListMode` name). Parsed with a forward-compatible fallback to
  /// [defaultCalendarOverviewMode].
  static const String calendarOverviewMode = 'calendar_overview_mode';

  /// The overview list's period, as `OverviewPeriod.encode` writes it:
  /// `thisYear` or `preset:<name>`. Absent — the default — is this year; a
  /// custom span or a past year is never stored, so the next launch opens on
  /// this year.
  static const String calendarOverviewPeriod = 'calendar_overview_period';

  /// The overview list's order (`OverviewOrder` name). Parsed with a
  /// forward-compatible fallback to [defaultCalendarOverviewOrder].
  static const String calendarOverviewOrder = 'calendar_overview_order';

  /// Whether the overview list shows every occurrence or one row per event
  /// (`OverviewRows` name). Parsed with a forward-compatible fallback to
  /// [defaultCalendarOverviewRows].
  static const String calendarOverviewRows = 'calendar_overview_rows';

  /// Whether the overview lists public holidays beside the events
  /// (`'true'` / `'false'`). The overview's own switch, never the grid's
  /// filters.
  static const String calendarOverviewShowHolidays =
      'calendar_overview_show_holidays';

  /// Whether the overview lists the configured fasts beside the events
  /// (`'true'` / `'false'`). The overview's own switch, never the grid's
  /// filters.
  static const String calendarOverviewShowFasting =
      'calendar_overview_show_fasting';

  /// The calendar report's period, in `OverviewPeriod.encode`'s grammar:
  /// `thisWeek`, `thisMonth`, `thisYear` or `preset:<name>`. Absent — the
  /// default — is this month; a stepped or custom span is never stored, so
  /// the report reopens on the base period (D35, D18).
  static const String reportPeriod = 'calendar_report_period';

  /// The Checks page's scale, a `CheckScale` name: `week`, `month` or
  /// `year`. Absent or unknown — the default — is the week (AX); the
  /// timeframe itself is never stored, so the page opens on the one holding
  /// today.
  static const String checksScale = 'calendar_checks_scale';

  /// The calendar report's category allowlist: a sorted CSV, empty = every
  /// category.
  static const String reportCategoryIds = 'calendar_report_categories';

  /// The calendar report's cards, in `ReportCards.encode`'s grammar: every
  /// `ReportCardKind` name once, in the page's order, comma-separated, an
  /// off card prefixed with `-` (`goals,insights,-dueSoon,totals,…`).
  /// Absent — the default — is the page's own order with every card on (W).
  static const String reportCards = 'calendar_report_cards';

  /// The links between the calendar's pages, in `CalendarViewLinks.encode`'s
  /// grammar: one JSON list, a link an object naming its two pages and the
  /// parts they share. Absent — the default — is no link; the key is
  /// deleted rather than stored as an empty list.
  static const String calendarViewLinks = 'calendar_view_links';

  /// Whether day-panel / agenda event rows mention the repeat pattern
  /// ("Daily", "Every 2 weeks", …) in their subtitle.
  static const String calendarShowRecurrenceLabels =
      'calendar_show_recurrence_labels';

  /// How occurrences marked as missed are drawn (`faded` / `hidden`). Parsed
  /// with a forward-compatible fallback by `CalendarMissedDisplay.fromName`.
  static const String calendarMissedDisplay = 'calendar_missed_display';

  /// Wash each day cell with its top event's colour, at a strength set by
  /// that event's priority.
  static const String calendarEventTint = 'calendar_event_tint';

  /// Which tint source wins a day that carries more than one (`eventWins` /
  /// `fastingWins` / `both`). Parsed with a forward-compatible fallback by
  /// `CalendarTintConflict.fromName`.
  static const String calendarTintConflict = 'calendar_tint_conflict';

  /// How the resolved day-cell wash is painted in the **light** theme
  /// (`solid` / `fade` / `outline`). Parsed with a forward-compatible
  /// fallback by `CalendarCellStyle.fromName`. Its own key per theme because
  /// one alpha does not read the same on a near-white and a near-black
  /// ground.
  static const String calendarCellStyleLight = 'calendar_cell_style_light';

  /// How the resolved day-cell wash is painted in the **dark** theme
  /// (`solid` / `fade` / `outline`). See [calendarCellStyleLight].
  static const String calendarCellStyleDark = 'calendar_cell_style_dark';

  /// How the left-edge day rail is drawn (`none` / `line` / `dot`). Parsed
  /// with a forward-compatible fallback by `DayRailStyle.fromName`.
  static const String calendarDayRailStyle = 'calendar_day_rail_style';

  /// Maximum rail marks per day cell before the neutral overflow mark. Its
  /// own key rather than a share of [calendarMaxDayBars]: different geometry,
  /// different capacity, different content.
  static const String calendarMaxDayRailMarks = 'calendar_max_day_rail_marks';

  /// Which end of the `line` rail the tint runner-up's band takes (`bottom` /
  /// `top`). Parsed with a forward-compatible fallback by
  /// `DayRailBasePosition.fromName`.
  static const String calendarDayRailBasePosition =
      'calendar_day_rail_base_position';

  /// JSON blob holding the calendar grid's filter set (`CalendarGridFilters`),
  /// one key rather than fifteen rows — the shape
  /// [calendarFastingSchedule] already uses for a compound setting. Only
  /// non-default fields are written, so an absent field reads as its default
  /// and a build that adds an axis still understands an older blob. Absent or
  /// malformed decodes to "nothing filtered".
  static const String calendarGridFilters = 'calendar_grid_filters';

  /// CSV of enabled [FastingTradition] names ('' or absent = fasting off).
  /// Unknown names are dropped on read for forward compatibility.
  static const String calendarFastingTraditions = 'calendar_fasting_traditions';

  /// Retired single global [FastingDisplayStyle]; still **read** as the seed
  /// for [calendarFastingAppearance] when the latter is absent, so an
  /// install that only ever had the global style keeps its look.
  static const String calendarFastingStyle = 'calendar_fasting_style';

  /// Per-tradition fasting look & feel, encoded by `FastingAppearance` as a
  /// JSON object keyed by tradition name (the retired
  /// `tradition:style|argb|iconKey|placement;…` form is still readable).
  /// Unknown traditions and malformed fields degrade to defaults on read.
  static const String calendarFastingAppearance = 'calendar_fasting_appearance';

  /// Whether the Orthodox multi-day fasts (plus strict single days and
  /// Cheesefare) are computed, or only the weekly fast days.
  static const String calendarFastingOrthodoxGreatFasts =
      'calendar_fasting_orthodox_great_fasts';

  /// Retired CSV of `DateTime.weekday` ints (1=Mon..7=Sun) for the weekly
  /// fast; still **read** as the seed for [calendarFastingSchedule] when the
  /// latter is absent, so an install that only ever picked weekdays keeps
  /// them. Absent = the traditional Wednesday+Friday; '' = the user cleared
  /// them all, and the two must stay distinguishable.
  static const String calendarFastingWeekdays = 'calendar_fasting_weekdays';

  /// The personal fasting practice — the weekdays and what a disabled weekday
  /// suppresses, the months kept, and exception dates — encoded by
  /// `FastingSchedule` as a JSON object. Malformed fields degrade to their
  /// defaults on read; an absent key falls back to [calendarFastingWeekdays].
  static const String calendarFastingSchedule = 'calendar_fasting_schedule';

  /// The icon keys picked most recently, newest first, as a CSV. Backs the
  /// icon picker's "Recently used" section — the thing that keeps a catalog
  /// of hundreds feeling small. Icon keys never contain a comma, and unknown
  /// keys are dropped on read, so a retired icon simply stops appearing.
  static const String recentIconKeys = 'recent_icon_keys';

  /// The navigation stack the user was looking at, bottom-to-top, encoded by
  /// `NavDestination.encodeStack`. Replayed on the next cold launch so the app
  /// reopens where it left off — folders, notes, the calendar and its
  /// sub-pages, and the drawer's settings pages alike.
  ///
  /// Lives in `user_settings`, so each local database remembers its own place
  /// across the restart a database switch prompts.
  static const String lastLocationStack = 'last_location_stack';

  /// How much of [lastLocationStack] to replay: `off`, `notes`, or
  /// `everything` (the default), parsed by `RestoreLocationMode.fromName`.
  /// Filters at replay only — recording never stops, so turning restore back
  /// on takes effect immediately rather than after the next navigation.
  static const String restoreLocationMode = 'restore_location_mode';
  static const String defaultRestoreLocationMode = 'everything';

  /// The Mac app's text zoom (`TextZoom`), one of its steps. In the app's
  /// preferences and never in a database, which is switched, shared whole and
  /// restored (D36 of `docs/macos-seam.md`): it is this machine's window's
  /// alone. No phone reads it, so it is none of `DeviceState.keys` either.
  static const String macTextZoom = 'mac_text_zoom';
  static const double defaultMacTextZoom = 1.0;

  /// Whether the user hid the Mac app's sidebar (`SidebarHidden`): kept where
  /// [macTextZoom] is, for the same reason, and read by no phone either.
  static const String macSidebarHidden = 'mac_sidebar_hidden';

  /// Whether the user put the Mac Calendar's day column away
  /// (`DayColumnHidden`), kept as [macSidebarHidden] is.
  static const String macDayColumnHidden = 'mac_day_column_hidden';

  /// Whether the user put the column beside the Mac's Overview away
  /// (`YearColumnHidden`), kept as [macSidebarHidden] is.
  static const String macYearColumnHidden = 'mac_year_column_hidden';

  /// Retired in favour of [lastLocationStack], which can express a chain of
  /// any depth instead of one folder plus one note. Kept only so
  /// `SettingsService` can migrate an existing install's value on first read
  /// and then delete these rows; nothing writes them any more.
  static const String lastFolderId = 'last_folder_id';
  static const String lastFolderTitle = 'last_folder_title';
  static const String lastNoteId = 'last_note_id';

  // Note position (prefix for per-note storage)
  static const String notePositionPrefix = 'note_position_';

  /// The view last shown on a chart, per chart id (`ChartViewMemory`): a
  /// row of this phone's database, never synced and left out of the backup
  /// as a note's position is.
  static const String chartViewPrefix = 'chart_view_';

  // Cloud sync pairing (Phase 01). These live in `user_settings`, so pairing
  // is per-database by construction — and they are deliberately absent from
  // `BackupService._exportSettings`: restoring a backup onto a third device
  // must not clone a pair membership.
  static const String pairingPairId = 'pairing_pair_id';

  /// The account the stored pairing belongs to. Signing in as a different
  /// Google account must clear the pairing rather than leave a `pairId` that
  /// answers `permission-denied` to every read.
  static const String pairingAccountUid = 'pairing_account_uid';

  static const String pairingPartnerUid = 'pairing_partner_uid';

  /// Cached so the paired row can name the partner while offline; the live
  /// value comes from the pair document's `profiles` map.
  static const String pairingPartnerName = 'pairing_partner_name';

  /// The invite this device generated. Persisted because a restart between
  /// generating and redeeming would otherwise strand the creator: the code is
  /// the only handle it has on the pair the other side is about to create.
  static const String pairingPendingCode = 'pairing_pending_code';
  static const String pairingPendingExpiresAt = 'pairing_pending_expires_at';

  /// Set when the partner ended the link, cleared when the user acknowledges
  /// it. The app has no push notifications, so next foreground is the only
  /// moment available to tell them.
  static const String pairingEndedNotice = 'pairing_ended_notice_pending';

  /// The pair the partner ended, kept with [pairingPartnerName] past the
  /// notice's dismissal while the leave of what it shared may still be told
  /// (share surfaces D35); cleared by a new pair and once that leave is
  /// told.
  static const String pairingEndedPair = 'pairing_ended_pair';

  /// The last pair this database was in, written with every pair stored and
  /// outliving its end: a pair lost locally — the server unreachable for a
  /// moment — and adopted again under the same id is that pair, not another
  /// one, and keeps what was chosen for it (share surfaces D38). A pairing
  /// row like the others: under [pairingPrefix], in no export, written back
  /// by no restore.
  static const String pairingLastPair = 'pairing_last_pair';

  // What a partner shares with this database, as the receiver decides to see
  // it (`docs/cloud-share-surfaces-roadmap.md` §6.4, §6.7, §6.8). Preferences
  // of this phone's, not part of the grant: the partner never reads them.
  // Prefixed apart from the pairing rows, so a restore carries them.

  /// How a partner's event is drawn (a `ShareEventLook` name).
  static const String shareEventLook = 'share_event_look';
  static const String defaultShareEventLook = 'outlined';

  /// How a partner's folders and notes are drawn (a `ShareNoteLook` name).
  static const String shareNoteLook = 'share_note_look';
  static const String defaultShareNoteLook = 'avatar';

  /// Whether my own shared rows carry the small "shared" mark.
  static const String shareMarkMine = 'share_mark_mine';
  static const bool defaultShareMarkMine = true;

  /// What may ring for a partner's event (a `ShareAlerts` name, D13).
  static const String shareAlerts = 'share_alerts';
  static const String defaultShareAlerts = 'own';

  /// The partner's categories this phone does not show, as a JSON list of
  /// ids; absent is none hidden.
  static const String shareHiddenCategories = 'share_hidden_categories';

  /// My own sort of each of the partner's folders, as a JSON map by folder
  /// id (`PartnerFolderSort`); absent is none set. The folder's own sort
  /// columns are the partner's row, which this database never writes.
  static const String shareFolderSorts = 'share_folder_sorts';

  // Cloud sync binding (readiness R6): the space this database syncs with.
  // Per database by construction, like the pairing rows — one database is
  // bound to one space (D3) — and absent from `BackupService._exportSettings`
  // for the same reason: a restore must not clone a binding onto a database
  // that never joined the space.
  static const String syncSpaceId = 'sync_space_id';
  static const String syncSpaceOwnerUid = 'sync_space_owner_uid';

  /// The account that bound the database, so a different account signing in
  /// suspends sync rather than re-owning rows (D3 ii).
  static const String syncSpaceAccountUid = 'sync_space_account_uid';
  static const String syncSpaceBoundAt = 'sync_space_bound_at';

  /// When the engine runs on its own — a `SyncCadence` name, `automatic`
  /// when absent. Per database like the binding, but outside
  /// [syncSpacePrefix] on purpose: a preference, not a binding, so a restore
  /// carries it the way it carries every other preference.
  static const String syncCadence = 'sync_cadence';

  /// Install-wide, so in `SharedPreferences` rather than `user_settings`:
  /// which database of this install holds which space (record §3.6). Two
  /// databases of one install share one `device_id`, and two writers with
  /// one node id in a space break the clock, so a space is held at most once.
  /// Outside [syncSpacePrefix] on purpose — never in a backup, never a
  /// per-database binding key.
  static const String syncBoundSpaces = 'sync_bound_spaces';

  /// Install-wide like [syncBoundSpaces], beside `active_database`: the
  /// `{from, to}` of a "Download into a new database" between its switch and
  /// its bind. A kill in that window would relaunch onto the empty new
  /// database, so a marker left behind switches back at launch (review
  /// BA-M2). Never in a backup.
  static const String syncDownloadInFlight = 'sync_download_in_flight';

  /// Install-wide like [syncDownloadInFlight]: `'1'` while a restore or an
  /// import is replacing a database's rows (`DatabaseReplacing`), for the
  /// isolate that is not the app's to read before it opens anything. Never
  /// in a backup.
  static const String databaseReplacing = 'database_replacing';

  /// Install-wide like [databaseReplacing]: how many times in a row a relay
  /// message's work has ended asking to be run again — a give-way, a read
  /// that failed, a run that was cut (`kSharedRefreshGiveWayAttempts`). In
  /// the preferences because the run that counts has closed its database,
  /// or never opened one. Absent is none. Never in a backup.
  ///
  /// Named `shared_refresh_gave_way` while it counted give-ways alone.
  /// That key is not read any more and none is migrated: it held a count
  /// of at most two, on development builds only.
  static const String sharedRefreshMessageRetries =
      'shared_refresh_message_retries';

  /// For the schedule's own check: how many times in a row its work gave
  /// way to another run before its successor was planned — its give-ways
  /// only, unlike [sharedRefreshMessageRetries]. A count of its own, since
  /// each of the two is retried by the platform by itself. Absent is none.
  /// Never in a backup.
  static const String sharedRefreshCheckGaveWay =
      'shared_refresh_check_gave_way';

  /// Install-wide like [pushAddressHeld]: `'1'` once a shared check was
  /// ever scheduled on this install. With it or a held push address a
  /// trigger can exist, and the app keeps its name against one on a timer
  /// while it is in front (`SharedRefreshApp.inFront`); an install with
  /// neither — one that never paired — runs no such timer. Never in a
  /// backup.
  static const String sharedRefreshPlanned = 'shared_refresh_planned';

  /// Install-wide like [sharedRefreshPlanned]: when the shared check
  /// scheduled in the platform's first slot is due, in milliseconds since
  /// the epoch — until its work reports that it runs, or it is taken off
  /// (`SharedRefreshMemory`). In the preferences because every launch and
  /// every run is a new isolate, and each plans against what stands.
  /// Absent is none. Never in a backup.
  static const String sharedRefreshStandsFirst = 'shared_refresh_stands_first';

  /// [sharedRefreshStandsFirst] for the second slot.
  static const String sharedRefreshStandsSecond =
      'shared_refresh_stands_second';

  /// Install-wide: the device id of the install the device-state keys were
  /// written on (`DeviceState`). The system's backup restores the
  /// preferences onto another phone and not what those keys speak of; a
  /// launch that finds another id here than its own clears them. Absent
  /// until the first launch of a build that stamps.
  static const String deviceStateOf = 'device_state_of';

  /// Install-wide, one key per pair — this prefix and the pair's id: when a
  /// relay message's work for that pair was handed to the platform and has
  /// not started, in milliseconds since the epoch
  /// (`SharedRefreshMessageGate`). While it is young a further message for
  /// the pair schedules nothing. Written by the isolate a message arrives
  /// in and taken off by the work as it starts, so each reads it off the
  /// store. Never in a backup.
  static const String sharedRefreshMessageWaitingPrefix =
      'shared_refresh_message_waiting.';

  /// Install-wide like [syncBoundSpaces], beside it: the cloud copies whose
  /// deletion began on this install and has not finished
  /// (`SyncPendingDeletion`). The database that started one is unbound by
  /// then, so only this install remembers the space to finish. Never in a
  /// backup.
  static const String syncPendingDeletions = 'sync_pending_deletions';

  /// Install-wide like [syncPendingDeletions], beside it: the uid of the
  /// account whose own deletion was asked for on this install and has not
  /// finished (cloud-multi-user-roadmap §6.1) — its cloud copies are the
  /// records above; this says the account goes once they are gone. One
  /// account at most: another one signing in drops it. Never in a backup.
  static const String syncPendingAccountDeletion =
      'sync_pending_account_deletion';

  /// Install-wide like [syncBoundSpaces]: where the push relay is, as
  /// `config/push` last named it (`docs/cloud-shared-freshness.md` §7) — one
  /// relay per project, whichever database is open — and when that was read,
  /// as epoch milliseconds. Never in a backup.
  static const String pushRelayUrl = 'push_relay_url';
  static const String pushRelayReadAt = 'push_relay_read_at';

  /// Install-wide: `'1'` while this install has registered a push address
  /// it has not given up — the address is the installation's, not a
  /// database's. Without it nothing is given up, so an install that never
  /// registered asks the platform nothing. Never in a backup.
  static const String pushAddressHeld = 'push_address_held';

  /// Install-wide: `'1'` while the installation an ended address belonged
  /// to is still to be deleted — a delete that failed. Paid before the next
  /// registration and at a launch, so an ended address never comes back
  /// (decision n). Never in a backup.
  static const String pushDeleteOwed = 'push_delete_owed';

  /// Install-wide: `<pair>|<address>|<epoch ms>` — the entry this install
  /// last wrote and when, by this phone's own clock: whether to write it
  /// again is never decided against a server stamp.
  static const String pushWritten = 'push_written';

  /// Install-wide like [pushAddressHeld]: `'1'` while this phone runs an
  /// expedited work without a notification (`kExpeditedWorkMinSdk`), so a
  /// relay message's work is expedited — read by the messaging plugin's
  /// isolate, which cannot ask the activity. Rewritten by the app at every
  /// hand-over of the background handler, so an Android update is picked up
  /// by the next run and a value restored onto an older phone is replaced
  /// before a message can reach it. Absent, unreadable or failed reads as
  /// not expedited — the direction that never costs a notification. Never
  /// in a backup, never per database.
  static const String pushExpeditedWork = 'push_expedited_work';

  /// The prefixes a restore never writes back, whatever the archive's
  /// settings map carries: a hand-edited or foreign backup must not pair or
  /// bind the database it is restored onto.
  static const String pairingPrefix = 'pairing_';
  static const String syncSpacePrefix = 'sync_space_';

  // Default values for control settings
  static const bool defaultFolderSwipeEnabled = true;
  static const bool defaultNoteSwipeEnabled = true;
  static const bool defaultConfirmDelete = true;
  static const bool defaultAutoSaveEnabled = true;
  static const int defaultAutoSaveInterval = 5;

  /// The interval slider's bounds, also the clamp on the stored value: an
  /// imported row of `0` must not write on every keystroke (record D23).
  static const int autoSaveIntervalMinSeconds = 1;
  static const int autoSaveIntervalMaxSeconds = 30;
  static const bool defaultShowNotePreview = true;

  /// Off (2026-10-30): character and line counts are noise under a first
  /// note; the editor's capture bar is what a new install should see.
  static const bool defaultShowStatsBar = false;
  static const bool defaultHapticFeedback = true;
  static const int defaultDefaultNotesSortOrder = 0;

  // Default values for editor settings
  static const bool defaultLiveMarkdownRendering = true;
  static const bool defaultShowLineNumbers = false;
  static const bool defaultWordWrap = true;
  static const bool defaultShowCursorLine = false;
  static const bool defaultAutoBreakLongLines = true;
  static const bool defaultPreviewWhenKeyboardHidden = false;

  /// On by default: the body shrinks by the keyboard's height, so without
  /// the reveal a tap in the lower half of a note leaves the caret behind
  /// the keyboard it just raised.
  static const bool defaultScrollCursorOnKeyboard = true;
  static const bool defaultPreviewModeEnabled = false;

  // Default values for vocabulary autocomplete
  static const bool defaultVocabularySuggestionsEnabled = true;
  static const String defaultVocabularyTriggerChar = '@';
  static const String defaultVocabularyMatching = 'smart';
  static const int defaultVocabularyMaxSuggestions = 8;
  static const bool defaultVocabularySpaceAfterInsert = true;
  static const String defaultVocabularyOrder = 'most_used';

  /// Off by default: every word of a sentence would otherwise put pills in
  /// the toolbar's place while the person only meant to write prose.
  static const bool defaultVocabularySuggestWhileTyping = false;

  /// A first visit opens the rows: they need no syntax to use.
  static const String defaultVocabularyEditorMode = 'list';

  // Default values for money ledger settings
  /// Ledger folds start from this balance (cents); 0 keeps the original
  /// "every note starts at zero" behavior.
  static const bool defaultMoneyLedgerEnabled = false;
  static const int defaultMoneyStartCents = 0;
  static const String defaultMoneyCurrencySymbol = '';
  static const bool defaultMoneyCurrencySuffix = false;

  // Default values for markdown colour settings
  /// No custom colours: the presets-only palette.
  static const String defaultMarkdownCustomColors = '';

  // Default values for preview settings
  static const bool defaultShowPreviewScrollbar = false;

  // Default values for toolbar settings
  /// Default ratio of shortcuts section width (0.0–1.0). 0.7 = 70% shortcuts.
  static const double defaultToolbarShortcutRatio = 0.7;
  static const bool defaultToolbarSplitEnabled = true;

  /// Off (2026-10-30): the pair's 96 dp go back to the shortcut strip, and
  /// undo and redo lead the utility order anyway, so unpinned they are still
  /// the first two utility buttons. The default shipped on from 2026-10-22 so
  /// no bar changed on that update; an install that set the switch keeps
  /// its value either way.
  static const bool defaultToolbarUndoRedoPinned = false;

  static const int defaultGeneratorMaxLines = 100;

  /// What the settings row offers for [generatorMaxLines].
  static const List<int> generatorMaxLinesChoices = [
    25,
    50,
    100,
    250,
    500,
    1000,
  ];

  /// Hard bounds for [generatorMaxLines], clamped on both sides of the
  /// boundary: a value a restore wrote outside them would let one press
  /// write a note's worth of lines, or none at all.
  static const int minGeneratorMaxLines = 1;
  static const int maxGeneratorMaxLines = 1000;

  // Default values for preview performance
  static const int defaultPreviewLinesPerChunk = 10;

  // Default values for calendar
  /// Maximum number of bars shown in a calendar day cell before an "+X"
  /// overflow indicator is rendered in place of the last bar.
  static const int defaultCalendarMaxDayBars = 3;

  /// Marker strip capacity, the 1-6 the appearance page has always offered.
  /// Clamped on both sides of the boundary like every other count setting: a
  /// value a restore or a sync wrote outside this range reaches a `Slider`,
  /// which asserts it is inside its own, and `CalendarDayBars.stripHeight(0,
  /// …)` would hand `rowHeightFor` a degenerate strip.
  static const int minCalendarMaxDayBars = 1;
  static const int maxCalendarMaxDayBars = 6;

  /// Character budget for an event description. 2000 is the value the field
  /// carried as a hardcoded `maxLength` before it became configurable.
  static const int defaultEventDescriptionLimit = 2000;

  /// Slider bounds for [eventDescriptionLimit]. The floor still comfortably
  /// holds a session checklist; the ceiling is where an "event note" has
  /// clearly become a note and belongs in one.
  static const int minEventDescriptionLimit = 500;
  static const int maxEventDescriptionLimit = 10000;

  /// Slider step for [eventDescriptionLimit].
  static const int eventDescriptionLimitStep = 500;

  /// Off: with it off the form is exactly what it was before suggestions.
  static const bool defaultEventCategorySuggestions = false;

  /// Off: the wheel brings the grid to the picked day and a tap confirms it,
  /// so a navigation never sets a date by itself.
  static const bool defaultDatePickerWheelSetsDate = false;

  // Default values for calendar appearance (enum names are parsed with a
  // forward-compatible fallback in `calendar_appearance.dart`).
  static const String defaultCalendarTodayStyle = 'tonal';
  static const String defaultCalendarMarkerStyle = 'bars';
  static const String defaultCalendarWeekStart = 'monday';
  static const bool defaultCalendarHighlightWeekends = false;
  static const bool defaultCalendarShowWeekNumbers = false;

  /// On (2026-10-30): the row is drawn only while a grid filter is active,
  /// so it costs nothing until then, and it is the one visible sign that a
  /// month is missing events because of a filter rather than a deletion.
  static const bool defaultCalendarShowFilterChips = true;

  /// Two: what the Filters sheet drew before the rows were a setting — its
  /// four chips never took more than two runs.
  static const int defaultCalendarSavedFilterChipRows = 2;

  /// Zero shows no chips at all; the saved filters stay one tap away in the
  /// Saved filter row's list.
  static const int minCalendarSavedFilterChipRows = 0;

  /// Four runs are 192 dp; past them the chips push every filter axis off a
  /// 360 × 780 phone's first screen, and the rest of the saved filters stay
  /// one tap away in the list.
  static const int maxCalendarSavedFilterChipRows = 4;

  static const bool defaultCalendarShowRecurrenceLabels = true;

  /// Missed occurrences stay visible by default: a mark the user just made
  /// should visibly do something, and hiding by default reads as a delete.
  static const String defaultCalendarMissedDisplay = 'faded';

  /// Event tinting is opt-in: it repaints most cells on a busy calendar and
  /// competes with the marker strip the user already reads.
  static const bool defaultCalendarEventTint = false;
  static const String defaultCalendarTintConflict = 'eventWins';

  /// Both themes default to the wash exactly as it has always shipped, so
  /// turning the setting on changes nothing until the user picks otherwise.
  static const String defaultCalendarCellStyleLight = 'solid';
  static const String defaultCalendarCellStyleDark = 'solid';

  /// The rail is opt-in like every other appearance option; there is no
  /// first-run nudge and no conditional default.
  static const String defaultCalendarDayRailStyle = 'none';

  /// Rail capacity runs 1-5, not the marker strip's 1-6: at the 44px usable
  /// height of a minimum row, five 5px dots and their gaps are what fits.
  static const int defaultCalendarMaxDayRailMarks = 3;
  static const int minCalendarMaxDayRailMarks = 1;
  static const int maxCalendarMaxDayRailMarks = 5;

  /// Commitments lead by default: the marks read downward from the day number
  /// and the fast is the condition underneath them.
  static const String defaultCalendarDayRailBasePosition = 'bottom';

  /// Default look-ahead window of the upcoming events sheet, in days.
  static const int defaultCalendarUpcomingRangeDays = 30;

  /// Default agenda priority filter: empty CSV = every priority shown.
  static const String defaultCalendarUpcomingPriorities = '';

  /// Default agenda holiday visibility: off, so the agenda stays a training
  /// log until the user opts in.
  static const bool defaultCalendarUpcomingShowHolidays = false;

  /// Default agenda fasting visibility: off (and inert until a fasting
  /// tradition is configured).
  static const bool defaultCalendarUpcomingShowFasting = false;

  /// Default event presentation: one card per category (2026-10-30). A
  /// first-time user reads "Gym 12×, Birthdays 2" faster than a wall of
  /// occurrence rows; the row listings stay one tap away in the filters.
  /// Shipped as `everyOccurrence` before that; an install that chose a
  /// presentation keeps it.
  static const String defaultCalendarUpcomingEventDisplay = 'summary';

  /// Default fasting presentation: one row per period. A single Lent would
  /// otherwise contribute forty consecutive rows.
  static const String defaultCalendarUpcomingFastingDisplay = 'periods';

  /// Default holiday presentation: one row per holiday, interleaved into the
  /// day walk — what the agenda has always done.
  static const String defaultCalendarUpcomingHolidayDisplay = 'everyDay';

  /// Default: the agenda window starts today, and a grid tap only moves the
  /// grid. Opt in to have the selection re-anchor the window.
  static const bool defaultCalendarUpcomingFollowSelectedDay = false;

  /// Default bottom-panel mode name (see `CalendarPanelMode`).
  static const String defaultCalendarPanelMode = 'day';

  /// Default drill-down presentation: the flat, grouped list (see
  /// `AgendaDayListMode`).
  static const String defaultCalendarDayListMode = 'list';

  /// Default overview-page presentation: the year of dot-matrix tiles.
  static const String defaultCalendarOverviewMode = 'year';

  /// Default overview-list order: oldest first, so the list reads like the
  /// calendar it summarises (see `OverviewOrder`).
  static const String defaultCalendarOverviewOrder = 'oldestFirst';

  /// Default overview-list rows: every occurrence (see `OverviewRows`).
  static const String defaultCalendarOverviewRows = 'everyOccurrence';

  /// Default overview holidays layer: on — a handful of rows a year, and
  /// they are days off.
  static const bool defaultCalendarOverviewShowHolidays = true;

  /// Default overview fasting layer: off — fasting is long and personal, so
  /// it is asked for.
  static const bool defaultCalendarOverviewShowFasting = false;

  // ── Event alerts (v40) ──────────────────────────────────────────────

  /// What a new **timed** event's first alert is seeded with, encoded as
  /// `mode:offsetMinutes` — or the literal `none` for "no default", which
  /// starts new events with no alerts at all.
  ///
  /// Ships as `none` (2026-09-21): an alert is something the user goes out of
  /// their way to add, never something an event arrives with. Seeding one is
  /// the opt-in, made here in Calendar settings.
  static const String alertDefaultTimed = 'alert_default_timed';
  static const String defaultAlertDefaultTimed = 'none';

  /// The same for an **all-day** event, encoded as
  /// `mode:daysBefore:minuteOfDay`. Ships as `none` for the same reason; an
  /// all-day alert that never chose a time still anchors on
  /// `kDefaultAlertDayMinute`.
  static const String alertDefaultAllDay = 'alert_default_all_day';
  static const String defaultAlertDefaultAllDay = 'none';

  /// Which sound an alarm plays when its own alert names none.
  ///
  /// Read only through `AlertSound` (`lib/models/alert_sound.dart`), which is
  /// the one place the spellings live: `''` and `system:default` are both the
  /// phone's *current* default alarm (the app ships no sound of its own), and
  /// anything else is a `content://` URI picked out of the phone, armed
  /// verbatim since the `alarm` fork plays a URI directly. A value this build
  /// cannot read decodes to the phone's default, and one this device cannot
  /// open rings it — never silence.
  static const String alertSound = 'alert_sound';
  static const String defaultAlertSound = '';

  /// How long Snooze postpones a ring, in minutes. One length for every alert,
  /// because a screen used half asleep should not ask a question.
  static const String alertSnoozeMinutes = 'alert_snooze_minutes';
  static const int defaultAlertSnoozeMinutes = 10;
  static const int minAlertSnoozeMinutes = 5;

  /// One step under `kLateFireGrace` (30 min), and that is not a taste
  /// (OS-2 review, 2026-09-22): a native snooze taken with no Dart running
  /// moves the plugin's entry while the registry row keeps the original
  /// instant, and the snoozed ring is what launches the app — so at that
  /// launch the row is exactly the snooze length late. Under the grace it is
  /// *in flight* and the ring handler settles it; at the grace it would be
  /// reported as missed and cancelled as a stray while it rings.
  static const int maxAlertSnoozeMinutes = 25;
  static const int alertSnoozeMinutesStep = 5;

  /// How far ahead of an alarm its quiet "Alarm at {time}" notice is posted
  /// (OS-3, **B6**), in minutes. `0` turns the notice off. A change re-arms
  /// every standing alarm through the arm signature, so it reaches alarms
  /// already armed as well as the ones planned next.
  static const String alertNoticeLeadMinutes = 'alert_notice_lead_minutes';
  static const int defaultAlertNoticeLeadMinutes = 120;
  static const int minAlertNoticeLeadMinutes = 0;
  static const int maxAlertNoticeLeadMinutes = 1440;
  static const int alertNoticeLeadMinutesStep = 30;

  /// How long an unacknowledged alarm keeps ringing before it gives up, in
  /// minutes.
  static const String alertSilenceAfterMinutes = 'alert_silence_after_minutes';
  static const int defaultAlertSilenceAfterMinutes = 10;
  static const int minAlertSilenceAfterMinutes = 1;
  static const int maxAlertSilenceAfterMinutes = 30;

  /// Whether the runtime notification prompt has already been raised once.
  ///
  /// A latch, not a setting: Android shows `POST_NOTIFICATIONS` once and
  /// silently refuses every later ask, so without it the first alert of every
  /// session would fire a dialog that can no longer appear. Deliberately
  /// **outside** the alert bundle and outside reset-to-defaults — resetting
  /// the calendar's options must not make the app ask again — and deliberately
  /// not a permission cache: what the user granted is asked of the gateway,
  /// live, every time it matters.
  static const String alertNotificationsAsked = 'alert_notifications_asked';
  static const bool defaultAlertNotificationsAsked = false;

  static const String permissionPromptAcknowledged =
      'permission_prompt_acknowledged';
  static const String permissionLaunchPrompt = 'permission_launch_prompt';
  static const bool defaultPermissionLaunchPrompt = true;

  /// Maximum number of recently-used custom event colors to remember.
  ///
  /// Only the retired [recentEventColors] key is bounded by it; it caps how
  /// many colors the one-time fold into [calendarCustomColors] can carry.
  static const int maxRecentEventColors = 6;

  /// Which geometry the custom-colour picker opens with (a
  /// `ColorPickerMode` name). A standing preference, not a per-pick one.
  static const String colorPickerMode = 'color_picker_mode';
  static const String defaultColorPickerMode = 'square';

  /// Ceiling on the user's own swatches. A picker is a `Wrap` the user scans,
  /// not a list they search, so an unbounded palette would quietly turn every
  /// colour row into a wall of dots.
  static const int maxCustomCalendarColors = 24;

  /// CSV of folded section ids on the calendar settings page. A view
  /// preference of that page only — it changes nothing the calendar draws,
  /// which is why it stays out of [SettingsService.getCalendarPageSettings].
  /// Absent means every section is open, and an id that no longer matches a
  /// section is inert rather than an error.
  static const String calendarSettingsCollapsedSections =
      'calendar_settings_collapsed_sections';

  /// CSV of folded section ids on the app settings page — the same view-only
  /// preference as [calendarSettingsCollapsedSections], kept separate so the
  /// two pages fold independently. Absent means every section is open, and an
  /// id that no longer matches a section is inert rather than an error.
  static const String appSettingsCollapsedSections =
      'app_settings_collapsed_sections';
}
