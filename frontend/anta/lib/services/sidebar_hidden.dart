import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/settings_keys.dart';

/// Whether the user hid the Mac's sidebar, kept from launch to launch in the
/// preferences, as `TextZoom` is and for its reason: it is this machine's
/// window's, whichever database is open.
///
/// What is set is the user's choice and is kept at once. The shell sets it
/// only in a window with room for the sidebar.
class SidebarHidden extends ValueNotifier<bool> {
  SidebarHidden() : super(false);

  /// The app-wide instance.
  static final SidebarHidden instance = SidebarHidden();

  /// Takes up what an earlier launch kept. Before the shell is first drawn, or
  /// the sidebar would be there and then go. Never throws: the launch waits
  /// for it.
  Future<void> restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final kept = preferences.getBool(SettingsKeys.macSidebarHidden);
      if (kept != null) super.value = kept;
    } catch (e, st) {
      debugPrint('[SidebarHidden] not restored: $e\n$st');
    }
  }

  @override
  set value(bool isHidden) {
    if (isHidden == value) return;
    super.value = isHidden;
    unawaited(_keep(isHidden));
  }

  Future<void> _keep(bool isHidden) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(SettingsKeys.macSidebarHidden, isHidden);
    } catch (e, st) {
      debugPrint('[SidebarHidden] $isHidden not kept: $e\n$st');
    }
  }
}
