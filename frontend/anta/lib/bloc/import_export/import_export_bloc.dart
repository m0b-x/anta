import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/mac_layout.dart';
import '../../database/daos/shared_row_dao.dart' show SharedRowException;
import '../../services/export_destination.dart';
import '../../services/import_export_service.dart';
import 'import_export_event.dart';
import 'import_export_state.dart';

/// Thin orchestrator over [ImportExportService]. Translates events into
/// service calls, emits in-progress / success / failure states, and on export
/// optionally has the resulting file shared or, on the Mac, saved.
class ImportExportBloc extends Bloc<ImportExportEvent, ImportExportState> {
  final ImportExportService _service;

  ImportExportBloc({required ImportExportService service})
    : _service = service,
      super(const ImportExportInitial()) {
    on<ExportNoteRequested>(_onExportNote);
    on<ExportFolderRequested>(_onExportFolder);
    on<ExportItemsRequested>(_onExportItems);
    on<ExportCalendarRequested>(_onExportCalendar);
    on<ExportTextRequested>(_onExportText);
    on<ImportFileRequested>(_onImportFile);
    on<ImportArchiveRequested>(_onImportArchive);
    on<ImportExportReset>((_, emit) => emit(const ImportExportInitial()));
  }

  Future<void> _onExportNote(
    ExportNoteRequested event,
    Emitter<ImportExportState> emit,
  ) => _export(
    event,
    emit,
    ImportExportOperation.exportNote,
    () => _service.exportNote(metadata: event.metadata, format: event.format),
  );

  Future<void> _onExportFolder(
    ExportFolderRequested event,
    Emitter<ImportExportState> emit,
  ) => _export(
    event,
    emit,
    ImportExportOperation.exportFolder,
    () => _service.exportFolder(folderId: event.folderId),
  );

  Future<void> _onExportItems(
    ExportItemsRequested event,
    Emitter<ImportExportState> emit,
  ) => _export(
    event,
    emit,
    ImportExportOperation.exportItems,
    () => _service.exportItems(
      noteIds: event.noteIds,
      folderIds: event.folderIds,
      noteFormat: event.noteFormat,
    ),
  );

  Future<void> _onExportCalendar(
    ExportCalendarRequested event,
    Emitter<ImportExportState> emit,
  ) => _export(
    event,
    emit,
    ImportExportOperation.exportCalendar,
    () => _service.exportCalendar(events: event.events),
  );

  Future<void> _onExportText(
    ExportTextRequested event,
    Emitter<ImportExportState> emit,
  ) => _export(
    event,
    emit,
    ImportExportOperation.exportText,
    () => _service.exportText(
      fileName: event.fileName,
      text: event.text,
      format: event.format,
    ),
  );

  /// Has [make] write the file, and lets it leave by the way [event] names.
  ///
  /// Dropped without a word while the Mac's [FileDoor] is shut: another file
  /// is on its way, and what it shows is in front.
  Future<void> _export(
    ExportRequested event,
    Emitter<ImportExportState> emit,
    ImportExportOperation operation,
    Future<ExportResult> Function() make,
  ) async {
    if (FileDoor.instance.isShut) return;
    emit(ImportExportInProgress(operation));
    try {
      final end = await FileDoor.instance.hold<ImportExportState>(() async {
        final result = await make();
        if (MacLayout.active && (event.share || event.save)) {
          emit(ImportExportHandingOver(operation));
        }
        var hasLeft = true;
        if (event.save) {
          hasLeft = await _service.saveExport(result);
        } else if (event.share) {
          hasLeft = await _service.shareExport(result, anchor: event.anchor);
        }
        // A sheet dismissed on the phone has always ended as exported.
        return hasLeft || !MacLayout.active
            ? ImportExportExportSuccess(operation: operation, result: result)
            : ImportExportCalledOff(operation);
      });
      emit(end);
    } catch (e, st) {
      debugPrint('[ImportExportBloc] ${operation.name} failed: $e\n$st');
      emit(
        ImportExportFailure(
          operation: operation,
          message: e.toString(),
          refusedShared: e is SharedRowException,
          saveFailed: e is FileSaveException,
        ),
      );
    }
  }

  Future<void> _onImportFile(
    ImportFileRequested event,
    Emitter<ImportExportState> emit,
  ) async {
    ExportDestination.remember(event.filePath);
    emit(const ImportExportInProgress(ImportExportOperation.importFile));
    try {
      final result = await FileDoor.instance.hold(
        () => _service.importFile(
          filePath: event.filePath,
          targetFolderId: event.targetFolderId,
        ),
      );
      emit(
        ImportExportImportSuccess(
          operation: ImportExportOperation.importFile,
          result: result,
        ),
      );
    } catch (e, st) {
      debugPrint('[ImportExportBloc] importFile failed: $e\n$st');
      emit(
        ImportExportFailure(
          operation: ImportExportOperation.importFile,
          message: e.toString(),
        ),
      );
    }
  }

  Future<void> _onImportArchive(
    ImportArchiveRequested event,
    Emitter<ImportExportState> emit,
  ) async {
    ExportDestination.remember(event.filePath);
    emit(const ImportExportInProgress(ImportExportOperation.importArchive));
    try {
      final result = await FileDoor.instance.hold(
        () => _service.importArchive(
          filePath: event.filePath,
          targetParentFolderId: event.targetParentFolderId,
        ),
      );
      emit(
        ImportExportImportSuccess(
          operation: ImportExportOperation.importArchive,
          result: result,
        ),
      );
    } catch (e, st) {
      debugPrint('[ImportExportBloc] importArchive failed: $e\n$st');
      emit(
        ImportExportFailure(
          operation: ImportExportOperation.importArchive,
          message: e.toString(),
        ),
      );
    }
  }
}
