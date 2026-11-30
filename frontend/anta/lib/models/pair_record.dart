import 'package:equatable/equatable.dart';

import '../utils/google_photo_url.dart';
import 'app_user.dart';

/// A member's public identity inside a pair. `members` carries uids only, so
/// this is what lets the UI name the partner rather than showing a raw uid.
class PairProfile extends Equatable {
  final String uid;
  final String? displayName;
  final String? photoUrl;

  const PairProfile({required this.uid, this.displayName, this.photoUrl});

  /// [user] as a pair shows them. The photo is kept only when the rules
  /// would take it ([googlePhotoUrl]): the pair's document can hold no
  /// other, so a profile built with one would differ from what is stored
  /// and be written again at every reconcile.
  factory PairProfile.fromUser(AppUser user) => PairProfile(
    uid: user.uid,
    displayName: user.displayName ?? user.email,
    photoUrl: googlePhotoUrl(user.photoUrl),
  );

  /// The partner as an [AppUser] so the Sharing row can reuse `UserAvatar`.
  AppUser toUser() =>
      AppUser(uid: uid, displayName: displayName, photoUrl: photoUrl);

  @override
  List<Object?> get props => [uid, displayName, photoUrl];
}

/// One device's push address in a pair's document, `push.<uid>.<deviceId>`
/// (`docs/cloud-shared-freshness.md` §7): what the relay wakes when the
/// other member's phone pokes it.
class PairPushDevice extends Equatable {
  /// The address itself — a Firebase Installation ID for [kindFid].
  final String id;

  /// Which kind of address [id] is, so the relay knows how to send to it.
  final String kind;

  /// When its device last wrote it: the relay skips one sixty days old, and
  /// the owner's next device drops it.
  final DateTime at;

  const PairPushDevice({
    required this.id,
    required this.kind,
    required this.at,
  });

  static const String kindFid = 'fid';
  static const String kindToken = 'token';

  @override
  List<Object?> get props => [id, kind, at];
}

/// A link between two accounts. Never reused: unpairing flips [isActive] to
/// false and leaves [members] intact, so the partner keeps read access and
/// can still find out who ended it. Only a member deleting their account
/// removes the document, once it is ended (cloud-multi-user-roadmap §6.1 g).
class PairRecord extends Equatable {
  final String pairId;
  final List<String> members;
  final bool isActive;

  /// Server-assigned. The tie-break when a uid ends up in two active pairs —
  /// earliest wins, which both devices can compute independently.
  final DateTime createdAt;

  final String? endedBy;
  final DateTime? endedAt;
  final Map<String, PairProfile> profiles;

  /// Each member's devices by device id, as far as they read: an older
  /// document, or a malformed entry, reads as none.
  final Map<String, Map<String, PairPushDevice>> push;

  const PairRecord({
    required this.pairId,
    required this.members,
    required this.isActive,
    required this.createdAt,
    this.endedBy,
    this.endedAt,
    this.profiles = const {},
    this.push = const {},
  });

  /// The devices [uid] has registered in this pair.
  Map<String, PairPushDevice> devicesOf(String uid) => push[uid] ?? const {};

  String? partnerUidOf(String uid) {
    for (final member in members) {
      if (member != uid) return member;
    }
    return null;
  }

  PairProfile? partnerProfileOf(String uid) {
    final partner = partnerUidOf(uid);
    return partner == null ? null : profiles[partner];
  }

  bool contains(String uid) => members.contains(uid);

  @override
  List<Object?> get props => [
    pairId,
    members,
    isActive,
    createdAt,
    endedBy,
    endedAt,
    profiles,
    push,
  ];
}

/// A pending invite. [pairId] is null until the other side redeems it — that
/// write-back is how the creator, who never sees the redeemer's device, learns
/// which pair it now belongs to.
class InviteRecord extends Equatable {
  final String code;
  final String creatorUid;
  final DateTime expiresAt;
  final String? pairId;
  final String? redeemedBy;

  const InviteRecord({
    required this.code,
    required this.creatorUid,
    required this.expiresAt,
    this.pairId,
    this.redeemedBy,
  });

  bool get isRedeemed => pairId != null && pairId!.isNotEmpty;

  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);

  @override
  List<Object?> get props => [code, creatorUid, expiresAt, pairId, redeemedBy];
}
