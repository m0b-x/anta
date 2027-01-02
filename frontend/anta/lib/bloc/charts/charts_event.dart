import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../models/saved_chart.dart';
import '../../services/chart_service.dart';

/// What the Charts list is asked for (`docs/note-charts-roadmap.md` §4.6).
/// No event of it reads a note: a row is the chart's name and what it reads
/// (N).
sealed class ChartsEvent extends Equatable {
  const ChartsEvent();

  @override
  List<Object?> get props => [];
}

/// The page has opened: list what the store holds.
final class ChartsOpened extends ChartsEvent {
  const ChartsOpened();
}

/// The setup sheet handed a new chart back. [done] answers once with the
/// chart as the store listed it, or null for a refusal — the store is full,
/// or the draft cannot be stored as a payload this build reads back — so the
/// page says the outcome it got; it is no part of the event's identity.
final class ChartsCreateRequested extends ChartsEvent {
  final SavedChart draft;
  final Completer<SavedChart?>? done;

  const ChartsCreateRequested(this.draft, {this.done});

  @override
  List<Object?> get props => [draft];
}

/// A row's rename, already trimmed to the store's rules by the sheet that
/// took it; [done] answers whether the store took it.
final class ChartsRenameRequested extends ChartsEvent {
  final String id;
  final String name;
  final Completer<bool>? done;

  const ChartsRenameRequested(this.id, this.name, {this.done});

  @override
  List<Object?> get props => [id, name];
}

/// The setup sheet handed an edited chart back. [done] answers once with
/// what the store made of it, or null where the write threw or the bloc
/// closed or found no store — so the caller tells "unchanged" from "refused"
/// and both from a failure.
final class ChartsSaveRequested extends ChartsEvent {
  final SavedChart chart;

  /// The chart the sheet opened with, so the edit lands on the chart as
  /// stored ([ChartService.save], §16 DM); null writes [chart] whole.
  final SavedChart? base;
  final Completer<ChartWriteOutcome?>? done;

  const ChartsSaveRequested(this.chart, {this.base, this.done});

  @override
  List<Object?> get props => [chart, base];
}

/// A row moved — dragged, or Move up / Move down from its menu or from a
/// screen reader. Both indices count in the list as shown, and [newIndex]
/// counts with the moved row already taken out, as
/// `SliverReorderableList.onReorderItem` reports it (`onReorder`'s after its
/// `if (newIndex > oldIndex) newIndex--`). [id] is the chart the page moved:
/// the list can be relisted between the press and its turn, and an index
/// alone would then move whichever row had taken that slot. [done] answers
/// whether the store took the order.
///
/// [isStep] is a Move up or a Move down, one slot from wherever the chart
/// stands once the steps before it are made; a drop goes behind the row it was
/// dropped behind ([ChartService.reorder]). Like [done] it is no part of the
/// event's identity.
final class ChartsReorderRequested extends ChartsEvent {
  final String id;
  final int oldIndex;
  final int newIndex;
  final bool isStep;
  final Completer<bool>? done;

  const ChartsReorderRequested(
    this.oldIndex,
    this.newIndex, {
    required this.id,
    this.isStep = false,
    this.done,
  });

  @override
  List<Object?> get props => [id, oldIndex, newIndex];
}

/// The store published its list again ([ChartService.changes]): another
/// surface wrote, a pull landed, or a database switch brought another
/// store. Added by the bloc itself; the list relists only once it is open.
final class ChartsStoreChanged extends ChartsEvent {
  const ChartsStoreChanged();
}

/// A row's delete, already confirmed on the page. The one write a chart
/// made by a newer version takes (Z); [done] as [ChartsRenameRequested]'s.
final class ChartsDeleteRequested extends ChartsEvent {
  final String id;
  final Completer<bool>? done;

  const ChartsDeleteRequested(this.id, {this.done});

  @override
  List<Object?> get props => [id];
}
