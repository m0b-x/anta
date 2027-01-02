import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/database/database.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/calendar_event_service.dart';

import '../database/support/db_test_support.dart';

/// The scheduler where the app's database cannot be opened. A suite of its
/// own: `path_provider` is not stubbed here, so nothing opens it, and the
/// scheduler suite's stub holds for every one of its cases.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CalendarEventService.reset();
    db = await openTestDatabase();
  });

  tearDown(() async {
    AlertScheduler.reset();
    CalendarEventService.reset();
    await db.close();
  });

  test('the hub\'s two reads say so, and answer no empty list', () async {
    final scheduler = AlertScheduler.forTesting(
      db: db,
      gateway: NoOpAlertGateway(),
      databaseName: 'gym_notes',
    );

    await expectLater(scheduler.hubEntries(), throwsStateError);
    await expectLater(
      scheduler.digestEntries(),
      throwsA(isA<MissingPluginException>()),
    );
  });
}
