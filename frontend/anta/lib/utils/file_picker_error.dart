import 'package:flutter/services.dart';

/// Whether [error] is a pick refused because the picker is already open —
/// `file_picker` on Android answers a second tap on Import so.
///
/// Never news: the first tap's picker is working, and a message over it
/// would say that import failed.
bool isPickerAlreadyOpen(Object error) =>
    error is PlatformException && error.code == 'already_active';
