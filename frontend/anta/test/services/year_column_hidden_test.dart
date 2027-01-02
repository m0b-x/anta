import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/settings_keys.dart';
import 'package:anta/services/device_state.dart';
import 'package:anta/services/sidebar_hidden.dart';

/// What the Overview's year column's choice has of its own; how one is kept is the
/// sidebar's too, in `sidebar_hidden_test.dart`.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test("is kept from launch to launch under a key of its own, and the "
      "sidebar's and the day column's choices are not touched", () async {
    final hidden = YearColumnHidden();
    await hidden.restore();
    expect(hidden.value, isFalse);

    hidden.value = true;
    await pumpEventQueue();
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getKeys(), {SettingsKeys.macYearColumnHidden});

    final next = YearColumnHidden();
    final sidebar = SidebarHidden();
    final day = DayColumnHidden();
    for (final part in [next, sidebar, day]) {
      await part.restore();
    }
    expect(next.value, isTrue);
    expect((sidebar.value, day.value), (false, false));
  });

  test("is this machine's window's: no state a new phone drops", () {
    expect(DeviceState.keys, isNot(contains(SettingsKeys.macYearColumnHidden)));
  });

  test('is taken up on the Mac alone, before the first frame of the app', () {
    final main = File('lib/main.dart').readAsStringSync();
    final restore = main.indexOf(
      'if (MacLayout.active) await YearColumnHidden.instance.restore();',
    );
    expect(restore, isNonNegative);
    expect(restore, lessThan(main.indexOf('await SidebarHidden.instance')));
  });
}
