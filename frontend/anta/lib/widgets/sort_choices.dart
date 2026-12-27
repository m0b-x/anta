import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../services/app_commands.dart';
import '../services/folder_storage_service.dart';
import '../services/note_storage_service.dart';

/// One order a list can be put in, as every surface that offers it says it: the
/// browser's sheet and the Mac's menu bar.
typedef SortChoice<T> = ({
  T order,
  String title,
  IconData icon,
  String identifier,
  bool isInUse,
});

/// The orders of a folder's folders, with the one that is [inUse] marked.
///
/// The one made by hand is among them where [hasCustom] says so, the last: in
/// the Mac's list a row can be dragged into place in that order alone, where a
/// phone's first drag begins it.
List<SortChoice<FoldersSortOrder>> folderSortChoices(
  AppLocalizations l10n, {
  required FoldersSortOrder inUse,
  required bool hasCustom,
}) => [
  for (final (order, title, icon, identifier) in [
    (
      FoldersSortOrder.nameAsc,
      '${l10n.sortByName} (A-Z)',
      Icons.sort_by_alpha,
      SemanticsIds.browserSortFolderNameAsc,
    ),
    (
      FoldersSortOrder.nameDesc,
      '${l10n.sortByName} (Z-A)',
      Icons.sort_by_alpha,
      SemanticsIds.browserSortFolderNameDesc,
    ),
    (
      FoldersSortOrder.createdDesc,
      '${l10n.sortByCreated} (${l10n.descending})',
      Icons.calendar_today,
      SemanticsIds.browserSortFolderCreatedDesc,
    ),
    (
      FoldersSortOrder.createdAsc,
      '${l10n.sortByCreated} (${l10n.ascending})',
      Icons.calendar_today,
      SemanticsIds.browserSortFolderCreatedAsc,
    ),
    (
      FoldersSortOrder.labelAsc,
      l10n.sortByLabel,
      Icons.label_outline,
      SemanticsIds.browserSortFolderLabel,
    ),
    if (hasCustom)
      (
        FoldersSortOrder.positionAsc,
        l10n.sortByCustom,
        Icons.drag_handle,
        SemanticsIds.browserSortFolderCustom,
      ),
  ])
    (
      order: order,
      title: title,
      icon: icon,
      identifier: identifier,
      isInUse: order.isCustom ? inUse.isCustom : order == inUse,
    ),
];

/// The orders of a folder's notes, as [folderSortChoices].
List<SortChoice<NotesSortOrder>> noteSortChoices(
  AppLocalizations l10n, {
  required NotesSortOrder inUse,
  required bool hasCustom,
}) => [
  for (final (order, title, icon, identifier) in [
    (
      NotesSortOrder.titleAsc,
      '${l10n.sortByTitle} (A-Z)',
      Icons.sort_by_alpha,
      SemanticsIds.browserSortNoteTitleAsc,
    ),
    (
      NotesSortOrder.titleDesc,
      '${l10n.sortByTitle} (Z-A)',
      Icons.sort_by_alpha,
      SemanticsIds.browserSortNoteTitleDesc,
    ),
    (
      NotesSortOrder.updatedDesc,
      '${l10n.sortByUpdated} (${l10n.descending})',
      Icons.update,
      SemanticsIds.browserSortNoteUpdatedDesc,
    ),
    (
      NotesSortOrder.updatedAsc,
      '${l10n.sortByUpdated} (${l10n.ascending})',
      Icons.update,
      SemanticsIds.browserSortNoteUpdatedAsc,
    ),
    (
      NotesSortOrder.createdDesc,
      '${l10n.sortByCreated} (${l10n.descending})',
      Icons.calendar_today,
      SemanticsIds.browserSortNoteCreatedDesc,
    ),
    (
      NotesSortOrder.createdAsc,
      '${l10n.sortByCreated} (${l10n.ascending})',
      Icons.calendar_today,
      SemanticsIds.browserSortNoteCreatedAsc,
    ),
    (
      NotesSortOrder.labelAsc,
      l10n.sortByLabel,
      Icons.label_outline,
      SemanticsIds.browserSortNoteLabel,
    ),
    if (hasCustom)
      (
        NotesSortOrder.positionAsc,
        l10n.sortByCustom,
        Icons.drag_handle,
        SemanticsIds.browserSortNoteCustom,
      ),
  ])
    (
      order: order,
      title: title,
      icon: icon,
      identifier: identifier,
      isInUse: order.isCustom ? inUse.isCustom : order == inUse,
    ),
];

/// The submenu of the Mac's menu bar that lists [choices], as they are when it
/// is read, and puts the list in the one chosen by [sort].
AppCommandBinding sortSubmenu<T>(
  ValueGetter<List<SortChoice<T>>> choices, {
  required ValueChanged<T> sort,
}) => AppCommandBinding.submenu(
  children: () => [
    for (final choice in choices())
      (label: choice.title, invoke: () => sort(choice.order)),
  ],
  checkedChild: () {
    final at = choices().indexWhere((choice) => choice.isInUse);
    return at < 0 ? null : at;
  },
);
