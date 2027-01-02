import 'dart:async';
import 'dart:io' show FileSystemException;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/services/export_destination.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/widgets/import_export_feedback.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../support/mac_layout_variant.dart';

/// What `ImportExportFeedback` shows of an export or an import: the loading
/// dialog's coming and going, and the message. The real bloc runs over a
/// service whose steps the test holds.
void main() {
  final en = AppLocalizationsEn();
  final day = DateTime.utc(2026, 9, 26);
  final note = NoteMetadata(
    id: 'n1',
    folderId: 'f1',
    title: 'Legs',
    preview: '',
    contentLength: 0,
    chunkCount: 0,
    isCompressed: false,
    createdAt: day,
    updatedAt: day,
  );
  final event = CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: day,
  );

  late _HeldService service;
  late ImportExportBloc bloc;

  Future<void> pump(
    WidgetTester tester, {
    bool ofShell = false,
    VoidCallback? onImported,
  }) async {
    // Here, or its futures would belong to a zone the test's clock is not in.
    service = _HeldService();
    bloc = ImportExportBloc(service: service);
    // Not waited for: a step still held would hold the close as well.
    addTearDown(() => unawaited(bloc.close()));
    const page = Scaffold(body: Text('page'));
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: ofShell
              ? const ImportExportFeedback.ofShell(child: page)
              : ImportExportFeedback(onImported: onImported, child: page),
        ),
      ),
    );
  }

  Finder dialog(String text) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  group('on the phone', () {
    for (final (name, event, text) in [
      (
        'a note',
        ExportNoteRequested(
          metadata: note,
          format: ExportFormat.markdown,
          share: true,
        ),
        en.exportingNote,
      ),
      (
        'a folder',
        const ExportFolderRequested(folderId: 'f1', share: true),
        en.exportingFolder,
      ),
      (
        'a selection',
        const ExportItemsRequested(
          noteIds: {'n1'},
          folderIds: {'f1'},
          noteFormat: ExportFormat.json,
          share: true,
        ),
        en.exportingSelection,
      ),
    ]) {
      testWidgets('the dialog of $name is there at once, stays under the share '
          'sheet and goes with it, and nothing is said', (tester) async {
        await pump(tester);
        bloc.add(event);
        // The turn the state is heard in, and the dialog's first frame.
        await tester.pump();
        await tester.pump();
        expect(dialog(text), findsOneWidget);

        service.made.complete();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(service.shared, 1);
        expect(dialog(text), findsOneWidget);

        service.handedOver.complete();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('page'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(bloc.state, const ImportExportInitial());
      });
    }

    testWidgets('a failure closes the dialog and says what went wrong', (
      tester,
    ) async {
      await pump(tester);
      bloc.add(const ExportFolderRequested(folderId: 'f1', share: true));
      await tester.pump();
      service.made.completeError(StateError('disk full'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text('${en.folderExportError}: Bad state: disk full'),
        findsOneWidget,
      );
    });

    testWidgets('the events and the report have no dialog', (tester) async {
      await pump(tester);
      for (final request in [
        ExportCalendarRequested(events: [event], share: true),
        const ExportTextRequested(
          fileName: 'a.md',
          text: '# Report',
          format: ExportFormat.markdown,
        ),
      ]) {
        bloc.add(request);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(bloc.state, isA<ImportExportInProgress>());
        expect(find.byType(AlertDialog), findsNothing);
        service.release();
        await tester.pumpAndSettle();
      }
    });
  });

  group('on the Mac, where the shell answers', () {
    /// The turn a step is heard in, and the time a dialog takes to leave.
    Future<void> hear(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    for (final (name, event, text) in [
      (
        'a folder',
        const ExportFolderRequested(folderId: 'f1', save: true),
        en.exportingFolder,
      ),
      (
        'the events',
        ExportCalendarRequested(events: [event], save: true),
        en.exportingEvents,
      ),
      (
        'the report',
        const ExportTextRequested(
          fileName: 'a.md',
          text: '# Report',
          format: ExportFormat.markdown,
        ),
        en.exportingReport,
      ),
    ]) {
      testWidgets('the dialog of $name comes after the wait, and is gone '
          'before the system\'s panel has answered', (tester) async {
        useMacLayout(tester);
        await pump(tester, ofShell: true);
        bloc.add(event);
        await tester.pump();
        await tester.pump(
          ShellMetrics.busyDelay - const Duration(milliseconds: 1),
        );
        expect(find.byType(AlertDialog), findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        expect(dialog(text), findsOneWidget);

        service.made.complete();
        await hear(tester);
        expect(service.shared + service.saved, 1);
        expect(bloc.state, isA<ImportExportHandingOver>());
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('page'), findsOneWidget);

        service.handedOver.complete();
        await tester.pumpAndSettle();
        expect(find.text('page'), findsOneWidget);
        expect(find.byType(OverlaySnackbarBody), findsNothing);
      });
    }

    testWidgets('a file that is made sooner shows no dialog, and none while '
        'the panel stands', (tester) async {
      useMacLayout(tester);
      await pump(tester, ofShell: true);
      bloc.add(const ExportFolderRequested(folderId: 'f1', save: true));
      await tester.pump();
      service.made.complete();
      await hear(tester);
      expect(service.saved, 1);
      expect(find.byType(AlertDialog), findsNothing);
      service.handedOver.complete();
      await tester.pumpAndSettle();
      expect(bloc.state, const ImportExportInitial());
    });

    testWidgets('a panel that is called off says nothing and leaves the bloc '
        'ready', (tester) async {
      useMacLayout(tester);
      await pump(tester, ofShell: true);
      service
        ..answer = false
        ..made.complete()
        ..handedOver.complete();
      final states = <ImportExportState>[];
      bloc.stream.listen(states.add);
      bloc.add(const ExportFolderRequested(folderId: 'f1', save: true));
      await tester.pumpAndSettle();
      expect(
        states,
        contains(
          const ImportExportCalledOff(ImportExportOperation.exportFolder),
        ),
      );
      expect(bloc.state, const ImportExportInitial());
      expect(find.byType(OverlaySnackbarBody), findsNothing);
    });

    testWidgets('a failure says its label alone, and a file that could not be '
        'written says that', (tester) async {
      useMacLayout(tester);
      await pump(tester, ofShell: true);
      bloc.add(const ExportFolderRequested(folderId: 'f1', save: true));
      await tester.pump();
      service.made.completeError(StateError('disk full'));
      await hear(tester);
      expect(find.text(en.folderExportError), findsOneWidget);
      expect(find.textContaining('disk full'), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 10));

      service.made = Completer()..complete();
      bloc.add(const ExportFolderRequested(folderId: 'f1', save: true));
      await tester.pump();
      service.handedOver.completeError(
        const FileSaveException(FileSystemException('disk full')),
      );
      await hear(tester);
      expect(find.text(en.fileSaveFailed), findsOneWidget);
      expect(find.textContaining('disk full'), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 10));
    });

    testWidgets('a shell that goes in the wait leaves no dialog behind', (
      tester,
    ) async {
      useMacLayout(tester);
      await pump(tester, ofShell: true);
      bloc.add(const ExportFolderRequested(folderId: 'f1', save: true));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(ShellMetrics.busyDelay);
      expect(tester.takeException(), isNull);
      service.release();
      await tester.pump();
    });
  });
}

