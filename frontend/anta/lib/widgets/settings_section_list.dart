import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../utils/settings_search.dart';
import 'focus_ring.dart';
import 'form_rows.dart' show FormSwitch, measureFormText;

/// Builds one settings row. [title] and [description] arrive pre-rendered
/// with the current search highlighted, so the row keeps its own widget type
/// — `SwitchListTile`, a `ListTile` with a dropdown, anything — instead of
/// being flattened into a common shape. Rows with no text slot (a preview,
/// a cluster of controls) simply ignore both and still stay searchable
/// through [SettingsEntry.title].
typedef SettingsRowBuilder =
    Widget Function(BuildContext context, Widget title, Widget? description);

class SettingsEntry {
  /// Searchable, and rendered into [SettingsRowBuilder]'s `title`.
  final String title;

  /// Searchable, and rendered into [SettingsRowBuilder]'s `description`.
  final String? description;

  /// Extra search terms that are matched but never shown — the thing that
  /// lets "vibration" find "Haptic feedback".
  final List<String> keywords;

  final SettingsRowBuilder builder;

  /// Merged over the default title style — lets a destructive row stay red,
  /// or a sub-heading stay muted, without giving up highlighting.
  final TextStyle? titleStyle;
  final TextStyle? descriptionStyle;

  /// A `SemanticsIds` value for a row a device flow targets, so neither a
  /// copy change nor the locale moves it. The row becomes a container node
  /// rather than a merged one: a tile's tap and text still land on that one
  /// node, while a row holding several controls (a segmented button, a
  /// swatch strip) keeps each control as its own node.
  final String? identifier;

  /// Cuts [description] with an ellipsis past this many lines — a list of
  /// names read back as a row's second line, which would otherwise grow the
  /// row a line per name. Null wraps freely.
  final int? descriptionMaxLines;

  const SettingsEntry({
    required this.title,
    required this.builder,
    this.description,
    this.keywords = const [],
    this.titleStyle,
    this.descriptionStyle,
    this.identifier,
    this.descriptionMaxLines,
  });
}

class SettingsSectionData {
  /// Kept for the call sites; the browser's section header draws no glyph,
  /// so the kit no longer shows it.
  final IconData icon;
  final String title;
  final List<SettingsEntry> entries;

  /// Section chrome rather than a row — a preview, an explanatory line.
  /// Shown whenever the section itself is visible, never filtered on its own.
  /// The kit insets it from the group's top edge and sets its text in the
  /// caption role; its sides and its foot are the intro's own.
  final Widget? intro;

  /// Stable, unlocalized identity used to remember whether the section is
  /// folded. It is persisted, so it must outlive title rewrites and
  /// reordering — never derive it from [title] or from the list index. A
  /// section without one simply cannot fold.
  final String? id;

  /// A status read beside the header's title ("Sending…"), null while there
  /// is none. It sits where a folded section's count does, so only a section
  /// that cannot fold — one without an [id] — may carry it.
  final String? trailing;

  /// A `SemanticsIds` value on the whole section, its header and its group
  /// together, for a flow or a suite that finds a section rather than one
  /// of its rows: a section whose rows change with state (the sync guide's
  /// "Your setup") has no one row that is always there.
  final String? identifier;

  /// Every status [trailing] may show. The slot is as wide as the widest,
  /// capped at `RowMetrics.settingsStatusMaxShare` of the header, and is
  /// reserved whether or not there is a status, so the title wraps the same
  /// with and without one and nothing under the header moves when it changes.
  final List<String> trailingTemplates;

  const SettingsSectionData({
    required this.icon,
    required this.title,
    required this.entries,
    this.intro,
    this.id,
    this.trailing,
    this.trailingTemplates = const [],
    this.identifier,
  }) : assert(
         id == null || trailing == null,
         'a section that can fold shows its count where the status would go',
       );
}

/// How densely the kit sets its rows. Both draw the same groups on the same
/// ground, so a page never looks like a different app for its density.
enum SettingsSectionStyle {
  /// Every settings page but one: 48 dp one-line and 62 dp two-line rows.
  standard,

  /// Developer options: tighter row padding for a page of debugging flags.
  compact,
}

/// Under it the kit's switches, choices, sliders and group labels have the
/// phone's form on the Mac too: a guide's stage is a picture of the phone
/// (G42 of `docs/macos-settings.md`).
class SettingsPhoneForm extends InheritedWidget {
  const SettingsPhoneForm._({required super.child});

  /// [child] so marked, on the Mac layout; [child] itself off it, where the
  /// kit has no other form.
  static Widget wrap({required Widget child}) =>
      MacLayout.active ? SettingsPhoneForm._(child: child) : child;

  static bool _isPhone(BuildContext context) =>
      !MacLayout.active ||
      context.dependOnInheritedWidgetOfExactType<SettingsPhoneForm>() != null;

  /// The one of the two that a row takes where it stands. Off the Mac it is
  /// [phone] with nothing round it.
  static Widget _choose({
    required Widget Function() phone,
    required Widget Function() mac,
  }) => MacLayout.active
      ? Builder(builder: (context) => _isPhone(context) ? phone() : mac())
      : phone();

  @override
  bool updateShouldNotify(SettingsPhoneForm oldWidget) => false;
}

/// Renders settings sections as the browser draws its lists — `rowGroup`
/// groups under the browser's section header on the page ground — filtered
/// by [query].
///
/// One `ListTileTheme` scope styles every entry, so the pages' own
/// `ListTile`s and `SwitchListTile`s take the browser's row heights and
/// type without a page being edited.
///
/// Dividers are inserted between *visible* rows only, so filtering can never
/// leave an orphan rule; sections whose rows all filter out disappear.
class SettingsSectionList extends StatelessWidget {
  final List<SettingsSectionData> sections;
  final SettingsQuery query;

  /// Trailing content (reset buttons and the like). Hidden while filtering —
  /// a "reset everything" button under three matched rows reads as if it
  /// applies to them.
  final List<Widget> footer;

  /// Content rendered above the first section, filtered out while searching
  /// (a warning banner has nothing to do with the rows you searched for).
  final List<Widget> header;

  /// Null is [FormMetrics.settingsListPadding].
  final EdgeInsets? padding;

  final SettingsSectionStyle style;

  /// Ids of the sections currently folded shut. Held by the page, which also
  /// persists it — the list itself is stateless so a rebuild can never lose
  /// or invent a fold.
  final Set<String> collapsedSections;

  /// Called with a section's id when its header is tapped. Folding is off
  /// entirely while this is null, which is what keeps the pages that never
  /// asked for it rendering exactly as before.
  final ValueChanged<String>? onToggleSection;

  /// A semantics id on the list's scrollable, for a device flow that swipes
  /// inside it to reach a row past the cache extent — the page's first
  /// scrollable may be its search field instead.
  final String? listIdentifier;

  const SettingsSectionList({
    super.key,
    required this.sections,
    required this.query,
    this.footer = const [],
    this.header = const [],
    this.padding,
    this.style = SettingsSectionStyle.standard,
    this.collapsedSections = const {},
    this.onToggleSection,
    this.listIdentifier,
    this.shrinkWrap = false,
  });

