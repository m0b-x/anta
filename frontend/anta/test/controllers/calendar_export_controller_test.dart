import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/controllers/calendar_export_controller.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/export_destination.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../database/support/db_test_support.dart';
import '../support/mac_layout_variant.dart';

/// D11 of `docs/calendar-header-roadmap.md`: the calendar and the overview
/// can both be mounted, and the import/export bloc is app-wide, so each page
/// answers only for the export it started. Two controllers share one bloc
/// here, the way the two pages do; the bloc records what it is asked instead
/// of exporting, and the test emits the outcome itself.
void main() {
  late AppDatabase db;
  late _RecordingImportExportBloc bloc;

  final event = CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 9, 26),
    rule: const DailyRecurrence(),
  );

  setUp(() async {
    db = await openTestDatabase();
    final notes = NoteRepository(database: db);
    final folders = FolderRepository(database: db);
    bloc = _RecordingImportExportBloc(
      ImportExportService(
        noteStorage: NoteStorageService(repository: notes),
        folderStorage: FolderStorageService(repository: folders),
        noteRepository: notes,
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await db.close();
  });

  final contexts = <String, BuildContext>{};

  Future<void> pumpPages(
    WidgetTester tester, {
    required CalendarExportController calendar,
    required CalendarExportController overview,
  }) async {
    Widget page(String name, CalendarExportController controller) {
      return BlocListener<ImportExportBloc, ImportExportState>(
        listener: controller.onState,
        child: Builder(
          builder: (context) {
            contexts[name] = context;
            return Text(name);
          },
        ),
      );
    }

    await tester.pumpWidget(
      BlocProvider<ImportExportBloc>.value(
        value: bloc,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: Column(
              children: [
                page('calendar', calendar),
                page('overview', overview),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void emit(ImportExportState state) {
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(state);
  }

  int resets() => bloc.recorded.whereType<ImportExportReset>().length;

  testWidgets('only the page that started the export answers for it', (
    tester,
  ) async {
    final calendar = CalendarExportController();
    final overview = CalendarExportController();
    await pumpPages(tester, calendar: calendar, overview: overview);

    overview.start(contexts['overview']!, [event]);
    expect(overview.isPending, isTrue);
    expect(calendar.isPending, isFalse);
    final request = bloc.recorded.single as ExportCalendarRequested;
    expect(request.events, [event]);
    expect(request.share, isTrue);

    emit(
      const ImportExportExportSuccess(
        operation: ImportExportOperation.exportCalendar,
        result: ExportResult(filePath: 'events.ics', eventsExported: 3),
      ),
    );
    await tester.pump();

    expect(resets(), 1, reason: 'one page answered, not both');
    expect(overview.isPending, isFalse);
    expect(find.text('3 events exported'), findsOneWidget);
  });

  testWidgets('a failure is reported with the service message', (tester) async {
    final calendar = CalendarExportController();
    final overview = CalendarExportController();
    await pumpPages(tester, calendar: calendar, overview: overview);

    calendar.start(contexts['calendar']!, [event]);
    emit(
      const ImportExportFailure(
        operation: ImportExportOperation.exportCalendar,
        message: 'disk full',
      ),
    );
    await tester.pump();

    expect(find.text('Could not export events: disk full'), findsOneWidget);
    expect(resets(), 1);
    expect(calendar.isPending, isFalse);
  });

  testWidgets('another operation leaves a pending export pending', (
    tester,
  ) async {
    final calendar = CalendarExportController();
    await pumpPages(
      tester,
      calendar: calendar,
      overview: CalendarExportController(),
    );

    calendar.start(contexts['calendar']!, [event]);
    emit(const ImportExportInProgress(ImportExportOperation.exportCalendar));
    emit(
      const ImportExportExportSuccess(
        operation: ImportExportOperation.exportNote,
        result: ExportResult(filePath: 'note.md'),
      ),
    );
    await tester.pump();

    expect(calendar.isPending, isTrue);
    expect(resets(), 0);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a text export answers its own operation with the report\'s '
      'words, never a calendar export\'s', (tester) async {
    final report = CalendarExportController();
    final overview = CalendarExportController();
    await pumpPages(tester, calendar: report, overview: overview);

    report.startText(
      contexts['calendar']!,
      fileName: 'anta_report_20260301-20260331.md',
      text: '# Report',
      format: ExportFormat.markdown,
    );
    final request = bloc.recorded.single as ExportTextRequested;
    expect(request.fileName, 'anta_report_20260301-20260331.md');
    expect(request.text, '# Report');
    expect(request.share, isTrue);

    emit(
      const ImportExportExportSuccess(
        operation: ImportExportOperation.exportCalendar,
        result: ExportResult(filePath: 'events.ics', eventsExported: 2),
      ),
    );
    await tester.pump();
    expect(report.isPending, isTrue);
    expect(resets(), 0);

    emit(
      const ImportExportFailure(
        operation: ImportExportOperation.exportText,
        message: 'disk full',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not export the report: disk full'), findsOneWidget);
    expect(report.isPending, isFalse);
    expect(resets(), 1);

    report.startText(
      contexts['calendar']!,
      fileName: 'a.md',
      text: '# Report',
      format: ExportFormat.markdown,
    );
    emit(
      const ImportExportExportSuccess(
        operation: ImportExportOperation.exportText,
        result: ExportResult(filePath: 'a.md', format: ExportFormat.markdown),
      ),
    );
    // The failure's bar leaves first.
    await tester.pumpAndSettle();
    expect(find.text('Report exported'), findsOneWidget);
    expect(resets(), 2);
  });

  testWidgets('an export nobody here started is not answered', (tester) async {
    await pumpPages(
      tester,
      calendar: CalendarExportController(),
      overview: CalendarExportController(),
    );

    emit(
      const ImportExportExportSuccess(
        operation: ImportExportOperation.exportCalendar,
        result: ExportResult(filePath: 'events.ics', eventsExported: 2),
      ),
    );
    await tester.pump();

    expect(resets(), 0);
    expect(find.byType(SnackBar), findsNothing);
  });

  group('on the Mac', () {
    const events = ImportExportOperation.exportCalendar;
    const report = ImportExportOperation.exportText;

    /// The turn a state is heard in, and the frame its message comes with.
    Future<void> hear(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
    }

    /// Lets a message go, so that the next one is told from it.
    Future<void> settle(WidgetTester tester) =>
        tester.pumpAndSettle(const Duration(seconds: 10));

    testWidgets('the events are saved, a panel that is called off frees the '
        'page without a word, and a second save is spoken of', (tester) async {
      useMacLayout(tester);
      final calendar = CalendarExportController();
      final overview = CalendarExportController();
      await pumpPages(tester, calendar: calendar, overview: overview);

      calendar.start(contexts['calendar']!, [event]);
      final request = bloc.recorded.single as ExportCalendarRequested;
      expect((request.save, request.share), (true, false));
      emit(const ImportExportInProgress(events));
      emit(const ImportExportHandingOver(events));
      await tester.pump();
      expect(calendar.isPending, isTrue);
      // Another's that was called off is not this page's.
      emit(const ImportExportCalledOff(ImportExportOperation.exportNote));
      await tester.pump();
      expect(calendar.isPending, isTrue);

      emit(const ImportExportCalledOff(events));
      await settle(tester);
      expect(calendar.isPending, isFalse);
      expect(resets(), 1);
      expect(find.byType(OverlaySnackbarBody), findsNothing);

      calendar.start(contexts['calendar']!, [event]);
      expect(calendar.isPending, isTrue);
      emit(
        const ImportExportExportSuccess(
          operation: events,
          result: ExportResult(filePath: 'events.ics', eventsExported: 3),
        ),
      );
      await hear(tester);
      expect(find.text('3 events exported'), findsOneWidget);
      expect(calendar.isPending, isFalse);
      await settle(tester);
    });

    testWidgets('the report is sent beside its button or saved, and only a '
        'saved one is spoken of', (tester) async {
      useMacLayout(tester);
      final page = CalendarExportController();
      await pumpPages(
        tester,
        calendar: page,
        overview: CalendarExportController(),
      );
      const anchor = Rect.fromLTWH(10, 20, 30, 40);
      const success = ImportExportExportSuccess(
        operation: report,
        result: ExportResult(filePath: 'a.md', format: ExportFormat.markdown),
      );
      void start({bool save = false, Rect? anchor}) => page.startText(
        contexts['calendar']!,
        fileName: 'a.md',
        text: '# Report',
        format: ExportFormat.markdown,
        save: save,
        anchor: anchor,
      );

      start(anchor: anchor);
      var request = bloc.recorded.last as ExportTextRequested;
      expect((request.save, request.share), (false, true));
      expect(request.anchor, anchor);
      emit(success);
      await settle(tester);
      expect(page.isPending, isFalse);
      expect(find.byType(OverlaySnackbarBody), findsNothing);

      start(save: true);
      request = bloc.recorded.last as ExportTextRequested;
      expect((request.save, request.share), (true, false));
      emit(const ImportExportInProgress(report));
      emit(success);
      await hear(tester);
      expect(find.text('Report exported'), findsOneWidget);
      await settle(tester);
    });

    testWidgets('a failure leaves out what the exception says, and a file '
        'that could not be written has its own words', (tester) async {
      useMacLayout(tester);
      final page = CalendarExportController();
      await pumpPages(
        tester,
        calendar: page,
        overview: CalendarExportController(),
      );
      for (final (saveFailed, text) in [
        (false, 'Could not export events'),
        (true, 'Couldn\'t save the file'),
      ]) {
        page.start(contexts['calendar']!, [event]);
        emit(
          ImportExportFailure(
            operation: events,
            message: 'disk full',
            saveFailed: saveFailed,
          ),
        );
        await hear(tester);
        expect(find.text(text), findsOneWidget);
        expect(find.textContaining('disk full'), findsNothing);
        expect(page.isPending, isFalse);
        await settle(tester);
      }
    });

    testWidgets('a press does nothing while another file is on its way', (
      tester,
    ) async {
      useMacLayout(tester);
      final page = CalendarExportController();
      await pumpPages(
        tester,
        calendar: page,
        overview: CalendarExportController(),
      );
      final other = Completer<void>();
      final held = FileDoor.instance.hold(() => other.future);
      page.start(contexts['calendar']!, [event]);
      expect(bloc.recorded, isEmpty);
      expect(page.isPending, isFalse);

      other.complete();
      await held;
      page.start(contexts['calendar']!, [event]);
      expect(page.isPending, isTrue);
    });
  });
}

/// Records every event instead of running it: the export itself would reach
/// the share sheet.
class _RecordingImportExportBloc extends ImportExportBloc {
  _RecordingImportExportBloc(ImportExportService service)
    : super(service: service);

  final List<ImportExportEvent> recorded = [];

  @override
  void add(ImportExportEvent event) => recorded.add(event);
}
