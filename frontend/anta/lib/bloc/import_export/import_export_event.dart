import 'dart:ui' show Rect;

import 'package:equatable/equatable.dart';

import '../../models/calendar_event.dart';
import '../../models/export_format.dart';
import '../../models/note_metadata.dart';

/// Events for [ImportExportBloc].
sealed class ImportExportEvent extends Equatable {
  const ImportExportEvent();

  @override
  List<Object?> get props => [];
}

/// An event that makes a file, and says how it leaves the app.
sealed class ExportRequested extends ImportExportEvent {
  /// Hands the file to another app, by the system's share sheet.
  final bool share;

  /// Asks where to save the file (`ExportDestination`): the Mac's other way
  /// out, never both. With neither the file is only made.
  final bool save;

  /// What the Mac's share picker opens beside (`ShareAnchor`); null on the
  /// phone.
  final Rect? anchor;

  const ExportRequested({required this.share, this.save = false, this.anchor})
    : assert(!(share && save), 'a file is shared or saved, never both');

  @override
  List<Object?> get props => [share, save, anchor];
}

/// Export a single note as [format] and surface the resulting file path
/// in [ImportExportSuccess]. Optionally invoke the share sheet.
final class ExportNoteRequested extends ExportRequested {
  final NoteMetadata metadata;
  final ExportFormat format;

  const ExportNoteRequested({
    required this.metadata,
    required this.format,
    super.share = false,
    super.save,
    super.anchor,
  });

  @override
  List<Object?> get props => [metadata, format, ...super.props];
}

/// Export a folder (recursively) as a `.zip` archive.
final class ExportFolderRequested extends ExportRequested {
  final String folderId;

  const ExportFolderRequested({
    required this.folderId,
    super.share = false,
    super.save,
    super.anchor,
  });

  @override
  List<Object?> get props => [folderId, ...super.props];
}

/// Export a mixed selection of notes and folders into a single `.zip`.
/// [noteFormat] is applied to every note in the archive (loose ones at
/// the root and the ones nested inside the selected folders).
final class ExportItemsRequested extends ExportRequested {
  final Set<String> noteIds;
  final Set<String> folderIds;
  final ExportFormat noteFormat;

  const ExportItemsRequested({
    required this.noteIds,
    required this.folderIds,
    required this.noteFormat,
    super.share = false,
    super.save,
    super.anchor,
  });

  @override
  List<Object?> get props => [noteIds, folderIds, noteFormat, ...super.props];
}

/// Export calendar events as a single iCalendar (`.ics`) file.
///
/// The events travel on the event rather than being re-read from storage:
/// the calendar page already holds the loaded list, and the export must
/// match exactly what the user is looking at.
final class ExportCalendarRequested extends ExportRequested {
  final List<CalendarEvent> events;

  const ExportCalendarRequested({
    required this.events,
    super.share = false,
    super.save,
    super.anchor,
  });

  @override
  List<Object?> get props => [events, ...super.props];
}

/// Export [text] a page has composed — the report's Markdown — as one file
/// named [fileName]. The text travels on the event for the calendar
/// export's reason: it must be exactly what the page shows.
final class ExportTextRequested extends ExportRequested {
  final String fileName;
  final String text;
  final ExportFormat format;

  const ExportTextRequested({
    required this.fileName,
    required this.text,
    required this.format,
    super.share = true,
    super.save,
    super.anchor,
  });

  @override
  List<Object?> get props => [fileName, text, format, ...super.props];
}

/// Import a single file (json/md/txt). Detects format from extension.
final class ImportFileRequested extends ImportExportEvent {
  final String filePath;
  final String targetFolderId;

  const ImportFileRequested({
    required this.filePath,
    required this.targetFolderId,
  });

  @override
  List<Object?> get props => [filePath, targetFolderId];
}

/// Import a folder archive (`.zip`) under [targetParentFolderId]
/// (`null` = root).
final class ImportArchiveRequested extends ImportExportEvent {
  final String filePath;
  final String? targetParentFolderId;

  const ImportArchiveRequested({
    required this.filePath,
    this.targetParentFolderId,
  });

  @override
  List<Object?> get props => [filePath, targetParentFolderId];
}

/// Reset the bloc back to [ImportExportInitial] (e.g. after the UI has
/// consumed the success/failure state).
final class ImportExportReset extends ImportExportEvent {
  const ImportExportReset();
}
