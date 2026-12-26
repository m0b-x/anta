import 'package:material_ui/material_ui.dart';

import '../constants/app_version.dart';
import '../l10n/app_localizations.dart';
import 'app_dialogs.dart';

/// The app's About, one dialog for the drawer's row and the Mac's menu.
Future<void> showAboutAnta(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  return AppDialogs.about(
    context,
    icon: Image.asset(kAppIconAsset),
    name: l10n.appTitle,
    version: kAppVersion,
    description: l10n.aboutDescription,
  );
}
