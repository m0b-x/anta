import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_detail.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the measure a tile opens on (§5.1)', () {
    test('every tile has one, and Attended and Missed share Attendance', () {
      expect(
        {
          for (final tile in ReportTile.values)
            tile: ReportTimeDetail.measureOfTile(tile),
        },
        {
          ReportTile.events: ReportBreakdownMeasure.events,
          ReportTile.planned: ReportBreakdownMeasure.events,
          ReportTile.attended: ReportBreakdownMeasure.attendance,
          ReportTile.missed: ReportBreakdownMeasure.attendance,
          ReportTile.hours: ReportBreakdownMeasure.hours,
          ReportTile.tasks: ReportBreakdownMeasure.tasks,
        },
      );
    });
  });

  group('the measure a category opens on (§5.1)', () {
    test('a primary with a period value of its own keeps it', () {
      expect(
        ReportTimeDetail.measureOfPrimary(ReportMeasure.hours),
        ReportBreakdownMeasure.hours,
      );
      expect(
        ReportTimeDetail.measureOfPrimary(ReportMeasure.attendance),
        ReportBreakdownMeasure.attendance,
      );
      expect(
        ReportTimeDetail.measureOfPrimary(ReportMeasure.tasks),
        ReportBreakdownMeasure.tasks,
      );
      expect(
        ReportTimeDetail.measureOfPrimary(ReportMeasure.money),
        ReportBreakdownMeasure.money,
      );
    });

    test('every other primary opens on Events', () {
      for (final primary in [
        ReportMeasure.count,
        ReportMeasure.events,
        ReportMeasure.cancelled,
        ReportMeasure.lastSeen,
        ReportMeasure.leadTime,
        ReportMeasure.timing,
        ReportMeasure.daysUntil,
      ]) {
        expect(
          ReportTimeDetail.measureOfPrimary(primary),
          ReportBreakdownMeasure.events,
          reason: primary.name,
        );
      }
    });
  });

  group('a category\'s page (ofCategory)', () {
    final measures = {
      for (final (id, primary) in [
        ('work', ReportMeasure.hours),
        ('gym', ReportMeasure.attendance),
        ('chores', ReportMeasure.tasks),
        ('rent', ReportMeasure.money),
      ])
        id: ReportMeasures(categoryId: id, primary: primary),
    };

    test('a category with a primary opens on its measure', () {
      expect(
        {
          for (final id in measures.keys)
            id: ReportTimeDetail.ofCategory(id, measures).measure,
        },
        {
          'work': ReportBreakdownMeasure.hours,
          'gym': ReportBreakdownMeasure.attendance,
          'chores': ReportBreakdownMeasure.tasks,
          'rent': ReportBreakdownMeasure.money,
        },
      );
      expect(
        ReportTimeDetail.ofCategory('gym', measures).scope,
        const ReportScopeCategory('gym'),
      );
    });

    test('one the measures do not hold opens on Events', () {
      expect(
        ReportTimeDetail.ofCategory('travel', measures),
        const ReportTimeDetail(
          ReportScopeCategory('travel'),
          measure: ReportBreakdownMeasure.events,
        ),
      );
    });

    test('the unit is passed through, and absent stays the chart\'s', () {
      expect(
        ReportTimeDetail.ofCategory(
          'work',
          measures,
          unit: ReportTrendUnit.month,
        ).unit,
        ReportTrendUnit.month,
      );
      expect(ReportTimeDetail.ofCategory('work', measures).unit, isNull);
    });
  });

  group('subjects are values', () {
    test('two taps on the same thing name the same subject', () {
      expect(
        const ReportTimeDetail(
          ReportScopeCategory('gym'),
          measure: ReportBreakdownMeasure.hours,
          unit: ReportTrendUnit.month,
        ),
        const ReportTimeDetail(
          ReportScopeCategory('gym'),
          measure: ReportBreakdownMeasure.hours,
          unit: ReportTrendUnit.month,
        ),
      );
      expect(const ReportGoalDetail('gym'), const ReportGoalDetail('gym'));
      expect(const ReportWhenDetail(), const ReportWhenDetail());
    });

    test('a scope, a measure or a unit apart is another subject', () {
      const base = ReportTimeDetail(ReportScopeCategory('gym'));
      expect(base, isNot(const ReportTimeDetail(ReportScopeCategory('run'))));
      expect(base, isNot(const ReportTimeDetail(ReportScopeAll())));
      expect(
        base,
        isNot(
          const ReportTimeDetail(
            ReportScopeCategory('gym'),
            measure: ReportBreakdownMeasure.tasks,
          ),
        ),
      );
      expect(
        base,
        isNot(
          const ReportTimeDetail(
            ReportScopeCategory('gym'),
            unit: ReportTrendUnit.week,
          ),
        ),
      );
      expect(const ReportGoalDetail('gym'), isNot(const ReportGoalDetail('x')));
    });
  });
}