  /// The list is as tall as its sections and never scrolls or takes the
  /// route's scroll controller: a page's section drawn inside another
  /// scroll — the Sharing page's Pairing rows on a sync guide stage.
  final bool shrinkWrap;

  /// Whether [query] leaves any row of [sections] in the list.
  static bool hasMatch(
    List<SettingsSectionData> sections,
    SettingsQuery query,
  ) => sections.any((section) => _visibleIn(section, query).isNotEmpty);

  /// The rows [query] leaves of [section], all of them where it has the words
  /// of the section's own title.
  static List<_VisibleEntry> _visibleIn(
    SettingsSectionData section,
    SettingsQuery query,
  ) {
    final sectionMatched = matchesSettingsQuery(query, [section.title]);
    return [
      for (final entry in section.entries)
        if (matchSettingsEntry(
              query,
              title: entry.title,
              description: entry.description,
              keywords: entry.keywords,
              sectionMatched: sectionMatched,
            )
            case final match?)
          _VisibleEntry(entry, match),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final l10n = AppLocalizations.of(context)!;

    final cards = <SettingsSectionCard>[];
    for (final section in sections) {
      final visible = _visibleIn(section, query);
      if (visible.isEmpty) continue;

      final id = section.id;
      final foldable = onToggleSection != null && id != null;
      // A fold may never swallow a search hit: while filtering, every
      // surviving section renders open and loses its chevron. The stored
      // fold is untouched, so it comes back when the query is cleared.
      final canFold = foldable && query.isEmpty;

      cards.add(
        SettingsSectionCard._(
          section: section,
          entries: visible,
          collapsed: canFold && collapsedSections.contains(id),
          onToggle: canFold ? () => onToggleSection!(id) : null,
          titleSpans:
              matchSettingsEntry(query, title: section.title)?.titleSpans ??
              const [],
        ),
      );
    }

    final padding = this.padding ?? FormMetrics.settingsListPadding;
    final primary = shrinkWrap ? false : null;
    final physics = shrinkWrap ? const NeverScrollableScrollPhysics() : null;
    final Widget list;
    if (cards.isEmpty) {
      list = ListView(
        padding: padding,
        primary: primary,
        shrinkWrap: shrinkWrap,
        physics: physics,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: RowMetrics.emptyStatePadding,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.search_off,
                    size: RowMetrics.emptyStateGlyphSize,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  SizedBox(height: RowMetrics.gap),
                  Text(
                    l10n.noMatchesFound,
                    style: TextStyle(
                      fontSize: RowMetrics.titleFontSize,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    } else {
      list = ListView(
        padding: padding,
        primary: primary,
        shrinkWrap: shrinkWrap,
        physics: physics,
        children: [
          if (query.isEmpty && header.isNotEmpty) ...[
            ...header,
            SizedBox(height: RowMetrics.groupGap),
          ],
          // Every header is a 48 dp box whose label sits at its bottom edge,
          // so its own height is the air above it.
          ...cards,
          if (query.isEmpty && footer.isNotEmpty) ...[
            SizedBox(height: RowMetrics.groupGap),
            ...footer,
          ],
        ],
      );
    }

    final compact = style == SettingsSectionStyle.compact;
    // A `Material`, not a coloured box: the headers' and the rows' ink is
    // drawn on the nearest one, and a box above the scaffold's would hide it.
    return Material(
      color: colorScheme.pageGround,
      child: ListTileTheme(
        data: ListTileThemeData(
          contentPadding: FormMetrics.settingsRowPadding,
          minVerticalPadding: compact
              ? FormMetrics.settingsCompactRowVerticalPadding
              : FormMetrics.settingsRowVerticalPadding,
          minTileHeight: FormMetrics.rowMinHeight,
          minLeadingWidth: FormMetrics.settingsLeadingWidth,
          horizontalTitleGap: FormMetrics.settingsTitleGap,
          // macOS's default density is compact, which a tile takes off its
          // title gap: the kit's own numbers are the Mac's density already.
          visualDensity: MacLayout.active ? VisualDensity.standard : null,
          // Over the theme's body styles: a tile sets these as its text
          // style outright, so a bare style would lose the app's font.
          titleTextStyle: textTheme.bodyLarge
              ?.merge(_entryTitleStyle)
              .copyWith(color: colorScheme.onSurface),
          subtitleTextStyle: textTheme.bodyMedium
              ?.merge(settingsCaptionStyle)
              .copyWith(color: colorScheme.onSurfaceVariant),
          // A value read back beside a title is the caption role, never
          // Material's 11 / 500 label.
          leadingAndTrailingTextStyle: textTheme.bodyMedium
              ?.merge(settingsCaptionStyle)
              .copyWith(color: colorScheme.onSurfaceVariant),
        ),
        // A tile leaves its leading icon the ambient size, so the slot's width
        // has to be the icon's too.
        child: IconTheme.merge(
          data: IconThemeData(size: FormMetrics.settingsLeadingWidth),
          child: listIdentifier == null
              ? list
              : Semantics(identifier: listIdentifier, child: list),
        ),
      ),
    );
  }
}

/// The space between the letters of a row's title and captions. Null leaves the
/// phone Material's, which is one for a tile and another for a row drawn
/// without one; at the Mac's sizes the two looked like two fonts in one group.
double? get _letterSpacing => MacLayout.active ? 0 : null;

/// A settings row's title: the browser's 15 / 400 on the form label's line.
/// Colourless, so a disabled tile's grey still reaches it.
TextStyle get _entryTitleStyle => TextStyle(
  fontSize: RowMetrics.titleFontSize,
  height: FormMetrics.labelLineHeight / RowMetrics.titleFontSize,
  fontWeight: FontWeight.w400,
  letterSpacing: _letterSpacing,
);

/// A settings row's description, the caption role: 13 / 400 on an 18 px
/// line, colourless. Public for a row that draws a caption of its own beside
/// the kit's descriptions — a slider's draft reading — so the two never
/// differ in size or line.
TextStyle get settingsCaptionStyle => TextStyle(
  fontSize: RowMetrics.secondLineFontSize,
  height: FormMetrics.captionLineHeight / RowMetrics.secondLineFontSize,
  fontWeight: FontWeight.w400,
  letterSpacing: _letterSpacing,
);

class _VisibleEntry {
  final SettingsEntry entry;
  final SettingsMatch match;

  const _VisibleEntry(this.entry, this.match);
}

/// The kit's group: one section's header over its `rowGroup` rows. Built
/// only by [SettingsSectionList]; public so a test can find a page's groups
/// by type.
class SettingsSectionCard extends StatelessWidget {
  final SettingsSectionData section;
  final List<_VisibleEntry> _entries;
  final List<TextRange> titleSpans;
  final bool collapsed;

  /// Null when this section cannot fold — no chevron, no ink, header not a
  /// button.
  final VoidCallback? onToggle;

  const SettingsSectionCard._({
    required this.section,
    required List<_VisibleEntry> entries,
    required this.titleSpans,
    this.collapsed = false,
    this.onToggle,
  }) : _entries = entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // A folded section builds nothing below its header — the point is to get
    // the rows out of the way, not to hide them while still paying for the
    // previews and sliders inside.
    final Widget body = collapsed
        ? const SizedBox(width: double.infinity)
        : Material(
            type: MaterialType.card,
            clipBehavior: Clip.antiAlias,
            color: colorScheme.rowGroup,
            borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (section.intro case final intro?)
                  // Inset from the group's edge as a row's text is, in the
                  // caption role its descriptions read in. Its own node: its
                  // text left loose on the section's node was read before
                  // the heading (S7 design review).
                  Semantics(
                    container: true,
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: FormMetrics.settingsRowVerticalPadding,
                      ),
                      child: DefaultTextStyle.merge(
                        style: settingsCaptionStyle.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        child: intro,
                      ),
                    ),
                  ),
                for (var i = 0; i < _entries.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: RowMetrics.dividerThickness,
                      thickness: RowMetrics.dividerThickness,
                      indent: RowMetrics.dividerIndentPlain,
                      endIndent: 0,
                      color: colorScheme.rowDivider,
                    ),
                  FocusRingCorners.wrap(
                    borderRadius: BorderRadius.vertical(
                      top: i == 0 && section.intro == null
                          ? Radius.circular(RowMetrics.groupRadius)
                          : Radius.zero,
                      bottom: i == _entries.length - 1
                          ? Radius.circular(RowMetrics.groupRadius)
                          : Radius.zero,
                    ),
                    child: FocusRing(
                      fillsOnly: true,
                      // For a row that sets its own text, the forms' radio row.
                      child: MacLayout.active
                          ? DefaultTextStyle.merge(
                              style: TextStyle(letterSpacing: _letterSpacing),
                              child: _buildRow(
                                context,
                                _entries[i],
                                colorScheme,
                              ),
                            )
                          : _buildRow(context, _entries[i], colorScheme),
                    ),
                  ),
                ],
              ],
            ),
          );

    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context, theme),
        if (onToggle == null)
          body
        else
          AnimatedSize(
            duration: FormMetrics.settingsFoldDuration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: body,
          ),
      ],
    );
    final identifier = section.identifier;
    return identifier == null
        ? card
        : Semantics(container: true, identifier: identifier, child: card);
  }

  /// The browser's section label above the group, on the bottom edge of a
  /// 48 dp box whether or not the section folds: the box is the air above
  /// the label, so the gap after a group is one number on every kit page, and
  /// folding only makes the box a target. Heading level 2 is what Android
  /// reads, the header flag what VoiceOver reads.
  Widget _buildHeader(BuildContext context, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      fontSize: RowMetrics.sectionLabelFontSize,
      fontWeight: RowMetrics.sectionLabelFontWeight,
      letterSpacing: RowMetrics.sectionLabelLetterSpacing,
      color: colorScheme.onSurfaceVariant,
    );
    final shown = section.title.toUpperCase();
    // The search's spans are offsets into the title as written; an
    // uppercasing that changes the length ("ß" → "SS") would shift them, so
    // the tint is dropped there rather than painted on the wrong letters.
    final title = Semantics(
      label: section.title,
      child: ExcludeSemantics(
        child: HighlightedText(
          text: shown,
          spans: shown.length == section.title.length ? titleSpans : const [],
          style: labelStyle,
        ),
      ),
    );
    final isPhone = SettingsPhoneForm._isPhone(context);
    final chevronSize = isPhone
        ? RowMetrics.phoneSectionChevronSize
        : RowMetrics.sectionChevronSize;
    final labelPadding = EdgeInsetsDirectional.only(
      start: RowMetrics.sectionLabelInset,
      top: isPhone ? 0 : RowMetrics.sectionLabelTopPadding,
      bottom: RowMetrics.sectionLabelBottomPadding,
    );

    Widget box(Widget child) => Container(
      constraints: BoxConstraints(
        minHeight: isPhone
            ? RowMetrics.phoneSingleLineMinHeight
            : RowMetrics.singleLineMinHeight,
      ),
      alignment: AlignmentDirectional.bottomStart,
      padding: labelPadding,
      child: child,
    );

    final toggle = onToggle;
    if (toggle == null) {
      // The chevron's height without its width, so a label that cannot fold
      // sits on the line a folding one does.
      final chevronLine = SizedBox(height: chevronSize);
      final hasStatus =
          section.id == null &&
          (section.trailing != null || section.trailingTemplates.isNotEmpty);
      final Widget content;
      if (!hasStatus) {
        content = Row(
          children: [
            Expanded(child: title),
            chevronLine,
          ],
        );
      } else if (_statusOnOwnLine(context)) {
        // Beside a title that already wraps a word a line, half the header
        // would leave neither readable: the status takes the line under it.
        // Stretched: on a line of its own the status may use all of it.
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: title),
                chevronLine,
              ],
            ),
            _buildStatus(labelStyle, ownLine: true),
          ],
        );
      } else {
        content = LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(child: title),
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: RowMetrics.gap,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        constraints.maxWidth *
                        RowMetrics.settingsStatusMaxShare,
                  ),
                  child: _buildStatus(labelStyle, ownLine: false),
                ),
              ),
              chevronLine,
            ],
          ),
        );
      }
      return Semantics(
        container: true,
        header: true,
        headingLevel: 2,
        child: box(content),
      );
    }

    final l10n = AppLocalizations.of(context)!;
    final line = LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(child: title),
          // Only while shut: a folded title says nothing about how much
          // is behind it, an open one is already showing you.
          if (collapsed)
            Padding(
              padding: EdgeInsetsDirectional.only(start: RowMetrics.gap),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      constraints.maxWidth * RowMetrics.settingsCountMaxShare,
                ),
                // One line, centred with the chevron: wrapped beside a
                // two-line title at 2.0 it sat low against both.
                child: Text(
                  l10n.settingsSectionCollapsedCount(_entries.length),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: isPhone
                  ? RowMetrics.sectionLabelInset
                  : RowMetrics.focusLineInset,
            ),
            child: AnimatedRotation(
              turns: collapsed ? 0.0 : 0.5,
              duration: FormMetrics.settingsFoldDuration,
              curve: Curves.easeOutCubic,
              child: Icon(
                Icons.expand_more_rounded,
                size: chevronSize,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
    final target = FocusRing(
      borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
      child: InkWell(
        onTap: toggle,
        borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
        child: isPhone
            ? box(line)
            : Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: RowMetrics.focusLineInset,
                  vertical: RowMetrics.sectionLabelBottomPadding,
                ),
                child: line,
              ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      expanded: !collapsed,
      header: true,
      headingLevel: 2,
      child: isPhone ? target : _aroundLabel(target),
    );
  }

  /// [target] where the Mac's label stands, which is where one that cannot
  /// fold does: the air over the label is left to the group above, and the
  /// focus line's room at the sides is taken from the pane's, outside the
  /// group.
  static Widget _aroundLabel(Widget target) => Padding(
    padding: EdgeInsets.only(
      top:
          RowMetrics.sectionLabelTopPadding -
          RowMetrics.sectionLabelBottomPadding,
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.maxWidth +
            2 * (RowMetrics.focusLineInset - RowMetrics.sectionLabelInset);
        return OverflowBox(
          minWidth: width,
          maxWidth: width,
          fit: OverflowBoxFit.deferToChild,
          child: target,
        );
      },
    ),
  );

  /// Decided by the scale, never by measuring the title, so a header never
  /// changes shape with the status it shows.
  static bool _statusOnOwnLine(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return scaler.scale(RowMetrics.titleFontSize) / RowMetrics.titleFontSize >=
        RowMetrics.compactLeadingTextScale;
  }

  /// The status slot: every template laid out unseen to size it, the status
  /// drawn over them in the folded count's style. Its own node, so the
  /// heading is still named by its title alone.
  Widget _buildStatus(TextStyle? labelStyle, {required bool ownLine}) {
    final style = labelStyle?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Text line(String text) => Text(
      text,
      textAlign: ownLine ? TextAlign.start : TextAlign.end,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final alignment = ownLine
        ? AlignmentDirectional.centerStart
        : AlignmentDirectional.centerEnd;
    final templates = section.trailingTemplates;
    final shown = section.trailing;
    final status = shown == null
        ? null
        : Semantics(container: true, child: line(shown));
    return Stack(
      alignment: alignment,
      children: [
        for (final template in templates)
          ExcludeSemantics(child: Opacity(opacity: 0, child: line(template))),
        if (status != null)
          // Over the templates, never beside them: a status wider than the
          // widest template is cut, not given more room.
          templates.isEmpty
              ? status
              : Positioned.fill(
                  child: Align(alignment: alignment, child: status),
                ),
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    _VisibleEntry visible,
    ColorScheme colorScheme,
  ) {
    final entry = visible.entry;
    final baseDescriptionStyle = settingsCaptionStyle.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    final title = HighlightedText(
      text: entry.title,
      spans: visible.match.titleSpans,
      style: _entryTitleStyle.merge(entry.titleStyle),
    );
    final description = entry.description == null
        ? null
        : HighlightedText(
            text: entry.description!,
            spans: visible.match.descriptionSpans,
            style: baseDescriptionStyle.merge(entry.descriptionStyle),
            maxLines: entry.descriptionMaxLines,
            overflow: entry.descriptionMaxLines == null
                ? null
                : TextOverflow.ellipsis,
            followsDisabledTile: true,
          );
    final row = entry.builder(context, title, description);
    final identifier = entry.identifier;
    return identifier == null
        ? row
        : Semantics(container: true, identifier: identifier, child: row);
  }
}

/// Text with the matched ranges tinted. [spans] are source offsets, already
/// merged and mapped back through the diacritics fold by `settings_search`.
class HighlightedText extends StatelessWidget {
  final String text;
  final List<TextRange> spans;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  /// A settings row's description carries the caption's colour, because a
  /// row the kit draws without a tile (a slider, a choice) has no tile to
  /// give it one; inside a disabled `ListTile` that colour would cover the
  /// tile's grey, so here the tile's `disabledColor`, when it is what the
  /// ambient text style holds, wins.
  final bool followsDisabledTile;

  const HighlightedText({
    super.key,
    required this.text,
    this.spans = const [],
    this.style,
    this.maxLines,
    this.overflow,
    this.followsDisabledTile = false,
  });

  @override
  Widget build(BuildContext context) {
    var style = this.style;
    if (followsDisabledTile) {
      final ambient = DefaultTextStyle.of(context).style.color;
      if (ambient != null && ambient == Theme.of(context).disabledColor) {
        style = (style ?? const TextStyle()).copyWith(color: ambient);
      }
    }
    if (spans.isEmpty) {
      return Text(text, style: style, maxLines: maxLines, overflow: overflow);
    }

    final colorScheme = Theme.of(context).colorScheme;
    return Text.rich(
      TextSpan(
        children: _pieces(
          _markStyle.copyWith(
            backgroundColor: colorScheme.primaryContainer,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
      ),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  /// What a mark does to the width of its text.
  static const TextStyle _markStyle = TextStyle(fontWeight: FontWeight.w700);

  /// [text] in its marked and its plain runs.
  List<TextSpan> _pieces(TextStyle highlight) {
    final children = <TextSpan>[];
    var cursor = 0;
    for (final span in spans) {
      final start = span.start.clamp(0, text.length);
      final end = span.end.clamp(0, text.length);
      if (start >= end || start < cursor) continue;
      if (start > cursor) {
        children.add(TextSpan(text: text.substring(cursor, start)));
      }
      children.add(
        TextSpan(text: text.substring(start, end), style: highlight),
      );
      cursor = end;
    }
    if (cursor < text.length) {
      children.add(TextSpan(text: text.substring(cursor)));
    }
    return children;
  }
}

/// The kit's row for a bounded trailing — a settings tile whose trailing
/// yields to its title.
///
/// `ListTile` lays its trailing out first and gives the title what is left,
/// so a trailing as wide as a sentence — a default alert read back, the
/// holiday set's dropdown, as wide as the widest profile's name — squeezed
/// the title to a letter a line at a large text scale, and at 200 % in
/// German the dropdown took the whole tile and the page would not lay out at
/// all (the Tier 2 device pass). Here the text column's longest word — the
/// title's or the subtitle's — is measured first: [trailing] gets what that
/// leaves beside the title, to wrap or ellipsize in, and goes under the
/// description with the text column's whole width instead when that is under
/// [FormMetrics.settingsValueMinBesideWidth], scaled with the text, or when
/// the value, laid out there, is taller than the
/// tile lets a trailing be ([listTileTrailingCap]). Where everything fits —
/// every row at the scales the page was drawn at — the tile is the stock one
/// it was. A raw `trailing:` wider than a third of the row is the defect this
/// row exists to replace.
class SettingsYieldingTile extends StatelessWidget {
  /// Null on a page still off the kit whose rows carry no glyph (Markdown
  /// settings): the title then starts at [contentPadding] and the text
  /// column is measured without a leading slot.
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;

  /// The text [trailing] shows, when it shows one — measured for the height
  /// it would take beside the title. Null for a trailing that is one line
  /// whatever its room; a trailing that holds text and passes none here is
  /// never measured, and crushed the holiday set's description beside its
  /// dropdown.
  final String? value;

  /// Builds the trailing for the width it may take: what is left beside the
  /// title, or the text column's width under the description.
  final Widget Function(double maxWidth) trailing;
  final VoidCallback? onTap;

  /// False greys the row in place and announces it disabled — a row whose
  /// tap is its action (Sharing's Unpair while a request runs) stays where
  /// it is rather than vanishing under the finger. [trailing] keeps its own
  /// colour, so a value drawn in one passes the disabled one itself.
  final bool enabled;

  /// `ListTile`'s own geometry, passed to it explicitly so the arithmetic
  /// below reads off the numbers the tile lays out with — the kit's row
  /// padding and its tile theme's leading slot, so this row's edges and
  /// title line up with its neighbours'. A page off the kit passes the
  /// padding its own rows have.
  final EdgeInsetsDirectional contentPadding;
  static double get _minLeadingWidth => FormMetrics.settingsLeadingWidth;
  static double get _titleGap => FormMetrics.settingsTitleGap;

  const SettingsYieldingTile({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.value,
    required this.trailing,
    this.onTap,
    this.enabled = true,
    this.contentPadding = FormMetrics.settingsRowPadding,
  });

  /// [text] as the tile lays it out in [style]: the bold-text setting, the
  /// text scale, the direction. The caller lays it out and disposes it.
  static TextPainter _painter(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    var effective = style;
    if (MediaQuery.boldTextOf(context)) {
      effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return TextPainter(
      text: TextSpan(text: text, style: effective),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
  }

  /// The widest run [text] cannot break — its longest word — in [style].
  static double _longestWord(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final painter = _painter(context, text, style)..layout();
    final width = painter.minIntrinsicWidth;
    painter.dispose();
    return width;
  }

  /// The widest run the text column cannot break: the longest word of the
  /// title and of the subtitle, each laid out as the tile lays it out — the
  /// tile's own style under the kit's. The subtitle counts too: a column cut
  /// to the title's word broke "Erinnerung" in the line under it.
  double _columnWordWidth(BuildContext context) {
    final theme = Theme.of(context);
    final tileTheme = ListTileTheme.of(context);
    var widest = 0.0;
    final title = this.title;
    if (title is HighlightedText) {
      widest = _longestWord(context, title.text, _titleStyle(context, title));
    }
    final subtitle = this.subtitle;
    if (subtitle is HighlightedText) {
      final word = _longestWord(
        context,
        subtitle.text,
        (tileTheme.subtitleTextStyle ??
                theme.textTheme.bodyMedium ??
                const TextStyle())
            .merge(subtitle.style),
      );
      if (word > widest) widest = word;
    }
    return widest;
  }

  /// [title]'s style as the tile lays it out: its own under the kit's.
  static TextStyle _titleStyle(BuildContext context, HighlightedText title) =>
      (ListTileTheme.of(context).titleTextStyle ??
              Theme.of(context).textTheme.bodyLarge ??
              const TextStyle())
          .merge(title.style);

  /// How wide the title is on one line; nothing for a title that is not
  /// text the tile can measure.
  double _titleLineWidth(BuildContext context) {
    final title = this.title;
    if (title is! HighlightedText) return 0;
    final painter = _painter(context, title.text, _titleStyle(context, title))
      ..layout();
    final width = painter.maxIntrinsicWidth;
    painter.dispose();
    return width;
  }

  /// The style the tile gives a trailing, which is what [value] is drawn in
  /// beside the title and, under the description, through
  /// `DefaultTextStyle.merge`.
  static TextStyle? _trailingStyle(BuildContext context) {
    final theme = Theme.of(context);
    return ListTileTheme.of(context).leadingAndTrailingTextStyle ??
        theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
  }

  /// The box [value] takes laid out in [width] beside the title, in the
  /// style the tile gives a trailing — as wide as its longest line, or the
  /// whole [width] once it wraps; nothing for a trailing with no text, or
  /// with no room beside the title at all — a title run as wide as the
  /// column ("Feiertags-Kalender" at 200 %) left a negative width, which a
  /// layout asserts on; the value goes under the description then anyway.
  Size _valueSize(BuildContext context, double width) {
    final value = this.value;
    if (value == null || width <= 0) return Size.zero;
    final painter = _painter(
      context,
      value,
      _trailingStyle(context) ?? const TextStyle(),
    )..layout(maxWidth: width);
    final size = Size(
      painter.maxIntrinsicWidth < width ? painter.maxIntrinsicWidth : width,
      painter.height,
    );
    painter.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) {
    return _ValueSlotKey(builder: (valueKey) => _buildTile(context, valueKey));
  }

  Widget _buildTile(BuildContext context, GlobalKey valueKey) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // One subtree wherever the trailing goes: a pick whose new value
        // moves it beside the title or under it keeps its state — the
        // `ValueChangeHighlight` inside flashes rather than starting over.
        Widget valueSlot(double maxWidth) =>
            KeyedSubtree(key: valueKey, child: trailing(maxWidth));
        final column =
            constraints.maxWidth -
            contentPadding.horizontal -
            (leading == null ? 0 : _minLeadingWidth + _titleGap);
        final beside = column - _columnWordWidth(context) - _titleGap;
        // Beside the title only while the value fits the height the tile
        // gives a trailing: a taller one is cut there, and a line's
        // descenders went first — "Alarm · 7 Tage vorher, 09:00" lost its
        // time at 200 % on the device.
        final minBeside = MediaQuery.textScalerOf(
          context,
        ).scale(FormMetrics.settingsValueMinBesideWidth);
        final valueSize = _valueSize(context, beside);
        // And only while what the value leaves the text holds the title on
        // one line and half the column: the longest-word check alone let a
        // wrapped value take all but "All-" of "All-day events".
        final textColumn = column - valueSize.width - _titleGap;
        if (beside >= minBeside &&
            valueSize.height <=
                listTileTrailingCap(context) +
                    FormMetrics.settingsValueCapTolerance &&
            (value == null ||
                (textColumn >= column * RowMetrics.settingsValueMinTextShare &&
                    _titleLineWidth(context) <= textColumn))) {
          return ListTile(
            contentPadding: contentPadding,
            minLeadingWidth: _minLeadingWidth,
            horizontalTitleGap: _titleGap,
            leading: leading,
            title: title,
            subtitle: subtitle,
            trailing: valueSlot(beside),
            onTap: onTap,
            enabled: enabled,
          );
        }
        // The style the tile gives a trailing, so the value reads the same
        // under the description as it does beside the title.
        final trailingStyle = _trailingStyle(context);
        return ListTile(
          contentPadding: contentPadding,
          minLeadingWidth: _minLeadingWidth,
          horizontalTitleGap: _titleGap,
          leading: leading,
          title: title,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ?subtitle,
              Padding(
                padding: const EdgeInsets.only(
                  top: FormMetrics.settingsValueUnderGap,
                ),
                child: trailingStyle == null
                    ? valueSlot(column)
                    : DefaultTextStyle.merge(
                        style: trailingStyle,
                        child: valueSlot(column),
                      ),
              ),
            ],
          ),
          onTap: onTap,
          enabled: enabled,
        );
      },
    );
  }
}

/// Holds [SettingsYieldingTile]'s value-slot key for as long as the tile
/// stays: a `GlobalKey`'d subtree moved within one frame keeps its state,
/// and the tile itself is stateless.
class _ValueSlotKey extends StatefulWidget {
  final Widget Function(GlobalKey valueKey) builder;

  const _ValueSlotKey({required this.builder});

  @override
  State<_ValueSlotKey> createState() => _ValueSlotKeyState();
}

class _ValueSlotKeyState extends State<_ValueSlotKey> {
  final GlobalKey _valueKey = GlobalKey();

  @override
  Widget build(BuildContext context) => widget.builder(_valueKey);
}

/// The tallest `ListTile` lets a trailing be: the one-line tile's height —
/// 48 dense, 56 otherwise — under the theme's visual density. That is the
/// tile's own `_RenderListTile.maxIconHeightConstraint`, which has no public
/// name, so the numbers are copied from it and
/// `calendar_settings_large_text_test` holds them to the constraint a laid-out
/// tile hands its trailing.
@visibleForTesting
double listTileTrailingCap(BuildContext context) {
  final tileTheme = ListTileTheme.of(context);
  final density = tileTheme.visualDensity ?? Theme.of(context).visualDensity;
  final dense = tileTheme.dense ?? false;
  return (dense ? _denseTileHeight : _tileHeight) +
      density.baseSizeAdjustment.dy;
}

/// `ListTile`'s one-line heights, as its `_defaultTileHeight` and the
/// trailing cap both read them.
const double _tileHeight = 56;
const double _denseTileHeight = 48;

/// The kit's switch row: Material's own tile on the phone. On the Mac the
/// switch is [FormSwitch], the whole row still toggles it, and its track ends
/// where the other rows' chevrons and values do.
Widget settingsSwitchRow({
  required Widget title,
  Widget? subtitle,
  Widget? secondary,
  required bool value,
  required ValueChanged<bool>? onChanged,
  bool? dense,
  EdgeInsetsDirectional? contentPadding,
}) => SettingsPhoneForm._choose(
  phone: () => SwitchListTile(
    title: title,
    subtitle: subtitle,
    secondary: secondary,
    value: value,
    onChanged: onChanged,
    dense: dense,
    contentPadding: contentPadding,
  ),
  mac: () => _macSwitchRow(
    title: title,
    subtitle: subtitle,
    secondary: secondary,
    value: value,
    onChanged: onChanged,
    dense: dense,
    inset: contentPadding ?? FormMetrics.settingsRowPadding,
  ),
);

Widget _macSwitchRow({
  required Widget title,
  required Widget? subtitle,
  required Widget? secondary,
  required bool value,
  required ValueChanged<bool>? onChanged,
  required bool? dense,
  required EdgeInsetsDirectional inset,
}) {
  return MergeSemantics(
    child: ListTile(
      leading: secondary,
      title: title,
      subtitle: subtitle,
      // Out of Tab's way, as in Material's tile: the row is the one stop.
      trailing: ExcludeFocus(
        child: FormSwitch(
          value: value,
          onChanged: onChanged,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      dense: dense,
      contentPadding: inset.copyWith(
        end: inset.end - FormMetrics.switchTrackMargin,
      ),
      enabled: onChanged != null,
      onTap: onChanged == null ? null : () => onChanged(!value),
      // The switch in the same node says what it is.
      internalAddSemanticForOnTap: false,
    ),
  );
}

/// A Mac row of the kit that is no tile, its text and one control: the control
/// at the row's end while the text keeps half the row, its title one line and
/// every word of it whole, and under the text otherwise. One tree either way,
/// so that a control keeps the keys as the window grows.
class _ControlRow extends StatelessWidget {
  const _ControlRow({
    required this.title,
    required this.description,
    this.caption,
    this.padding,
    required this.controlWidth,
    required this.control,
  });

  final Widget title;

  /// What the text is measured by, and drawn where there is no [caption].
  final Widget? description;

  /// Drawn in the place of [description].
  final Widget? caption;

  /// Null is the kit's own, and the kit's least height with it.
  final EdgeInsetsGeometry? padding;

  final double controlWidth;

  /// Built for the room it may take: [controlWidth], or the whole row's under
  /// the text, which may be less.
  final Widget Function(double room) control;

  static double _widthOf(
    BuildContext context,
    Widget? text,
    double Function(TextPainter painter) read,
  ) {
    final (String words, TextStyle? style)? drawn = switch (text) {
      HighlightedText(:final text, :final style) => (text, style),
      Text(data: final words?, :final style) => (words, style),
      _ => null,
    };
    if (drawn == null) return 0;
    final painter = measureFormText(
      context,
      drawn.$1,
      drawn.$2 ?? const TextStyle(),
    );
    // What a search marks is drawn bolder, and so wider, than the rest.
    if (text is HighlightedText && text.spans.isNotEmpty) {
      painter
        ..text = TextSpan(
          style: painter.text!.style,
          children: text._pieces(HighlightedText._markStyle),
        )
        ..layout();
    }
    final width = read(painter);
    painter.dispose();
    return width;
  }

  bool _isBeside(BuildContext context, double row) {
    final text = row - controlWidth - FormMetrics.settingsTitleGap;
    final words = text - _wordFitTolerance;
    return text >= row * RowMetrics.settingsValueMinTextShare &&
        _widthOf(context, title, (line) => line.maxIntrinsicWidth) <= words &&
        _widthOf(context, description, (line) => line.minIntrinsicWidth) <=
            words;
  }

  @override
  Widget build(BuildContext context) {
    final inset = (padding ?? FormMetrics.settingsControlRowPadding).resolve(
      Directionality.of(context),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: padding == null ? FormMetrics.rowMinHeight : 0,
      ),
      child: Padding(
        padding: EdgeInsets.only(left: inset.left, right: inset.right),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final row = constraints.maxWidth;
            final isBeside = _isBeside(context, row);
            return Flex(
              direction: isBeside ? Axis.horizontal : Axis.vertical,
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: isBeside
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Flexible(
                  flex: isBeside ? 1 : 0,
                  fit: FlexFit.tight,
                  // The text's alone: a control at the row's end is higher
                  // than one line of text, and would make the row higher.
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: inset.top,
                      bottom: isBeside ? inset.bottom : 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [title, ?(caption ?? description)],
                    ),
                  ),
                ),
                SizedBox(
                  width: isBeside ? FormMetrics.settingsTitleGap : 0,
                  height: isBeside ? 0 : FormMetrics.settingsControlGap,
                ),
                Padding(
                  padding: EdgeInsets.only(bottom: isBeside ? 0 : inset.bottom),
                  child: control(isBeside ? controlWidth : row),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The kit's one-of-N row. The options sit under the title rather than
/// beside it so three labels still fit on a narrow phone without the row
/// reflowing as the locale changes; side by side while every word fits its
/// segment, stacked otherwise. On the Mac they are as wide as their words, at
/// the row's end where the text leaves them the room.
///
/// [enabled] false makes the segments inert at Material's disabled 38 %,
/// announced disabled, where hiding the row would move everything under it
/// and take it out of search; the caller dims the title and description
/// through the entry's styles, as for a disabled slider row.
///
/// [T] is any value with equality, not only an enum: Markdown settings'
/// vocabulary trigger chooses among characters. [padding] is for a page
/// still off the kit whose own section already insets its rows.
///
/// [icons] keeps a glyph beside a segment's label (Appearance's markers),
/// and the word-fit measures the label beside it. [identifiers] gives a
/// segment the id a device flow taps; it merges into the segment's node.
Widget settingsChoiceRow<T extends Object>({
  required Widget title,
  required Widget? description,
  required T value,
  required Map<T, String> labels,
  required ValueChanged<T> onChanged,
  bool enabled = true,
  EdgeInsetsGeometry? padding,
  Map<T, IconData>? icons,
  Map<T, String>? identifiers,
}) => SettingsPhoneForm._choose(
  phone: () => _phoneChoiceRow(
    title: title,
    description: description,
    value: value,
    labels: labels,
    onChanged: enabled ? onChanged : null,
    padding: padding,
    icons: icons,
    identifiers: identifiers,
  ),
  mac: () => _MacChoiceRow<T>(
    title: title,
    description: description,
    value: value,
    labels: labels,
    onChanged: enabled ? onChanged : null,
    padding: padding,
    icons: icons,
    identifiers: identifiers,
  ),
);

Widget _phoneChoiceRow<T extends Object>({
  required Widget title,
  required Widget? description,
  required T value,
  required Map<T, String> labels,
  required ValueChanged<T>? onChanged,
  required EdgeInsetsGeometry? padding,
  required Map<T, IconData>? icons,
  required Map<T, String>? identifiers,
}) {
  return Padding(
    padding: padding ?? FormMetrics.settingsControlRowPadding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        ?description,
        const SizedBox(height: FormMetrics.settingsControlGap),
        LayoutBuilder(
          builder: (context, constraints) {
            // Side by side while every word fits its segment; a segmented
            // button never moves a word to another segment, so a word
            // wider than its third ("Ordner und Notizen" at 200 %) broke
            // mid-word. Stacked, each choice has the row's full width.
            final horizontal = settingsChoiceWordsFit(
              context,
              labels.values,
              constraints.maxWidth / labels.length,
              withIcon: icons != null,
            );
            return SizedBox(
              width: double.infinity,
              child: SegmentedButton<T>(
                direction: horizontal ? Axis.horizontal : Axis.vertical,
                // A stadium as tall as three stacked choices reads as one
                // big pill; stacked, the group takes the menu's corners.
                style: settingsSegmentedStyle(
                  Theme.of(context).colorScheme,
                  shape: horizontal
                      ? null
                      : const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(
                            Radius.circular(FormMetrics.menuRadius),
                          ),
                        ),
                ).merge(MacLayout.active ? _phoneSegmentSize : null),
                showSelectedIcon: false,
                segments: [
                  for (final entry in labels.entries)
                    ButtonSegment<T>(
                      value: entry.key,
                      icon: icons?[entry.key] == null
                          ? null
                          : Icon(icons![entry.key]),
                      label: _choiceLabel(entry.value, identifiers?[entry.key]),
                    ),
                ],
                selected: {value},
                onSelectionChanged: onChanged == null
                    ? null
                    : (selection) => onChanged(selection.first),
              ),
            );
          },
        ),
      ],
    ),
  );
}

/// What a segment would take from the Mac's theme, as the phone's has it: for
/// the phone's form on the Mac.
const ButtonStyle _phoneSegmentSize = ButtonStyle(
  visualDensity: VisualDensity.standard,
  tapTargetSize: MaterialTapTargetSize.padded,
);

/// [settingsChoiceRow] on the Mac.
class _MacChoiceRow<T extends Object> extends StatelessWidget {
  const _MacChoiceRow({
    required this.title,
    required this.description,
    required this.value,
    required this.labels,
    required this.onChanged,
    required this.padding,
    required this.icons,
    required this.identifiers,
  });

  final Widget title;
  final Widget? description;
  final T value;
  final Map<T, String> labels;
  final ValueChanged<T>? onChanged;
  final EdgeInsetsGeometry? padding;
  final Map<T, IconData>? icons;
  final Map<T, String>? identifiers;

  /// Past half the height of any choice, which the painter brings it down to.
  static const Radius _stadium = Radius.circular(1000);

  double get _iconExtent => icons == null
      ? 0
      : FormMetrics.settingsChoiceGlyphSize +
            FormMetrics.settingsChoiceGlyphGap;

  /// As wide as the widest label makes every segment, each on whole pixels: a
  /// label in a hair less than it needs takes a second line.
  double _width(BuildContext context, TextStyle? style) {
    var widest = 0.0;
    for (final label in labels.values) {
      final painter = SettingsYieldingTile._painter(
        context,
        label,
        style ?? const TextStyle(),
      )..layout();
      widest = math.max(widest, painter.maxIntrinsicWidth);
      painter.dispose();
    }
    return labels.length *
        (widest +
                2 * FormMetrics.settingsChoicePadding +
                _iconExtent +
                _wordFitTolerance)
            .ceilToDouble();
  }

  /// A glyph goes in the label, not in the segment's `icon`, beside which
  /// Material sets its own padding in the place of the style's.
  Widget _label(T choice) {
    final text = _choiceLabel(labels[choice]!, identifiers?[choice]);
    final icon = icons?[choice];
    if (icon == null) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: FormMetrics.settingsChoiceGlyphSize),
        SizedBox(width: FormMetrics.settingsChoiceGlyphGap),
        Flexible(child: text),
      ],
    );
  }

  Widget _control(
    BuildContext context,
    TextStyle? style, {
    required double width,
    required double room,
  }) {
    final isWhole = width <= room;
    final isHorizontal =
        isWhole ||
        _wordsFit(
          context,
          labels.values,
          room / labels.length -
              2 * FormMetrics.settingsChoicePadding -
              _iconExtent,
          style,
        );
    // Where the labels wrap a stadium's curve would run into an end one.
    const corners = BorderRadius.all(Radius.circular(FormMetrics.menuRadius));
    final button = FocusRing(
      within: true,
      borderRadius: isWhole ? const BorderRadius.all(_stadium) : corners,
      child: SegmentedButton<T>(
        direction: isHorizontal ? Axis.horizontal : Axis.vertical,
        style:
            settingsSegmentedStyle(
              Theme.of(context).colorScheme,
              shape: isWhole
                  ? null
                  : const RoundedRectangleBorder(borderRadius: corners),
            ).copyWith(
              visualDensity: FormMetrics.settingsChoiceDensity,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(
                  horizontal: FormMetrics.settingsChoicePadding,
                  // The density is taken off this as well as off the height.
                  vertical:
                      FormMetrics.settingsChoiceVerticalPadding -
                      FormMetrics.settingsChoiceDensity.baseSizeAdjustment.dy,
                ),
              ),
              textStyle: WidgetStatePropertyAll(style),
            ),
        showSelectedIcon: false,
        segments: [
          for (final choice in labels.keys)
            ButtonSegment<T>(value: choice, label: _label(choice)),
        ],
        selected: {value},
        onSelectionChanged: onChanged == null
            ? null
            : (selection) => onChanged!(selection.first),
      ),
    );
    // Its own width is set, not left to the button: Material's segment is 64
    // at least, which no style reaches, but takes its share of a smaller box.
    // And a box either way: a segment lost the keys where the slot's widget
    // changed its type.
    return SizedBox(width: isWhole ? width : double.infinity, child: button);
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontSize: FormMetrics.settingsChoiceLabelSize,
    );
    final width = _width(context, style);
    return _ControlRow(
      title: title,
      description: description,
      padding: padding,
      controlWidth: width,
      control: (room) => _control(context, style, width: width, room: room),
    );
  }
}

