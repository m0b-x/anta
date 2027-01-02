import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/sync/sync_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/calendar_categories.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/alert_hub_entry.dart';
import '../models/app_user.dart';
import '../models/calendar_event.dart';
import '../models/event_alert.dart';
import '../models/event_digest.dart';
import '../models/partner_look.dart';
import '../services/app_navigator.dart';
import '../services/day_summary_resolver.dart';
import '../services/event_time_formatter.dart';
import '../utils/marker_contrast.dart';
import '../utils/share_copy.dart';
import '../utils/single_line_width.dart';
import 'agenda_list_view.dart';
import 'automation_id.dart';
import 'column_empty_state.dart';
import 'content_rows.dart';
import 'form_rows.dart';
import 'list_column_body.dart';
import 'user_avatar.dart';

/// A row of the Mac's Alerts page. The page says what it is and what it does;
/// how it is drawn is [MacAlertsList]'s.
sealed class MacAlertsItem {
  const MacAlertsItem({required this.onOpen});

  /// Null for a row with nothing behind it: a digest of a newer build.
  final VoidCallback? onOpen;
}

/// A digest in its own group.
class MacDigestItem extends MacAlertsItem {
  const MacDigestItem({
    required this.digest,
    required this.title,
    required this.caption,
    required this.isOn,
    required this.onToggle,
    required super.onOpen,
  });

  final EventDigest digest;
  final String title;
  final String caption;
  final bool isOn;

  /// Null draws the switch read-only.
  final ValueChanged<bool>? onToggle;
}

/// A row under a day, by the time it stands for.
sealed class MacFireItem extends MacAlertsItem {
  const MacFireItem({required super.onOpen});

  DateTime get fireAt;
}

/// An alert the phone will ring, or would were it switched on.
class MacAlertItem extends MacFireItem {
  const MacAlertItem({
    required this.entry,
    required this.partnerLook,
    required this.isOn,
    required this.onToggle,
    required this.onCancel,
    required super.onOpen,
  });

  final AlertHubEntry entry;
  final PartnerLook partnerLook;
  final bool isOn;

  /// Null draws the switch read-only.
  final ValueChanged<bool>? onToggle;

  /// Asks, then removes the event with its alarm; the row's button and its
  /// context menu both lead here. Null for a row that has neither.
  final VoidCallback? onCancel;

  @override
  DateTime get fireAt => entry.fireAt;
}

/// A digest's sending, which has no switch of its own: the digest's is the one
/// there is.
class MacDigestFireItem extends MacFireItem {
  const MacDigestFireItem({
    required this.digest,
    required this.fireAt,
    required this.title,
    required this.caption,
    required super.onOpen,
  });

  final EventDigest digest;
  final String title;
  final String caption;

  @override
  final DateTime fireAt;
}

/// The Alerts page on a Mac, which rings nothing: where alerts do ring, the
/// digests, and by day what is still to come, in rounded groups of one column
/// at the area's start (`docs/macos-alerts.md`, A1 and A3).
///
/// The scroll view takes the whole area, so that the wheel works all over it
/// and its bar stands at the window's edge; only the rows keep to the column.
class MacAlertsList extends StatefulWidget {
  const MacAlertsList({
    super.key,
    required this.digests,
    required this.fires,
    required this.today,
    required this.onAddDigest,
  });

  final List<MacDigestItem> digests;

  /// Soonest first.
  final List<MacFireItem> fires;

  /// Date-only UTC.
  final DateTime today;

  /// Null where there is no room for one more.
  final VoidCallback? onAddDigest;

  @override
  State<MacAlertsList> createState() => _MacAlertsListState();
}

class _MacAlertsListState extends State<MacAlertsList> {
  final ScrollController _scroll = ScrollController();

  /// What [ContentRowShell] and [ContentSectionHeader] leave of
  /// [ShellMetrics.pageColumnInset], which count [RowMetrics.groupInset] in.
  static const double _columnStart =
      ShellMetrics.pageColumnInset - RowMetrics.groupInset;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static DateTime _dayOf(MacFireItem fire) =>
      DateTime.utc(fire.fireAt.year, fire.fireAt.month, fire.fireAt.day);

