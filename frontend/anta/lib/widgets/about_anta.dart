import 'package:material_ui/material_ui.dart';

import '../constants/app_version.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/developer_unlock.dart';
import '../utils/custom_snackbar.dart';
import 'app_dialogs.dart';

/// The app's About, one dialog for the drawer's row and the Mac's menu.
///
/// The Mac has no drawer, whose icon unlocks the developer options, so there
/// the dialog's own counts the clicks (G9 of `docs/macos-settings.md`). The
/// fifth closes it, and the phone's message is said where it was opened.
Future<void> showAboutAnta(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final icon = Image.asset(kAppIconAsset);
  var hasUnlocked = false;
  await AppDialogs.about(
    context,
    icon: MacLayout.active
        ? _UnlockingIcon(
            name: l10n.appTitle,
            onUnlocked: () => hasUnlocked = true,
            child: icon,
          )
        : ExcludeSemantics(child: icon),
    name: l10n.appTitle,
    version: kAppVersion,
    description: l10n.aboutDescription,
  );
  if (hasUnlocked && context.mounted) {
    CustomSnackbar.showSuccess(context, l10n.developerModeUnlocked);
  }
}

/// A picture to whoever asks for it: that it counts is said by nothing, no
/// hand, no hover and no hint.
class _UnlockingIcon extends StatefulWidget {
  const _UnlockingIcon({
    required this.name,
    required this.onUnlocked,
    required this.child,
  });

  final String name;
  final VoidCallback onUnlocked;
  final Widget child;

  @override
  State<_UnlockingIcon> createState() => _UnlockingIconState();
}

class _UnlockingIconState extends State<_UnlockingIcon> {
  final DeveloperUnlock _unlock = DeveloperUnlock();

  Future<void> _press() async {
    if (!await _unlock.press() || !mounted) return;
    widget.onUnlocked();
    AppNavigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: widget.name,
    child: ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _press,
        child: widget.child,
      ),
    ),
  );
}
