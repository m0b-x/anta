import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/widgets/app_menu_model.dart';
import 'package:anta/widgets/app_places.dart';

void main() {
  final items = [
    for (final menu in appMenus)
      for (final group in menu.groups) ...group,
  ];

  test('every command of the app stands in the menus once', () {
    final ids = [
      for (final item in items)
        ...switch (item) {
          AppMenuCommand(:final id) || AppMenuSubmenu(:final id) => [id],
          AppMenuSystemItem() => const <AppCommandId>[],
        },
    ];
    expect(ids, unorderedEquals(AppCommandId.values));
  });

  test('no two items share a shortcut, the system\'s own included', () {
    final shortcuts = [
      for (final item in items)
        if (item.shortcut case final shortcut?)
          (
            shortcut.trigger,
            shortcut.meta,
            shortcut.shift,
            shortcut.alt,
            shortcut.control,
          ),
    ];
    expect(shortcuts.toSet(), hasLength(shortcuts.length));
    expect(shortcuts.every((shortcut) => shortcut.$2), isTrue);
  });

  test('Go lists the sidebar\'s places in their order', () {
    final go = appMenus[5].groups.expand((group) => group);
    final places = [for (final place in AppPlace.values) commandTo(place)];
    expect([
      for (final item in go.whereType<AppMenuCommand>())
        if (places.contains(item.id)) item.id,
    ], places);
  });

  for (final language in ['en', 'de', 'ro']) {
    test('every title is there in $language, and no menu says one twice', () {
      final l10n = lookupAppLocalizations(Locale(language));
      for (final menu in appMenus) {
        final titles = [
          menu.title(l10n),
          for (final item in menu.groups.expand((group) => group))
            for (final title in switch (item) {
              AppMenuCommand(:final title, :final checkedTitle) => [
                title,
                ?checkedTitle,
              ],
              AppMenuSubmenu(:final title) => [title],
              AppMenuSystemItem(:final title, :final fullScreenTitle) => [
                title,
                ?fullScreenTitle,
              ],
            })
              title(l10n),
        ];
        expect(titles, everyElement(isNotEmpty));
        // The ANTA menu's own name is none of its lines.
        final lines = titles.skip(1);
        expect(lines.toSet(), hasLength(lines.length), reason: '$titles');
      }
    });
  }

  test('each of the system\'s items is in the xib, where Flutter finds it by '
      'its selector', () {
    final xib = File('macos/Runner/Base.lproj/MainMenu.xib').readAsStringSync();
    final system = items.whereType<AppMenuSystemItem>();
    expect(system, hasLength(7));
    for (final item in system) {
      expect(xib, contains('<action selector="${item.selector}"'));
    }
  });
}