  List<Widget> _children(BuildContext context, AppLocalizations l10n) {
    final MacAlertsList(:digests, :fires, :onAddDigest) = widget;
    final clocks = [for (final fire in fires) _clockOf(context, fire.fireAt)];
    final timeStyle = DefaultTextStyle.of(
      context,
    ).style.merge(_MacAlertsRow.timeStyle);
    // The widest of the whole list, so that the titles of two days stand in
    // one line (A16).
    final timeWidth = clocks.toSet().fold<double>(
      0,
      (width, clock) =>
          math.max(width, singleLineWidth(context, clock, timeStyle)),
    );
    return [
      const _Notice(),
      ContentSectionHeader(label: l10n.alertsDigestChannel),
      for (final (index, digest) in digests.indexed)
        _MacAlertsRow(
          key: ValueKey('digest-row|${digest.digest.id}'),
          item: digest,
          position: _positionOf(
            isFirst: index == 0,
            isLast: onAddDigest == null && index == digests.length - 1,
          ),
        ),
      if (onAddDigest != null)
        _AddDigestRow(
          position: _positionOf(isFirst: digests.isEmpty, isLast: true),
          onTap: onAddDigest,
        ),
      // A digest fills the page, whether or not it has anything to send (A27).
      if (fires.isEmpty && digests.isEmpty)
        ColumnEmptyState(
          icon: Icons.notifications_none_rounded,
          text: l10n.alertsEmptyDesc,
        ),
      for (final (index, fire) in fires.indexed) ...[
        if (index == 0 || _dayOf(fire) != _dayOf(fires[index - 1]))
          _DayHeading(
            AgendaListView.dayHeaderLabel(l10n, _dayOf(fire), widget.today),
          ),
        _MacAlertsRow(
          key: _keyOf(fire),
          item: fire,
          clock: clocks[index],
          timeWidth: timeWidth,
          onSecondaryClick: switch (fire) {
            MacAlertItem(:final onCancel?) => (at) => _openMenu(
              _keyOf(fire),
              onCancel,
              at,
            ),
            _ => null,
          },
          position: _positionOf(
            isFirst: index == 0 || _dayOf(fire) != _dayOf(fires[index - 1]),
            isLast:
                index == fires.length - 1 ||
                _dayOf(fire) != _dayOf(fires[index + 1]),
          ),
        ),
      ],
    ];
  }

  /// From the list's own context, which outlives a row: one that leaves under
  /// its open menu, as its time passes, takes its *Cancel alarm* with it.
  void _openMenu(Key row, VoidCallback onCancel, Offset at) => unawaited(
    showRowActionMenu(
      context,
      at: at,
      actions: [
        RowAction(
          icon: Icons.alarm_off_rounded,
          label: AppLocalizations.of(context)!.alertsCancelAlarm,
          identifier: SemanticsIds.rowActionCancelAlarm,
          isDestructive: true,
          onSelected: onCancel,
        ),
      ],
      isThere: () => widget.fires.any(
        (fire) =>
            fire is MacAlertItem &&
            fire.onCancel != null &&
            _keyOf(fire) == row,
      ),
    ),
  );

  /// The event as well as the alert, and the day: an inherited alert's one id
  /// is shared by every event of its category, and a repeating event lists an
  /// alert once a day.
  static Key _keyOf(MacFireItem fire) => switch (fire) {
    MacAlertItem(:final entry) => ValueKey(
      '${entry.event.id}|${entry.alert.id}|'
      '${entry.day.millisecondsSinceEpoch}',
    ),
    MacDigestFireItem(:final digest, :final fireAt) => ValueKey(
      'digest|${digest.id}|${fireAt.toIso8601String()}',
    ),
  };

