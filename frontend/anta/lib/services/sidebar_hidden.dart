import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/settings_keys.dart';

/// Whether the user put a part of the Mac's window away, kept from launch to
/// launch in the preferences, as `TextZoom` is and for its reason: it is this
/// machine's window's, whichever database is open.
///
/// What is set is the user's choice and is kept at once.
abstract class HiddenPart extends ValueNotifier<bool> {
  HiddenPart(this._key) : super(false);

  final String _key;

  /// Takes up what an earlier launch kept. Before the shell is first drawn, or
  /// the part would be there and then go. Never throws: the launch waits for
  /// it.
  Future<void> restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final kept = preferences.getBool(_key);
      if (kept != null) super.value = kept;
    } catch (e, st) {
      debugPrint('[HiddenPart] $_key not restored: $e\n$st');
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
      await preferences.setBool(_key, isHidden);
    } catch (e, st) {
      debugPrint('[HiddenPart] $_key: $isHidden not kept: $e\n$st');
    }
  }
}

/// The Mac's sidebar. The shell sets it only in a window with room for the
/// sidebar.
class SidebarHidden extends HiddenPart {
  SidebarHidden() : super(SettingsKeys.macSidebarHidden);

  /// The app-wide instance.
  static final SidebarHidden instance = SidebarHidden();
}

/// The day column beside the Mac's Calendar, in a window of any width.
class DayColumnHidden extends HiddenPart {
  DayColumnHidden() : super(SettingsKeys.macDayColumnHidden);

  /// The app-wide instance: every calendar of the window reads the one
  /// choice.
  static final DayColumnHidden instance = DayColumnHidden();
}

/// The column beside the Mac's Overview, the year's months by its List and the
/// month's days by its Month: one choice for both, in a window of any width.
class YearColumnHidden extends HiddenPart {
  YearColumnHidden() : super(SettingsKeys.macYearColumnHidden);

  /// The app-wide instance.
  static final YearColumnHidden instance = YearColumnHidden();
}
