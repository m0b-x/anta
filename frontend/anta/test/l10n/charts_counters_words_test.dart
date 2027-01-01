import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/l10n/app_localizations.dart';

/// The words Charts and Counters have on the Mac alone
/// (`docs/macos-counters-charts-spec.md` §9), each count in the form its
/// number takes: Romanian has one for 2 to 19 and another from 20 on.
void main() {
  List<String> words(String language) {
    final l10n = lookupAppLocalizations(Locale(language));
    return [
      for (final count in const [0, 1, 2, 19, 20]) ...[
        l10n.chartsCount(count),
        l10n.countersCount(count),
      ],
      l10n.noChartOpen,
      l10n.counterAddStep(5),
      l10n.counterSubtractStep(5),
    ];
  }

  test('in English', () {
    expect(words('en'), [
      ...['No charts', 'No counters', '1 chart', '1 counter'],
      ...['2 charts', '2 counters', '19 charts', '19 counters'],
      ...['20 charts', '20 counters'],
      ...['No chart open', 'Add 5', 'Subtract 5'],
    ]);
  });

  test('in German', () {
    expect(words('de'), [
      ...['Keine Diagramme', 'Keine Zähler', '1 Diagramm', '1 Zähler'],
      ...['2 Diagramme', '2 Zähler', '19 Diagramme', '19 Zähler'],
      ...['20 Diagramme', '20 Zähler'],
      ...['Kein Diagramm geöffnet', 'Um 5 erhöhen', 'Um 5 verringern'],
    ]);
  });

  test('in Romanian', () {
    expect(words('ro'), [
      ...['Niciun grafic', 'Niciun contor', '1 grafic', '1 contor'],
      ...['2 grafice', '2 contoare', '19 grafice', '19 contoare'],
      ...['20 de grafice', '20 de contoare'],
      ...['Niciun grafic deschis', 'Adaugă 5', 'Scade 5'],
    ]);
  });
}