  static RowGroupPosition _positionOf({
    required bool isFirst,
    required bool isLast,
  }) => switch ((isFirst, isLast)) {
    (true, true) => RowGroupPosition.single,
    (true, false) => RowGroupPosition.first,
    (false, true) => RowGroupPosition.last,
    (false, false) => RowGroupPosition.middle,
  };

  static String _clockOf(BuildContext context, DateTime instant) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(instant),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  @override
  Widget build(BuildContext context) {
    final children = _children(context, AppLocalizations.of(context)!);
    return _SyncReader(
      child: ScrollEdge(
        controller: _scroll,
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            controller: _scroll,
            padding: EdgeInsetsDirectional.only(
              start: _columnStart,
              end: math.max(
                0,
                constraints.maxWidth - ShellMetrics.contentMaxWidth,
              ),
              bottom: ShellMetrics.listBottomPadding,
            ),
            children: children,
          ),
        ),
      ),
    );
  }
}

/// The state the sidebar's sync row reads, for [_Notice]: over the list, which
/// drops the notice as it is scrolled away.
class _SyncReader extends StatelessWidget {
  const _SyncReader({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GetIt.I.isRegistered<SyncBloc>()
      ? BlocProvider<SyncBloc>(
          create: (_) => GetIt.I<SyncBloc>()..add(const LoadSyncStatus()),
          child: child,
        )
      : child;
}

/// Where alerts ring, over the list and scrolled with it. Without sync an
/// alert made here never reaches the phone, and the notice says so and leads
/// to Sync & sharing. It cannot be put away (A3, A9).
class _Notice extends StatelessWidget {
  const _Notice();

  /// Until the state is known the phone is taken to be reached, as it is while
  /// sync rests: why it does is the sidebar's to say. Where sync cannot run at
  /// all, a way to its page would be one to nothing.
  static ({bool reachesPhone, bool offersSync}) _of(SyncState? state) =>
      switch (state) {
        SyncUnavailable() => (reachesPhone: false, offersSync: false),
        SyncSignedOut() ||
        SyncSignedIn(
          statusRead: true,
          status: SyncStatus(binding: null),
        ) => (reachesPhone: false, offersSync: true),
        _ => (reachesPhone: true, offersSync: false),
      };

  @override
  Widget build(BuildContext context) => GetIt.I.isRegistered<SyncBloc>()
      ? BlocBuilder<SyncBloc, SyncState>(builder: _notice)
      : _notice(context, null);

  Widget _notice(BuildContext context, SyncState? state) {
    final (:reachesPhone, :offersSync) = _of(state);
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: RowMetrics.titleFontSize,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurfaceVariant,
      ),
    );
    final line =
        MediaQuery.textScalerOf(context).scale(RowMetrics.titleFontSize) *
        (style.height ?? 1);
    final firstLine = math.max(ShellMetrics.alertNoticeButtonHeight, line);
    // The first line has the button's height with the button or without it, so
    // that nothing under it moves as the state comes in.
    final around = (firstLine - line) / 2;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        RowMetrics.groupInset + RowMetrics.sectionLabelInset,
        math.max(0, ShellMetrics.listTopPadding - around),
        RowMetrics.groupInset,
        math.max(0, RowMetrics.groupGap - around),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: firstLine,
            child: Icon(
              Icons.info_outline_rounded,
              size: ShellMetrics.alertNoticeGlyph,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: RowMetrics.sharedLineGap),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(vertical: around),
                  child: Semantics(
                    container: true,
                    child: Text(
                      reachesPhone
                          ? l10n.alertsMacNotice
                          : l10n.alertsMacNoticeNoSync,
                      style: style,
                    ),
                  ),
                ),
                if (offersSync)
                  AutomationId(
                    identifier: SemanticsIds.alertsNoticeSync,
                    child: TextButton(
                      onPressed: () => AppNavigator.toSyncSettings(context),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(
                          0,
                          ShellMetrics.alertNoticeButtonHeight,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: RowMetrics.sharedLineGap,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: TextStyle(
                          fontSize: RowMetrics.titleFontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: Text(l10n.sharingSettings),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A day over its group, in the accent: the digests' label is a group's name,
/// and this a date.
class _DayHeading extends StatelessWidget {
  const _DayHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    headingLevel: 2,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        RowMetrics.groupInset + RowMetrics.sectionLabelInset,
        0,
        RowMetrics.groupInset,
        RowMetrics.sectionLabelBottomPadding,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: RowMetrics.titleFontSize,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}

/// The last row of the digests' group, its words where their titles start.
class _AddDigestRow extends StatelessWidget {
  const _AddDigestRow({required this.position, required this.onTap});

  final RowGroupPosition position;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return ContentRowShell(
      position: position,
      child: Semantics(
        container: true,
        button: true,
        identifier: SemanticsIds.alertsDigestAdd,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: FormMetrics.rowMinHeight),
            child: Padding(
              padding: RowMetrics.twoLinePadding,
              child: Row(
                children: [
                  SizedBox(
                    width: RowMetrics.alertGlyphSlot,
                    child: Icon(
                      Icons.add_rounded,
                      size: RowMetrics.glyphSize,
                      color: color,
                    ),
                  ),
                  SizedBox(width: RowMetrics.gap),
                  Expanded(
                    child: Text(
                      AppLocalizations.of(context)!.digestsAdd,
                      style: TextStyle(
                        fontSize: RowMetrics.titleFontSize,
                        fontWeight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a [MacAlertsItem] draws, in the one shape all of them have.
typedef _Look = ({
  String title,

  /// Said before the title and not drawn: the mark says it to the eye.
  String? from,
  String secondLine,
  AlertMode? kind,
  Widget leading,
  bool isOn,
  Widget? cancel,
  Widget? toggle,
  String? identifier,
});

/// A digest, an alert or a digest's sending: the time in a column of its own
/// where there is one, the mark, two lines, the button that cancels an alarm
/// whose event goes with it, the switch.
class _MacAlertsRow extends StatelessWidget {
  const _MacAlertsRow({
    super.key,
    required this.item,
    required this.position,
    this.clock,
    this.timeWidth = 0,
    this.onSecondaryClick,
  });

  final MacAlertsItem item;
  final RowGroupPosition position;

  /// The time as it is written, in a column of [timeWidth]; null for a digest,
  /// which stands under no day.
  final String? clock;
  final double timeWidth;

  /// Opens the row's menu at the pointer; null for a row without one.
  final ValueChanged<Offset>? onSecondaryClick;

  static TextStyle get timeStyle => TextStyle(
    fontSize: RowMetrics.titleFontSize,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  _Look _lookOf(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final summary = Icon(
      Icons.summarize_rounded,
      size: RowMetrics.glyphSize,
      color: Theme.of(context).colorScheme.primary,
    );
    switch (item) {
      case MacDigestItem(
        :final digest,
        :final title,
        :final caption,
        :final isOn,
        :final onToggle,
      ):
        return (
          title: title,
          from: null,
          secondLine: caption,
          kind: null,
          leading: summary,
          isOn: isOn,
          cancel: null,
          toggle: _RowSwitch(
            label: title,
            identifier: SemanticsIds.alertsDigestSwitch(digest.id),
            value: isOn,
            onChanged: onToggle,
          ),
          identifier: SemanticsIds.alertsDigestRow(digest.id),
        );
      case MacDigestFireItem(
        :final digest,
        :final fireAt,
        :final title,
        :final caption,
      ):
        return (
          title: title,
          from: null,
          secondLine: caption,
          kind: null,
          leading: summary,
          isOn: true,
          cancel: null,
          toggle: null,
          identifier: SemanticsIds.alertsDigestFire(digest.id, fireAt),
        );
      case MacAlertItem(
        :final entry,
        :final partnerLook,
        :final isOn,
        :final onToggle,
        :final onCancel,
      ):
        final AlertHubEntry(:event, :alert, :partnerName) = entry;
        final categoryId = alert.categoryId;
        return (
          title: event.title,
          from: event.fromPartner
              ? l10n.shareMarkPartnerLabel(
                  ShareCopy.partnerName(l10n, partnerName),
                )
              : null,
          secondLine: [
            alert.describe(
              l10n,
              event,
              formatMinute: (minute) =>
                  EventTimeFormatter.formatMinute(minute, context),
            ),
            if (categoryId != null)
              l10n.eventAlertFromCategory(
                CalendarCategories.labelOf(
                  CalendarCategories.resolve(categoryId),
                  l10n,
                ),
              ),
            // A partner's flag removes nothing once my phone has rung.
            if (event.removeAfterAlert && !event.fromPartner)
              l10n.eventRemovedAfterAlert,
          ].join(' · '),
          kind: alert.mode,
          leading: _EventMark(event: event, look: partnerLook),
          isOn: isOn,
          cancel: onCancel == null
              ? null
              : _CancelButton(eventId: event.id, onPressed: onCancel),
          toggle: _RowSwitch(
            label: l10n.alertsToggleLabel(event.title),
            hint: categoryId == null ? null : l10n.eventCategoryAlerts,
            value: isOn,
            onChanged: onToggle,
          ),
          identifier: null,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final (
      :title,
      :from,
      :secondLine,
      :kind,
      :leading,
      :isOn,
      :cancel,
      :toggle,
      :identifier,
    ) = _lookOf(
      context,
    );
    // Off, every word is `onSurface`: at this alpha `onSurfaceVariant` falls
    // under 4.5:1 on the light group.
    final ink = isOn
        ? colorScheme.onSurface
        : colorScheme.onSurface.withValues(
            alpha: FormMetrics.switchedOffTextAlpha,
          );
    final quietInk = isOn ? colorScheme.onSurfaceVariant : ink;
    final onOpen = item.onOpen;
    final time = clock;
    return ContentRowShell(
      position: position,
      dividerIndent: time == null
          ? RowMetrics.dividerIndentWithSlot
          : RowMetrics.dividerIndentPlain,
      onSecondaryClick: onSecondaryClick,
      // The cancel button and the switch are nodes after the row's button and
      // not in it (A26).
      child: _RowHover(
        fills: onOpen != null,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                button: onOpen == null ? null : true,
                identifier: identifier,
                child: InkWell(
                  onTap: onOpen,
                  hoverColor: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: RowMetrics.twoLineMinHeight,
                    ),
                    child: Padding(
                      padding: RowMetrics.twoLinePadding.copyWith(
                        right: toggle == null
                            ? FormMetrics.rowEndPadding
                            : RowMetrics.gap,
                      ),
                      child: Row(
                        children: [
                          if (time != null) ...[
                            SizedBox(
                              width: timeWidth,
                              child: Text(
                                time,
                                softWrap: false,
                                style: timeStyle.copyWith(color: ink),
                              ),
                            ),
                            SizedBox(width: RowMetrics.gap),
                          ],
                          SizedBox.square(
                            dimension: RowMetrics.alertGlyphSlot,
                            child: Center(
                              child: Opacity(
                                opacity: isOn
                                    ? 1
                                    : FormMetrics.switchedOffOpacity,
                                child: leading,
                              ),
                            ),
                          ),
                          SizedBox(width: RowMetrics.gap),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  semanticsLabel: from == null
                                      ? null
                                      : '$from, $title',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: RowMetrics.titleFontSize,
                                    fontWeight: FontWeight.w500,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: RowMetrics.lineGap),
                                Row(
                                  children: [
                                    if (kind != null) ...[
                                      _KindMark(
                                        kind: kind,
                                        l10n: l10n,
                                        color: isOn && kind == AlertMode.ring
                                            ? colorScheme.primary
                                            : quietInk,
                                      ),
                                      const SizedBox(
                                        width: RowMetrics.alertKindGap,
                                      ),
                                    ],
                                    Flexible(
                                      child: Text(
                                        secondLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize:
                                              RowMetrics.secondLineFontSize,
                                          fontWeight: FontWeight.w400,
                                          color: quietInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (cancel != null) ...[
              cancel,
              const SizedBox(width: RowMetrics.alertCancelGap),
            ],
            if (toggle != null)
              Padding(
                padding: const EdgeInsets.only(
                  right: FormMetrics.rowEndPadding,
                ),
                child: toggle,
              ),
          ],
        ),
      ),
    );
  }
}

/// The pointer's fill under a whole row, which its button, ending before the
/// switch, would draw under a part of it.
class _RowHover extends StatefulWidget {
  const _RowHover({required this.fills, required this.child});

  /// False for a row with nothing behind it.
  final bool fills;
  final Widget child;

  @override
  State<_RowHover> createState() => _RowHoverState();
}

class _RowHoverState extends State<_RowHover> {
  bool _isPointedAt = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _isPointedAt = true),
    onExit: (_) => setState(() => _isPointedAt = false),
    child: ColoredBox(
      color: _isPointedAt && widget.fills
          ? Theme.of(context).hoverColor
          : Colors.transparent,
      child: widget.child,
    ),
  );
}

/// *Cancel alarm*, in sight at rest: nothing else on the row says that there is
/// a menu (A4).
class _CancelButton extends StatelessWidget {
  const _CancelButton({required this.eventId, required this.onPressed});

  final String eventId;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AutomationId(
    identifier: SemanticsIds.alertsCancel(eventId),
    child: IconButton(
      icon: const Icon(Icons.alarm_off_rounded),
      iconSize: RowMetrics.glyphSize,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      tooltip: AppLocalizations.of(context)!.alertsCancelAlarm,
      onPressed: onPressed,
    ),
  );
}

/// Alarm or reminder, before the second line.
class _KindMark extends StatelessWidget {
  const _KindMark({
    required this.kind,
    required this.l10n,
    required this.color,
  });

  final AlertMode kind;
  final AppLocalizations l10n;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (kind) {
      AlertMode.ring => (Icons.alarm_rounded, l10n.eventAlertModeRing),
      AlertMode.notify => (
        Icons.notifications_active_rounded,
        l10n.eventAlertModeNotify,
      ),
    };
    return Icon(
      icon,
      size: RowMetrics.alertKindGlyph,
      color: color,
      semanticLabel: label,
    );
  }
}

/// The event's glyph, and on a partner's event the look the settings give one:
/// a ring around it, or the partner's face in its place.
class _EventMark extends StatelessWidget {
  const _EventMark({required this.event, required this.look});

  final CalendarEvent event;
  final PartnerLook look;

  @override
  Widget build(BuildContext context) {
    final icon = CalendarCategories.iconFor(event);
    final tint = EventSummaryProvider.colorFor(
      event,
      CalendarCategories.resolve(event.categoryId),
    );
    if (event.fromPartner && look.avatar) {
      return ExcludeSemantics(
        child: UserAvatar(
          user: look.partner ?? const AppUser(uid: ''),
          radius: RowMetrics.alertGlyphSlot / 2,
        ),
      );
    }
    if (event.fromPartner && look.outlined) {
      final ink = MarkerContrast.atLeast(
        tint,
        Theme.of(context).colorScheme.rowGroup,
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: ink, width: FormMetrics.shareOutlineWidth),
        ),
        child: SizedBox.square(
          dimension: RowMetrics.alertGlyphSlot,
          child: Icon(icon, size: RowMetrics.alertRingIconSize, color: ink),
        ),
      );
    }
    return Icon(icon, size: RowMetrics.glyphSize, color: tint);
  }
}

/// The switch of a row, a target and a node of its own.
class _RowSwitch extends StatelessWidget {
  const _RowSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.identifier,
  });

  final String label;

  /// What an inherited alert's switch stands for: the event's opt-out.
  final String? hint;
  final String? identifier;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      container: true,
      label: label,
      hint: hint,
      identifier: identifier,
      // Between the switch and the row's [FocusRing], which draws for what has
      // the keys directly under it.
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child: FormSwitch(value: value, onChanged: onChanged),
      ),
    ),
  );
}
