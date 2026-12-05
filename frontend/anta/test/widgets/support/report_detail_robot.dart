import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/bloc/calendar_report/report_detail_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/pages/calendar_report_detail_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/report_detail_time_body.dart';

import 'report_robot.dart';

/// Drives a Report detail page for its suite, over a report page the
/// [ReportRobot] opened: pushes one from a card or straight through the
/// navigator, reads the top page's state and rows by their `SemanticsIds`,
/// and picks in its menus.
class ReportDetailRobot {
  const ReportDetailRobot(this.tester, this.report);

  final WidgetTester tester;

  /// The report page underneath.
  final ReportRobot report;

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  /// The report page's body, offstage too: a detail covers it.
  Finder get _reportBody =>
      find.bySemanticsIdentifier(SemanticsIds.reportBody, skipOffstage: false);

  /// The report bloc both pages read.
  CalendarReportBloc get reportBloc =>
      tester.element(_reportBody).read<CalendarReportBloc>();

  /// Taps the report's Over time card and pumps the pushed route's first
  /// frame only: what a case reads next is that frame.
  Future<void> openFromTrend() async {
    await report.reveal(byId(SemanticsIds.reportTrend));
    await tester.tap(byId(SemanticsIds.reportTrend));
    await tester.pump();
  }

  /// Taps the report's [tile] and lets the push run out.
  Future<void> openFromTile(String tile) async {
    await tester.tap(byId(SemanticsIds.reportTile(tile)));
    await tester.pumpAndSettle();
  }

  /// Pushes [subject]'s page over the report, as a card's tap would.
  Future<void> openSubject(ReportDetailSubject subject) async {
    final context = tester.element(_reportBody);
    AppNavigator.toCalendarReportDetail(
      context,
      bloc: reportBloc,
      subject: subject,
    );
    await tester.pumpAndSettle();
  }

  /// Every detail page in the tree, the top one last: a route's first frame
  /// is built offstage, and a covered route stays in the tree offstage.
  Finder get pages =>
      find.byType(CalendarReportDetailPage, skipOffstage: false);

  /// The top detail page.
  Finder get page => pages.last;

  /// The top detail page's state, read off its Over time body.
  ReportDetailState get state => tester
      .widget<ReportDetailTimeBody>(
        find.byType(ReportDetailTimeBody, skipOffstage: false).last,
      )
      .state;

  ReportBreakdown get breakdown => state.breakdown!;

  Finder period(DateTime start) => byId(SemanticsIds.reportDetailPeriod(start));

  /// A period row, found offstage too, so a case can read a route's first
  /// frame.
  FormMeterRow periodRow(DateTime start) {
    final id = SemanticsIds.reportDetailPeriod(start);
    return tester.widget<FormMeterRow>(
      find
          .byWidgetPredicate(
            (w) => w is FormMeterRow && w.identifier == id,
            skipOffstage: false,
          )
          .last,
    );
  }

  /// The top page's meter row [id] — a goal period, a weekday, an hour —
  /// found offstage too and by the row's own identifier, so a route still
  /// animating in is read.
  FormMeterRow meterRow(String id) => tester.widget<FormMeterRow>(
    find
        .byWidgetPredicate(
          (w) => w is FormMeterRow && w.identifier == id,
          skipOffstage: false,
        )
        .last,
  );

  /// Whether the top page has built a meter row [id].
  bool hasMeterRow(String id) => find
      .byWidgetPredicate(
        (w) => w is FormMeterRow && w.identifier == id,
        skipOffstage: false,
      )
      .evaluate()
      .isNotEmpty;

  /// The value of the top page's read row [id] — Total, Goal, This year —
  /// which is its caption.
  String? readValue(String id) => meterRow(id).caption;

  /// The report shown under both pages.
  CalendarReport get shownReport => (reportBloc.state as ReportShown).shown!;

  Finder get _scrollable => find
      .descendant(
        of: byId(SemanticsIds.reportDetailBody),
        matching: find.byType(Scrollable),
      )
      .first;

  /// Scrolls the top page until [finder] is built and on screen.
  Future<void> reveal(Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: _scrollable,
      maxScrolls: 200,
    );
    await tester.pump();
  }

  Future<void> _pick(String row, String item) async {
    await tester.tap(byId(row));
    await tester.pumpAndSettle();
    await tester.tap(byId(item));
    await tester.pumpAndSettle();
  }

  /// Opens Show and leaves its menu up.
  Future<void> openShow() async {
    await tester.tap(byId(SemanticsIds.reportDetailShow));
    await tester.pumpAndSettle();
  }

  /// The items of the menu up, by id, with whether each is enabled.
  Map<String, bool> get menuItems => {
    for (final row in tester.widgetList<FormMenuItemRow>(
      find.byType(FormMenuItemRow),
    ))
      row.identifier!: row.enabled,
  };

  Future<void> closeMenu() async {
    Navigator.of(tester.element(find.byType(FormMenuItemRow).first)).pop();
    await tester.pumpAndSettle();
  }

  Future<void> pickShow(ReportBreakdownMeasure measure) => _pick(
    SemanticsIds.reportDetailShow,
    SemanticsIds.reportDetailShowItem(measure.name),
  );

  Future<void> pickBy(ReportTrendUnit unit) => _pick(
    SemanticsIds.reportDetailBy,
    SemanticsIds.reportDetailByItem(unit.name),
  );
}
