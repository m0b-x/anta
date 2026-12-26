import 'package:drift/drift.dart' show QueryExecutor, QueryInterceptor;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/config/default_markdown_shortcuts.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/markdown_bar_profile.dart';
import 'package:anta/services/markdown_bar_service.dart';

import '../database/support/db_test_support.dart';

/// The Generator reaches every bar that lacks it once, hidden and at the end
/// — a bar restored from an older backup included — and leaves a bar that
/// holds it as its owner arranged it.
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

  /// The service over a database that holds [profiles], or what it already
  /// held.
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

  /// Every profile is [before] with the hidden Generator behind it.
  void expectAppended(MarkdownBarService service) {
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

  test('every existing profile gains it once, hidden, at the end; the next '
      'load writes nothing', () async {
    final writes = _ProfileWrites();
    final db = await openTestDatabase(interceptor: writes);
    addTearDown(db.close);
    expectAppended(
      await open(db, [
        profile(MarkdownBarProfile.defaultProfileId),
        profile('second'),
      ]),
    );
    final stored = await db.userSettingsDao.getValue('markdown_bar_profiles');

    expect(writes.count, isPositive);
    MarkdownBarService.reset();
    writes.count = 0;
    expectAppended(await open(db));

    expect(writes.count, 0);
    expect(await db.userSettingsDao.getValue('markdown_bar_profiles'), stored);
  });

  test('profiles restored from a backup older than it gain it too', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final first = await open(db);
    expect(generatorsOf(first.profiles.single), hasLength(1));

    // As `BackupService` does: the restored rows are written, then the bar
    // is reset and read again.
    MarkdownBarService.reset();
    expectAppended(
      await open(db, [
        profile(MarkdownBarProfile.defaultProfileId),
        profile('second'),
      ]),
    );
  });

  test('one the owner showed and moved stays as it is', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    var service = await open(db);
    final arranged = [
      generatorsOf(service.profiles.single).single.copyWith(isVisible: true),
      ...before,
    ];
    await service.updateShortcuts(
      MarkdownBarProfile.defaultProfileId,
      arranged,
    );

    MarkdownBarService.reset();
    service = await open(db);

    expect(service.profiles.single.shortcuts, arranged);
  });

  test('a new profile holds it once, in its shipped place', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    var service = await open(db);
    final added = await service.addProfile('Second');

    void check() {
      expect(service.profiles, hasLength(2));
      final profile = service.profiles.firstWhere((p) => p.id == added);
      expect(generatorsOf(profile), hasLength(1));
      expect(profile.shortcuts, DefaultMarkdownShortcuts.shortcuts);
    }

    check();
    MarkdownBarService.reset();
    service = await open(db);
    check();
  });
}

/// Counts the writes of the profiles' own row.
class _ProfileWrites extends QueryInterceptor {
  int count = 0;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (args.contains('markdown_bar_profiles')) count++;
    return super.runInsert(executor, statement, args);
  }
}
