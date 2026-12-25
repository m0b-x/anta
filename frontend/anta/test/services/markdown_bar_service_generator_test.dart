import 'package:flutter_test/flutter_test.dart';

import 'package:anta/config/default_markdown_shortcuts.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/markdown_bar_profile.dart';
import 'package:anta/services/markdown_bar_service.dart';

import '../database/support/db_test_support.dart';

/// The Generator reaches a bar saved before it existed once, hidden and at
/// the end, and never comes back to a bar it was taken out of.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(MarkdownBarService.reset);

  const id = 'default_generator';

  /// The shortcuts of a build that had no Generator yet, in an order of
  /// their owner's.
  final before = [
    for (final s in DefaultMarkdownShortcuts.shortcuts.reversed)
      if (s.id != id) s,
  ];

  MarkdownBarProfile profile(String profileId) => MarkdownBarProfile(
    id: profileId,
    name: profileId,
    isDefault: profileId == MarkdownBarProfile.defaultProfileId,
    shortcuts: before,
    updatedAt: DateTime(2026, 10, 1),
  );

  /// The service over a database that held [profiles] before its first load
  /// by this build.
  Future<MarkdownBarService> open(
    AppDatabase db, [
    List<MarkdownBarProfile>? profiles,
  ]) async {
    if (profiles != null) {
      await db.userSettingsDao.setValue(
        'markdown_bar_profiles',
        MarkdownBarProfile.encodeList(profiles),
      );
    }
    return MarkdownBarService.forTesting(db);
  }

  Iterable<CustomMarkdownShortcut> generatorsOf(MarkdownBarProfile profile) =>
      profile.shortcuts.where((s) => s.id == id);

  test('every existing profile gains it once, hidden, at the end', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    var service = await open(db, [
      profile(MarkdownBarProfile.defaultProfileId),
      profile('second'),
    ]);

    void check() {
      expect(service.profiles, hasLength(2));
      for (final profile in service.profiles) {
        expect(
          profile.shortcuts.take(before.length),
          before,
          reason: 'nothing the owner had moved',
        );
        expect(profile.shortcuts, hasLength(before.length + 1));
        expect(profile.shortcuts.last.id, id);
        expect(profile.shortcuts.last.isVisible, isFalse);
      }
    }

    check();
    MarkdownBarService.reset();
    service = await open(db);
    check();
  });

  test('one that was taken out does not return on the next load', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    var service = await open(db, [
      profile(MarkdownBarProfile.defaultProfileId),
    ]);
    await service.updateShortcuts(MarkdownBarProfile.defaultProfileId, before);

    MarkdownBarService.reset();
    service = await open(db);

    expect(generatorsOf(service.profiles.single), isEmpty);
  });

  test('a new profile holds it once, in its shipped place', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final service = await open(db);

    expect(generatorsOf(service.profiles.single), hasLength(1));
    expect(
      service.profiles.single.shortcuts,
      DefaultMarkdownShortcuts.shortcuts,
    );
  });
}
