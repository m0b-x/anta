import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/app_settings/app_settings_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/settings_catalogue.dart';
import '../widgets/app_settings_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/form_rows.dart';
import '../widgets/unified_app_bars.dart';

/// The app's language in the Mac's Settings, where the phone's hub asks by a
/// dialog ([showLanguageDialog]): a click applies at once and the page stays.
class LanguageSettingsPage extends StatelessWidget {
  const LanguageSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final current = context.select(
      (AppSettingsBloc bloc) => bloc.state.localeCode,
    );
    return _ChoicePage(
      title: l10n.languageSettings,
      identifier: SemanticsIds.settingsBarLanguage,
      choices: [
        for (final (:code, :ownName) in appLanguages)
          (
            identifier: SemanticsIds.settingsLanguage(code),
            // Who cannot read the app's language finds theirs by it (G49).
            label: ownName ?? languageName(l10n, code),
            selected: code == current,
            onTap: () =>
                context.read<AppSettingsBloc>().add(ChangeLocale(code)),
          ),
      ],
    );
  }
}

/// Light, dark or the system's, as [LanguageSettingsPage] has the language.
class ThemeSettingsPage extends StatelessWidget {
  const ThemeSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final current = context.select(
      (AppSettingsBloc bloc) => bloc.state.themeMode,
    );
    return _ChoicePage(
      title: l10n.settingsRowTheme,
      identifier: SemanticsIds.settingsBarTheme,
      choices: [
        for (final mode in ThemeMode.values)
          (
            identifier: SemanticsIds.settingsTheme(mode.name),
            label: themeName(l10n, mode),
            selected: mode == current,
            onTap: () =>
                context.read<AppSettingsBloc>().add(ChangeThemeMode(mode)),
          ),
      ],
    );
  }
}

typedef _Choice = ({
  String identifier,
  String label,
  bool selected,
  VoidCallback onTap,
});

class _ChoicePage extends StatelessWidget {
  const _ChoicePage({
    required this.title,
    required this.identifier,
    required this.choices,
  });

  final String title;
  final String identifier;
  final List<_Choice> choices;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).colorScheme.pageGround,
    appBar: SettingsAppBar(title: title, identifier: identifier),
    body: ListView(
      padding: ShellMetrics.paneGroupInsets,
      children: [
        FormRowGroup(
          trailingGap: false,
          children: [
            for (final (:identifier, :label, :selected, :onTap) in choices)
              FormIndentedRow(
                dividerIndent: FormMetrics.dividerIndentPlain,
                child: AutomationId(
                  identifier: identifier,
                  child: FormRadioRow(
                    label: label,
                    selected: selected,
                    onTap: onTap,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
