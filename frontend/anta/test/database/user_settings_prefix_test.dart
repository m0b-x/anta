import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';

import 'support/db_test_support.dart';

/// `UserSettingsDao.getKeysWithPrefix` reads a range of the key, whose upper
/// bound is the prefix with its last character bumped: right for an ASCII
/// last character only, so any other prefix is refused, as an empty one is.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() async {
    db = await openTestDatabase();
  });

  tearDown(() => db.close());

  test('the keys that start with the prefix, and no other', () async {
    await db.userSettingsDao.setValues({
      'p_1': 'a',
      'p_2': 'b',
      'p': 'c',
      'pX1': 'd',
      'pa1': 'e',
      'o_1': 'f',
    });

    final keys = await db.userSettingsDao.getKeysWithPrefix('p_');

    expect(keys..sort(), ['p_1', 'p_2']);
  });

  test('an empty prefix and one that ends outside ASCII throw', () {
    expect(() => db.userSettingsDao.getKeysWithPrefix(''), throwsArgumentError);
    expect(
      () => db.userSettingsDao.getKeysWithPrefix('chart_ü'),
      throwsArgumentError,
    );
    expect(
      () => db.userSettingsDao.getKeysWithPrefix('chart_\u{1F4C8}'),
      throwsArgumentError,
    );
  });
}