/// A service that waits at each step until the test lets it on.
class _HeldService extends Fake implements ImportExportService {
  Completer<void> made = Completer();
  Completer<void> handedOver = Completer();
  int shared = 0;
  int saved = 0;

  /// What the sheet or the panel answers: false is called off.
  bool answer = true;

  /// Lets the export that waits through, and holds the next one.
  void release() {
    made.complete();
    handedOver.complete();
    made = Completer();
    handedOver = Completer();
  }

  Future<ExportResult> _make(String name) async {
    await made.future;
    return ExportResult(filePath: name);
  }

  @override
  Future<ExportResult> exportNote({
    required NoteMetadata metadata,
    required ExportFormat format,
  }) => _make('note.md');

  @override
  Future<ExportResult> exportFolder({
    required String folderId,
    ExportFormat noteFormat = ExportFormat.json,
  }) => _make('folder.zip');

  @override
  Future<ExportResult> exportItems({
    required Set<String> noteIds,
    required Set<String> folderIds,
    required ExportFormat noteFormat,
  }) => _make('items.zip');

  @override
  Future<ExportResult> exportCalendar({required List<CalendarEvent> events}) =>
      _make('events.ics');

  @override
  Future<ExportResult> exportText({
    required String fileName,
    required String text,
    required ExportFormat format,
  }) => _make(fileName);

  @override
  Future<bool> shareExport(ExportResult result, {Rect? anchor}) async {
    shared++;
    await handedOver.future;
    return answer;
  }

  @override
  Future<bool> saveExport(ExportResult result) async {
    saved++;
    await handedOver.future;
    return answer;
  }
}
