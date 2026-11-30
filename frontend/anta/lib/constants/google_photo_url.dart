/// The one kind of photo address a pair's profile may carry, mirroring
/// `validProfile` in `firestore.rules`: the partner's app fetches it as it
/// is, so any other host would learn that phone's IP address and when it
/// draws the avatar. Change both together.
abstract final class GooglePhotoUrlRule {
  /// A Google account photo, matched as a whole: HTTPS on an
  /// `lh<N>.googleusercontent.com` host, never a look-alike host around it.
  static const String pattern =
      r'^https://lh[0-9]+[.]googleusercontent[.]com/.*$';

  /// The longest address the rules accept.
  static const int maxLength = 2000;
}
