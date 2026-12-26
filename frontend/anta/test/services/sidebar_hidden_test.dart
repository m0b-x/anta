import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/services/device_state.dart';
import 'package:anta/services/sidebar_hidden.dart';

import '../support/scripted_prefs_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<bool?> kept() async {
    await pumpEventQueue();
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(SettingsKeys.macSidebarHidden);
  }

  test('each choice is kept, and the next launch takes it up', () async {
    final hidden = SidebarHidden();
    await hidden.restore();
    expect(hidden.value, isFalse);
    expect(await kept(), isNull);

    for (final choice in [true, false]) {
      hidden.value = choice;
      expect(await kept(), choice);
      final next = SidebarHidden();
      await next.restore();
      expect(next.value, choice);
    }
  });

  test('what is no choice is left aside', () async {
    SharedPreferences.setMockInitialValues({
      SettingsKeys.macSidebarHidden: 'yes',
    });
    final hidden = SidebarHidden();
    await hidden.restore();
    expect(hidden.value, isFalse);
  });

  test('taking it up writes nothing, and one that cannot be kept still '
      'holds', () async {
    final store = ScriptedPrefsStore.install({
      SettingsKeys.macSidebarHidden: true,
    });
    var writes = 0;
    store.failWrite = (_) {
      writes++;
      return true;
    };
    final hidden = SidebarHidden();
    await hidden.restore();
    await pumpEventQueue();
    expect(hidden.value, isTrue);
    expect(writes, 0);

    hidden.value = false;
    await pumpEventQueue();
    expect(hidden.value, isFalse);
    expect(writes, 1);
  });

  test("is this machine's: a database switch leaves it, and it is no state "
      'a new phone drops', () async {
    final hidden = SidebarHidden()..value = true;
    await pumpEventQueue();
    DatabaseLifecycle.notifyDatabaseSwitching();
    expect(hidden.value, isTrue);
    expect(await kept(), isTrue);
    expect(DeviceState.keys, isNot(contains(SettingsKeys.macSidebarHidden)));
  });
}
