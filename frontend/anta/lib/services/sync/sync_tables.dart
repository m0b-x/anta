import 'sync_table_binding.dart';
import 'tables/calendar_categories_binding.dart';
import 'tables/calendar_checks_binding.dart';
import 'tables/calendar_category_alerts_binding.dart';
import 'tables/calendar_category_profiles_binding.dart';
import 'tables/calendar_event_absences_binding.dart';
import 'tables/calendar_event_alerts_binding.dart';
import 'tables/calendar_event_occurrences_binding.dart';
import 'tables/calendar_event_skips_binding.dart';
import 'tables/calendar_event_templates_binding.dart';
import 'tables/calendar_events_binding.dart';
import 'tables/calendar_filter_presets_binding.dart';
import 'tables/charts_binding.dart';
import 'tables/content_chunks_binding.dart';
import 'tables/counter_values_binding.dart';
import 'tables/counters_binding.dart';
import 'tables/event_digests_binding.dart';
import 'tables/folders_binding.dart';
import 'tables/notes_binding.dart';
import 'tables/overview_views_binding.dart';
import 'tables/vocabularies_binding.dart';
import 'tables/vocabulary_items_binding.dart';

export '../../database/crdt/synced_tables.dart' show sharedTables;

/// Every synced table's binding, in pull order: a parent before its children,
/// so a page of children lands under rows the screens already know. Nothing
/// in SQLite enforces it (no `PRAGMA foreign_keys`); the order is for the
/// screens' sake. One entry per `syncedTables` row — `sync_tables_test` pins
/// it complete — `content_chunks` before `notes`, whose manifests name its
/// documents; this build pushes chunks and never pulls them
/// ([SyncTableBinding.pulls]).
///
/// One exception, deliberate: an event's `noteId` points at a note, and the
/// calendar block comes before `notes` — the calendar is the heavier read
/// and the link is followed only on a tap. Inside one run a merged event can
/// name a note that has not arrived; `afterRun` refreshes once it has (R82).
const List<SyncTableBinding<Object>> syncTableBindings = [
  CalendarCategoriesBinding(),
  CalendarEventTemplatesBinding(),
  CalendarEventsBinding(),
  CalendarEventOccurrencesBinding(),
  CalendarEventAbsencesBinding(),
  CalendarEventSkipsBinding(),
  CalendarEventAlertsBinding(),
  CalendarCategoryAlertsBinding(),
  CalendarCategoryProfilesBinding(),
  EventDigestsBinding(),
  CalendarChecksBinding(),
  CalendarFilterPresetsBinding(),
  OverviewViewsBinding(),
  FoldersBinding(),
  ContentChunksBinding(),
  NotesBinding(),
  CountersBinding(),
  CounterValuesBinding(),
  VocabulariesBinding(),
  VocabularyItemsBinding(),
  // After `notes`, whose ids a chart's source names: a chart that arrives
  // first would read notes this run has not merged yet, and its points are
  // read from their text, never stored (H).
  ChartsBinding(),
];
