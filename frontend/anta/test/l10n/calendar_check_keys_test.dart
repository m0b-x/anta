import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// gen-l10n takes a message's placeholders from the English file alone, so a
/// German or Romanian check string that drops one still compiles and stops
/// saying the number. This holds every `calendarCheck*` key to the three
/// ARBs, to the English placeholders, and every Romanian plural among them
/// to its `few` form ("de 5 ori", not "de 5 de ori").
void main() {
  Map<String, dynamic> read(String language) =>
      json.decode(File('lib/l10n/app_$language.arb').readAsStringSync())
          as Map<String, dynamic>;

  final english = read('en');
  final keys = [
    for (final key in english.keys)
      if (key.startsWith('calendarCheck')) key,
  ];

  test('the checks have strings to check', () {
    expect(keys, isNotEmpty);
  });

  Iterable<String> placeholdersOf(String key) {
    final meta = english['@$key'] as Map<String, dynamic>?;
    return (meta?['placeholders'] as Map<String, dynamic>?)?.keys ??
        const <String>[];
  }

  bool says(String message, String name) =>
      RegExp('\\{${RegExp.escape(name)}[,}]').hasMatch(message);

  // A placeholder English does not need may still be declared for another
  // language's grammar (the Romanian gender of a period's noun).
  for (final language in const ['de', 'ro']) {
    test('every $language check string keeps the English placeholders', () {
      final strings = read(language);
      for (final key in keys) {
        final value = strings[key];
        expect(value, isA<String>(), reason: '$language lacks $key');
        for (final name in placeholdersOf(key)) {
          if (!says(english[key] as String, name)) continue;
          expect(
            says(value as String, name),
            isTrue,
            reason: '$language $key drops {$name}',
          );
        }
      }
    });
  }

  test('every Romanian check plural carries few', () {
    final romanian = read('ro');
    for (final key in keys) {
      final value = romanian[key] as String;
      if (!value.contains(', plural,')) continue;
      final plurals = ', plural,'.allMatches(value).length;
      expect(
        'few{'.allMatches(value).length,
        plurals,
        reason: 'ro $key lacks a few form',
      );
    }
  });
}