Widget _choiceLabel(String label, String? identifier) {
  final text = Text(label, textAlign: TextAlign.center);
  return identifier == null
      ? text
      : Semantics(identifier: identifier, child: text);
}

/// The style of a settings row's `SegmentedButton`. Material paints a
/// disabled selected segment with no background, so a row disabled by the
/// switch it depends on showed its segments all alike and hid the value the
/// user would get back; here that segment keeps the selected wash and its
/// label colour, dimmed to [FormMetrics.disabledOpacity]. Background only,
/// never the check icon: an icon that came and went with the switch would
/// narrow the label's room and could rewrap it, moving the rows below.
ButtonStyle settingsSegmentedStyle(
  ColorScheme colors, {
  OutlinedBorder? shape,
}) {
  bool disabledSelected(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled) &&
      states.contains(WidgetState.selected);
  return ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => disabledSelected(states)
          ? colors.secondaryContainer.withValues(
              alpha: FormMetrics.disabledOpacity,
            )
          : null,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => disabledSelected(states)
          ? colors.onSecondaryContainer.withValues(
              alpha: FormMetrics.disabledOpacity,
            )
          : null,
    ),
    shape: shape == null ? null : WidgetStatePropertyAll(shape),
  );
}

/// The spaces the line breaker breaks at: the no-break ones (U+00A0,
/// U+2007, U+202F) hold their words together, so a word is measured with
/// them.
final RegExp _breakingSpaces = RegExp(
  '[ \\t\\n\\u1680\\u2000-\\u2006\\u2008-\\u200A\\u205F\\u3000]+',
);

