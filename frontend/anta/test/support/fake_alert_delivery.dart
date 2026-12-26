import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/alert_scheduler.dart';

/// Registers a silent gateway for the current test that says whether this
/// device rings: [canDeliver] false is the Mac's own binding, true a phone's
/// answer over the same silence. It takes the place of a binding the app's own
/// registration made, and of a scheduler built over it: a live one answers by
/// the gateway it was built with.
void bindAlertDelivery({required bool canDeliver}) {
  AlertScheduler.reset();
  if (GetIt.I.isRegistered<AlertGateway>()) {
    GetIt.I.unregister<AlertGateway>();
  }
  GetIt.I.registerSingleton<AlertGateway>(
    canDeliver ? const _DeliveringGateway() : const NoOpAlertGateway(),
  );
  addTearDown(() {
    AlertScheduler.reset();
    GetIt.I.unregister<AlertGateway>();
  });
}

class _DeliveringGateway extends NoOpAlertGateway {
  const _DeliveringGateway();

  @override
  bool get canDeliver => true;
}
