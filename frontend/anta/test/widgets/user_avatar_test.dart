import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/app_user.dart';
import 'package:anta/widgets/user_avatar.dart';

Widget _wrap(AppUser user) => MaterialApp(
  home: Scaffold(body: UserAvatar(user: user)),
);

const _googlePhoto = 'https://lh3.googleusercontent.com/a/abc=s96-c';

void main() {
  testWidgets('falls back to the person icon without a photo', (tester) async {
    await tester.pumpWidget(_wrap(const AppUser(uid: 'u1')));

    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.foregroundImage, isNull);
    // Must stay null alongside a null image, or CircleAvatar asserts.
    expect(avatar.onForegroundImageError, isNull);
  });

  testWidgets('uses the photo when one is present', (tester) async {
    await tester.pumpWidget(
      _wrap(const AppUser(uid: 'u1', photoUrl: _googlePhoto)),
    );

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(
      avatar.foregroundImage,
      isA<NetworkImage>().having((image) => image.url, 'url', _googlePhoto),
    );
    expect(avatar.onForegroundImageError, isNotNull);
  });

  testWidgets('a non-Google address draws the icon and fetches nothing', (
    tester,
  ) async {
    for (final address in [
      'https://evil.example/x.png',
      'http://lh3.googleusercontent.com/a/abc',
      'https://lh3.googleusercontent.com.evil.example/a',
    ]) {
      await tester.pumpWidget(_wrap(AppUser(uid: 'u1', photoUrl: address)));

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.foregroundImage, isNull, reason: address);
      expect(avatar.onForegroundImageError, isNull, reason: address);
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    }
  });

  testWidgets('a failed photo fetch does not throw', (tester) async {
    await tester.pumpWidget(
      _wrap(const AppUser(uid: 'u1', photoUrl: _googlePhoto)),
    );
    // The test HTTP client fails the request; the error handler must swallow
    // it and leave the icon showing.
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
  });
}
