// The SDK's own Material library is the one this file exists to reach.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as sdk;
import 'package:material_ui/material_ui.dart';

/// Gives a dependency still built on the SDK's own Material library what its
/// widgets look up above themselves: that library's `Theme` and a `Material`.
///
/// The app draws with `package:material_ui`. `package:flutter/material.dart`
/// is a second, frozen copy of the same widgets, and neither copy finds the
/// other's ancestors. `table_calendar` (3.3.0 included) builds its header
/// chevrons from the SDK's `InkWell`: with no SDK `Material` above it that
/// throws while building in debug and on the first tap in release, and with
/// no SDK `Theme` it reads a stock light theme whatever the app's is.
///
/// Wrap a `TableCalendar` that shows the package's own header, and nothing
/// else. The widget goes, with its uses, when the package moves to
/// `material_ui`.
///
/// The app's own widgets under [child] must not notice the scope. The SDK's
/// `Theme` and `Material` reset inherited defaults for their subtree — the
/// icon theme, the text style, the selection style's mouse cursor — so the
/// ones in force above the scope are handed down again below it.
///
/// Flutter's `MaterialUiCompatibilityBridge` is not used: it gives no
/// `Material`, resets the icon theme, and builds a whole `ThemeData` on every
/// build. This maps what the calendar's buttons read — the platform, the four
/// ink colours, and the scheme a Cupertino button tints itself from on macOS
/// and iOS — once per theme. The splash itself stays the SDK's default, which
/// on Android draws with a shader the Flutter tool still bundles for the
/// SDK's copy: a ripple gone from the chevrons after an SDK upgrade means
/// that bundling ended.
class LegacyMaterialScope extends StatelessWidget {
  const LegacyMaterialScope({super.key, required this.child});

  final Widget child;

  /// One mapped theme per app theme, for every scope on screen and for as
  /// long as the app theme lives. `Theme.of` answers the same instance while
  /// the theme stands, so identity is the whole key.
  static final Expando<sdk.ThemeData> _mapped = Expando<sdk.ThemeData>();

  static sdk.ThemeData _sdkThemeOf(ThemeData theme) {
    final cached = _mapped[theme];
    if (cached != null) return cached;
    final scheme = theme.colorScheme;
    final mapped = sdk.ThemeData(
      platform: theme.platform,
      colorScheme: sdk.ColorScheme(
        brightness: scheme.brightness,
        primary: scheme.primary,
        onPrimary: scheme.onPrimary,
        secondary: scheme.secondary,
        onSecondary: scheme.onSecondary,
        error: scheme.error,
        onError: scheme.onError,
        surface: scheme.surface,
        onSurface: scheme.onSurface,
      ),
      splashColor: theme.splashColor,
      highlightColor: theme.highlightColor,
      hoverColor: theme.hoverColor,
      focusColor: theme.focusColor,
    );
    _mapped[theme] = mapped;
    return mapped;
  }

  @override
  Widget build(BuildContext context) {
    final text = DefaultTextStyle.of(context);
    final selection = DefaultSelectionStyle.of(context);
    return sdk.Theme(
      data: _sdkThemeOf(Theme.of(context)),
      child: sdk.Material(
        type: sdk.MaterialType.transparency,
        child: DefaultSelectionStyle(
          cursorColor: selection.cursorColor,
          selectionColor: selection.selectionColor,
          mouseCursor: selection.mouseCursor,
          child: IconTheme(
            data: IconTheme.of(context),
            child: DefaultTextStyle(
              style: text.style,
              textAlign: text.textAlign,
              softWrap: text.softWrap,
              overflow: text.overflow,
              maxLines: text.maxLines,
              textWidthBasis: text.textWidthBasis,
              textHeightBehavior: text.textHeightBehavior,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
