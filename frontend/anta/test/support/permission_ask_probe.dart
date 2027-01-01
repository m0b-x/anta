import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:anta/models/app_permission.dart';
import 'package:anta/services/permission_service.dart';
import 'package:anta/services/settings_service.dart';

import '../services/permission_support.dart';
import 'fake_alert_delivery.dart';

/// What a save does about the permissions an alert needs, seen from outside:
/// the prompt, the message under it and the note that the person was asked.
/// On a device that rings all three come, on one that does not none does
/// (`docs/macos-alerts.md`, A19).
///
/// It stands at the end of each surface's own road, so the suite that drives
/// the road [bind]s one before the save and calls [expectAnswer] after it. The
/// suite owns the settings database the note is read back from.
class PermissionAskProbe {
  PermissionAskProbe._(this._tester, this._gateway, {required this.canDeliver});

  /// Binds a device that [canDeliver] or cannot, where notifications were
  /// never granted and alarms stay refused.
  factory PermissionAskProbe.bind(
    WidgetTester tester, {
    required bool canDeliver,
  }) {
    bindAlertDelivery(canDeliver: canDeliver);
    final gateway = FakePermissionGateway(
      statuses: {
        for (final permission in AppPermission.values)
          permission: PermissionStatus.granted,
        AppPermission.notifications: PermissionStatus.denied,
        AppPermission.exactAlarms: PermissionStatus.denied,
      },
    );
    final permissions = permissionServiceOver(gateway);
    GetIt.I.registerSingleton<PermissionService>(permissions);
    addTearDown(() async {
      await GetIt.I.unregister<PermissionService>();
      await permissions.dispose();
    });
    return PermissionAskProbe._(tester, gateway, canDeliver: canDeliver);
  }

  /// A device as the title of a case names it.
  static String deviceName({required bool canDeliver}) =>
      canDeliver ? 'a device that rings' : 'a device that does not ring';

  final WidgetTester _tester;
  final FakePermissionGateway _gateway;
  final bool canDeliver;

  final Finder _message = find.text(
    "This can't ring until a permission is turned on",
  );

  Future<void> expectAnswer() async {
    // Real time for the database under the save and under the check. Where
    // nothing is to come there is nothing to wait for, so a fixed while of it,
    // longer than the answer takes on a device that rings.
    for (var i = 0; i < 300; i++) {
      await _tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await _tester.pump();
      if (canDeliver ? _message.evaluate().isNotEmpty : i == 30) break;
    }
    expect(
      _gateway.prompts,
      canDeliver ? [AppPermission.notifications] : isEmpty,
    );
    expect(_message, canDeliver ? findsOneWidget : findsNothing);
    final asked = await _tester.runAsync(
      () async =>
          (await SettingsService.getInstance()).getAlertNotificationsAsked(),
    );
    expect(asked, canDeliver);
    // The message runs out, so its timer does not outlive the case.
    await _tester.pump(const Duration(seconds: 10));
    await _tester.pumpAndSettle();
  }
}
