import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'package:anta/core/mac_layout.dart';
import 'package:anta/services/export_destination.dart';
import 'package:anta/services/unsaved_work_registry.dart';

import '../support/mac_layout_variant.dart';
import '../widgets/support/settings_platform_fakes.dart';

/// Where a saved file goes, what a sent one opens beside, and the one door.
/// The ways of an export through the bloc are `import_export_ways_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a save', () {
    late Directory dir;
    late FakeFilePicker picker;
    late File file;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('anta_destination');
      MacLayout.debugActive = true;
      picker = FakeFilePicker()
        ..nextPlace = p.join(dir.path, 'saved.md')
        ..install();
      file = File(p.join(dir.path, 'made.md'))..writeAsStringSync('text');
      addTearDown(() async {
        MacLayout.debugActive = null;
        ExportDestination.lastFolder = null;
        ExportDestination.debugChunkWritten = null;
        await dir.delete(recursive: true);
      });
    });

    test('holds a quit while the chosen file is written, and not while the '
        'panel stands or after', () async {
      final unsaved = UnsavedWorkRegistry();
      GetIt.I.registerSingleton(unsaved);
      addTearDown(() => GetIt.I.unregister<UnsavedWorkRegistry>());
      bool? whileAsked;
      bool? whileWritten;
      picker.whileSaving = () async => whileAsked = unsaved.hasUnwritten;
      ExportDestination.debugChunkWritten = (_) =>
          whileWritten = unsaved.hasUnwritten;

      expect(await ExportDestination.save(file), isTrue);
      expect(whileAsked, isFalse);
      expect(whileWritten, isTrue);
      expect(unsaved.hasUnwritten, isFalse);
    });

    test('of a file that is not there asks for no place: an older file there '
        'would be emptied for nothing', () async {
      await file.delete();
      await expectLater(
        ExportDestination.save(file),
        throwsA(isA<FileSaveException>()),
      );
      expect(picker.saves, isEmpty);
    });
  });

  group('the anchor', () {
    Future<BuildContext> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        const Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 40, top: 30),
            child: SizedBox(key: ValueKey('button'), width: 28, height: 24),
          ),
        ),
      );
      return tester.element(find.byKey(const ValueKey('button')));
    }

    testWidgets('is the control\'s rectangle in the window, or the click', (
      tester,
    ) async {
      useMacLayout(tester);
      final button = await pump(tester);
      expect(ShareAnchor.of(button), const Rect.fromLTWH(40, 30, 28, 24));
      expect(
        ShareAnchor.at(const Offset(5, 7)),
        const Rect.fromLTWH(5, 7, 1, 1),
      );
    });

    testWidgets('is none on the phone', (tester) async {
      final button = await pump(tester);
      expect(ShareAnchor.of(button), isNull);
      expect(ShareAnchor.at(const Offset(5, 7)), isNull);
    });

    test('is held to the window', () {
      const window = Size(700, 480);
      for (final (anchor, within) in [
        (
          const Rect.fromLTWH(10, 20, 30, 40),
          const Rect.fromLTWH(10, 20, 30, 40),
        ),
        (
          const Rect.fromLTRB(-10, -10, 30, 40),
          const Rect.fromLTRB(0, 0, 30, 40),
        ),
        (
          const Rect.fromLTWH(680, 470, 100, 28),
          const Rect.fromLTRB(680, 470, 700, 480),
        ),
        // The window was made smaller, and the button is out of it.
        (
          const Rect.fromLTWH(1200, 700, 28, 28),
          const Rect.fromLTRB(699, 479, 700, 480),
        ),
        (
          const Rect.fromLTWH(-200, -200, 28, 28),
          const Rect.fromLTRB(0, 0, 1, 1),
        ),
      ]) {
        expect(ShareAnchor.within(anchor, window), within);
      }
    });
  });

  group('the door', () {
    final door = FileDoor.instance;

    test('is shut from the very turn until the last work ends, one that fails '
        'included', () async {
      MacLayout.debugActive = true;
      addTearDown(() => MacLayout.debugActive = null);
      final first = door.hold(() async => 7);
      expect(door.isShut, isTrue);
      final second = door.hold<void>(() async => throw StateError('no'));
      await expectLater(second, throwsStateError);
      expect(await first, 7);
      expect(door.isShut, isFalse);
    });

    test('is never shut on the phone', () async {
      final work = door.hold(() async => door.isShut);
      expect(door.isShut, isFalse);
      expect(await work, isFalse);
    });
  });
}
