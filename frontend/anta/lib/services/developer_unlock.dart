import 'package:flutter/services.dart';

import '../models/dev_options.dart';
import 'dev_options_service.dart';

/// The way into the developer options that no screen names: [presses] on the
/// app's icon, none longer than [pause] after the one before it. One for each
/// icon that counts them: the drawer's, and on the Mac the About's.
class DeveloperUnlock {
  static const int presses = 5;
  static const Duration pause = Duration(seconds: 2);

  int _count = 0;
  DateTime? _last;

  /// Counts a press and answers true once it has unlocked the mode. Further
  /// ones do nothing where it is unlocked already.
  Future<bool> press() async {
    final now = DateTime.now();
    final last = _last;
    if (last != null && now.difference(last) > pause) _count = 0;
    _last = now;
    if (++_count < presses) return false;
    _count = 0;
    _last = null;
    return unlock();
  }

  /// Unlocks the mode without a count, for a road of its own. False where it
  /// was.
  static Future<bool> unlock() async {
    final options = DevOptions.instance;
    if (options.developerModeUnlocked) return false;
    options.developerModeUnlocked = true;
    final service = await DevOptionsService.getInstance();
    await service.saveOptions();
    HapticFeedback.mediumImpact();
    return true;
  }
}
