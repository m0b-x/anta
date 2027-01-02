import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_settings/app_settings_bloc.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import 'app_dialogs.dart';

/// The name the language picker gives [localeCode] (`null` for the
/// phone's), so the hub's Language row reads its value in the dialog's
/// own words.
String languageName(AppLocalizations l10n, String? localeCode) =>
    switch (localeCode) {
      'en' => l10n.english,
      'de' => l10n.german,
      'ro' => l10n.romanian,
      _ => l10n.systemDefault,
    };

/// The name the theme picker gives [mode].
String themeName(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
  ThemeMode.system => l10n.systemTheme,
  ThemeMode.light => l10n.lightTheme,
  ThemeMode.dark => l10n.darkTheme,
};

/// The languages there are to choose, null being the system's, each with the
/// name it has in itself: who cannot read the one the app speaks finds theirs
/// by that.
const List<({String? code, String? ownName})> appLanguages = [
  (code: null, ownName: null),
  (code: 'en', ownName: 'English'),
  (code: 'de', ownName: 'Deutsch'),
  (code: 'ro', ownName: 'Română'),
];

/// The app language picker the settings hub opens. Completes once the
/// dialog is answered or dismissed; the change itself lands through
/// [AppSettingsBloc].
Future<void> showLanguageDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final settingsBloc = context.read<AppSettingsBloc>();
  final currentLocale = settingsBloc.state.localeCode;

  const systemDefault = '_system_';
  final selected = await AppDialogs.radioSelect<String>(
    context,
    title: l10n.selectLanguage,
    options: [
      for (final (:code, :ownName) in appLanguages)
        (
          value: code ?? systemDefault,
          label: languageName(l10n, code),
          subtitle: ownName,
        ),
    ],
    currentValue: currentLocale ?? systemDefault,
    cancelText: l10n.close,
    identifier: SemanticsIds.languageDialog,
  );
  if (selected == null) return; // cancelled
  settingsBloc.add(ChangeLocale(selected == systemDefault ? null : selected));
}

/// The theme picker the settings hub opens. Completes once the dialog is
/// answered or dismissed; the change itself lands through [AppSettingsBloc].
Future<void> showThemeDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final settingsBloc = context.read<AppSettingsBloc>();
  final currentTheme = settingsBloc.state.themeMode;

  final selected = await AppDialogs.choose<ThemeMode>(
    context,
    title: l10n.selectTheme,
    options: [
      (
        value: ThemeMode.system,
        label: themeName(l10n, ThemeMode.system),
        icon: Icons.settings_brightness_rounded,
      ),
      (
        value: ThemeMode.light,
        label: themeName(l10n, ThemeMode.light),
        icon: Icons.light_mode_rounded,
      ),
      (
        value: ThemeMode.dark,
        label: themeName(l10n, ThemeMode.dark),
        icon: Icons.dark_mode_rounded,
      ),
    ],
    currentValue: currentTheme,
    cancelText: l10n.close,
    identifier: SemanticsIds.themeDialog,
  );
  if (selected == null) return;
  settingsBloc.add(ChangeThemeMode(selected));
}
