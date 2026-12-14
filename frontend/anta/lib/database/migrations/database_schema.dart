import 'package:drift/drift.dart';

abstract class DatabaseSchema {
  static const int currentVersion = 61;

  /// The version the sync space carries and every engine compares against:
  /// a space written by a higher one pauses this build as outdated. Bumped
  /// only when the wire changes (the documents the sync bindings write),
  /// never for a local-only migration, so a device on a newer local schema
  /// does not pause every other device; it never exceeds [currentVersion]
  /// (`docs/scalability-roadmap.md` §5.1 S1). 46: a note's body crosses as
  /// chunk documents and a manifest (§5.3 S6). 47: an event and a folder
  /// carry the pair they are shared into — a build before it would push
  /// such a row back without its mark, and the share would end unasked
  /// (`docs/cloud-sharing-foundations.md` §4). 48: a category carries its
  /// mark too, and an event without one of its own is shared as its
  /// category is — a build at 47 would push a category back without its
  /// mark and encode its events as private
  /// (`docs/cloud-share-surfaces-roadmap.md` §7.4). A vocabulary's
  /// `byNameOnly` (v58) joined the wire without a bump: absent reads as
  /// false, and a build at 48 that pushes a list back without it is
  /// accepted (`docs/vocabulary-autocomplete-rework-roadmap.md` D14). The
  /// checks' table (v60) joined without one either: a build at 48 pulls only
  /// the tables it has a binding for, so it never reads a check
  /// (`docs/calendar-checks-roadmap.md` §4.12). The charts' table (v61) is
  /// the same case, and it is born bound: a build without its binding pulls
  /// none of it (`docs/note-charts-roadmap.md` §4.2, Q).
  static const int syncSchemaVersion = 48;

  /// The wire version that re-cut every note's body into chunks: a database
  /// that last ran below it re-sends every note once, and one at or above
  /// it never does for a later bump, which changed no body.
  static const int bodyWireVersion = 46;

  /// The wire version that first carried a share mark: a database that last
  /// ran below it may hold an event or a folder a newer build had marked,
  /// merged without the mark it could not read, so it reads those two
  /// tables again once (`docs/cloud-sharing-foundations.md` §4).
  static const int shareWireVersion = 47;

  /// The wire version that first carried a category's share mark: a
  /// database that last ran below it reads `calendar_categories` again once,
  /// as one below [shareWireVersion] reads events and folders
  /// (`docs/cloud-share-surfaces-roadmap.md` §7.4).
  static const int categoryShareWireVersion = 48;

  static const int v1Initial = 1;
  static const int v2UserSettings = 2;
  static const int v3ContentChunksIsDeleted = 3;
  static const int v4ManualOrdering = 4;
  static const int v5FolderSortPreferences = 5;
  static const int v6CounterTables = 6;
  static const int v7CounterDateTimeFix = 7;
  static const int v8CounterPinAndOrder = 8;
  static const int v9NameUniquenessIndexes = 9;
  static const int v10CalendarTables = 10;
  static const int v11CalendarEndDateAndTimeOfDay = 11;
  static const int v12CalendarDescription = 12;
  static const int v13HolidayProfiles = 13;
  static const int v14CalendarEventNoteLink = 14;
  static const int v15CalendarCategories = 15;
  static const int v16CalendarEventColorPriority = 16;
  static const int v17PublicHolidaySuppressed = 17;
  static const int v18EventPriorityInverted = 18;
  static const int v19EventRetroactive = 19;
  static const int v20EventOccurrenceCount = 20;
  static const int v21EventCountStyle = 21;
  static const int v22ComputedHolidays = 22;
  static const int v23YearlyCountsFromZero = 23;
  static const int v24EventOccurrenceDescriptions = 24;
  static const int v25PositionIndexesOnFreshInstalls = 25;
  static const int v26EventPresence = 26;
  static const int v27CalendarEventsCrdt = 27;
  static const int v28DescriptionScope = 28;
  static const int v29EventTemplates = 29;
  static const int v30EventSkips = 30;
  static const int v31CalendarDeltaIndexes = 31;
  static const int v32Vocabularies = 32;
  static const int v33CategoryHidden = 33;
  static const int v34EventShowInDayRail = 34;
  static const int v35CalendarFilterPresets = 35;
  static const int v36NoteTitleIndex = 36;
  static const int v37AssumeAbsent = 37;
  static const int v38PresenceDefaultRepair = 38;
  static const int v39ItemLabels = 39;
  static const int v40EventAlerts = 40;
  static const int v41OverviewViews = 41;
  static const int v42CategoryAlertsAndDigests = 42;
  static const int v43SyncReadiness = 43;
  static const int v44CategoryProfiles = 44;
  static const int v45OneOffSkipSweep = 45;
  static const int v46ContentChunkHashes = 46;
  static const int v47StorageHygiene = 47;
  static const int v48NoteBodySearch = 48;
  static const int v49Counters = 49;
  static const int v50QuickSearchIndex = 50;
  static const int v51OutboxRepublish = 51;
  static const int v52SharedPair = 52;
  static const int v53ShareStamp = 53;
  static const int v54SharedRowFences = 54;
  static const int v55FencesAgain = 55;
  static const int v56CategorySharedPair = 56;
  static const int v57LedgerTags = 57;
  static const int v58VocabularyByNameOnly = 58;
  static const int v59CalendarChecks = 59;
  static const int v60CalendarChecksSync = 60;
  static const int v61Charts = 61;
}

typedef MigrationStep = Future<void> Function(Migrator m, GeneratedDatabase db);

class Migration {
  final int fromVersion;
  final int toVersion;
  final MigrationStep migrate;

  const Migration({
    required this.fromVersion,
    required this.toVersion,
    required this.migrate,
  });
}
