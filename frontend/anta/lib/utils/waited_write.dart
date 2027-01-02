import 'dart:async';

import 'package:get_it/get_it.dart';

import '../core/mac_layout.dart';
import '../services/unsaved_work_registry.dart';

/// Has a quit of the Mac app wait for [write], and answers what it does.
///
/// A quit applies what a small window keeps in the turn in which that leaves,
/// and would end the app over the write (`docs/macos-calendar-forms.md`, F21).
/// Only while it is out: one that is refused is over, and not tried again. Off
/// the Mac this is [write] alone.
Future<T> waitedForByQuit<T>(Future<T> write) {
  if (MacLayout.active && GetIt.I.isRegistered<UnsavedWorkRegistry>()) {
    final release = GetIt.I<UnsavedWorkRegistry>().registerHolder(
      () => write,
      isWritten: () => false,
    );
    // Before whoever waits for it: the quit asks what is left right after.
    unawaited(write.then((_) => release(), onError: (_) => release()));
  }
  return write;
}
