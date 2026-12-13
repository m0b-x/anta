import 'package:equatable/equatable.dart';

/// What a chart's setup knows of one of its notes (§4.6): whether the note
/// can be read, and the title it is listed by.
enum ChartNoteState {
  /// The note is there and its text can be read.
  found,

  /// No row, a deleted row, or a partner's note: listed as "Note not
  /// found" and never read.
  missing,

  /// The row is there but its text has not arrived on this phone yet:
  /// listed by its title as not available.
  notAvailable,
}

/// One note of a chart as the setup lists it.
final class ChartNoteEntry extends Equatable {
  final String id;

  /// The note's title, `''` for an untitled or a missing note.
  final String title;

  final ChartNoteState state;

  const ChartNoteEntry({
    required this.id,
    this.title = '',
    this.state = ChartNoteState.found,
  });

  @override
  List<Object?> get props => [id, title, state];
}

/// Names a chart's notes for its setup, in any order; an id it leaves out
/// is listed as missing. The setup holds no repository of its own, so the
/// caller hands it the one door to the notes (the data service, S6) and a
/// test hands it a fake.
typedef ChartNotesResolver =
    Future<List<ChartNoteEntry>> Function(List<String> noteIds);
