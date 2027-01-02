import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:flutter_test/flutter_test.dart';

/// The words the phone's hub finds its pages by. The Mac's column adds the
/// titles of their rows (`SettingsHubRow.rowTitles`), which the hub never
/// reads: a page there has a search field of its own.
void main() {
  final l10n = AppLocalizationsEn();

  const words = {
    SettingsHubRow.calendarSettings: [
      'Holidays',
      'More settings',
      'Filtering',
      'Events',
      'Holiday set',
      'Removed holidays',
      'Filter chips',
      'Quick filter rows',
      'Event templates',
      'Description length',
      'Suggest a category',
      'Date wheel sets the date',
      'Delete all events',
    ],
    SettingsHubRow.calendarAppearance: [
      'Day cell',
      'Markers',
      'Day rail',
      'Week',
      'Color',
      'Row labels',
    ],
    SettingsHubRow.calendarCategories: ['Create category', 'Delete category'],
    SettingsHubRow.fastingSettings: [
      'Religious fasting',
      'Traditions',
      'Orthodox',
      'Catholic',
      'Muslim',
      'Jewish',
      'Look on the calendar',
      'Multi-day fasts',
      'Your practice',
      'Weekly fast days',
      'Months you keep',
      "Dates I don't fast",
      'How it works',
      'Fasting days',
    ],
    SettingsHubRow.alertSettings: [
      'Alerts',
      'Defaults',
      'Sound and timing',
      'Permissions',
      'Categories',
      'How it works',
      'Get reminded',
      'Timed events',
      'All-day events',
      'Alarm sound',
      'Snooze length',
      'Upcoming alarm notice',
      'Silence after',
      'Test alarm in 10 s',
    ],
    SettingsHubRow.markdownSettings: [
      'Markdown Shortcuts',
      'Toolbar Layout',
      'Utility Buttons',
      'Text colors',
      'Autocomplete',
      'Money ledger',
      'Generator',
      'Generator limit',
    ],
    SettingsHubRow.counterManagement: [
      'Counter Scope',
      'Start Value',
      'Reset Counter',
    ],
    SettingsHubRow.settings: [
      'Startup',
      'Folders & notes',
      'Editor',
      'Auto-save',
      'Feedback & confirmation',
      'Deprecated features',
    ],
    SettingsHubRow.language: ['English', 'German', 'Romanian'],
    SettingsHubRow.theme: ['Select Theme', 'Light', 'Dark', 'System'],
    SettingsHubRow.databaseSettings: [
      'Available Databases',
      'Create New Database',
      'Import Database',
      'Share Database',
      'Maintenance',
      'Danger Zone',
    ],
    SettingsHubRow.syncSettings: [
      'Account',
      'Sync',
      'Pairing',
      'cloud',
      'sync',
      'devices',
      'phone',
      'tablet',
      'space',
      'merge',
      'download',
      'upload',
      'status',
      'offline',
      'stop',
      'automatic',
      'manual',
      'delete',
    ],
    SettingsHubRow.permissions: ['Essential', 'Recommended', 'Options'],
    SettingsHubRow.developerOptions: [
      'Visualization / Debug',
      'Performance Monitoring',
      'Editor Debug',
      'Storage / Data',
    ],
  };

  for (final MapEntry(key: row, value: words) in words.entries) {
    test('the hub finds ${row.name} by the words it always did', () {
      expect(row.keywords(l10n), words);
    });
  }

  test('titles are listed for a page of the Mac\'s alone', () {
    for (final row in SettingsHubRow.values) {
      if (row.pane == null) {
        expect(row.rowTitles(l10n), isEmpty, reason: row.name);
      }
    }
  });
}