/// Material's padding around a text button's label at 1×, 2× and 3× its
/// label size (`ButtonStyleButton.scaledPadding`), which a label-only
/// segment draws inside, and the label size those steps scale from.
const EdgeInsets _segmentPadding1x = EdgeInsets.symmetric(horizontal: 12);
const EdgeInsets _segmentPadding2x = EdgeInsets.symmetric(horizontal: 8);
const EdgeInsets _segmentPadding3x = EdgeInsets.symmetric(horizontal: 4);
const double _segmentLabelSize = 14;

/// What a segment with an icon draws instead (`SegmentedButton`'s copy of
/// `TextButton.icon`): its padding at 1× and from 2× up, the icon at
/// Material's unscaled 18, and the gap beside it, 8 at 1× narrowing to 4 at
/// 2×.
const EdgeInsetsDirectional _iconSegmentPadding1x =
    EdgeInsetsDirectional.fromSTEB(12, 8, 16, 8);
const EdgeInsets _iconSegmentPadding2x = EdgeInsets.symmetric(horizontal: 4);
const double _segmentIconSize = 18;
const double _segmentIconGap1x = 8;
const double _segmentIconGap2x = 4;

/// An exact fit can still wrap in the engine, so a word needs this much to
/// spare.
const double _wordFitTolerance = 0.5;

