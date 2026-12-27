import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../core/mac_layout.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'form_metrics.dart';
import 'shell_metrics.dart';

/// The app's palette, declared token by token rather than derived from a seed.
///
/// These are the Material 3 **baseline** roles — the ones the approved
/// navigation mock is drawn in. `ColorScheme.fromSeed` cannot reproduce them:
/// its tonal-spot algorithm desaturates whatever it is handed, so
/// `deepPurple` lands on `#68548E` and even seeding with `#6750A4` itself
/// lands on `#65558F`. Nothing here is generated, so nothing here moves when
/// the framework retunes its harmonisation.
abstract final class AppTheme {
  /// The baseline light scheme, exactly as the mock's CSS declares it.
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF6750A4),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFEADDFF),
    onPrimaryContainer: Color(0xFF21005D),
    primaryFixed: Color(0xFFEADDFF),
    primaryFixedDim: Color(0xFFD0BCFF),
    onPrimaryFixed: Color(0xFF21005D),
    onPrimaryFixedVariant: Color(0xFF4F378B),
    secondary: Color(0xFF625B71),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE8DEF8),
    onSecondaryContainer: Color(0xFF1D192B),
    secondaryFixed: Color(0xFFE8DEF8),
    secondaryFixedDim: Color(0xFFCCC2DC),
    onSecondaryFixed: Color(0xFF1D192B),
    onSecondaryFixedVariant: Color(0xFF4A4458),
    tertiary: Color(0xFF7D5260),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFFD8E4),
    onTertiaryContainer: Color(0xFF31111D),
    tertiaryFixed: Color(0xFFFFD8E4),
    tertiaryFixedDim: Color(0xFFEFB8C8),
    onTertiaryFixed: Color(0xFF31111D),
    onTertiaryFixedVariant: Color(0xFF633B48),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFFEF7FF),
    onSurface: Color(0xFF1D1B20),
    surfaceDim: Color(0xFFDED8E1),
    surfaceBright: Color(0xFFFEF7FF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F2FA),
    surfaceContainer: Color(0xFFF3EDF7),
    surfaceContainerHigh: Color(0xFFECE6F0),
    surfaceContainerHighest: Color(0xFFE6E0E9),
    onSurfaceVariant: Color(0xFF49454F),
    outline: Color(0xFF79747E),
    outlineVariant: Color(0xFFCAC4D0),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF322F35),
    onInverseSurface: Color(0xFFF5EFF7),
    inversePrimary: Color(0xFFD0BCFF),
    surfaceTint: Color(0xFF6750A4),
  );

  /// The baseline dark scheme. The fixed roles are shared with [lightScheme]
  /// by definition — that is what "fixed" means in Material 3.
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFD0BCFF),
    onPrimary: Color(0xFF381E72),
    primaryContainer: Color(0xFF4F378B),
    onPrimaryContainer: Color(0xFFEADDFF),
    primaryFixed: Color(0xFFEADDFF),
    primaryFixedDim: Color(0xFFD0BCFF),
    onPrimaryFixed: Color(0xFF21005D),
    onPrimaryFixedVariant: Color(0xFF4F378B),
    secondary: Color(0xFFCCC2DC),
    onSecondary: Color(0xFF332D41),
    secondaryContainer: Color(0xFF4A4458),
    onSecondaryContainer: Color(0xFFE8DEF8),
    secondaryFixed: Color(0xFFE8DEF8),
    secondaryFixedDim: Color(0xFFCCC2DC),
    onSecondaryFixed: Color(0xFF1D192B),
    onSecondaryFixedVariant: Color(0xFF4A4458),
    tertiary: Color(0xFFEFB8C8),
    onTertiary: Color(0xFF492532),
    tertiaryContainer: Color(0xFF633B48),
    onTertiaryContainer: Color(0xFFFFD8E4),
    tertiaryFixed: Color(0xFFFFD8E4),
    tertiaryFixedDim: Color(0xFFEFB8C8),
    onTertiaryFixed: Color(0xFF31111D),
    onTertiaryFixedVariant: Color(0xFF633B48),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFF9DEDC),
    surface: Color(0xFF141218),
    onSurface: Color(0xFFE6E0E9),
    surfaceDim: Color(0xFF141218),
    surfaceBright: Color(0xFF3B383E),
    surfaceContainerLowest: Color(0xFF0F0D13),
    surfaceContainerLow: Color(0xFF1D1B20),
    surfaceContainer: Color(0xFF211F26),
    surfaceContainerHigh: Color(0xFF2B2930),
    surfaceContainerHighest: Color(0xFF36343B),
    onSurfaceVariant: Color(0xFFCAC4D0),
    outline: Color(0xFF938F99),
    outlineVariant: Color(0xFF49454F),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE6E0E9),
    onInverseSurface: Color(0xFF322F35),
    inversePrimary: Color(0xFF6750A4),
    surfaceTint: Color(0xFFD0BCFF),
  );

  /// Menu geometry the mock draws: 236 wide, 44 dp rows, a 15/400 label and
  /// a 20 px glyph in `onSurfaceVariant`. Declared on the theme so both
  /// overflow menus and the ancestor `showMenu` cannot drift apart. The Mac's
  /// menu is narrower and denser, on the second value of each.
  static double get menuWidth => MacLayout.active ? 208.0 : 236.0;
  static double get menuItemHeight => MacLayout.active ? 28.0 : 44.0;
  static double get menuIconSize => MacLayout.active ? 16.0 : 20.0;
  static double get menuLabelSize => MacLayout.active ? 13.0 : 15.0;
  static double get menuTrailingSize => MacLayout.active ? 11.5 : 13.0;
  static double get menuDividerHeight => MacLayout.active ? 11.0 : 13.0;
  static const double menuVerticalPadding = 6.0;

  /// Material's popup menu default, named so the snackbar can float at the
  /// same height as the menu whose surface it wears.
  static const double menuElevation = 3.0;

  /// The widest a menu that sizes to its labels may grow — Material's own
  /// ceiling. The calendar's menus take [menuWidth] as their floor and this
  /// as their cap, because a German label such as "Ereignisse exportieren
  /// (.ics)" does not fit 236.
  static const double menuMaxWidth = 280.0;

  /// Vertical breathing room around the editor toolbar's 48 dp button row,
  /// which with the top hairline puts the bar at 55 dp. Read by the markdown
  /// bar and by the vocabulary bar that swaps in for it — the two must stay
  /// the same height or the swap shifts the editor mid-word.
  static double get editorBarVerticalPadding => MacLayout.active ? 4.0 : 3.0;

  /// The editor toolbar's ground: `surface` under a hairline, never a
  /// shadow. A 10 % black drop shadow is invisible on a dark ground, which
  /// is what left the toolbar unseparated from the body in dark mode.
  ///
  /// The hairline is always between the bar and its text: at the top of one
  /// docked under it, at the bottom of one that [standsOverText], as the
  /// Mac's note has it. On the Mac it is the line between the columns.
  static BoxDecoration editorBarDecoration(
    ColorScheme scheme, {
    bool standsOverText = false,
  }) {
    final line = BorderSide(
      color: MacLayout.active ? scheme.rowDivider : scheme.outlineVariant,
      width: 1,
    );
    return BoxDecoration(
      color: scheme.surface,
      border: standsOverText ? Border(bottom: line) : Border(top: line),
    );
  }

  /// Keyed by all that a build of the theme reads: the layout for its sizes,
  /// and the platform, which `ThemeData` fixes as it is built, its density and
  /// tap target with it. The app only ever fills one key of each brightness;
  /// a test that turns either would otherwise leave its theme to the next.
  static final Map<(Brightness, TargetPlatform, bool), ThemeData> _themes = {};

  static ThemeData _cached(ColorScheme scheme) =>
      _themes[(scheme.brightness, defaultTargetPlatform, MacLayout.active)] ??=
          _themeFor(scheme);

  /// The light theme `MaterialApp` is handed.
  ///
  /// One instance per layout and platform for the process: `MaterialApp` is
  /// rebuilt on every settings emission and a fresh `ThemeData` there
  /// invalidates every theme-keyed cache below it, the editor's render
  /// context included.
  static ThemeData light() => _cached(lightScheme);

  /// The dark theme `MaterialApp` is handed.
  static ThemeData dark() => _cached(darkScheme);

  /// The Mac's icon button: a 28 square where Material's own is 40, padded to
  /// 48. The density is named because macOS's default is compact, which would
  /// take 8 more off that square.
  ///
  /// Its tints are left to Material, which mixes them from the glyph's own
  /// colour: 8 % under the pointer, 10 % pressed or focused.
  static ButtonStyle _macIconButton(ColorScheme scheme) => IconButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: const Size.square(ShellMetrics.toolbarButtonSize),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(
        Radius.circular(ShellMetrics.toolbarButtonRadius),
      ),
    ),
  ).copyWith(side: _macFocusLine(scheme));

  /// The line of `FocusRing` as a button's own outline, for the buttons that
  /// draw theirs from the theme. Null while unfocused, so a button that has an
  /// outline keeps it.
  static WidgetStateProperty<BorderSide?> _macFocusLine(ColorScheme scheme) =>
      WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.focused) &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional
            ? BorderSide(
                color: scheme.primary,
                width: ShellMetrics.focusRingWidth,
              )
            : null,
      );

  /// `scaffoldBackgroundColor` is deliberately left at its default (`surface`):
  /// the settings pages paint `surfaceContainer` cards onto it and the editor
  /// body is `surface` in the mock, so the browser's darker ground is a
  /// per-page decision made through `SurfaceRoles.pageGround`, not a global
  /// one.
  static ThemeData _themeFor(ColorScheme scheme) {
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      iconButtonTheme: MacLayout.active
          ? IconButtonThemeData(style: _macIconButton(scheme))
          : null,
      // The line alone: a dialog's Cancel and a panel's Done have to show the
      // focus too.
      textButtonTheme: MacLayout.active
          ? TextButtonThemeData(style: ButtonStyle(side: _macFocusLine(scheme)))
          : null,
      tooltipTheme: MacLayout.active
          ? const TooltipThemeData(waitDuration: ShellMetrics.tooltipWait)
          : null,
      // In the theme rather than in `AppDialogs`, so that a dialog built
      // elsewhere — the counter form, the folder picker — has the width too.
      dialogTheme: MacLayout.active
          ? const DialogThemeData(
              constraints: BoxConstraints(
                minWidth: ShellMetrics.dialogMinWidth,
                maxWidth: ShellMetrics.dialogMaxWidth,
              ),
            )
          : null,
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        elevation: menuElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormMetrics.menuRadius),
        ),
        menuPadding: const EdgeInsets.symmetric(vertical: menuVerticalPadding),
        // Material 3 reads `labelTextStyle`; `textStyle` is the Material 2
        // slot and is never consulted under `useMaterial3`.
        labelTextStyle: WidgetStatePropertyAll<TextStyle>(
          TextStyle(
            fontSize: menuLabelSize,
            fontWeight: FontWeight.w400,
            color: scheme.onSurface,
          ),
        ),
      ),
      // The popup menu's twin: a message floats on the same surface, so it
      // never paints `inverseSurface`, a near-white card in the dark theme.
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.menuSurface,
        contentTextStyle: TextStyle(
          fontSize: menuLabelSize,
          color: scheme.onSurface,
        ),
        actionTextColor: scheme.primary,
        closeIconColor: scheme.onSurfaceVariant,
        elevation: menuElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormMetrics.menuRadius),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        behavior: SnackBarBehavior.floating,
        // A bar with a width is centred in its `Scaffold` and keeps only the
        // vertical half of its margin.
        width: MacLayout.active ? ShellMetrics.snackbarMaxWidth : null,
        insetPadding: MacLayout.active ? AppSpacing.snackbarMargin() : null,
      ),
    );
  }
}
