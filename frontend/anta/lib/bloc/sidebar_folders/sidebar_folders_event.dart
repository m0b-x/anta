import 'package:equatable/equatable.dart';

sealed class SidebarFoldersEvent extends Equatable {
  const SidebarFoldersEvent();

  @override
  List<Object?> get props => [];
}

/// Reads the folders and the counts now: as the sidebar is first there, and
/// after an import, which every list reads anew for.
final class LoadSidebarFolders extends SidebarFoldersEvent {
  const LoadSidebarFolders();
}

/// The folder whose section is selected; null while the section is none.
final class SelectSidebarFolder extends SidebarFoldersEvent {
  const SelectSidebarFolder(this.folderId);

  final String? folderId;

  @override
  List<Object?> get props => [folderId];
}

/// Folds or unfolds a folder by hand. Says which of the two, so that one
/// asked for twice is done once.
final class FoldSidebarFolder extends SidebarFoldersEvent {
  const FoldSidebarFolder(this.folderId, {required this.isUnfolded});

  final String folderId;
  final bool isUnfolded;

  @override
  List<Object?> get props => [folderId, isUnfolded];
}