/// Whether every word of [labels] fits a segment [segmentWidth] wide on one
/// line, measured as a segment draws it: the theme's `labelLarge` inside the
/// text button padding Material scales with the text size, and [withIcon]
/// beside the icon and its gap.
///
/// [trailingExtent] is room a segment's label shares with something of its
/// own that does not scale — the guide's flip keeps a dot slot after each
/// label — and is taken off before the words are measured. Public so such a
/// segmented control decides its direction by the kit's rule, never a copy.
bool settingsChoiceWordsFit(
  BuildContext context,
  Iterable<String> labels,
  double segmentWidth, {
  bool withIcon = false,
  double trailingExtent = 0,
}) {
  final style = Theme.of(context).textTheme.labelLarge;
  final textScaler = MediaQuery.textScalerOf(context);
  final fontSize = style?.fontSize ?? _segmentLabelSize;
  final scale = textScaler.scale(fontSize) / _segmentLabelSize;
  final padding =
      (withIcon
              ? ButtonStyleButton.scaledPadding(
                  _iconSegmentPadding1x,
                  _iconSegmentPadding2x,
                  _iconSegmentPadding2x,
                  scale,
                )
              : ButtonStyleButton.scaledPadding(
                  _segmentPadding1x,
                  _segmentPadding2x,
                  _segmentPadding3x,
                  scale,
                ))
          .resolve(Directionality.of(context));
  final icon = withIcon
      ? _segmentIconSize +
            _segmentIconGap1x +
            (_segmentIconGap2x - _segmentIconGap1x) *
                (scale.clamp(1.0, 2.0) - 1)
      : 0.0;
  return _wordsFit(
    context,
    labels,
    segmentWidth - padding.horizontal - icon - trailingExtent,
    style,
  );
}

