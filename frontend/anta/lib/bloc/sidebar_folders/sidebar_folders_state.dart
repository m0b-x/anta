import 'package:equatable/equatable.dart';

/// A folder as the sidebar lists it.
final class SidebarFolder extends Equatable {
  const SidebarFolder({
    required this.id,
    required this.name,
    required this.noteCount,
    this.fromPartner = false,
    this.subfolders = const [],
  });

  final String id;
  final String name;

  /// The notes in it and in every folder below it, as its row in a list says.
  final int noteCount;
  final bool fromPartner;

  /// By name; of a folder on the sidebar's last level always empty, whatever
  /// it holds.
  final List<SidebarFolder> subfolders;

  @override
  List<Object?> get props => [id, name, noteCount, fromPartner, subfolders];
}

sealed class SidebarFoldersState extends Equatable {
  const SidebarFoldersState();

  @override
  List<Object?> get props => [];
}

/// Nothing was read yet, or the first read failed.
final class SidebarFoldersInitial extends SidebarFoldersState {
  const SidebarFoldersInitial();
}

final class SidebarFoldersLoaded extends SidebarFoldersState {
  const SidebarFoldersLoaded({
    required this.own,
    required this.partners,
    required this.allNotesCount,
    required this.unfolded,
  });

  /// The person's own top folders, by name.
  final List<SidebarFolder> own;

  /// The top folders the partner shares, by name.
  final List<SidebarFolder> partners;

  final int allNotesCount;

  /// The ids of the folders whose subfolders are listed under them.
  final Set<String> unfolded;

  /// The id of the top folder that has the one of [id] under it, unfolded or
  /// not; null for a top one, and for one the sidebar does not list.
  String? topOver(String? id) => own
      .followedBy(partners)
      .where((top) => top.subfolders.any((folder) => folder.id == id))
      .firstOrNull
      ?.id;

  /// Whether the folder of [id] has a row now: a top one, or one in a folder
  /// that is unfolded.
  bool hasRow(String id) =>
      own.followedBy(partners).any((top) => top.id == id) ||
      unfolded.contains(topOver(id));

  SidebarFoldersLoaded withUnfolded(Set<String> unfolded) =>
      SidebarFoldersLoaded(
        own: own,
        partners: partners,
        allNotesCount: allNotesCount,
        unfolded: unfolded,
      );

  @override
  List<Object?> get props => [own, partners, allNotesCount, unfolded];
}
