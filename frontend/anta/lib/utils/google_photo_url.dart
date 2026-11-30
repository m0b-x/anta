import '../constants/google_photo_url.dart';

final RegExp _googlePhoto = RegExp(GooglePhotoUrlRule.pattern);

/// [raw] when it is an address the rules' `validProfile` accepts, else
/// null: what the app sends, reads back from a pair, and fetches, so an
/// address put there by another client never reaches the network.
String? googlePhotoUrl(String? raw) =>
    raw != null &&
        raw.length <= GooglePhotoUrlRule.maxLength &&
        _googlePhoto.hasMatch(raw)
    ? raw
    : null;
