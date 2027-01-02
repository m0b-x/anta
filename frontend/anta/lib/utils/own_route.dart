import 'package:flutter/widgets.dart';

/// Takes the route [context] stands on away with [result], whatever lies over
/// it, and nothing where it has left already.
///
/// For a sheet that leaves as its write ends: a quit of the Mac app that has
/// waited too long for that write puts its question over the sheet, and a pop
/// would answer it for the person.
void leaveOwnRoute(BuildContext context, [Object? result]) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}
