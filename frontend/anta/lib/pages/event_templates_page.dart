import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_templates.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/event_template.dart';
import '../services/event_template_service.dart';
import '../utils/custom_snackbar.dart';
import '../utils/event_template_summary.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/content_rows.dart';
import '../widgets/cut_text_tooltip.dart';
import '../widgets/event_avatar.dart';
import '../widgets/event_template_editor_sheet.dart';
import '../widgets/form_rows.dart' show FormTrailingButton;
import '../widgets/unified_app_bars.dart';

/// Management page for event templates. Mirrors [CalendarCategoriesPage]:
/// mutations go directly through [EventTemplateService] (the same
/// service-direct pattern the category and holiday pages use), and the
/// in-memory [CalendarTemplates] cache is republished by the service, so the
/// calendar's quick-add reflects changes as soon as the user returns to it.
class EventTemplatesPage extends StatefulWidget {
  const EventTemplatesPage({super.key});

  @override
  State<EventTemplatesPage> createState() => _EventTemplatesPageState();
}

class _EventTemplatesPageState extends State<EventTemplatesPage> {
  EventTemplateService? _service;
  List<EventTemplate> _templates = const [];
  bool _isLoading = true;

  /// The templates re-read beneath the page, by a pull or a restore. On the Mac
  /// alone, where the page stands open beside other work (§8 of
  /// `docs/macos-counters-charts-spec.md`).
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final service = await EventTemplateService.getInstance();
    if (!mounted) return;
    if (MacLayout.active) {
      _changes = service.changes.listen((_) => unawaited(_reresolve()));
    }
    setState(() {
      _service = service;
      _templates = service.templates;
      _isLoading = false;
    });
  }

  /// The singleton as it is now: after a database switch the instance this
  /// page loaded through answers for the closed database.
  Future<void> _reresolve() async {
    final service = await EventTemplateService.getInstance();
    if (!mounted) return;
    setState(() {
      _service = service;
      _templates = service.templates;
    });
  }

  void _refresh() {
    final service = _service;
    if (service == null) return;
    setState(() => _templates = service.templates);
  }

  Future<void> _create() async {
    final created = await EventTemplateEditorSheet.show(context);
    if (created == null || !mounted) return;
    _refresh();
  }

  Future<void> _edit(EventTemplate template) async {
    final updated = await EventTemplateEditorSheet.show(
      context,
      initial: template,
    );
    if (updated == null || !mounted) return;
    _refresh();
  }

  Future<void> _delete(EventTemplate template) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.deleteTemplate,
      content: l10n.deleteTemplateConfirm(template.name),
      confirmText: l10n.delete,
      icon: Icons.delete_rounded,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await _service?.deleteTemplate(template.id);
    if (!mounted) return;
    _refresh();
    CustomSnackbar.showSuccess(context, l10n.templateDeleted);
  }

  EventTemplate? _held(String id) =>
      _templates.where((template) => template.id == id).firstOrNull;

  /// A row's right-click. The template is found again by its [id] as an entry
  /// is chosen: a pull can change it or take it away under the open menu.
  void _openMenu(String id, Offset at) {
    final l10n = AppLocalizations.of(context)!;
    unawaited(
      showRowActionMenu(
        context,
        at: at,
        isThere: () => _held(id) != null,
        actions: [
          RowAction(
            icon: Icons.edit_rounded,
            label: l10n.edit,
            identifier: SemanticsIds.templateMenuEdit,
            onSelected: () => unawaited(_edit(_held(id)!)),
          ),
          RowAction(
            icon: Icons.delete_outline_rounded,
            label: l10n.delete,
            identifier: SemanticsIds.templateMenuDelete,
            isDestructive: true,
            onSelected: () => unawaited(_delete(_held(id)!)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      MacLayout.active ? _buildMac(context) : _buildPhone(context);

  Widget _buildMac(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.eventTemplates,
        actions: [
          AutomationId(
            identifier: SemanticsIds.templatesCreate,
            child: IconButton(
              icon: const Icon(Icons.add_rounded),
              tooltip: l10n.createTemplate,
              onPressed: _isLoading ? null : _create,
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _templates.isEmpty
          ? ColumnEmptyState(
              icon: Icons.bookmark_border_rounded,
              text: l10n.noEventTemplates,
              hint: l10n.noEventTemplatesDesc,
            )
          : ListView.builder(
              // The last row has the group's gap under it.
              padding: const EdgeInsets.only(top: FormMetrics.bodyTop),
              itemCount: _templates.length,
              itemBuilder: (context, index) {
                final template = _templates[index];
                return _MacTemplateRow(
                  key: ValueKey(template.id),
                  template: template,
                  index: index,
                  count: _templates.length,
                  onTap: () => _edit(template),
                  onDelete: () => _delete(template),
                  onMenu: (at) => _openMenu(template.id, at),
                );
              },
            ),
    );
  }

  Widget _buildPhone(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(title: l10n.eventTemplates),
      floatingActionButton: AutomationId(
        identifier: SemanticsIds.templatesCreate,
        child: FloatingActionButton.extended(
          onPressed: _create,
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.createTemplate),
        ),
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _templates.isEmpty
            ? _EmptyState(
                title: l10n.noEventTemplates,
                body: l10n.noEventTemplatesDesc,
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                itemCount: _templates.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  final template = _templates[index];
                  final color = CalendarTemplates.colorFor(template);
                  return Card(
                    margin: EdgeInsets.zero,
                    elevation: 0,
                    color: theme.colorScheme.surfaceContainer,
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.18),
                        foregroundColor: color,
                        child: Icon(CalendarTemplates.iconFor(template)),
                      ),
                      title: Text(
                        template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        templateSummary(template, l10n, l10n.localeName),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: false,
                      trailing: AutomationId(
                        identifier: SemanticsIds.templateDelete(index),
                        child: IconButton(
                          tooltip: l10n.deleteTemplate,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: theme.colorScheme.error,
                          ),
                          onPressed: () => _delete(template),
                        ),
                      ),
                      onTap: () => _edit(template),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// A template on the Mac: one of the cards inside Settings, with the avatar its
/// event will have. No handle, for templates have no order of their own (R of
/// `docs/macos-counters-charts-spec.md`).
class _MacTemplateRow extends StatelessWidget {
  const _MacTemplateRow({
    super.key,
    required this.template,
    required this.index,
    required this.count,
    required this.onTap,
    required this.onDelete,
    required this.onMenu,
  });

  final EventTemplate template;
  final int index;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final summary = templateSummary(template, l10n, l10n.localeName);

    Widget line(String text, TextStyle style) => CutTextTooltip(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );

    return ContentRowShell(
      position: switch (index) {
        _ when count == 1 => RowGroupPosition.single,
        0 => RowGroupPosition.first,
        _ when index == count - 1 => RowGroupPosition.last,
        _ => RowGroupPosition.middle,
      },
      dividerIndent: RowMetrics.avatarTextInset,
      onSecondaryClick: onMenu,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              identifier: SemanticsIds.templateRow(template.id),
              button: true,
              excludeSemantics: true,
              label: [template.name, summary].join('\n'),
              onTap: onTap,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: RowMetrics.twoLineMinHeight,
                  ),
                  child: Padding(
                    padding: RowMetrics.twoLinePadding,
                    child: Row(
                      children: [
                        EventAvatar(
                          icon: CalendarTemplates.iconFor(template),
                          color: CalendarTemplates.colorFor(template),
                        ),
                        SizedBox(width: RowMetrics.gap),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              line(
                                template.name,
                                TextStyle(
                                  fontSize: RowMetrics.titleFontSize,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: RowMetrics.lineGap),
                              line(
                                summary,
                                TextStyle(
                                  fontSize: RowMetrics.secondLineFontSize,
                                  color: colorScheme.onSurfaceVariant,
                                ),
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
          FormTrailingButton(
            icon: Icons.delete_outline_rounded,
            tooltip: l10n.deleteTemplate,
            color: colorScheme.error,
            identifier: SemanticsIds.templateDelete(index),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String body;

  const _EmptyState({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bookmark_border_rounded,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