/// Whether every word of [labels] is whole on a line [room] wide.
bool _wordsFit(
  BuildContext context,
  Iterable<String> labels,
  double room,
  TextStyle? style,
) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  );
  try {
    for (final label in labels) {
      for (final word in label.split(_breakingSpaces)) {
        painter
          ..text = TextSpan(text: word, style: style)
          ..layout();
        if (room - painter.width < _wordFitTolerance) return false;
      }
    }
    return true;
  } finally {
    painter.dispose();
  }
}

/// The kit's slider row for a value written on every tick (App settings'
/// auto-save interval and preview chunk size; `SliderSettingRow` is the one
/// that holds a draft). One node to a screen reader — the title and the
/// slider merged — whose value is [semanticValue], the number with its unit,
/// where the slider alone would say a percentage. The caption says the same
/// sentence, so it is left out of the node rather than read twice.
Widget settingsSliderRow({
  required Widget title,
  required Widget? description,
  required double value,
  required double min,
  required double max,
  required int divisions,
  required ValueChanged<double> onChanged,
  required String Function(int value) semanticValue,
  String Function(int)? labelBuilder,
  bool enabled = true,
}) {
  return MergeSemantics(
    child: settingsSliderLayout(
      title: title,
      description: description,
      caption: description == null
          ? null
          : ExcludeSemantics(child: description),
      slider: Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: labelBuilder != null
            ? labelBuilder(value.round())
            : '${value.round()}',
        semanticFormatterCallback: (value) => semanticValue(value.round()),
        onChanged: enabled ? onChanged : null,
      ),
    ),
  );
}

