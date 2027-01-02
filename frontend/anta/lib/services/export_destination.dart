import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../utils/waited_write.dart';

/// The file was made and could not be written where the person chose, which
/// has words of its own (`fileSaveFailed`): the export itself did not fail.
class FileSaveException implements Exception {
  final Object cause;
  const FileSaveException(this.cause);

  @override
  String toString() => 'FileSaveException: $cause';
}

/// Where a file goes that the person saves, by the system's save panel. The
/// Mac alone asks for one: on the phone every file leaves by the share sheet.
abstract final class ExportDestination {
  /// The folder last saved to or imported from, where the next save panel
  /// starts. In memory alone (X9 of `docs/macos-sync-files.md`): before the
  /// first one the system starts in the home folder.
  static String? lastFolder;

  /// Takes the folder of [path], a file the person just picked or saved.
  static void remember(String path) => lastFolder = p.dirname(path);

  /// How much of a file is in memory while it is copied.
  @visibleForTesting
  static const int chunkBytes = 64 * 1024;

  /// Called with the size of each chunk once it is written, so that a test can
  /// count them, or throw as a disk does that has run full.
  @visibleForTesting
  static void Function(int bytes)? debugChunkWritten;

  /// Asks where [file] is to be saved, under its own name, and saves it there.
  /// False when the person called it off.
  ///
  /// Throws a [FileSaveException] for whatever goes wrong, the panel that
  /// cannot open included.
  static Future<bool> save(File file) async {
    try {
      final saved = await _saveWhereChosen(file);
      if (saved == null) return false;
      remember(saved);
      return true;
    } catch (e, st) {
      debugPrint('[ExportDestination] save failed: $e\n$st');
      throw FileSaveException(e);
    }
  }

  /// The one place that writes what the person chose: the path, or null for a
  /// panel that was cancelled.
  ///
  /// The package's own call takes a file whole, in memory. Handed no bytes it
  /// only asks for the place, and empties the file that stood there; then the
  /// bytes follow in chunks, so that a large folder or database is never held
  /// whole (X19). Should the sandbox refuse that second write, this is where
  /// the bytes are handed to the panel instead.
  ///
  /// [file] is opened before the panel, for by the time a place is chosen an
  /// older file there is already emptied: what cannot be read must fail
  /// sooner. What a failure leaves half-written is deleted if it can be.
  static Future<String?> _saveWhereChosen(File file) async {
    final source = await file.open();
    try {
      final extension = p.extension(file.path);
      final chosen = await FilePicker.saveFile(
        fileName: p.basename(file.path),
        bytes: Uint8List(0),
        initialDirectory: lastFolder,
        allowedExtensions: extension.isEmpty ? null : [extension.substring(1)],
      );
      if (chosen == null) return null;
      final target = File(chosen.toFilePath());
      try {
        // A quit in the middle would leave half a file under the name of the
        // whole one.
        await waitedForByQuit(_copy(source, target));
      } catch (_) {
        try {
          await target.delete();
        } catch (e) {
          debugPrint('[ExportDestination] half-written file kept: $e');
        }
        rethrow;
      }
      return target.path;
    } finally {
      await source.close();
    }
  }

  static Future<void> _copy(RandomAccessFile source, File target) async {
    final output = await target.open(mode: FileMode.writeOnly);
    try {
      while (true) {
        final chunk = await source.read(chunkBytes);
        if (chunk.isEmpty) break;
        await output.writeFrom(chunk);
        debugChunkWritten?.call(chunk.length);
      }
      await output.flush();
    } finally {
      await output.close();
    }
  }
}

/// What the system's share picker opens beside on the Mac: a rectangle of the
/// window, in logical pixels. Taken at the click, before a question about the
/// format or a wait, and handed to the export; on the phone there is none.
abstract final class ShareAnchor {
  /// The control [context] is in: a button, a ⋮, a row.
  static Rect? of(BuildContext context) {
    if (!MacLayout.active) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The click of a right-click menu, at [global].
  static Rect? at(Offset global) =>
      MacLayout.active ? global & ShellMetrics.sharePointSize : null;

  /// [anchor] as far as it is in a window of [window]'s size, which may have
  /// been made smaller since the click. What lies outside comes to the nearest
  /// edge, a point of it at least.
  static Rect within(Rect anchor, Size window) {
    double between(double value, double low, double high) =>
        math.min(math.max(value, low), math.max(low, high));
    const least = ShellMetrics.sharePointSize;
    final left = between(anchor.left, 0, window.width - least.width);
    final top = between(anchor.top, 0, window.height - least.height);
    return Rect.fromLTRB(
      left,
      top,
      between(anchor.right, left + least.width, window.width),
      between(anchor.bottom, top + least.height, window.height),
    );
  }
}

/// The one door through which files come and go on the Mac (X24): while one is
/// made, read, saved or sent, nothing else that opens a panel or a picker may
/// start, for the system queues a second panel where the phone refuses it.
///
/// Whoever offers such an act is off while [isShut] and hears of a change as a
/// listener. `ImportExportBloc` holds the door for what it runs and drops an
/// export that is asked for meanwhile; what goes past it — a picker, a
/// database's copy — holds it itself, and lets go before it hands the bloc an
/// event.
///
/// On the phone it is never shut: there the sheet and the dialog are in the
/// way.
class FileDoor extends ChangeNotifier {
  FileDoor._();

  static final FileDoor instance = FileDoor._();

  int _holders = 0;

  bool get isShut => _holders > 0;

  /// Runs [work] with the door shut, from this very turn until it ends.
  Future<T> hold<T>(Future<T> Function() work) async {
    if (!MacLayout.active) return work();
    if (++_holders == 1) notifyListeners();
    try {
      return await work();
    } finally {
      if (--_holders == 0) notifyListeners();
    }
  }
}
