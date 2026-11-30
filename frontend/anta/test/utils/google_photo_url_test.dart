import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/google_photo_url.dart';

void main() {
  // The same addresses `test/firestore/rules_test.dart` puts to
  // `validProfile`, so the app and the rules judge alike.
  const google = 'https://lh3.googleusercontent.com/a/abc=s96-c';

  test('a Google-hosted photo passes as it is', () {
    expect(googlePhotoUrl(google), google);
    expect(
      googlePhotoUrl('https://lh6.googleusercontent.com/-x/photo.jpg'),
      'https://lh6.googleusercontent.com/-x/photo.jpg',
    );
  });

  test('no address stays none', () {
    expect(googlePhotoUrl(null), isNull);
  });

  test('any other address is none', () {
    for (final address in [
      'https://evil.example/x.png',
      'http://lh3.googleusercontent.com/a/abc',
      'https://lh3.googleusercontent.com.evil.example/a',
      'https://xlh3.googleusercontent.com/a',
      'https://evil.example/?u=https://lh3.googleusercontent.com/a',
      'https://lh3.googleusercontent.com',
      'https://lh3.googleusercontentXcom/a',
      ' $google',
      '$google\n',
      '',
    ]) {
      expect(googlePhotoUrl(address), isNull, reason: address);
    }
  });

  test('a Google-hosted address past 2000 characters is none', () {
    const host = 'https://lh3.googleusercontent.com/';
    final longest = host + 'a' * (2000 - host.length);
    expect(googlePhotoUrl(longest), longest);
    expect(googlePhotoUrl('${longest}a'), isNull);
  });
}