/// How the kit's two slider rows stand: the slider under the text, as wide as
/// the row; on the Mac by the rule of [settingsChoiceRow], with the focus line
/// round the row. [caption] is what is drawn of the [description] that the
/// row's text is measured by.
Widget settingsSliderLayout({
  required Widget title,
  required Widget? description,
  required Widget? caption,
  required Widget slider,
}) => SettingsPhoneForm._choose(
  phone: () => Padding(
    padding: FormMetrics.settingsControlRowPadding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [title, ?caption, slider],
    ),
  ),
  mac: () => _macSliderLayout(
    title: title,
    description: description,
    caption: caption,
    slider: slider,
  ),
);

Widget _macSliderLayout({
  required Widget title,
  required Widget? description,
  required Widget? caption,
  required Widget slider,
}) {
  return FocusRing(
    // A slider's keys are a node of their own round its focus.
    within: true,
    child: _ControlRow(
      title: title,
      description: description,
      caption: caption,
      controlWidth: FormMetrics.settingsSliderWidth,
      control: (_) => SliderTheme(
        data: SliderThemeData(
          trackHeight: FormMetrics.settingsSliderTrackHeight,
          thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: FormMetrics.settingsSliderThumbRadius,
          ),
          overlayShape: RoundSliderOverlayShape(
            overlayRadius: FormMetrics.settingsSliderOverlayRadius,
          ),
          tickMarkShape: SliderTickMarkShape.noTickMark,
        ),
        child: SizedBox(
          width: FormMetrics.settingsSliderWidth,
          height: FormMetrics.settingsSliderHeight,
          child: slider,
        ),
      ),
    ),
  );
}
