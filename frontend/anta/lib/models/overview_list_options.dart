import 'package:equatable/equatable.dart';

/// Which end of the period the overview list starts from. Persisted by name;
/// [fromName] falls back to [oldestFirst] for a value written by a newer
/// build.
enum OverviewOrder {
  oldestFirst,
  newestFirst;

  static OverviewOrder fromName(String? name) {
    for (final order in values) {
      if (order.name == name) return order;
    }
    return oldestFirst;
  }
}

/// Whether a recurring event lists every occurrence in the period or one row
/// standing for all of them. Persisted by name; [fromName] falls back to
/// [everyOccurrence].
enum OverviewRows {
  everyOccurrence,
  perEvent;

  static OverviewRows fromName(String? name) {
    for (final rows in values) {
      if (rows.name == name) return rows;
    }
    return everyOccurrence;
  }
}

/// The overview list's options sheet, every one persisted. Missed only,
/// which narrows rather than presents, is an axis of the page's filter
/// since D34 of `docs/calendar-linked-views-roadmap.md`.
///
/// The two layers default apart: holidays are a handful of days off a year,
/// so they are on; fasting is long and personal, so it is asked for.
class OverviewListOptions extends Equatable {
  final OverviewOrder order;
  final OverviewRows rows;
  final bool showHolidays;
  final bool showFasting;

  const OverviewListOptions({
    this.order = OverviewOrder.oldestFirst,
    this.rows = OverviewRows.everyOccurrence,
    this.showHolidays = true,
    this.showFasting = false,
  });

  static const OverviewListOptions defaults = OverviewListOptions();

  OverviewListOptions copyWith({
    OverviewOrder? order,
    OverviewRows? rows,
    bool? showHolidays,
    bool? showFasting,
  }) {
    return OverviewListOptions(
      order: order ?? this.order,
      rows: rows ?? this.rows,
      showHolidays: showHolidays ?? this.showHolidays,
      showFasting: showFasting ?? this.showFasting,
    );
  }

  @override
  List<Object?> get props => [order, rows, showHolidays, showFasting];
}
