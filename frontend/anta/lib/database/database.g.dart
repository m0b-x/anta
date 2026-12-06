// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $FoldersTable extends Folders with TableInfo<$FoldersTable, Folder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 255,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<int> label = GeneratedColumn<int>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteSortOrderMeta = const VerificationMeta(
    'noteSortOrder',
  );
  @override
  late final GeneratedColumn<String> noteSortOrder = GeneratedColumn<String>(
    'note_sort_order',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subfolderSortOrderMeta =
      const VerificationMeta('subfolderSortOrder');
  @override
  late final GeneratedColumn<String> subfolderSortOrder =
      GeneratedColumn<String>(
        'subfolder_sort_order',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedPairMeta = const VerificationMeta(
    'sharedPair',
  );
  @override
  late final GeneratedColumn<String> sharedPair = GeneratedColumn<String>(
    'shared_pair',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedStampMeta = const VerificationMeta(
    'sharedStamp',
  );
  @override
  late final GeneratedColumn<String> sharedStamp = GeneratedColumn<String>(
    'shared_stamp',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    parentId,
    position,
    label,
    createdAt,
    updatedAt,
    noteSortOrder,
    subfolderSortOrder,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    sharedPair,
    sharedStamp,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<Folder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('note_sort_order')) {
      context.handle(
        _noteSortOrderMeta,
        noteSortOrder.isAcceptableOrUnknown(
          data['note_sort_order']!,
          _noteSortOrderMeta,
        ),
      );
    }
    if (data.containsKey('subfolder_sort_order')) {
      context.handle(
        _subfolderSortOrderMeta,
        subfolderSortOrder.isAcceptableOrUnknown(
          data['subfolder_sort_order']!,
          _subfolderSortOrderMeta,
        ),
      );
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('shared_pair')) {
      context.handle(
        _sharedPairMeta,
        sharedPair.isAcceptableOrUnknown(data['shared_pair']!, _sharedPairMeta),
      );
    }
    if (data.containsKey('shared_stamp')) {
      context.handle(
        _sharedStampMeta,
        sharedStamp.isAcceptableOrUnknown(
          data['shared_stamp']!,
          _sharedStampMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Folder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Folder(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}label'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      noteSortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_sort_order'],
      ),
      subfolderSortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subfolder_sort_order'],
      ),
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      sharedPair: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_pair'],
      ),
      sharedStamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_stamp'],
      ),
    );
  }

  @override
  $FoldersTable createAlias(String alias) {
    return $FoldersTable(attachedDatabase, alias);
  }
}

class Folder extends DataClass implements Insertable<Folder> {
  final String id;
  final String name;
  final String? parentId;
  final int position;
  final int label;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? noteSortOrder;
  final String? subfolderSortOrder;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;

  /// The pair this folder is shared into (**v52**,
  /// `docs/cloud-sharing-foundations.md` §3); NULL for a folder that carries
  /// no mark of its own. A marked folder shares its whole subtree — the
  /// folders and notes under it carry nothing and are shared as the nearest
  /// marked folder above them is.
  final String? sharedPair;

  /// The stamp of the write that last set or cleared [sharedPair] (**v53**);
  /// NULL while the mark was never touched. The mark is a register of its
  /// own beside the row: a merge keeps the mark with the newer stamp here
  /// whichever side's row wins, so a rename made on a device that had not
  /// yet heard of a share being ended cannot bring the share back.
  final String? sharedStamp;
  const Folder({
    required this.id,
    required this.name,
    this.parentId,
    required this.position,
    required this.label,
    required this.createdAt,
    required this.updatedAt,
    this.noteSortOrder,
    this.subfolderSortOrder,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
    this.sharedPair,
    this.sharedStamp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['position'] = Variable<int>(position);
    map['label'] = Variable<int>(label);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || noteSortOrder != null) {
      map['note_sort_order'] = Variable<String>(noteSortOrder);
    }
    if (!nullToAbsent || subfolderSortOrder != null) {
      map['subfolder_sort_order'] = Variable<String>(subfolderSortOrder);
    }
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    if (!nullToAbsent || sharedPair != null) {
      map['shared_pair'] = Variable<String>(sharedPair);
    }
    if (!nullToAbsent || sharedStamp != null) {
      map['shared_stamp'] = Variable<String>(sharedStamp);
    }
    return map;
  }

  FoldersCompanion toCompanion(bool nullToAbsent) {
    return FoldersCompanion(
      id: Value(id),
      name: Value(name),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      position: Value(position),
      label: Value(label),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      noteSortOrder: noteSortOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(noteSortOrder),
      subfolderSortOrder: subfolderSortOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(subfolderSortOrder),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      sharedPair: sharedPair == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedPair),
      sharedStamp: sharedStamp == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedStamp),
    );
  }

  factory Folder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Folder(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      position: serializer.fromJson<int>(json['position']),
      label: serializer.fromJson<int>(json['label']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      noteSortOrder: serializer.fromJson<String?>(json['noteSortOrder']),
      subfolderSortOrder: serializer.fromJson<String?>(
        json['subfolderSortOrder'],
      ),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      sharedPair: serializer.fromJson<String?>(json['sharedPair']),
      sharedStamp: serializer.fromJson<String?>(json['sharedStamp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'parentId': serializer.toJson<String?>(parentId),
      'position': serializer.toJson<int>(position),
      'label': serializer.toJson<int>(label),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'noteSortOrder': serializer.toJson<String?>(noteSortOrder),
      'subfolderSortOrder': serializer.toJson<String?>(subfolderSortOrder),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
      'sharedPair': serializer.toJson<String?>(sharedPair),
      'sharedStamp': serializer.toJson<String?>(sharedStamp),
    };
  }

  Folder copyWith({
    String? id,
    String? name,
    Value<String?> parentId = const Value.absent(),
    int? position,
    int? label,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<String?> noteSortOrder = const Value.absent(),
    Value<String?> subfolderSortOrder = const Value.absent(),
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
    Value<String?> sharedPair = const Value.absent(),
    Value<String?> sharedStamp = const Value.absent(),
  }) => Folder(
    id: id ?? this.id,
    name: name ?? this.name,
    parentId: parentId.present ? parentId.value : this.parentId,
    position: position ?? this.position,
    label: label ?? this.label,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    noteSortOrder: noteSortOrder.present
        ? noteSortOrder.value
        : this.noteSortOrder,
    subfolderSortOrder: subfolderSortOrder.present
        ? subfolderSortOrder.value
        : this.subfolderSortOrder,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    sharedPair: sharedPair.present ? sharedPair.value : this.sharedPair,
    sharedStamp: sharedStamp.present ? sharedStamp.value : this.sharedStamp,
  );
  Folder copyWithCompanion(FoldersCompanion data) {
    return Folder(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      position: data.position.present ? data.position.value : this.position,
      label: data.label.present ? data.label.value : this.label,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      noteSortOrder: data.noteSortOrder.present
          ? data.noteSortOrder.value
          : this.noteSortOrder,
      subfolderSortOrder: data.subfolderSortOrder.present
          ? data.subfolderSortOrder.value
          : this.subfolderSortOrder,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      sharedPair: data.sharedPair.present
          ? data.sharedPair.value
          : this.sharedPair,
      sharedStamp: data.sharedStamp.present
          ? data.sharedStamp.value
          : this.sharedStamp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Folder(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('position: $position, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('noteSortOrder: $noteSortOrder, ')
          ..write('subfolderSortOrder: $subfolderSortOrder, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('sharedPair: $sharedPair, ')
          ..write('sharedStamp: $sharedStamp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    parentId,
    position,
    label,
    createdAt,
    updatedAt,
    noteSortOrder,
    subfolderSortOrder,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    sharedPair,
    sharedStamp,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Folder &&
          other.id == this.id &&
          other.name == this.name &&
          other.parentId == this.parentId &&
          other.position == this.position &&
          other.label == this.label &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.noteSortOrder == this.noteSortOrder &&
          other.subfolderSortOrder == this.subfolderSortOrder &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId &&
          other.sharedPair == this.sharedPair &&
          other.sharedStamp == this.sharedStamp);
}

class FoldersCompanion extends UpdateCompanion<Folder> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> parentId;
  final Value<int> position;
  final Value<int> label;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String?> noteSortOrder;
  final Value<String?> subfolderSortOrder;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<String?> sharedPair;
  final Value<String?> sharedStamp;
  final Value<int> rowid;
  const FoldersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.parentId = const Value.absent(),
    this.position = const Value.absent(),
    this.label = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.noteSortOrder = const Value.absent(),
    this.subfolderSortOrder = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sharedPair = const Value.absent(),
    this.sharedStamp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FoldersCompanion.insert({
    required String id,
    required String name,
    this.parentId = const Value.absent(),
    this.position = const Value.absent(),
    this.label = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.noteSortOrder = const Value.absent(),
    this.subfolderSortOrder = const Value.absent(),
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sharedPair = const Value.absent(),
    this.sharedStamp = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<Folder> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? parentId,
    Expression<int>? position,
    Expression<int>? label,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? noteSortOrder,
    Expression<String>? subfolderSortOrder,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<String>? sharedPair,
    Expression<String>? sharedStamp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (parentId != null) 'parent_id': parentId,
      if (position != null) 'position': position,
      if (label != null) 'label': label,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (noteSortOrder != null) 'note_sort_order': noteSortOrder,
      if (subfolderSortOrder != null)
        'subfolder_sort_order': subfolderSortOrder,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (sharedPair != null) 'shared_pair': sharedPair,
      if (sharedStamp != null) 'shared_stamp': sharedStamp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FoldersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? parentId,
    Value<int>? position,
    Value<int>? label,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String?>? noteSortOrder,
    Value<String?>? subfolderSortOrder,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<String?>? sharedPair,
    Value<String?>? sharedStamp,
    Value<int>? rowid,
  }) {
    return FoldersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      position: position ?? this.position,
      label: label ?? this.label,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      noteSortOrder: noteSortOrder ?? this.noteSortOrder,
      subfolderSortOrder: subfolderSortOrder ?? this.subfolderSortOrder,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      sharedPair: sharedPair ?? this.sharedPair,
      sharedStamp: sharedStamp ?? this.sharedStamp,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (label.present) {
      map['label'] = Variable<int>(label.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (noteSortOrder.present) {
      map['note_sort_order'] = Variable<String>(noteSortOrder.value);
    }
    if (subfolderSortOrder.present) {
      map['subfolder_sort_order'] = Variable<String>(subfolderSortOrder.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (sharedPair.present) {
      map['shared_pair'] = Variable<String>(sharedPair.value);
    }
    if (sharedStamp.present) {
      map['shared_stamp'] = Variable<String>(sharedStamp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FoldersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('position: $position, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('noteSortOrder: $noteSortOrder, ')
          ..write('subfolderSortOrder: $subfolderSortOrder, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('sharedPair: $sharedPair, ')
          ..write('sharedStamp: $sharedStamp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotesTable extends Notes with TableInfo<$NotesTable, Note> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 500,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _previewMeta = const VerificationMeta(
    'preview',
  );
  @override
  late final GeneratedColumn<String> preview = GeneratedColumn<String>(
    'preview',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _contentLengthMeta = const VerificationMeta(
    'contentLength',
  );
  @override
  late final GeneratedColumn<int> contentLength = GeneratedColumn<int>(
    'content_length',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _chunkCountMeta = const VerificationMeta(
    'chunkCount',
  );
  @override
  late final GeneratedColumn<int> chunkCount = GeneratedColumn<int>(
    'chunk_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isCompressedMeta = const VerificationMeta(
    'isCompressed',
  );
  @override
  late final GeneratedColumn<bool> isCompressed = GeneratedColumn<bool>(
    'is_compressed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_compressed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<int> label = GeneratedColumn<int>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    folderId,
    title,
    preview,
    contentLength,
    chunkCount,
    isCompressed,
    position,
    label,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Note> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('preview')) {
      context.handle(
        _previewMeta,
        preview.isAcceptableOrUnknown(data['preview']!, _previewMeta),
      );
    }
    if (data.containsKey('content_length')) {
      context.handle(
        _contentLengthMeta,
        contentLength.isAcceptableOrUnknown(
          data['content_length']!,
          _contentLengthMeta,
        ),
      );
    }
    if (data.containsKey('chunk_count')) {
      context.handle(
        _chunkCountMeta,
        chunkCount.isAcceptableOrUnknown(data['chunk_count']!, _chunkCountMeta),
      );
    }
    if (data.containsKey('is_compressed')) {
      context.handle(
        _isCompressedMeta,
        isCompressed.isAcceptableOrUnknown(
          data['is_compressed']!,
          _isCompressedMeta,
        ),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Note map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Note(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      preview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}preview'],
      )!,
      contentLength: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}content_length'],
      )!,
      chunkCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chunk_count'],
      )!,
      isCompressed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_compressed'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}label'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class Note extends DataClass implements Insertable<Note> {
  final String id;
  final String folderId;
  final String title;
  final String preview;
  final int contentLength;
  final int chunkCount;
  final bool isCompressed;
  final int position;
  final int label;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const Note({
    required this.id,
    required this.folderId,
    required this.title,
    required this.preview,
    required this.contentLength,
    required this.chunkCount,
    required this.isCompressed,
    required this.position,
    required this.label,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['folder_id'] = Variable<String>(folderId);
    map['title'] = Variable<String>(title);
    map['preview'] = Variable<String>(preview);
    map['content_length'] = Variable<int>(contentLength);
    map['chunk_count'] = Variable<int>(chunkCount);
    map['is_compressed'] = Variable<bool>(isCompressed);
    map['position'] = Variable<int>(position);
    map['label'] = Variable<int>(label);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      folderId: Value(folderId),
      title: Value(title),
      preview: Value(preview),
      contentLength: Value(contentLength),
      chunkCount: Value(chunkCount),
      isCompressed: Value(isCompressed),
      position: Value(position),
      label: Value(label),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory Note.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Note(
      id: serializer.fromJson<String>(json['id']),
      folderId: serializer.fromJson<String>(json['folderId']),
      title: serializer.fromJson<String>(json['title']),
      preview: serializer.fromJson<String>(json['preview']),
      contentLength: serializer.fromJson<int>(json['contentLength']),
      chunkCount: serializer.fromJson<int>(json['chunkCount']),
      isCompressed: serializer.fromJson<bool>(json['isCompressed']),
      position: serializer.fromJson<int>(json['position']),
      label: serializer.fromJson<int>(json['label']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'folderId': serializer.toJson<String>(folderId),
      'title': serializer.toJson<String>(title),
      'preview': serializer.toJson<String>(preview),
      'contentLength': serializer.toJson<int>(contentLength),
      'chunkCount': serializer.toJson<int>(chunkCount),
      'isCompressed': serializer.toJson<bool>(isCompressed),
      'position': serializer.toJson<int>(position),
      'label': serializer.toJson<int>(label),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  Note copyWith({
    String? id,
    String? folderId,
    String? title,
    String? preview,
    int? contentLength,
    int? chunkCount,
    bool? isCompressed,
    int? position,
    int? label,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => Note(
    id: id ?? this.id,
    folderId: folderId ?? this.folderId,
    title: title ?? this.title,
    preview: preview ?? this.preview,
    contentLength: contentLength ?? this.contentLength,
    chunkCount: chunkCount ?? this.chunkCount,
    isCompressed: isCompressed ?? this.isCompressed,
    position: position ?? this.position,
    label: label ?? this.label,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  Note copyWithCompanion(NotesCompanion data) {
    return Note(
      id: data.id.present ? data.id.value : this.id,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      title: data.title.present ? data.title.value : this.title,
      preview: data.preview.present ? data.preview.value : this.preview,
      contentLength: data.contentLength.present
          ? data.contentLength.value
          : this.contentLength,
      chunkCount: data.chunkCount.present
          ? data.chunkCount.value
          : this.chunkCount,
      isCompressed: data.isCompressed.present
          ? data.isCompressed.value
          : this.isCompressed,
      position: data.position.present ? data.position.value : this.position,
      label: data.label.present ? data.label.value : this.label,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Note(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('title: $title, ')
          ..write('preview: $preview, ')
          ..write('contentLength: $contentLength, ')
          ..write('chunkCount: $chunkCount, ')
          ..write('isCompressed: $isCompressed, ')
          ..write('position: $position, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    folderId,
    title,
    preview,
    contentLength,
    chunkCount,
    isCompressed,
    position,
    label,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Note &&
          other.id == this.id &&
          other.folderId == this.folderId &&
          other.title == this.title &&
          other.preview == this.preview &&
          other.contentLength == this.contentLength &&
          other.chunkCount == this.chunkCount &&
          other.isCompressed == this.isCompressed &&
          other.position == this.position &&
          other.label == this.label &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class NotesCompanion extends UpdateCompanion<Note> {
  final Value<String> id;
  final Value<String> folderId;
  final Value<String> title;
  final Value<String> preview;
  final Value<int> contentLength;
  final Value<int> chunkCount;
  final Value<bool> isCompressed;
  final Value<int> position;
  final Value<int> label;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.folderId = const Value.absent(),
    this.title = const Value.absent(),
    this.preview = const Value.absent(),
    this.contentLength = const Value.absent(),
    this.chunkCount = const Value.absent(),
    this.isCompressed = const Value.absent(),
    this.position = const Value.absent(),
    this.label = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesCompanion.insert({
    required String id,
    required String folderId,
    required String title,
    this.preview = const Value.absent(),
    this.contentLength = const Value.absent(),
    this.chunkCount = const Value.absent(),
    this.isCompressed = const Value.absent(),
    this.position = const Value.absent(),
    this.label = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       folderId = Value(folderId),
       title = Value(title),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<Note> custom({
    Expression<String>? id,
    Expression<String>? folderId,
    Expression<String>? title,
    Expression<String>? preview,
    Expression<int>? contentLength,
    Expression<int>? chunkCount,
    Expression<bool>? isCompressed,
    Expression<int>? position,
    Expression<int>? label,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (folderId != null) 'folder_id': folderId,
      if (title != null) 'title': title,
      if (preview != null) 'preview': preview,
      if (contentLength != null) 'content_length': contentLength,
      if (chunkCount != null) 'chunk_count': chunkCount,
      if (isCompressed != null) 'is_compressed': isCompressed,
      if (position != null) 'position': position,
      if (label != null) 'label': label,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesCompanion copyWith({
    Value<String>? id,
    Value<String>? folderId,
    Value<String>? title,
    Value<String>? preview,
    Value<int>? contentLength,
    Value<int>? chunkCount,
    Value<bool>? isCompressed,
    Value<int>? position,
    Value<int>? label,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return NotesCompanion(
      id: id ?? this.id,
      folderId: folderId ?? this.folderId,
      title: title ?? this.title,
      preview: preview ?? this.preview,
      contentLength: contentLength ?? this.contentLength,
      chunkCount: chunkCount ?? this.chunkCount,
      isCompressed: isCompressed ?? this.isCompressed,
      position: position ?? this.position,
      label: label ?? this.label,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (preview.present) {
      map['preview'] = Variable<String>(preview.value);
    }
    if (contentLength.present) {
      map['content_length'] = Variable<int>(contentLength.value);
    }
    if (chunkCount.present) {
      map['chunk_count'] = Variable<int>(chunkCount.value);
    }
    if (isCompressed.present) {
      map['is_compressed'] = Variable<bool>(isCompressed.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (label.present) {
      map['label'] = Variable<int>(label.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('title: $title, ')
          ..write('preview: $preview, ')
          ..write('contentLength: $contentLength, ')
          ..write('chunkCount: $chunkCount, ')
          ..write('isCompressed: $isCompressed, ')
          ..write('position: $position, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ContentChunksTable extends ContentChunks
    with TableInfo<$ContentChunksTable, ContentChunk> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ContentChunksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<String> noteId = GeneratedColumn<String>(
    'note_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chunkIndexMeta = const VerificationMeta(
    'chunkIndex',
  );
  @override
  late final GeneratedColumn<int> chunkIndex = GeneratedColumn<int>(
    'chunk_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isCompressedMeta = const VerificationMeta(
    'isCompressed',
  );
  @override
  late final GeneratedColumn<bool> isCompressed = GeneratedColumn<bool>(
    'is_compressed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_compressed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentHashMeta = const VerificationMeta(
    'contentHash',
  );
  @override
  late final GeneratedColumn<String> contentHash = GeneratedColumn<String>(
    'content_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    noteId,
    chunkIndex,
    content,
    isCompressed,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    ownerId,
    contentHash,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'content_chunks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ContentChunk> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('note_id')) {
      context.handle(
        _noteIdMeta,
        noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('chunk_index')) {
      context.handle(
        _chunkIndexMeta,
        chunkIndex.isAcceptableOrUnknown(data['chunk_index']!, _chunkIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_chunkIndexMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('is_compressed')) {
      context.handle(
        _isCompressedMeta,
        isCompressed.isAcceptableOrUnknown(
          data['is_compressed']!,
          _isCompressedMeta,
        ),
      );
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('content_hash')) {
      context.handle(
        _contentHashMeta,
        contentHash.isAcceptableOrUnknown(
          data['content_hash']!,
          _contentHashMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ContentChunk map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ContentChunk(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      noteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_id'],
      )!,
      chunkIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chunk_index'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      isCompressed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_compressed'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      contentHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_hash'],
      ),
    );
  }

  @override
  $ContentChunksTable createAlias(String alias) {
    return $ContentChunksTable(attachedDatabase, alias);
  }
}

class ContentChunk extends DataClass implements Insertable<ContentChunk> {
  final String id;
  final String noteId;
  final int chunkIndex;
  final String content;
  final bool isCompressed;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;

  /// The owning account once sync binds one (**v43**); NULL until then. Here
  /// for parity with `notes` only: a chunk is local storage of a note's body.
  final String? ownerId;

  /// The SHA-256 of the chunk's text as `ChunkHasher` defines it (**v46**):
  /// what a save diffs by, so no stored chunk is decompressed to compare.
  /// NULL on a legacy fixed slice, which its note's next body save re-cuts.
  final String? contentHash;
  const ContentChunk({
    required this.id,
    required this.noteId,
    required this.chunkIndex,
    required this.content,
    required this.isCompressed,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.ownerId,
    this.contentHash,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['note_id'] = Variable<String>(noteId);
    map['chunk_index'] = Variable<int>(chunkIndex);
    map['content'] = Variable<String>(content);
    map['is_compressed'] = Variable<bool>(isCompressed);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    if (!nullToAbsent || contentHash != null) {
      map['content_hash'] = Variable<String>(contentHash);
    }
    return map;
  }

  ContentChunksCompanion toCompanion(bool nullToAbsent) {
    return ContentChunksCompanion(
      id: Value(id),
      noteId: Value(noteId),
      chunkIndex: Value(chunkIndex),
      content: Value(content),
      isCompressed: Value(isCompressed),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      contentHash: contentHash == null && nullToAbsent
          ? const Value.absent()
          : Value(contentHash),
    );
  }

  factory ContentChunk.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ContentChunk(
      id: serializer.fromJson<String>(json['id']),
      noteId: serializer.fromJson<String>(json['noteId']),
      chunkIndex: serializer.fromJson<int>(json['chunkIndex']),
      content: serializer.fromJson<String>(json['content']),
      isCompressed: serializer.fromJson<bool>(json['isCompressed']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      contentHash: serializer.fromJson<String?>(json['contentHash']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'noteId': serializer.toJson<String>(noteId),
      'chunkIndex': serializer.toJson<int>(chunkIndex),
      'content': serializer.toJson<String>(content),
      'isCompressed': serializer.toJson<bool>(isCompressed),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'ownerId': serializer.toJson<String?>(ownerId),
      'contentHash': serializer.toJson<String?>(contentHash),
    };
  }

  ContentChunk copyWith({
    String? id,
    String? noteId,
    int? chunkIndex,
    String? content,
    bool? isCompressed,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<String?> ownerId = const Value.absent(),
    Value<String?> contentHash = const Value.absent(),
  }) => ContentChunk(
    id: id ?? this.id,
    noteId: noteId ?? this.noteId,
    chunkIndex: chunkIndex ?? this.chunkIndex,
    content: content ?? this.content,
    isCompressed: isCompressed ?? this.isCompressed,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    contentHash: contentHash.present ? contentHash.value : this.contentHash,
  );
  ContentChunk copyWithCompanion(ContentChunksCompanion data) {
    return ContentChunk(
      id: data.id.present ? data.id.value : this.id,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      chunkIndex: data.chunkIndex.present
          ? data.chunkIndex.value
          : this.chunkIndex,
      content: data.content.present ? data.content.value : this.content,
      isCompressed: data.isCompressed.present
          ? data.isCompressed.value
          : this.isCompressed,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      contentHash: data.contentHash.present
          ? data.contentHash.value
          : this.contentHash,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ContentChunk(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('chunkIndex: $chunkIndex, ')
          ..write('content: $content, ')
          ..write('isCompressed: $isCompressed, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('ownerId: $ownerId, ')
          ..write('contentHash: $contentHash')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    noteId,
    chunkIndex,
    content,
    isCompressed,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    ownerId,
    contentHash,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ContentChunk &&
          other.id == this.id &&
          other.noteId == this.noteId &&
          other.chunkIndex == this.chunkIndex &&
          other.content == this.content &&
          other.isCompressed == this.isCompressed &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.ownerId == this.ownerId &&
          other.contentHash == this.contentHash);
}

class ContentChunksCompanion extends UpdateCompanion<ContentChunk> {
  final Value<String> id;
  final Value<String> noteId;
  final Value<int> chunkIndex;
  final Value<String> content;
  final Value<bool> isCompressed;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<String?> ownerId;
  final Value<String?> contentHash;
  final Value<int> rowid;
  const ContentChunksCompanion({
    this.id = const Value.absent(),
    this.noteId = const Value.absent(),
    this.chunkIndex = const Value.absent(),
    this.content = const Value.absent(),
    this.isCompressed = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ContentChunksCompanion.insert({
    required String id,
    required String noteId,
    required int chunkIndex,
    required String content,
    this.isCompressed = const Value.absent(),
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       noteId = Value(noteId),
       chunkIndex = Value(chunkIndex),
       content = Value(content),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<ContentChunk> custom({
    Expression<String>? id,
    Expression<String>? noteId,
    Expression<int>? chunkIndex,
    Expression<String>? content,
    Expression<bool>? isCompressed,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<String>? ownerId,
    Expression<String>? contentHash,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (noteId != null) 'note_id': noteId,
      if (chunkIndex != null) 'chunk_index': chunkIndex,
      if (content != null) 'content': content,
      if (isCompressed != null) 'is_compressed': isCompressed,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (ownerId != null) 'owner_id': ownerId,
      if (contentHash != null) 'content_hash': contentHash,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ContentChunksCompanion copyWith({
    Value<String>? id,
    Value<String>? noteId,
    Value<int>? chunkIndex,
    Value<String>? content,
    Value<bool>? isCompressed,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<String?>? ownerId,
    Value<String?>? contentHash,
    Value<int>? rowid,
  }) {
    return ContentChunksCompanion(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      chunkIndex: chunkIndex ?? this.chunkIndex,
      content: content ?? this.content,
      isCompressed: isCompressed ?? this.isCompressed,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      ownerId: ownerId ?? this.ownerId,
      contentHash: contentHash ?? this.contentHash,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<String>(noteId.value);
    }
    if (chunkIndex.present) {
      map['chunk_index'] = Variable<int>(chunkIndex.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (isCompressed.present) {
      map['is_compressed'] = Variable<bool>(isCompressed.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (contentHash.present) {
      map['content_hash'] = Variable<String>(contentHash.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ContentChunksCompanion(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('chunkIndex: $chunkIndex, ')
          ..write('content: $content, ')
          ..write('isCompressed: $isCompressed, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('ownerId: $ownerId, ')
          ..write('contentHash: $contentHash, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncMetadataTable extends SyncMetadata
    with TableInfo<$SyncMetadataTable, SyncMetadataData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncMetadataData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SyncMetadataData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncMetadataData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $SyncMetadataTable createAlias(String alias) {
    return $SyncMetadataTable(attachedDatabase, alias);
  }
}

class SyncMetadataData extends DataClass
    implements Insertable<SyncMetadataData> {
  final String key;
  final String value;
  final DateTime updatedAt;
  const SyncMetadataData({
    required this.key,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  SyncMetadataCompanion toCompanion(bool nullToAbsent) {
    return SyncMetadataCompanion(
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory SyncMetadataData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncMetadataData(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  SyncMetadataData copyWith({
    String? key,
    String? value,
    DateTime? updatedAt,
  }) => SyncMetadataData(
    key: key ?? this.key,
    value: value ?? this.value,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SyncMetadataData copyWithCompanion(SyncMetadataCompanion data) {
    return SyncMetadataData(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataData(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncMetadataData &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class SyncMetadataCompanion extends UpdateCompanion<SyncMetadataData> {
  final Value<String> key;
  final Value<String> value;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const SyncMetadataCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncMetadataCompanion.insert({
    required String key,
    required String value,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<SyncMetadataData> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncMetadataCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return SyncMetadataCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncMetadataCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserSettingsTable extends UserSettings
    with TableInfo<$UserSettingsTable, UserSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  UserSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $UserSettingsTable createAlias(String alias) {
    return $UserSettingsTable(attachedDatabase, alias);
  }
}

class UserSetting extends DataClass implements Insertable<UserSetting> {
  final String key;
  final String value;
  final DateTime updatedAt;
  const UserSetting({
    required this.key,
    required this.value,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  UserSettingsCompanion toCompanion(bool nullToAbsent) {
    return UserSettingsCompanion(
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory UserSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  UserSetting copyWith({String? key, String? value, DateTime? updatedAt}) =>
      UserSetting(
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  UserSetting copyWithCompanion(UserSettingsCompanion data) {
    return UserSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserSetting(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserSetting &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class UserSettingsCompanion extends UpdateCompanion<UserSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const UserSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserSettingsCompanion.insert({
    required String key,
    required String value,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value),
       updatedAt = Value(updatedAt);
  static Insertable<UserSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return UserSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CountersTable extends Counters
    with TableInfo<$CountersTable, CounterRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CountersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startValueMeta = const VerificationMeta(
    'startValue',
  );
  @override
  late final GeneratedColumn<int> startValue = GeneratedColumn<int>(
    'start_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('global'),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isPinnedMeta = const VerificationMeta(
    'isPinned',
  );
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
    'is_pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    startValue,
    step,
    scope,
    position,
    isPinned,
    createdAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counters';
  @override
  VerificationContext validateIntegrity(
    Insertable<CounterRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('start_value')) {
      context.handle(
        _startValueMeta,
        startValue.isAcceptableOrUnknown(data['start_value']!, _startValueMeta),
      );
    }
    if (data.containsKey('step')) {
      context.handle(
        _stepMeta,
        step.isAcceptableOrUnknown(data['step']!, _stepMeta),
      );
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('is_pinned')) {
      context.handle(
        _isPinnedMeta,
        isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CounterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CounterRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      startValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_value'],
      )!,
      step: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}step'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      isPinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $CountersTable createAlias(String alias) {
    return $CountersTable(attachedDatabase, alias);
  }
}

class CounterRow extends DataClass implements Insertable<CounterRow> {
  final String id;
  final String name;
  final int startValue;
  final int step;
  final String scope;
  final int position;
  final bool isPinned;
  final DateTime createdAt;

  /// The `calendar_events` block (**v43**): added to a populated table, so the
  /// identity pair carries the `''` default SQLite's `ADD COLUMN NOT NULL`
  /// demands, and the migration backfills it in the same run. All stamping
  /// lives in `CounterDao`.
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const CounterRow({
    required this.id,
    required this.name,
    required this.startValue,
    required this.step,
    required this.scope,
    required this.position,
    required this.isPinned,
    required this.createdAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['start_value'] = Variable<int>(startValue);
    map['step'] = Variable<int>(step);
    map['scope'] = Variable<String>(scope);
    map['position'] = Variable<int>(position);
    map['is_pinned'] = Variable<bool>(isPinned);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  CountersCompanion toCompanion(bool nullToAbsent) {
    return CountersCompanion(
      id: Value(id),
      name: Value(name),
      startValue: Value(startValue),
      step: Value(step),
      scope: Value(scope),
      position: Value(position),
      isPinned: Value(isPinned),
      createdAt: Value(createdAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory CounterRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CounterRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      startValue: serializer.fromJson<int>(json['startValue']),
      step: serializer.fromJson<int>(json['step']),
      scope: serializer.fromJson<String>(json['scope']),
      position: serializer.fromJson<int>(json['position']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'startValue': serializer.toJson<int>(startValue),
      'step': serializer.toJson<int>(step),
      'scope': serializer.toJson<String>(scope),
      'position': serializer.toJson<int>(position),
      'isPinned': serializer.toJson<bool>(isPinned),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  CounterRow copyWith({
    String? id,
    String? name,
    int? startValue,
    int? step,
    String? scope,
    int? position,
    bool? isPinned,
    DateTime? createdAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => CounterRow(
    id: id ?? this.id,
    name: name ?? this.name,
    startValue: startValue ?? this.startValue,
    step: step ?? this.step,
    scope: scope ?? this.scope,
    position: position ?? this.position,
    isPinned: isPinned ?? this.isPinned,
    createdAt: createdAt ?? this.createdAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  CounterRow copyWithCompanion(CountersCompanion data) {
    return CounterRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      startValue: data.startValue.present
          ? data.startValue.value
          : this.startValue,
      step: data.step.present ? data.step.value : this.step,
      scope: data.scope.present ? data.scope.value : this.scope,
      position: data.position.present ? data.position.value : this.position,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CounterRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('startValue: $startValue, ')
          ..write('step: $step, ')
          ..write('scope: $scope, ')
          ..write('position: $position, ')
          ..write('isPinned: $isPinned, ')
          ..write('createdAt: $createdAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    startValue,
    step,
    scope,
    position,
    isPinned,
    createdAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CounterRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.startValue == this.startValue &&
          other.step == this.step &&
          other.scope == this.scope &&
          other.position == this.position &&
          other.isPinned == this.isPinned &&
          other.createdAt == this.createdAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class CountersCompanion extends UpdateCompanion<CounterRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<int> startValue;
  final Value<int> step;
  final Value<String> scope;
  final Value<int> position;
  final Value<bool> isPinned;
  final Value<DateTime> createdAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const CountersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.startValue = const Value.absent(),
    this.step = const Value.absent(),
    this.scope = const Value.absent(),
    this.position = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CountersCompanion.insert({
    required String id,
    required String name,
    this.startValue = const Value.absent(),
    this.step = const Value.absent(),
    this.scope = const Value.absent(),
    this.position = const Value.absent(),
    this.isPinned = const Value.absent(),
    required DateTime createdAt,
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<CounterRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? startValue,
    Expression<int>? step,
    Expression<String>? scope,
    Expression<int>? position,
    Expression<bool>? isPinned,
    Expression<DateTime>? createdAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (startValue != null) 'start_value': startValue,
      if (step != null) 'step': step,
      if (scope != null) 'scope': scope,
      if (position != null) 'position': position,
      if (isPinned != null) 'is_pinned': isPinned,
      if (createdAt != null) 'created_at': createdAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CountersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int>? startValue,
    Value<int>? step,
    Value<String>? scope,
    Value<int>? position,
    Value<bool>? isPinned,
    Value<DateTime>? createdAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return CountersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      startValue: startValue ?? this.startValue,
      step: step ?? this.step,
      scope: scope ?? this.scope,
      position: position ?? this.position,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (startValue.present) {
      map['start_value'] = Variable<int>(startValue.value);
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CountersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('startValue: $startValue, ')
          ..write('step: $step, ')
          ..write('scope: $scope, ')
          ..write('position: $position, ')
          ..write('isPinned: $isPinned, ')
          ..write('createdAt: $createdAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CounterValuesTable extends CounterValues
    with TableInfo<$CounterValuesTable, CounterValueRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CounterValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _counterIdMeta = const VerificationMeta(
    'counterId',
  );
  @override
  late final GeneratedColumn<String> counterId = GeneratedColumn<String>(
    'counter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<String> noteId = GeneratedColumn<String>(
    'note_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<int> value = GeneratedColumn<int>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isPinnedMeta = const VerificationMeta(
    'isPinned',
  );
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
    'is_pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _epochHlcMeta = const VerificationMeta(
    'epochHlc',
  );
  @override
  late final GeneratedColumn<String> epochHlc = GeneratedColumn<String>(
    'epoch_hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _epochValueMeta = const VerificationMeta(
    'epochValue',
  );
  @override
  late final GeneratedColumn<int> epochValue = GeneratedColumn<int>(
    'epoch_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _shardsMeta = const VerificationMeta('shards');
  @override
  late final GeneratedColumn<String> shards = GeneratedColumn<String>(
    'shards',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    counterId,
    noteId,
    value,
    position,
    isPinned,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    epochHlc,
    epochValue,
    shards,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counter_values';
  @override
  VerificationContext validateIntegrity(
    Insertable<CounterValueRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('counter_id')) {
      context.handle(
        _counterIdMeta,
        counterId.isAcceptableOrUnknown(data['counter_id']!, _counterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_counterIdMeta);
    }
    if (data.containsKey('note_id')) {
      context.handle(
        _noteIdMeta,
        noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta),
      );
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('is_pinned')) {
      context.handle(
        _isPinnedMeta,
        isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta),
      );
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('epoch_hlc')) {
      context.handle(
        _epochHlcMeta,
        epochHlc.isAcceptableOrUnknown(data['epoch_hlc']!, _epochHlcMeta),
      );
    }
    if (data.containsKey('epoch_value')) {
      context.handle(
        _epochValueMeta,
        epochValue.isAcceptableOrUnknown(data['epoch_value']!, _epochValueMeta),
      );
    }
    if (data.containsKey('shards')) {
      context.handle(
        _shardsMeta,
        shards.isAcceptableOrUnknown(data['shards']!, _shardsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {counterId, noteId};
  @override
  CounterValueRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CounterValueRow(
      counterId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}counter_id'],
      )!,
      noteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_id'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      isPinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      epochHlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}epoch_hlc'],
      )!,
      epochValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}epoch_value'],
      )!,
      shards: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shards'],
      )!,
    );
  }

  @override
  $CounterValuesTable createAlias(String alias) {
    return $CounterValuesTable(attachedDatabase, alias);
  }
}

class CounterValueRow extends DataClass implements Insertable<CounterValueRow> {
  final String counterId;
  final String noteId;
  final int value;
  final int position;
  final bool isPinned;

  /// The `calendar_events` block (**v43**), as on `counters`. A deleted
  /// counter tombstones its values with it, so the composite key keeps a row
  /// to merge against.
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;

  /// The value as a PN-counter (**v49**, scalability record D8 A; the state
  /// is `PnCounterState`): the stamp and number of the last absolute write,
  /// and each replica's `[p, n]` since as JSON (`''` for none). [value] always
  /// equals `epochValue + Σ(p − n)`, so every reader keeps reading [value].
  final String epochHlc;
  final int epochValue;
  final String shards;
  const CounterValueRow({
    required this.counterId,
    required this.noteId,
    required this.value,
    required this.position,
    required this.isPinned,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
    required this.epochHlc,
    required this.epochValue,
    required this.shards,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['counter_id'] = Variable<String>(counterId);
    map['note_id'] = Variable<String>(noteId);
    map['value'] = Variable<int>(value);
    map['position'] = Variable<int>(position);
    map['is_pinned'] = Variable<bool>(isPinned);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    map['epoch_hlc'] = Variable<String>(epochHlc);
    map['epoch_value'] = Variable<int>(epochValue);
    map['shards'] = Variable<String>(shards);
    return map;
  }

  CounterValuesCompanion toCompanion(bool nullToAbsent) {
    return CounterValuesCompanion(
      counterId: Value(counterId),
      noteId: Value(noteId),
      value: Value(value),
      position: Value(position),
      isPinned: Value(isPinned),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      epochHlc: Value(epochHlc),
      epochValue: Value(epochValue),
      shards: Value(shards),
    );
  }

  factory CounterValueRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CounterValueRow(
      counterId: serializer.fromJson<String>(json['counterId']),
      noteId: serializer.fromJson<String>(json['noteId']),
      value: serializer.fromJson<int>(json['value']),
      position: serializer.fromJson<int>(json['position']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      epochHlc: serializer.fromJson<String>(json['epochHlc']),
      epochValue: serializer.fromJson<int>(json['epochValue']),
      shards: serializer.fromJson<String>(json['shards']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'counterId': serializer.toJson<String>(counterId),
      'noteId': serializer.toJson<String>(noteId),
      'value': serializer.toJson<int>(value),
      'position': serializer.toJson<int>(position),
      'isPinned': serializer.toJson<bool>(isPinned),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
      'epochHlc': serializer.toJson<String>(epochHlc),
      'epochValue': serializer.toJson<int>(epochValue),
      'shards': serializer.toJson<String>(shards),
    };
  }

  CounterValueRow copyWith({
    String? counterId,
    String? noteId,
    int? value,
    int? position,
    bool? isPinned,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
    String? epochHlc,
    int? epochValue,
    String? shards,
  }) => CounterValueRow(
    counterId: counterId ?? this.counterId,
    noteId: noteId ?? this.noteId,
    value: value ?? this.value,
    position: position ?? this.position,
    isPinned: isPinned ?? this.isPinned,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    epochHlc: epochHlc ?? this.epochHlc,
    epochValue: epochValue ?? this.epochValue,
    shards: shards ?? this.shards,
  );
  CounterValueRow copyWithCompanion(CounterValuesCompanion data) {
    return CounterValueRow(
      counterId: data.counterId.present ? data.counterId.value : this.counterId,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      value: data.value.present ? data.value.value : this.value,
      position: data.position.present ? data.position.value : this.position,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      epochHlc: data.epochHlc.present ? data.epochHlc.value : this.epochHlc,
      epochValue: data.epochValue.present
          ? data.epochValue.value
          : this.epochValue,
      shards: data.shards.present ? data.shards.value : this.shards,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CounterValueRow(')
          ..write('counterId: $counterId, ')
          ..write('noteId: $noteId, ')
          ..write('value: $value, ')
          ..write('position: $position, ')
          ..write('isPinned: $isPinned, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('epochHlc: $epochHlc, ')
          ..write('epochValue: $epochValue, ')
          ..write('shards: $shards')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    counterId,
    noteId,
    value,
    position,
    isPinned,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    epochHlc,
    epochValue,
    shards,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CounterValueRow &&
          other.counterId == this.counterId &&
          other.noteId == this.noteId &&
          other.value == this.value &&
          other.position == this.position &&
          other.isPinned == this.isPinned &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId &&
          other.epochHlc == this.epochHlc &&
          other.epochValue == this.epochValue &&
          other.shards == this.shards);
}

class CounterValuesCompanion extends UpdateCompanion<CounterValueRow> {
  final Value<String> counterId;
  final Value<String> noteId;
  final Value<int> value;
  final Value<int> position;
  final Value<bool> isPinned;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<String> epochHlc;
  final Value<int> epochValue;
  final Value<String> shards;
  final Value<int> rowid;
  const CounterValuesCompanion({
    this.counterId = const Value.absent(),
    this.noteId = const Value.absent(),
    this.value = const Value.absent(),
    this.position = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.epochHlc = const Value.absent(),
    this.epochValue = const Value.absent(),
    this.shards = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CounterValuesCompanion.insert({
    required String counterId,
    this.noteId = const Value.absent(),
    required int value,
    this.position = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.epochHlc = const Value.absent(),
    this.epochValue = const Value.absent(),
    this.shards = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : counterId = Value(counterId),
       value = Value(value);
  static Insertable<CounterValueRow> custom({
    Expression<String>? counterId,
    Expression<String>? noteId,
    Expression<int>? value,
    Expression<int>? position,
    Expression<bool>? isPinned,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<String>? epochHlc,
    Expression<int>? epochValue,
    Expression<String>? shards,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (counterId != null) 'counter_id': counterId,
      if (noteId != null) 'note_id': noteId,
      if (value != null) 'value': value,
      if (position != null) 'position': position,
      if (isPinned != null) 'is_pinned': isPinned,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (epochHlc != null) 'epoch_hlc': epochHlc,
      if (epochValue != null) 'epoch_value': epochValue,
      if (shards != null) 'shards': shards,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CounterValuesCompanion copyWith({
    Value<String>? counterId,
    Value<String>? noteId,
    Value<int>? value,
    Value<int>? position,
    Value<bool>? isPinned,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<String>? epochHlc,
    Value<int>? epochValue,
    Value<String>? shards,
    Value<int>? rowid,
  }) {
    return CounterValuesCompanion(
      counterId: counterId ?? this.counterId,
      noteId: noteId ?? this.noteId,
      value: value ?? this.value,
      position: position ?? this.position,
      isPinned: isPinned ?? this.isPinned,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      epochHlc: epochHlc ?? this.epochHlc,
      epochValue: epochValue ?? this.epochValue,
      shards: shards ?? this.shards,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (counterId.present) {
      map['counter_id'] = Variable<String>(counterId.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<String>(noteId.value);
    }
    if (value.present) {
      map['value'] = Variable<int>(value.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (epochHlc.present) {
      map['epoch_hlc'] = Variable<String>(epochHlc.value);
    }
    if (epochValue.present) {
      map['epoch_value'] = Variable<int>(epochValue.value);
    }
    if (shards.present) {
      map['shards'] = Variable<String>(shards.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CounterValuesCompanion(')
          ..write('counterId: $counterId, ')
          ..write('noteId: $noteId, ')
          ..write('value: $value, ')
          ..write('position: $position, ')
          ..write('isPinned: $isPinned, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('epochHlc: $epochHlc, ')
          ..write('epochValue: $epochValue, ')
          ..write('shards: $shards, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarEventsTable extends CalendarEvents
    with TableInfo<$CalendarEventsTable, CalendarEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startDateMeta = const VerificationMeta(
    'startDate',
  );
  @override
  late final GeneratedColumn<DateTime> startDate = GeneratedColumn<DateTime>(
    'start_date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _allDayMeta = const VerificationMeta('allDay');
  @override
  late final GeneratedColumn<bool> allDay = GeneratedColumn<bool>(
    'all_day',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("all_day" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleKindMeta = const VerificationMeta(
    'ruleKind',
  );
  @override
  late final GeneratedColumn<String> ruleKind = GeneratedColumn<String>(
    'rule_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rulePayloadMeta = const VerificationMeta(
    'rulePayload',
  );
  @override
  late final GeneratedColumn<String> rulePayload = GeneratedColumn<String>(
    'rule_payload',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endDateMeta = const VerificationMeta(
    'endDate',
  );
  @override
  late final GeneratedColumn<DateTime> endDate = GeneratedColumn<DateTime>(
    'end_date',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startMinuteMeta = const VerificationMeta(
    'startMinute',
  );
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
    'start_minute',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMinutesMeta = const VerificationMeta(
    'durationMinutes',
  );
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
    'duration_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<String> noteId = GeneratedColumn<String>(
    'note_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorValueMeta = const VerificationMeta(
    'colorValue',
  );
  @override
  late final GeneratedColumn<int> colorValue = GeneratedColumn<int>(
    'color_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tintIconMeta = const VerificationMeta(
    'tintIcon',
  );
  @override
  late final GeneratedColumn<bool> tintIcon = GeneratedColumn<bool>(
    'tint_icon',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("tint_icon" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3),
  );
  static const VerificationMeta _retroactiveMeta = const VerificationMeta(
    'retroactive',
  );
  @override
  late final GeneratedColumn<bool> retroactive = GeneratedColumn<bool>(
    'retroactive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("retroactive" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _countOccurrencesMeta = const VerificationMeta(
    'countOccurrences',
  );
  @override
  late final GeneratedColumn<bool> countOccurrences = GeneratedColumn<bool>(
    'count_occurrences',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("count_occurrences" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _countStyleMeta = const VerificationMeta(
    'countStyle',
  );
  @override
  late final GeneratedColumn<String> countStyle = GeneratedColumn<String>(
    'count_style',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('numbered'),
  );
  static const VerificationMeta _tracksPresenceMeta = const VerificationMeta(
    'tracksPresence',
  );
  @override
  late final GeneratedColumn<bool> tracksPresence = GeneratedColumn<bool>(
    'tracks_presence',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("tracks_presence" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _perOccurrenceDescriptionsMeta =
      const VerificationMeta('perOccurrenceDescriptions');
  @override
  late final GeneratedColumn<bool> perOccurrenceDescriptions =
      GeneratedColumn<bool>(
        'per_occurrence_descriptions',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("per_occurrence_descriptions" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _showInDayRailMeta = const VerificationMeta(
    'showInDayRail',
  );
  @override
  late final GeneratedColumn<bool> showInDayRail = GeneratedColumn<bool>(
    'show_in_day_rail',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_in_day_rail" IN (0, 1))',
    ),
  );
  static const VerificationMeta _assumeAbsentMeta = const VerificationMeta(
    'assumeAbsent',
  );
  @override
  late final GeneratedColumn<bool> assumeAbsent = GeneratedColumn<bool>(
    'assume_absent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("assume_absent" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _assumeAbsentFromMeta = const VerificationMeta(
    'assumeAbsentFrom',
  );
  @override
  late final GeneratedColumn<DateTime> assumeAbsentFrom =
      GeneratedColumn<DateTime>(
        'assume_absent_from',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _removeAfterAlertMeta = const VerificationMeta(
    'removeAfterAlert',
  );
  @override
  late final GeneratedColumn<bool> removeAfterAlert = GeneratedColumn<bool>(
    'remove_after_alert',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("remove_after_alert" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _categoryAlertsMeta = const VerificationMeta(
    'categoryAlerts',
  );
  @override
  late final GeneratedColumn<bool> categoryAlerts = GeneratedColumn<bool>(
    'category_alerts',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("category_alerts" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedPairMeta = const VerificationMeta(
    'sharedPair',
  );
  @override
  late final GeneratedColumn<String> sharedPair = GeneratedColumn<String>(
    'shared_pair',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedStampMeta = const VerificationMeta(
    'sharedStamp',
  );
  @override
  late final GeneratedColumn<String> sharedStamp = GeneratedColumn<String>(
    'shared_stamp',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    category,
    startDate,
    allDay,
    iconKey,
    ruleKind,
    rulePayload,
    endDate,
    startMinute,
    durationMinutes,
    description,
    noteId,
    colorValue,
    tintIcon,
    priority,
    retroactive,
    countOccurrences,
    countStyle,
    tracksPresence,
    perOccurrenceDescriptions,
    showInDayRail,
    assumeAbsent,
    assumeAbsentFrom,
    removeAfterAlert,
    categoryAlerts,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    sharedPair,
    sharedStamp,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalendarEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('all_day')) {
      context.handle(
        _allDayMeta,
        allDay.isAcceptableOrUnknown(data['all_day']!, _allDayMeta),
      );
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    }
    if (data.containsKey('rule_kind')) {
      context.handle(
        _ruleKindMeta,
        ruleKind.isAcceptableOrUnknown(data['rule_kind']!, _ruleKindMeta),
      );
    } else if (isInserting) {
      context.missing(_ruleKindMeta);
    }
    if (data.containsKey('rule_payload')) {
      context.handle(
        _rulePayloadMeta,
        rulePayload.isAcceptableOrUnknown(
          data['rule_payload']!,
          _rulePayloadMeta,
        ),
      );
    }
    if (data.containsKey('end_date')) {
      context.handle(
        _endDateMeta,
        endDate.isAcceptableOrUnknown(data['end_date']!, _endDateMeta),
      );
    }
    if (data.containsKey('start_minute')) {
      context.handle(
        _startMinuteMeta,
        startMinute.isAcceptableOrUnknown(
          data['start_minute']!,
          _startMinuteMeta,
        ),
      );
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
        _durationMinutesMeta,
        durationMinutes.isAcceptableOrUnknown(
          data['duration_minutes']!,
          _durationMinutesMeta,
        ),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('note_id')) {
      context.handle(
        _noteIdMeta,
        noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta),
      );
    }
    if (data.containsKey('color_value')) {
      context.handle(
        _colorValueMeta,
        colorValue.isAcceptableOrUnknown(data['color_value']!, _colorValueMeta),
      );
    }
    if (data.containsKey('tint_icon')) {
      context.handle(
        _tintIconMeta,
        tintIcon.isAcceptableOrUnknown(data['tint_icon']!, _tintIconMeta),
      );
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('retroactive')) {
      context.handle(
        _retroactiveMeta,
        retroactive.isAcceptableOrUnknown(
          data['retroactive']!,
          _retroactiveMeta,
        ),
      );
    }
    if (data.containsKey('count_occurrences')) {
      context.handle(
        _countOccurrencesMeta,
        countOccurrences.isAcceptableOrUnknown(
          data['count_occurrences']!,
          _countOccurrencesMeta,
        ),
      );
    }
    if (data.containsKey('count_style')) {
      context.handle(
        _countStyleMeta,
        countStyle.isAcceptableOrUnknown(data['count_style']!, _countStyleMeta),
      );
    }
    if (data.containsKey('tracks_presence')) {
      context.handle(
        _tracksPresenceMeta,
        tracksPresence.isAcceptableOrUnknown(
          data['tracks_presence']!,
          _tracksPresenceMeta,
        ),
      );
    }
    if (data.containsKey('per_occurrence_descriptions')) {
      context.handle(
        _perOccurrenceDescriptionsMeta,
        perOccurrenceDescriptions.isAcceptableOrUnknown(
          data['per_occurrence_descriptions']!,
          _perOccurrenceDescriptionsMeta,
        ),
      );
    }
    if (data.containsKey('show_in_day_rail')) {
      context.handle(
        _showInDayRailMeta,
        showInDayRail.isAcceptableOrUnknown(
          data['show_in_day_rail']!,
          _showInDayRailMeta,
        ),
      );
    }
    if (data.containsKey('assume_absent')) {
      context.handle(
        _assumeAbsentMeta,
        assumeAbsent.isAcceptableOrUnknown(
          data['assume_absent']!,
          _assumeAbsentMeta,
        ),
      );
    }
    if (data.containsKey('assume_absent_from')) {
      context.handle(
        _assumeAbsentFromMeta,
        assumeAbsentFrom.isAcceptableOrUnknown(
          data['assume_absent_from']!,
          _assumeAbsentFromMeta,
        ),
      );
    }
    if (data.containsKey('remove_after_alert')) {
      context.handle(
        _removeAfterAlertMeta,
        removeAfterAlert.isAcceptableOrUnknown(
          data['remove_after_alert']!,
          _removeAfterAlertMeta,
        ),
      );
    }
    if (data.containsKey('category_alerts')) {
      context.handle(
        _categoryAlertsMeta,
        categoryAlerts.isAcceptableOrUnknown(
          data['category_alerts']!,
          _categoryAlertsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('shared_pair')) {
      context.handle(
        _sharedPairMeta,
        sharedPair.isAcceptableOrUnknown(data['shared_pair']!, _sharedPairMeta),
      );
    }
    if (data.containsKey('shared_stamp')) {
      context.handle(
        _sharedStampMeta,
        sharedStamp.isAcceptableOrUnknown(
          data['shared_stamp']!,
          _sharedStampMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CalendarEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarEventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}start_date'],
      )!,
      allDay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}all_day'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      ),
      ruleKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_kind'],
      )!,
      rulePayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_payload'],
      ),
      endDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}end_date'],
      ),
      startMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_minute'],
      ),
      durationMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_minutes'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      noteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note_id'],
      ),
      colorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_value'],
      ),
      tintIcon: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}tint_icon'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      retroactive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}retroactive'],
      )!,
      countOccurrences: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}count_occurrences'],
      )!,
      countStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}count_style'],
      )!,
      tracksPresence: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}tracks_presence'],
      )!,
      perOccurrenceDescriptions: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}per_occurrence_descriptions'],
      )!,
      showInDayRail: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_in_day_rail'],
      ),
      assumeAbsent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}assume_absent'],
      )!,
      assumeAbsentFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}assume_absent_from'],
      ),
      removeAfterAlert: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}remove_after_alert'],
      )!,
      categoryAlerts: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}category_alerts'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      sharedPair: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_pair'],
      ),
      sharedStamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_stamp'],
      ),
    );
  }

  @override
  $CalendarEventsTable createAlias(String alias) {
    return $CalendarEventsTable(attachedDatabase, alias);
  }
}

class CalendarEventRow extends DataClass
    implements Insertable<CalendarEventRow> {
  final String id;
  final String title;
  final String category;
  final DateTime startDate;
  final bool allDay;
  final String? iconKey;
  final String ruleKind;
  final String? rulePayload;
  final DateTime? endDate;
  final int? startMinute;
  final int? durationMinutes;
  final String? description;
  final String? noteId;
  final int? colorValue;
  final bool tintIcon;
  final int priority;
  final bool retroactive;
  final bool countOccurrences;
  final String countStyle;
  final bool tracksPresence;
  final bool perOccurrenceDescriptions;
  final bool? showInDayRail;
  final bool assumeAbsent;
  final DateTime? assumeAbsentFrom;

  /// Whether acknowledging this event's first alert deletes the event
  /// (**v40**). A statement about the event's purpose — a quick alarm exists
  /// only until it rings — not about any one alert, which is why it lives
  /// here and not on `calendar_event_alerts`.
  ///
  /// Off by default, and read by nothing on the rendering path: `occursOn`,
  /// the grid, presence and skips never see it.
  final bool removeAfterAlert;

  /// Whether this event inherits its category's alerts (**v42**). On by
  /// default — the reason to set an alert on a category at all — and off is
  /// the one-event opt-out ("not this birthday") that spares a second
  /// category. Read only through `EventAlerts.effectiveFor`.
  final bool categoryAlerts;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;

  /// The pair this event is shared into (**v52**,
  /// `docs/cloud-sharing-foundations.md` §3); NULL for a private event. The
  /// event's skipped days and per-day texts carry no mark of their own:
  /// they are shared as their event is.
  final String? sharedPair;

  /// The stamp of the write that last set or cleared [sharedPair] (**v53**);
  /// NULL while the mark was never touched. The mark is a register of its
  /// own beside the row: a merge keeps the mark with the newer stamp here
  /// whichever side's row wins, so an edit made on a device that had not
  /// yet heard of a share being ended cannot bring the share back.
  final String? sharedStamp;
  const CalendarEventRow({
    required this.id,
    required this.title,
    required this.category,
    required this.startDate,
    required this.allDay,
    this.iconKey,
    required this.ruleKind,
    this.rulePayload,
    this.endDate,
    this.startMinute,
    this.durationMinutes,
    this.description,
    this.noteId,
    this.colorValue,
    required this.tintIcon,
    required this.priority,
    required this.retroactive,
    required this.countOccurrences,
    required this.countStyle,
    required this.tracksPresence,
    required this.perOccurrenceDescriptions,
    this.showInDayRail,
    required this.assumeAbsent,
    this.assumeAbsentFrom,
    required this.removeAfterAlert,
    required this.categoryAlerts,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
    this.sharedPair,
    this.sharedStamp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['category'] = Variable<String>(category);
    map['start_date'] = Variable<DateTime>(startDate);
    map['all_day'] = Variable<bool>(allDay);
    if (!nullToAbsent || iconKey != null) {
      map['icon_key'] = Variable<String>(iconKey);
    }
    map['rule_kind'] = Variable<String>(ruleKind);
    if (!nullToAbsent || rulePayload != null) {
      map['rule_payload'] = Variable<String>(rulePayload);
    }
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<DateTime>(endDate);
    }
    if (!nullToAbsent || startMinute != null) {
      map['start_minute'] = Variable<int>(startMinute);
    }
    if (!nullToAbsent || durationMinutes != null) {
      map['duration_minutes'] = Variable<int>(durationMinutes);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || noteId != null) {
      map['note_id'] = Variable<String>(noteId);
    }
    if (!nullToAbsent || colorValue != null) {
      map['color_value'] = Variable<int>(colorValue);
    }
    map['tint_icon'] = Variable<bool>(tintIcon);
    map['priority'] = Variable<int>(priority);
    map['retroactive'] = Variable<bool>(retroactive);
    map['count_occurrences'] = Variable<bool>(countOccurrences);
    map['count_style'] = Variable<String>(countStyle);
    map['tracks_presence'] = Variable<bool>(tracksPresence);
    map['per_occurrence_descriptions'] = Variable<bool>(
      perOccurrenceDescriptions,
    );
    if (!nullToAbsent || showInDayRail != null) {
      map['show_in_day_rail'] = Variable<bool>(showInDayRail);
    }
    map['assume_absent'] = Variable<bool>(assumeAbsent);
    if (!nullToAbsent || assumeAbsentFrom != null) {
      map['assume_absent_from'] = Variable<DateTime>(assumeAbsentFrom);
    }
    map['remove_after_alert'] = Variable<bool>(removeAfterAlert);
    map['category_alerts'] = Variable<bool>(categoryAlerts);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    if (!nullToAbsent || sharedPair != null) {
      map['shared_pair'] = Variable<String>(sharedPair);
    }
    if (!nullToAbsent || sharedStamp != null) {
      map['shared_stamp'] = Variable<String>(sharedStamp);
    }
    return map;
  }

  CalendarEventsCompanion toCompanion(bool nullToAbsent) {
    return CalendarEventsCompanion(
      id: Value(id),
      title: Value(title),
      category: Value(category),
      startDate: Value(startDate),
      allDay: Value(allDay),
      iconKey: iconKey == null && nullToAbsent
          ? const Value.absent()
          : Value(iconKey),
      ruleKind: Value(ruleKind),
      rulePayload: rulePayload == null && nullToAbsent
          ? const Value.absent()
          : Value(rulePayload),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      startMinute: startMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(startMinute),
      durationMinutes: durationMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMinutes),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      noteId: noteId == null && nullToAbsent
          ? const Value.absent()
          : Value(noteId),
      colorValue: colorValue == null && nullToAbsent
          ? const Value.absent()
          : Value(colorValue),
      tintIcon: Value(tintIcon),
      priority: Value(priority),
      retroactive: Value(retroactive),
      countOccurrences: Value(countOccurrences),
      countStyle: Value(countStyle),
      tracksPresence: Value(tracksPresence),
      perOccurrenceDescriptions: Value(perOccurrenceDescriptions),
      showInDayRail: showInDayRail == null && nullToAbsent
          ? const Value.absent()
          : Value(showInDayRail),
      assumeAbsent: Value(assumeAbsent),
      assumeAbsentFrom: assumeAbsentFrom == null && nullToAbsent
          ? const Value.absent()
          : Value(assumeAbsentFrom),
      removeAfterAlert: Value(removeAfterAlert),
      categoryAlerts: Value(categoryAlerts),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      sharedPair: sharedPair == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedPair),
      sharedStamp: sharedStamp == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedStamp),
    );
  }

  factory CalendarEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarEventRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      category: serializer.fromJson<String>(json['category']),
      startDate: serializer.fromJson<DateTime>(json['startDate']),
      allDay: serializer.fromJson<bool>(json['allDay']),
      iconKey: serializer.fromJson<String?>(json['iconKey']),
      ruleKind: serializer.fromJson<String>(json['ruleKind']),
      rulePayload: serializer.fromJson<String?>(json['rulePayload']),
      endDate: serializer.fromJson<DateTime?>(json['endDate']),
      startMinute: serializer.fromJson<int?>(json['startMinute']),
      durationMinutes: serializer.fromJson<int?>(json['durationMinutes']),
      description: serializer.fromJson<String?>(json['description']),
      noteId: serializer.fromJson<String?>(json['noteId']),
      colorValue: serializer.fromJson<int?>(json['colorValue']),
      tintIcon: serializer.fromJson<bool>(json['tintIcon']),
      priority: serializer.fromJson<int>(json['priority']),
      retroactive: serializer.fromJson<bool>(json['retroactive']),
      countOccurrences: serializer.fromJson<bool>(json['countOccurrences']),
      countStyle: serializer.fromJson<String>(json['countStyle']),
      tracksPresence: serializer.fromJson<bool>(json['tracksPresence']),
      perOccurrenceDescriptions: serializer.fromJson<bool>(
        json['perOccurrenceDescriptions'],
      ),
      showInDayRail: serializer.fromJson<bool?>(json['showInDayRail']),
      assumeAbsent: serializer.fromJson<bool>(json['assumeAbsent']),
      assumeAbsentFrom: serializer.fromJson<DateTime?>(
        json['assumeAbsentFrom'],
      ),
      removeAfterAlert: serializer.fromJson<bool>(json['removeAfterAlert']),
      categoryAlerts: serializer.fromJson<bool>(json['categoryAlerts']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      sharedPair: serializer.fromJson<String?>(json['sharedPair']),
      sharedStamp: serializer.fromJson<String?>(json['sharedStamp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'category': serializer.toJson<String>(category),
      'startDate': serializer.toJson<DateTime>(startDate),
      'allDay': serializer.toJson<bool>(allDay),
      'iconKey': serializer.toJson<String?>(iconKey),
      'ruleKind': serializer.toJson<String>(ruleKind),
      'rulePayload': serializer.toJson<String?>(rulePayload),
      'endDate': serializer.toJson<DateTime?>(endDate),
      'startMinute': serializer.toJson<int?>(startMinute),
      'durationMinutes': serializer.toJson<int?>(durationMinutes),
      'description': serializer.toJson<String?>(description),
      'noteId': serializer.toJson<String?>(noteId),
      'colorValue': serializer.toJson<int?>(colorValue),
      'tintIcon': serializer.toJson<bool>(tintIcon),
      'priority': serializer.toJson<int>(priority),
      'retroactive': serializer.toJson<bool>(retroactive),
      'countOccurrences': serializer.toJson<bool>(countOccurrences),
      'countStyle': serializer.toJson<String>(countStyle),
      'tracksPresence': serializer.toJson<bool>(tracksPresence),
      'perOccurrenceDescriptions': serializer.toJson<bool>(
        perOccurrenceDescriptions,
      ),
      'showInDayRail': serializer.toJson<bool?>(showInDayRail),
      'assumeAbsent': serializer.toJson<bool>(assumeAbsent),
      'assumeAbsentFrom': serializer.toJson<DateTime?>(assumeAbsentFrom),
      'removeAfterAlert': serializer.toJson<bool>(removeAfterAlert),
      'categoryAlerts': serializer.toJson<bool>(categoryAlerts),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
      'sharedPair': serializer.toJson<String?>(sharedPair),
      'sharedStamp': serializer.toJson<String?>(sharedStamp),
    };
  }

  CalendarEventRow copyWith({
    String? id,
    String? title,
    String? category,
    DateTime? startDate,
    bool? allDay,
    Value<String?> iconKey = const Value.absent(),
    String? ruleKind,
    Value<String?> rulePayload = const Value.absent(),
    Value<DateTime?> endDate = const Value.absent(),
    Value<int?> startMinute = const Value.absent(),
    Value<int?> durationMinutes = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> noteId = const Value.absent(),
    Value<int?> colorValue = const Value.absent(),
    bool? tintIcon,
    int? priority,
    bool? retroactive,
    bool? countOccurrences,
    String? countStyle,
    bool? tracksPresence,
    bool? perOccurrenceDescriptions,
    Value<bool?> showInDayRail = const Value.absent(),
    bool? assumeAbsent,
    Value<DateTime?> assumeAbsentFrom = const Value.absent(),
    bool? removeAfterAlert,
    bool? categoryAlerts,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
    Value<String?> sharedPair = const Value.absent(),
    Value<String?> sharedStamp = const Value.absent(),
  }) => CalendarEventRow(
    id: id ?? this.id,
    title: title ?? this.title,
    category: category ?? this.category,
    startDate: startDate ?? this.startDate,
    allDay: allDay ?? this.allDay,
    iconKey: iconKey.present ? iconKey.value : this.iconKey,
    ruleKind: ruleKind ?? this.ruleKind,
    rulePayload: rulePayload.present ? rulePayload.value : this.rulePayload,
    endDate: endDate.present ? endDate.value : this.endDate,
    startMinute: startMinute.present ? startMinute.value : this.startMinute,
    durationMinutes: durationMinutes.present
        ? durationMinutes.value
        : this.durationMinutes,
    description: description.present ? description.value : this.description,
    noteId: noteId.present ? noteId.value : this.noteId,
    colorValue: colorValue.present ? colorValue.value : this.colorValue,
    tintIcon: tintIcon ?? this.tintIcon,
    priority: priority ?? this.priority,
    retroactive: retroactive ?? this.retroactive,
    countOccurrences: countOccurrences ?? this.countOccurrences,
    countStyle: countStyle ?? this.countStyle,
    tracksPresence: tracksPresence ?? this.tracksPresence,
    perOccurrenceDescriptions:
        perOccurrenceDescriptions ?? this.perOccurrenceDescriptions,
    showInDayRail: showInDayRail.present
        ? showInDayRail.value
        : this.showInDayRail,
    assumeAbsent: assumeAbsent ?? this.assumeAbsent,
    assumeAbsentFrom: assumeAbsentFrom.present
        ? assumeAbsentFrom.value
        : this.assumeAbsentFrom,
    removeAfterAlert: removeAfterAlert ?? this.removeAfterAlert,
    categoryAlerts: categoryAlerts ?? this.categoryAlerts,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    sharedPair: sharedPair.present ? sharedPair.value : this.sharedPair,
    sharedStamp: sharedStamp.present ? sharedStamp.value : this.sharedStamp,
  );
  CalendarEventRow copyWithCompanion(CalendarEventsCompanion data) {
    return CalendarEventRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      category: data.category.present ? data.category.value : this.category,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      allDay: data.allDay.present ? data.allDay.value : this.allDay,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      ruleKind: data.ruleKind.present ? data.ruleKind.value : this.ruleKind,
      rulePayload: data.rulePayload.present
          ? data.rulePayload.value
          : this.rulePayload,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      startMinute: data.startMinute.present
          ? data.startMinute.value
          : this.startMinute,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      description: data.description.present
          ? data.description.value
          : this.description,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      colorValue: data.colorValue.present
          ? data.colorValue.value
          : this.colorValue,
      tintIcon: data.tintIcon.present ? data.tintIcon.value : this.tintIcon,
      priority: data.priority.present ? data.priority.value : this.priority,
      retroactive: data.retroactive.present
          ? data.retroactive.value
          : this.retroactive,
      countOccurrences: data.countOccurrences.present
          ? data.countOccurrences.value
          : this.countOccurrences,
      countStyle: data.countStyle.present
          ? data.countStyle.value
          : this.countStyle,
      tracksPresence: data.tracksPresence.present
          ? data.tracksPresence.value
          : this.tracksPresence,
      perOccurrenceDescriptions: data.perOccurrenceDescriptions.present
          ? data.perOccurrenceDescriptions.value
          : this.perOccurrenceDescriptions,
      showInDayRail: data.showInDayRail.present
          ? data.showInDayRail.value
          : this.showInDayRail,
      assumeAbsent: data.assumeAbsent.present
          ? data.assumeAbsent.value
          : this.assumeAbsent,
      assumeAbsentFrom: data.assumeAbsentFrom.present
          ? data.assumeAbsentFrom.value
          : this.assumeAbsentFrom,
      removeAfterAlert: data.removeAfterAlert.present
          ? data.removeAfterAlert.value
          : this.removeAfterAlert,
      categoryAlerts: data.categoryAlerts.present
          ? data.categoryAlerts.value
          : this.categoryAlerts,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      sharedPair: data.sharedPair.present
          ? data.sharedPair.value
          : this.sharedPair,
      sharedStamp: data.sharedStamp.present
          ? data.sharedStamp.value
          : this.sharedStamp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarEventRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('startDate: $startDate, ')
          ..write('allDay: $allDay, ')
          ..write('iconKey: $iconKey, ')
          ..write('ruleKind: $ruleKind, ')
          ..write('rulePayload: $rulePayload, ')
          ..write('endDate: $endDate, ')
          ..write('startMinute: $startMinute, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('description: $description, ')
          ..write('noteId: $noteId, ')
          ..write('colorValue: $colorValue, ')
          ..write('tintIcon: $tintIcon, ')
          ..write('priority: $priority, ')
          ..write('retroactive: $retroactive, ')
          ..write('countOccurrences: $countOccurrences, ')
          ..write('countStyle: $countStyle, ')
          ..write('tracksPresence: $tracksPresence, ')
          ..write('perOccurrenceDescriptions: $perOccurrenceDescriptions, ')
          ..write('showInDayRail: $showInDayRail, ')
          ..write('assumeAbsent: $assumeAbsent, ')
          ..write('assumeAbsentFrom: $assumeAbsentFrom, ')
          ..write('removeAfterAlert: $removeAfterAlert, ')
          ..write('categoryAlerts: $categoryAlerts, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('sharedPair: $sharedPair, ')
          ..write('sharedStamp: $sharedStamp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    title,
    category,
    startDate,
    allDay,
    iconKey,
    ruleKind,
    rulePayload,
    endDate,
    startMinute,
    durationMinutes,
    description,
    noteId,
    colorValue,
    tintIcon,
    priority,
    retroactive,
    countOccurrences,
    countStyle,
    tracksPresence,
    perOccurrenceDescriptions,
    showInDayRail,
    assumeAbsent,
    assumeAbsentFrom,
    removeAfterAlert,
    categoryAlerts,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    sharedPair,
    sharedStamp,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarEventRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.category == this.category &&
          other.startDate == this.startDate &&
          other.allDay == this.allDay &&
          other.iconKey == this.iconKey &&
          other.ruleKind == this.ruleKind &&
          other.rulePayload == this.rulePayload &&
          other.endDate == this.endDate &&
          other.startMinute == this.startMinute &&
          other.durationMinutes == this.durationMinutes &&
          other.description == this.description &&
          other.noteId == this.noteId &&
          other.colorValue == this.colorValue &&
          other.tintIcon == this.tintIcon &&
          other.priority == this.priority &&
          other.retroactive == this.retroactive &&
          other.countOccurrences == this.countOccurrences &&
          other.countStyle == this.countStyle &&
          other.tracksPresence == this.tracksPresence &&
          other.perOccurrenceDescriptions == this.perOccurrenceDescriptions &&
          other.showInDayRail == this.showInDayRail &&
          other.assumeAbsent == this.assumeAbsent &&
          other.assumeAbsentFrom == this.assumeAbsentFrom &&
          other.removeAfterAlert == this.removeAfterAlert &&
          other.categoryAlerts == this.categoryAlerts &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId &&
          other.sharedPair == this.sharedPair &&
          other.sharedStamp == this.sharedStamp);
}

class CalendarEventsCompanion extends UpdateCompanion<CalendarEventRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> category;
  final Value<DateTime> startDate;
  final Value<bool> allDay;
  final Value<String?> iconKey;
  final Value<String> ruleKind;
  final Value<String?> rulePayload;
  final Value<DateTime?> endDate;
  final Value<int?> startMinute;
  final Value<int?> durationMinutes;
  final Value<String?> description;
  final Value<String?> noteId;
  final Value<int?> colorValue;
  final Value<bool> tintIcon;
  final Value<int> priority;
  final Value<bool> retroactive;
  final Value<bool> countOccurrences;
  final Value<String> countStyle;
  final Value<bool> tracksPresence;
  final Value<bool> perOccurrenceDescriptions;
  final Value<bool?> showInDayRail;
  final Value<bool> assumeAbsent;
  final Value<DateTime?> assumeAbsentFrom;
  final Value<bool> removeAfterAlert;
  final Value<bool> categoryAlerts;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<String?> sharedPair;
  final Value<String?> sharedStamp;
  final Value<int> rowid;
  const CalendarEventsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.category = const Value.absent(),
    this.startDate = const Value.absent(),
    this.allDay = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.ruleKind = const Value.absent(),
    this.rulePayload = const Value.absent(),
    this.endDate = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.description = const Value.absent(),
    this.noteId = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.tintIcon = const Value.absent(),
    this.priority = const Value.absent(),
    this.retroactive = const Value.absent(),
    this.countOccurrences = const Value.absent(),
    this.countStyle = const Value.absent(),
    this.tracksPresence = const Value.absent(),
    this.perOccurrenceDescriptions = const Value.absent(),
    this.showInDayRail = const Value.absent(),
    this.assumeAbsent = const Value.absent(),
    this.assumeAbsentFrom = const Value.absent(),
    this.removeAfterAlert = const Value.absent(),
    this.categoryAlerts = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sharedPair = const Value.absent(),
    this.sharedStamp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarEventsCompanion.insert({
    required String id,
    required String title,
    required String category,
    required DateTime startDate,
    this.allDay = const Value.absent(),
    this.iconKey = const Value.absent(),
    required String ruleKind,
    this.rulePayload = const Value.absent(),
    this.endDate = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.description = const Value.absent(),
    this.noteId = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.tintIcon = const Value.absent(),
    this.priority = const Value.absent(),
    this.retroactive = const Value.absent(),
    this.countOccurrences = const Value.absent(),
    this.countStyle = const Value.absent(),
    this.tracksPresence = const Value.absent(),
    this.perOccurrenceDescriptions = const Value.absent(),
    this.showInDayRail = const Value.absent(),
    this.assumeAbsent = const Value.absent(),
    this.assumeAbsentFrom = const Value.absent(),
    this.removeAfterAlert = const Value.absent(),
    this.categoryAlerts = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sharedPair = const Value.absent(),
    this.sharedStamp = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       category = Value(category),
       startDate = Value(startDate),
       ruleKind = Value(ruleKind),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CalendarEventRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? category,
    Expression<DateTime>? startDate,
    Expression<bool>? allDay,
    Expression<String>? iconKey,
    Expression<String>? ruleKind,
    Expression<String>? rulePayload,
    Expression<DateTime>? endDate,
    Expression<int>? startMinute,
    Expression<int>? durationMinutes,
    Expression<String>? description,
    Expression<String>? noteId,
    Expression<int>? colorValue,
    Expression<bool>? tintIcon,
    Expression<int>? priority,
    Expression<bool>? retroactive,
    Expression<bool>? countOccurrences,
    Expression<String>? countStyle,
    Expression<bool>? tracksPresence,
    Expression<bool>? perOccurrenceDescriptions,
    Expression<bool>? showInDayRail,
    Expression<bool>? assumeAbsent,
    Expression<DateTime>? assumeAbsentFrom,
    Expression<bool>? removeAfterAlert,
    Expression<bool>? categoryAlerts,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<String>? sharedPair,
    Expression<String>? sharedStamp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (category != null) 'category': category,
      if (startDate != null) 'start_date': startDate,
      if (allDay != null) 'all_day': allDay,
      if (iconKey != null) 'icon_key': iconKey,
      if (ruleKind != null) 'rule_kind': ruleKind,
      if (rulePayload != null) 'rule_payload': rulePayload,
      if (endDate != null) 'end_date': endDate,
      if (startMinute != null) 'start_minute': startMinute,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (description != null) 'description': description,
      if (noteId != null) 'note_id': noteId,
      if (colorValue != null) 'color_value': colorValue,
      if (tintIcon != null) 'tint_icon': tintIcon,
      if (priority != null) 'priority': priority,
      if (retroactive != null) 'retroactive': retroactive,
      if (countOccurrences != null) 'count_occurrences': countOccurrences,
      if (countStyle != null) 'count_style': countStyle,
      if (tracksPresence != null) 'tracks_presence': tracksPresence,
      if (perOccurrenceDescriptions != null)
        'per_occurrence_descriptions': perOccurrenceDescriptions,
      if (showInDayRail != null) 'show_in_day_rail': showInDayRail,
      if (assumeAbsent != null) 'assume_absent': assumeAbsent,
      if (assumeAbsentFrom != null) 'assume_absent_from': assumeAbsentFrom,
      if (removeAfterAlert != null) 'remove_after_alert': removeAfterAlert,
      if (categoryAlerts != null) 'category_alerts': categoryAlerts,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (sharedPair != null) 'shared_pair': sharedPair,
      if (sharedStamp != null) 'shared_stamp': sharedStamp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarEventsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? category,
    Value<DateTime>? startDate,
    Value<bool>? allDay,
    Value<String?>? iconKey,
    Value<String>? ruleKind,
    Value<String?>? rulePayload,
    Value<DateTime?>? endDate,
    Value<int?>? startMinute,
    Value<int?>? durationMinutes,
    Value<String?>? description,
    Value<String?>? noteId,
    Value<int?>? colorValue,
    Value<bool>? tintIcon,
    Value<int>? priority,
    Value<bool>? retroactive,
    Value<bool>? countOccurrences,
    Value<String>? countStyle,
    Value<bool>? tracksPresence,
    Value<bool>? perOccurrenceDescriptions,
    Value<bool?>? showInDayRail,
    Value<bool>? assumeAbsent,
    Value<DateTime?>? assumeAbsentFrom,
    Value<bool>? removeAfterAlert,
    Value<bool>? categoryAlerts,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<String?>? sharedPair,
    Value<String?>? sharedStamp,
    Value<int>? rowid,
  }) {
    return CalendarEventsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      startDate: startDate ?? this.startDate,
      allDay: allDay ?? this.allDay,
      iconKey: iconKey ?? this.iconKey,
      ruleKind: ruleKind ?? this.ruleKind,
      rulePayload: rulePayload ?? this.rulePayload,
      endDate: endDate ?? this.endDate,
      startMinute: startMinute ?? this.startMinute,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      description: description ?? this.description,
      noteId: noteId ?? this.noteId,
      colorValue: colorValue ?? this.colorValue,
      tintIcon: tintIcon ?? this.tintIcon,
      priority: priority ?? this.priority,
      retroactive: retroactive ?? this.retroactive,
      countOccurrences: countOccurrences ?? this.countOccurrences,
      countStyle: countStyle ?? this.countStyle,
      tracksPresence: tracksPresence ?? this.tracksPresence,
      perOccurrenceDescriptions:
          perOccurrenceDescriptions ?? this.perOccurrenceDescriptions,
      showInDayRail: showInDayRail ?? this.showInDayRail,
      assumeAbsent: assumeAbsent ?? this.assumeAbsent,
      assumeAbsentFrom: assumeAbsentFrom ?? this.assumeAbsentFrom,
      removeAfterAlert: removeAfterAlert ?? this.removeAfterAlert,
      categoryAlerts: categoryAlerts ?? this.categoryAlerts,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      sharedPair: sharedPair ?? this.sharedPair,
      sharedStamp: sharedStamp ?? this.sharedStamp,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<DateTime>(startDate.value);
    }
    if (allDay.present) {
      map['all_day'] = Variable<bool>(allDay.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (ruleKind.present) {
      map['rule_kind'] = Variable<String>(ruleKind.value);
    }
    if (rulePayload.present) {
      map['rule_payload'] = Variable<String>(rulePayload.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<DateTime>(endDate.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<String>(noteId.value);
    }
    if (colorValue.present) {
      map['color_value'] = Variable<int>(colorValue.value);
    }
    if (tintIcon.present) {
      map['tint_icon'] = Variable<bool>(tintIcon.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (retroactive.present) {
      map['retroactive'] = Variable<bool>(retroactive.value);
    }
    if (countOccurrences.present) {
      map['count_occurrences'] = Variable<bool>(countOccurrences.value);
    }
    if (countStyle.present) {
      map['count_style'] = Variable<String>(countStyle.value);
    }
    if (tracksPresence.present) {
      map['tracks_presence'] = Variable<bool>(tracksPresence.value);
    }
    if (perOccurrenceDescriptions.present) {
      map['per_occurrence_descriptions'] = Variable<bool>(
        perOccurrenceDescriptions.value,
      );
    }
    if (showInDayRail.present) {
      map['show_in_day_rail'] = Variable<bool>(showInDayRail.value);
    }
    if (assumeAbsent.present) {
      map['assume_absent'] = Variable<bool>(assumeAbsent.value);
    }
    if (assumeAbsentFrom.present) {
      map['assume_absent_from'] = Variable<DateTime>(assumeAbsentFrom.value);
    }
    if (removeAfterAlert.present) {
      map['remove_after_alert'] = Variable<bool>(removeAfterAlert.value);
    }
    if (categoryAlerts.present) {
      map['category_alerts'] = Variable<bool>(categoryAlerts.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (sharedPair.present) {
      map['shared_pair'] = Variable<String>(sharedPair.value);
    }
    if (sharedStamp.present) {
      map['shared_stamp'] = Variable<String>(sharedStamp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarEventsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('startDate: $startDate, ')
          ..write('allDay: $allDay, ')
          ..write('iconKey: $iconKey, ')
          ..write('ruleKind: $ruleKind, ')
          ..write('rulePayload: $rulePayload, ')
          ..write('endDate: $endDate, ')
          ..write('startMinute: $startMinute, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('description: $description, ')
          ..write('noteId: $noteId, ')
          ..write('colorValue: $colorValue, ')
          ..write('tintIcon: $tintIcon, ')
          ..write('priority: $priority, ')
          ..write('retroactive: $retroactive, ')
          ..write('countOccurrences: $countOccurrences, ')
          ..write('countStyle: $countStyle, ')
          ..write('tracksPresence: $tracksPresence, ')
          ..write('perOccurrenceDescriptions: $perOccurrenceDescriptions, ')
          ..write('showInDayRail: $showInDayRail, ')
          ..write('assumeAbsent: $assumeAbsent, ')
          ..write('assumeAbsentFrom: $assumeAbsentFrom, ')
          ..write('removeAfterAlert: $removeAfterAlert, ')
          ..write('categoryAlerts: $categoryAlerts, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('sharedPair: $sharedPair, ')
          ..write('sharedStamp: $sharedStamp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PublicHolidaysTableTable extends PublicHolidaysTable
    with TableInfo<$PublicHolidaysTableTable, PublicHolidayRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PublicHolidaysTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileMeta = const VerificationMeta(
    'profile',
  );
  @override
  late final GeneratedColumn<String> profile = GeneratedColumn<String>(
    'profile',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('generic'),
  );
  static const VerificationMeta _customLabelMeta = const VerificationMeta(
    'customLabel',
  );
  @override
  late final GeneratedColumn<String> customLabel = GeneratedColumn<String>(
    'custom_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suppressedMeta = const VerificationMeta(
    'suppressed',
  );
  @override
  late final GeneratedColumn<bool> suppressed = GeneratedColumn<bool>(
    'suppressed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("suppressed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    date,
    nameKey,
    profile,
    customLabel,
    suppressed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'public_holidays';
  @override
  VerificationContext validateIntegrity(
    Insertable<PublicHolidayRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_nameKeyMeta);
    }
    if (data.containsKey('profile')) {
      context.handle(
        _profileMeta,
        profile.isAcceptableOrUnknown(data['profile']!, _profileMeta),
      );
    }
    if (data.containsKey('custom_label')) {
      context.handle(
        _customLabelMeta,
        customLabel.isAcceptableOrUnknown(
          data['custom_label']!,
          _customLabelMeta,
        ),
      );
    }
    if (data.containsKey('suppressed')) {
      context.handle(
        _suppressedMeta,
        suppressed.isAcceptableOrUnknown(data['suppressed']!, _suppressedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {date, nameKey};
  @override
  PublicHolidayRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PublicHolidayRow(
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
      profile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile'],
      )!,
      customLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_label'],
      ),
      suppressed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}suppressed'],
      )!,
    );
  }

  @override
  $PublicHolidaysTableTable createAlias(String alias) {
    return $PublicHolidaysTableTable(attachedDatabase, alias);
  }
}

class PublicHolidayRow extends DataClass
    implements Insertable<PublicHolidayRow> {
  /// UTC date-only (year, month, day).
  final DateTime date;
  final String nameKey;

  /// Owning `HolidayProfile.name` for built-in rows, or the sentinel
  /// `custom` for user-added rows. Defaulted in SQL so legacy rows from
  /// schema versions ≤ 12 (which had no profile concept) cleanly back-fill
  /// to the historical Catholic-leaning seed set.
  final String profile;
  final String? customLabel;

  /// User-suppressed for this specific dated row. Built-in rows are kept
  /// (not deleted) when suppressed, precisely so the seeder's
  /// insert-if-missing pass never resurrects them on the next app start
  /// or after a backup restore; `PublicHolidayService._load()` skips
  /// suppressed rows when building the lookup cache. Custom rows are
  /// still hard-deleted on removal since there is no re-seed to defend
  /// against. Defaults to `false` so existing rows are unaffected.
  final bool suppressed;
  const PublicHolidayRow({
    required this.date,
    required this.nameKey,
    required this.profile,
    this.customLabel,
    required this.suppressed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['date'] = Variable<DateTime>(date);
    map['name_key'] = Variable<String>(nameKey);
    map['profile'] = Variable<String>(profile);
    if (!nullToAbsent || customLabel != null) {
      map['custom_label'] = Variable<String>(customLabel);
    }
    map['suppressed'] = Variable<bool>(suppressed);
    return map;
  }

  PublicHolidaysTableCompanion toCompanion(bool nullToAbsent) {
    return PublicHolidaysTableCompanion(
      date: Value(date),
      nameKey: Value(nameKey),
      profile: Value(profile),
      customLabel: customLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(customLabel),
      suppressed: Value(suppressed),
    );
  }

  factory PublicHolidayRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PublicHolidayRow(
      date: serializer.fromJson<DateTime>(json['date']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
      profile: serializer.fromJson<String>(json['profile']),
      customLabel: serializer.fromJson<String?>(json['customLabel']),
      suppressed: serializer.fromJson<bool>(json['suppressed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'date': serializer.toJson<DateTime>(date),
      'nameKey': serializer.toJson<String>(nameKey),
      'profile': serializer.toJson<String>(profile),
      'customLabel': serializer.toJson<String?>(customLabel),
      'suppressed': serializer.toJson<bool>(suppressed),
    };
  }

  PublicHolidayRow copyWith({
    DateTime? date,
    String? nameKey,
    String? profile,
    Value<String?> customLabel = const Value.absent(),
    bool? suppressed,
  }) => PublicHolidayRow(
    date: date ?? this.date,
    nameKey: nameKey ?? this.nameKey,
    profile: profile ?? this.profile,
    customLabel: customLabel.present ? customLabel.value : this.customLabel,
    suppressed: suppressed ?? this.suppressed,
  );
  PublicHolidayRow copyWithCompanion(PublicHolidaysTableCompanion data) {
    return PublicHolidayRow(
      date: data.date.present ? data.date.value : this.date,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
      profile: data.profile.present ? data.profile.value : this.profile,
      customLabel: data.customLabel.present
          ? data.customLabel.value
          : this.customLabel,
      suppressed: data.suppressed.present
          ? data.suppressed.value
          : this.suppressed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PublicHolidayRow(')
          ..write('date: $date, ')
          ..write('nameKey: $nameKey, ')
          ..write('profile: $profile, ')
          ..write('customLabel: $customLabel, ')
          ..write('suppressed: $suppressed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(date, nameKey, profile, customLabel, suppressed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PublicHolidayRow &&
          other.date == this.date &&
          other.nameKey == this.nameKey &&
          other.profile == this.profile &&
          other.customLabel == this.customLabel &&
          other.suppressed == this.suppressed);
}

class PublicHolidaysTableCompanion extends UpdateCompanion<PublicHolidayRow> {
  final Value<DateTime> date;
  final Value<String> nameKey;
  final Value<String> profile;
  final Value<String?> customLabel;
  final Value<bool> suppressed;
  final Value<int> rowid;
  const PublicHolidaysTableCompanion({
    this.date = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.profile = const Value.absent(),
    this.customLabel = const Value.absent(),
    this.suppressed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PublicHolidaysTableCompanion.insert({
    required DateTime date,
    required String nameKey,
    this.profile = const Value.absent(),
    this.customLabel = const Value.absent(),
    this.suppressed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : date = Value(date),
       nameKey = Value(nameKey);
  static Insertable<PublicHolidayRow> custom({
    Expression<DateTime>? date,
    Expression<String>? nameKey,
    Expression<String>? profile,
    Expression<String>? customLabel,
    Expression<bool>? suppressed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (date != null) 'date': date,
      if (nameKey != null) 'name_key': nameKey,
      if (profile != null) 'profile': profile,
      if (customLabel != null) 'custom_label': customLabel,
      if (suppressed != null) 'suppressed': suppressed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PublicHolidaysTableCompanion copyWith({
    Value<DateTime>? date,
    Value<String>? nameKey,
    Value<String>? profile,
    Value<String?>? customLabel,
    Value<bool>? suppressed,
    Value<int>? rowid,
  }) {
    return PublicHolidaysTableCompanion(
      date: date ?? this.date,
      nameKey: nameKey ?? this.nameKey,
      profile: profile ?? this.profile,
      customLabel: customLabel ?? this.customLabel,
      suppressed: suppressed ?? this.suppressed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (profile.present) {
      map['profile'] = Variable<String>(profile.value);
    }
    if (customLabel.present) {
      map['custom_label'] = Variable<String>(customLabel.value);
    }
    if (suppressed.present) {
      map['suppressed'] = Variable<bool>(suppressed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PublicHolidaysTableCompanion(')
          ..write('date: $date, ')
          ..write('nameKey: $nameKey, ')
          ..write('profile: $profile, ')
          ..write('customLabel: $customLabel, ')
          ..write('suppressed: $suppressed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarCategoriesTable extends CalendarCategories
    with TableInfo<$CalendarCategoriesTable, CalendarCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorValueMeta = const VerificationMeta(
    'colorValue',
  );
  @override
  late final GeneratedColumn<int> colorValue = GeneratedColumn<int>(
    'color_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isBuiltInMeta = const VerificationMeta(
    'isBuiltIn',
  );
  @override
  late final GeneratedColumn<bool> isBuiltIn = GeneratedColumn<bool>(
    'is_built_in',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_built_in" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isHiddenMeta = const VerificationMeta(
    'isHidden',
  );
  @override
  late final GeneratedColumn<bool> isHidden = GeneratedColumn<bool>(
    'is_hidden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_hidden" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedPairMeta = const VerificationMeta(
    'sharedPair',
  );
  @override
  late final GeneratedColumn<String> sharedPair = GeneratedColumn<String>(
    'shared_pair',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sharedStampMeta = const VerificationMeta(
    'sharedStamp',
  );
  @override
  late final GeneratedColumn<String> sharedStamp = GeneratedColumn<String>(
    'shared_stamp',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    colorValue,
    iconKey,
    sortOrder,
    isBuiltIn,
    isHidden,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    sharedPair,
    sharedStamp,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalendarCategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color_value')) {
      context.handle(
        _colorValueMeta,
        colorValue.isAcceptableOrUnknown(data['color_value']!, _colorValueMeta),
      );
    } else if (isInserting) {
      context.missing(_colorValueMeta);
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_iconKeyMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('is_built_in')) {
      context.handle(
        _isBuiltInMeta,
        isBuiltIn.isAcceptableOrUnknown(data['is_built_in']!, _isBuiltInMeta),
      );
    }
    if (data.containsKey('is_hidden')) {
      context.handle(
        _isHiddenMeta,
        isHidden.isAcceptableOrUnknown(data['is_hidden']!, _isHiddenMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('shared_pair')) {
      context.handle(
        _sharedPairMeta,
        sharedPair.isAcceptableOrUnknown(data['shared_pair']!, _sharedPairMeta),
      );
    }
    if (data.containsKey('shared_stamp')) {
      context.handle(
        _sharedStampMeta,
        sharedStamp.isAcceptableOrUnknown(
          data['shared_stamp']!,
          _sharedStampMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CalendarCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarCategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      colorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_value'],
      )!,
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      isBuiltIn: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_built_in'],
      )!,
      isHidden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_hidden'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      sharedPair: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_pair'],
      ),
      sharedStamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shared_stamp'],
      ),
    );
  }

  @override
  $CalendarCategoriesTable createAlias(String alias) {
    return $CalendarCategoriesTable(attachedDatabase, alias);
  }
}

class CalendarCategoryRow extends DataClass
    implements Insertable<CalendarCategoryRow> {
  final String id;
  final String name;

  /// 32-bit ARGB color value.
  final int colorValue;

  /// Key into the `CalendarIcons` palette.
  final String iconKey;
  final int sortOrder;
  final bool isBuiltIn;

  /// Archived: dropped from the pickers and the filter surfaces, but still
  /// resolvable, so events already carrying it keep their own colour instead
  /// of falling through to `other`. Distinct from the calendar page's
  /// transient `hiddenCategoryIds` render filter, which is not persisted.
  final bool isHidden;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The `calendar_events` block (**v43**): added to a populated table, so the
  /// identity pair carries the `''` default SQLite's `ADD COLUMN NOT NULL`
  /// demands, and the migration backfills it in the same run. All stamping
  /// lives in `CalendarCategoryDao`.
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;

  /// The pair this category is shared into (**v56**,
  /// `docs/cloud-share-surfaces-roadmap.md` §7); NULL for a private one. Its
  /// events carry no mark for it: an event without a mark of its own is
  /// shared as its live category is, now and whenever it is added later.
  final String? sharedPair;

  /// The stamp of the write that last set or cleared [sharedPair] (**v56**),
  /// the register `calendar_events.shared_stamp` is: a merge keeps the mark
  /// with the newer stamp whichever side's row wins.
  final String? sharedStamp;
  const CalendarCategoryRow({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.iconKey,
    required this.sortOrder,
    required this.isBuiltIn,
    required this.isHidden,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
    this.sharedPair,
    this.sharedStamp,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['color_value'] = Variable<int>(colorValue);
    map['icon_key'] = Variable<String>(iconKey);
    map['sort_order'] = Variable<int>(sortOrder);
    map['is_built_in'] = Variable<bool>(isBuiltIn);
    map['is_hidden'] = Variable<bool>(isHidden);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    if (!nullToAbsent || sharedPair != null) {
      map['shared_pair'] = Variable<String>(sharedPair);
    }
    if (!nullToAbsent || sharedStamp != null) {
      map['shared_stamp'] = Variable<String>(sharedStamp);
    }
    return map;
  }

  CalendarCategoriesCompanion toCompanion(bool nullToAbsent) {
    return CalendarCategoriesCompanion(
      id: Value(id),
      name: Value(name),
      colorValue: Value(colorValue),
      iconKey: Value(iconKey),
      sortOrder: Value(sortOrder),
      isBuiltIn: Value(isBuiltIn),
      isHidden: Value(isHidden),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      sharedPair: sharedPair == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedPair),
      sharedStamp: sharedStamp == null && nullToAbsent
          ? const Value.absent()
          : Value(sharedStamp),
    );
  }

  factory CalendarCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarCategoryRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      colorValue: serializer.fromJson<int>(json['colorValue']),
      iconKey: serializer.fromJson<String>(json['iconKey']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      isBuiltIn: serializer.fromJson<bool>(json['isBuiltIn']),
      isHidden: serializer.fromJson<bool>(json['isHidden']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      sharedPair: serializer.fromJson<String?>(json['sharedPair']),
      sharedStamp: serializer.fromJson<String?>(json['sharedStamp']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'colorValue': serializer.toJson<int>(colorValue),
      'iconKey': serializer.toJson<String>(iconKey),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'isBuiltIn': serializer.toJson<bool>(isBuiltIn),
      'isHidden': serializer.toJson<bool>(isHidden),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
      'sharedPair': serializer.toJson<String?>(sharedPair),
      'sharedStamp': serializer.toJson<String?>(sharedStamp),
    };
  }

  CalendarCategoryRow copyWith({
    String? id,
    String? name,
    int? colorValue,
    String? iconKey,
    int? sortOrder,
    bool? isBuiltIn,
    bool? isHidden,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
    Value<String?> sharedPair = const Value.absent(),
    Value<String?> sharedStamp = const Value.absent(),
  }) => CalendarCategoryRow(
    id: id ?? this.id,
    name: name ?? this.name,
    colorValue: colorValue ?? this.colorValue,
    iconKey: iconKey ?? this.iconKey,
    sortOrder: sortOrder ?? this.sortOrder,
    isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    isHidden: isHidden ?? this.isHidden,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    sharedPair: sharedPair.present ? sharedPair.value : this.sharedPair,
    sharedStamp: sharedStamp.present ? sharedStamp.value : this.sharedStamp,
  );
  CalendarCategoryRow copyWithCompanion(CalendarCategoriesCompanion data) {
    return CalendarCategoryRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      colorValue: data.colorValue.present
          ? data.colorValue.value
          : this.colorValue,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isBuiltIn: data.isBuiltIn.present ? data.isBuiltIn.value : this.isBuiltIn,
      isHidden: data.isHidden.present ? data.isHidden.value : this.isHidden,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      sharedPair: data.sharedPair.present
          ? data.sharedPair.value
          : this.sharedPair,
      sharedStamp: data.sharedStamp.present
          ? data.sharedStamp.value
          : this.sharedStamp,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarCategoryRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorValue: $colorValue, ')
          ..write('iconKey: $iconKey, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isBuiltIn: $isBuiltIn, ')
          ..write('isHidden: $isHidden, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('sharedPair: $sharedPair, ')
          ..write('sharedStamp: $sharedStamp')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    colorValue,
    iconKey,
    sortOrder,
    isBuiltIn,
    isHidden,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    sharedPair,
    sharedStamp,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarCategoryRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.colorValue == this.colorValue &&
          other.iconKey == this.iconKey &&
          other.sortOrder == this.sortOrder &&
          other.isBuiltIn == this.isBuiltIn &&
          other.isHidden == this.isHidden &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId &&
          other.sharedPair == this.sharedPair &&
          other.sharedStamp == this.sharedStamp);
}

class CalendarCategoriesCompanion extends UpdateCompanion<CalendarCategoryRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<int> colorValue;
  final Value<String> iconKey;
  final Value<int> sortOrder;
  final Value<bool> isBuiltIn;
  final Value<bool> isHidden;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<String?> sharedPair;
  final Value<String?> sharedStamp;
  final Value<int> rowid;
  const CalendarCategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isBuiltIn = const Value.absent(),
    this.isHidden = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sharedPair = const Value.absent(),
    this.sharedStamp = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarCategoriesCompanion.insert({
    required String id,
    required String name,
    required int colorValue,
    required String iconKey,
    this.sortOrder = const Value.absent(),
    this.isBuiltIn = const Value.absent(),
    this.isHidden = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sharedPair = const Value.absent(),
    this.sharedStamp = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       colorValue = Value(colorValue),
       iconKey = Value(iconKey),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CalendarCategoryRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<int>? colorValue,
    Expression<String>? iconKey,
    Expression<int>? sortOrder,
    Expression<bool>? isBuiltIn,
    Expression<bool>? isHidden,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<String>? sharedPair,
    Expression<String>? sharedStamp,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (colorValue != null) 'color_value': colorValue,
      if (iconKey != null) 'icon_key': iconKey,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isBuiltIn != null) 'is_built_in': isBuiltIn,
      if (isHidden != null) 'is_hidden': isHidden,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (sharedPair != null) 'shared_pair': sharedPair,
      if (sharedStamp != null) 'shared_stamp': sharedStamp,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarCategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<int>? colorValue,
    Value<String>? iconKey,
    Value<int>? sortOrder,
    Value<bool>? isBuiltIn,
    Value<bool>? isHidden,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<String?>? sharedPair,
    Value<String?>? sharedStamp,
    Value<int>? rowid,
  }) {
    return CalendarCategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      sortOrder: sortOrder ?? this.sortOrder,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      isHidden: isHidden ?? this.isHidden,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      sharedPair: sharedPair ?? this.sharedPair,
      sharedStamp: sharedStamp ?? this.sharedStamp,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (colorValue.present) {
      map['color_value'] = Variable<int>(colorValue.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (isBuiltIn.present) {
      map['is_built_in'] = Variable<bool>(isBuiltIn.value);
    }
    if (isHidden.present) {
      map['is_hidden'] = Variable<bool>(isHidden.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (sharedPair.present) {
      map['shared_pair'] = Variable<String>(sharedPair.value);
    }
    if (sharedStamp.present) {
      map['shared_stamp'] = Variable<String>(sharedStamp.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorValue: $colorValue, ')
          ..write('iconKey: $iconKey, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isBuiltIn: $isBuiltIn, ')
          ..write('isHidden: $isHidden, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('sharedPair: $sharedPair, ')
          ..write('sharedStamp: $sharedStamp, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventOccurrenceDescriptionsTable extends EventOccurrenceDescriptions
    with TableInfo<$EventOccurrenceDescriptionsTable, EventOccurrenceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventOccurrenceDescriptionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    day,
    description,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_event_occurrences';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventOccurrenceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_descriptionMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId, day};
  @override
  EventOccurrenceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventOccurrenceRow(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $EventOccurrenceDescriptionsTable createAlias(String alias) {
    return $EventOccurrenceDescriptionsTable(attachedDatabase, alias);
  }
}

class EventOccurrenceRow extends DataClass
    implements Insertable<EventOccurrenceRow> {
  final String eventId;

  /// UTC date-only (year, month, day).
  final DateTime day;

  /// Materialized markdown source for this one occurrence. Non-nullable: the
  /// row's existence is the override, and an empty string is a meaningful
  /// value (see the class doc).
  final String description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const EventOccurrenceRow({
    required this.eventId,
    required this.day,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['day'] = Variable<DateTime>(day);
    map['description'] = Variable<String>(description);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  EventOccurrenceDescriptionsCompanion toCompanion(bool nullToAbsent) {
    return EventOccurrenceDescriptionsCompanion(
      eventId: Value(eventId),
      day: Value(day),
      description: Value(description),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory EventOccurrenceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventOccurrenceRow(
      eventId: serializer.fromJson<String>(json['eventId']),
      day: serializer.fromJson<DateTime>(json['day']),
      description: serializer.fromJson<String>(json['description']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'day': serializer.toJson<DateTime>(day),
      'description': serializer.toJson<String>(description),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  EventOccurrenceRow copyWith({
    String? eventId,
    DateTime? day,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => EventOccurrenceRow(
    eventId: eventId ?? this.eventId,
    day: day ?? this.day,
    description: description ?? this.description,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  EventOccurrenceRow copyWithCompanion(
    EventOccurrenceDescriptionsCompanion data,
  ) {
    return EventOccurrenceRow(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      day: data.day.present ? data.day.value : this.day,
      description: data.description.present
          ? data.description.value
          : this.description,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventOccurrenceRow(')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('description: $description, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    eventId,
    day,
    description,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventOccurrenceRow &&
          other.eventId == this.eventId &&
          other.day == this.day &&
          other.description == this.description &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class EventOccurrenceDescriptionsCompanion
    extends UpdateCompanion<EventOccurrenceRow> {
  final Value<String> eventId;
  final Value<DateTime> day;
  final Value<String> description;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const EventOccurrenceDescriptionsCompanion({
    this.eventId = const Value.absent(),
    this.day = const Value.absent(),
    this.description = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventOccurrenceDescriptionsCompanion.insert({
    required String eventId,
    required DateTime day,
    required String description,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       day = Value(day),
       description = Value(description),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<EventOccurrenceRow> custom({
    Expression<String>? eventId,
    Expression<DateTime>? day,
    Expression<String>? description,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (day != null) 'day': day,
      if (description != null) 'description': description,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventOccurrenceDescriptionsCompanion copyWith({
    Value<String>? eventId,
    Value<DateTime>? day,
    Value<String>? description,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return EventOccurrenceDescriptionsCompanion(
      eventId: eventId ?? this.eventId,
      day: day ?? this.day,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventOccurrenceDescriptionsCompanion(')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('description: $description, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventAbsencesTable extends EventAbsences
    with TableInfo<$EventAbsencesTable, EventAbsenceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventAbsencesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('missed'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    day,
    status,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_event_absences';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventAbsenceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId, day};
  @override
  EventAbsenceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventAbsenceRow(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $EventAbsencesTable createAlias(String alias) {
    return $EventAbsencesTable(attachedDatabase, alias);
  }
}

class EventAbsenceRow extends DataClass implements Insertable<EventAbsenceRow> {
  final String eventId;

  /// UTC date-only (year, month, day).
  final DateTime day;

  /// `PresenceStatus.name` — `missed` (the pre-v37 meaning of every row, and
  /// the default) or `present`. Unknown values decode to `missed`; no `CHECK`
  /// clause, matching the other additive columns in this schema.
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const EventAbsenceRow({
    required this.eventId,
    required this.day,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['day'] = Variable<DateTime>(day);
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  EventAbsencesCompanion toCompanion(bool nullToAbsent) {
    return EventAbsencesCompanion(
      eventId: Value(eventId),
      day: Value(day),
      status: Value(status),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory EventAbsenceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventAbsenceRow(
      eventId: serializer.fromJson<String>(json['eventId']),
      day: serializer.fromJson<DateTime>(json['day']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'day': serializer.toJson<DateTime>(day),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  EventAbsenceRow copyWith({
    String? eventId,
    DateTime? day,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => EventAbsenceRow(
    eventId: eventId ?? this.eventId,
    day: day ?? this.day,
    status: status ?? this.status,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  EventAbsenceRow copyWithCompanion(EventAbsencesCompanion data) {
    return EventAbsenceRow(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      day: data.day.present ? data.day.value : this.day,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventAbsenceRow(')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    eventId,
    day,
    status,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventAbsenceRow &&
          other.eventId == this.eventId &&
          other.day == this.day &&
          other.status == this.status &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class EventAbsencesCompanion extends UpdateCompanion<EventAbsenceRow> {
  final Value<String> eventId;
  final Value<DateTime> day;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const EventAbsencesCompanion({
    this.eventId = const Value.absent(),
    this.day = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventAbsencesCompanion.insert({
    required String eventId,
    required DateTime day,
    this.status = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       day = Value(day),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<EventAbsenceRow> custom({
    Expression<String>? eventId,
    Expression<DateTime>? day,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (day != null) 'day': day,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventAbsencesCompanion copyWith({
    Value<String>? eventId,
    Value<DateTime>? day,
    Value<String>? status,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return EventAbsencesCompanion(
      eventId: eventId ?? this.eventId,
      day: day ?? this.day,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventAbsencesCompanion(')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventTemplatesTable extends EventTemplates
    with TableInfo<$EventTemplatesTable, EventTemplateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventTemplatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _ruleKindMeta = const VerificationMeta(
    'ruleKind',
  );
  @override
  late final GeneratedColumn<String> ruleKind = GeneratedColumn<String>(
    'rule_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('oneTime'),
  );
  static const VerificationMeta _rulePayloadMeta = const VerificationMeta(
    'rulePayload',
  );
  @override
  late final GeneratedColumn<String> rulePayload = GeneratedColumn<String>(
    'rule_payload',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startMinuteMeta = const VerificationMeta(
    'startMinute',
  );
  @override
  late final GeneratedColumn<int> startMinute = GeneratedColumn<int>(
    'start_minute',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMinutesMeta = const VerificationMeta(
    'durationMinutes',
  );
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
    'duration_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _iconKeyMeta = const VerificationMeta(
    'iconKey',
  );
  @override
  late final GeneratedColumn<String> iconKey = GeneratedColumn<String>(
    'icon_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _colorValueMeta = const VerificationMeta(
    'colorValue',
  );
  @override
  late final GeneratedColumn<int> colorValue = GeneratedColumn<int>(
    'color_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tintIconMeta = const VerificationMeta(
    'tintIcon',
  );
  @override
  late final GeneratedColumn<bool> tintIcon = GeneratedColumn<bool>(
    'tint_icon',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("tint_icon" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3),
  );
  static const VerificationMeta _retroactiveMeta = const VerificationMeta(
    'retroactive',
  );
  @override
  late final GeneratedColumn<bool> retroactive = GeneratedColumn<bool>(
    'retroactive',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("retroactive" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _countOccurrencesMeta = const VerificationMeta(
    'countOccurrences',
  );
  @override
  late final GeneratedColumn<bool> countOccurrences = GeneratedColumn<bool>(
    'count_occurrences',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("count_occurrences" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _countStyleMeta = const VerificationMeta(
    'countStyle',
  );
  @override
  late final GeneratedColumn<String> countStyle = GeneratedColumn<String>(
    'count_style',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('numbered'),
  );
  static const VerificationMeta _tracksPresenceMeta = const VerificationMeta(
    'tracksPresence',
  );
  @override
  late final GeneratedColumn<bool> tracksPresence = GeneratedColumn<bool>(
    'tracks_presence',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("tracks_presence" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _assumeAbsentMeta = const VerificationMeta(
    'assumeAbsent',
  );
  @override
  late final GeneratedColumn<bool> assumeAbsent = GeneratedColumn<bool>(
    'assume_absent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("assume_absent" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _perOccurrenceDescriptionsMeta =
      const VerificationMeta('perOccurrenceDescriptions');
  @override
  late final GeneratedColumn<bool> perOccurrenceDescriptions =
      GeneratedColumn<bool>(
        'per_occurrence_descriptions',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("per_occurrence_descriptions" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    category,
    sortOrder,
    ruleKind,
    rulePayload,
    startMinute,
    durationMinutes,
    description,
    iconKey,
    colorValue,
    tintIcon,
    priority,
    retroactive,
    countOccurrences,
    countStyle,
    tracksPresence,
    assumeAbsent,
    perOccurrenceDescriptions,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_event_templates';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventTemplateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('rule_kind')) {
      context.handle(
        _ruleKindMeta,
        ruleKind.isAcceptableOrUnknown(data['rule_kind']!, _ruleKindMeta),
      );
    }
    if (data.containsKey('rule_payload')) {
      context.handle(
        _rulePayloadMeta,
        rulePayload.isAcceptableOrUnknown(
          data['rule_payload']!,
          _rulePayloadMeta,
        ),
      );
    }
    if (data.containsKey('start_minute')) {
      context.handle(
        _startMinuteMeta,
        startMinute.isAcceptableOrUnknown(
          data['start_minute']!,
          _startMinuteMeta,
        ),
      );
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
        _durationMinutesMeta,
        durationMinutes.isAcceptableOrUnknown(
          data['duration_minutes']!,
          _durationMinutesMeta,
        ),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('icon_key')) {
      context.handle(
        _iconKeyMeta,
        iconKey.isAcceptableOrUnknown(data['icon_key']!, _iconKeyMeta),
      );
    }
    if (data.containsKey('color_value')) {
      context.handle(
        _colorValueMeta,
        colorValue.isAcceptableOrUnknown(data['color_value']!, _colorValueMeta),
      );
    }
    if (data.containsKey('tint_icon')) {
      context.handle(
        _tintIconMeta,
        tintIcon.isAcceptableOrUnknown(data['tint_icon']!, _tintIconMeta),
      );
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('retroactive')) {
      context.handle(
        _retroactiveMeta,
        retroactive.isAcceptableOrUnknown(
          data['retroactive']!,
          _retroactiveMeta,
        ),
      );
    }
    if (data.containsKey('count_occurrences')) {
      context.handle(
        _countOccurrencesMeta,
        countOccurrences.isAcceptableOrUnknown(
          data['count_occurrences']!,
          _countOccurrencesMeta,
        ),
      );
    }
    if (data.containsKey('count_style')) {
      context.handle(
        _countStyleMeta,
        countStyle.isAcceptableOrUnknown(data['count_style']!, _countStyleMeta),
      );
    }
    if (data.containsKey('tracks_presence')) {
      context.handle(
        _tracksPresenceMeta,
        tracksPresence.isAcceptableOrUnknown(
          data['tracks_presence']!,
          _tracksPresenceMeta,
        ),
      );
    }
    if (data.containsKey('assume_absent')) {
      context.handle(
        _assumeAbsentMeta,
        assumeAbsent.isAcceptableOrUnknown(
          data['assume_absent']!,
          _assumeAbsentMeta,
        ),
      );
    }
    if (data.containsKey('per_occurrence_descriptions')) {
      context.handle(
        _perOccurrenceDescriptionsMeta,
        perOccurrenceDescriptions.isAcceptableOrUnknown(
          data['per_occurrence_descriptions']!,
          _perOccurrenceDescriptionsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventTemplateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventTemplateRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      ruleKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_kind'],
      )!,
      rulePayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_payload'],
      ),
      startMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_minute'],
      ),
      durationMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_minutes'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      iconKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_key'],
      ),
      colorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_value'],
      ),
      tintIcon: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}tint_icon'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      retroactive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}retroactive'],
      )!,
      countOccurrences: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}count_occurrences'],
      )!,
      countStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}count_style'],
      )!,
      tracksPresence: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}tracks_presence'],
      )!,
      assumeAbsent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}assume_absent'],
      )!,
      perOccurrenceDescriptions: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}per_occurrence_descriptions'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $EventTemplatesTable createAlias(String alias) {
    return $EventTemplatesTable(attachedDatabase, alias);
  }
}

class EventTemplateRow extends DataClass
    implements Insertable<EventTemplateRow> {
  final String id;
  final String name;

  /// Category id, matching `calendar_events.category`.
  final String category;
  final int sortOrder;
  final String ruleKind;
  final String? rulePayload;
  final int? startMinute;
  final int? durationMinutes;
  final String? description;
  final String? iconKey;
  final int? colorValue;
  final bool tintIcon;
  final int priority;
  final bool retroactive;
  final bool countOccurrences;
  final String countStyle;
  final bool tracksPresence;

  /// The **v37** presence-default flag. Templates carry the flag but never a
  /// from-date: a from-date is a statement about one event's history, and a
  /// stamped-out event starts today with none.
  final bool assumeAbsent;
  final bool perOccurrenceDescriptions;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const EventTemplateRow({
    required this.id,
    required this.name,
    required this.category,
    required this.sortOrder,
    required this.ruleKind,
    this.rulePayload,
    this.startMinute,
    this.durationMinutes,
    this.description,
    this.iconKey,
    this.colorValue,
    required this.tintIcon,
    required this.priority,
    required this.retroactive,
    required this.countOccurrences,
    required this.countStyle,
    required this.tracksPresence,
    required this.assumeAbsent,
    required this.perOccurrenceDescriptions,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['category'] = Variable<String>(category);
    map['sort_order'] = Variable<int>(sortOrder);
    map['rule_kind'] = Variable<String>(ruleKind);
    if (!nullToAbsent || rulePayload != null) {
      map['rule_payload'] = Variable<String>(rulePayload);
    }
    if (!nullToAbsent || startMinute != null) {
      map['start_minute'] = Variable<int>(startMinute);
    }
    if (!nullToAbsent || durationMinutes != null) {
      map['duration_minutes'] = Variable<int>(durationMinutes);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || iconKey != null) {
      map['icon_key'] = Variable<String>(iconKey);
    }
    if (!nullToAbsent || colorValue != null) {
      map['color_value'] = Variable<int>(colorValue);
    }
    map['tint_icon'] = Variable<bool>(tintIcon);
    map['priority'] = Variable<int>(priority);
    map['retroactive'] = Variable<bool>(retroactive);
    map['count_occurrences'] = Variable<bool>(countOccurrences);
    map['count_style'] = Variable<String>(countStyle);
    map['tracks_presence'] = Variable<bool>(tracksPresence);
    map['assume_absent'] = Variable<bool>(assumeAbsent);
    map['per_occurrence_descriptions'] = Variable<bool>(
      perOccurrenceDescriptions,
    );
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  EventTemplatesCompanion toCompanion(bool nullToAbsent) {
    return EventTemplatesCompanion(
      id: Value(id),
      name: Value(name),
      category: Value(category),
      sortOrder: Value(sortOrder),
      ruleKind: Value(ruleKind),
      rulePayload: rulePayload == null && nullToAbsent
          ? const Value.absent()
          : Value(rulePayload),
      startMinute: startMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(startMinute),
      durationMinutes: durationMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMinutes),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      iconKey: iconKey == null && nullToAbsent
          ? const Value.absent()
          : Value(iconKey),
      colorValue: colorValue == null && nullToAbsent
          ? const Value.absent()
          : Value(colorValue),
      tintIcon: Value(tintIcon),
      priority: Value(priority),
      retroactive: Value(retroactive),
      countOccurrences: Value(countOccurrences),
      countStyle: Value(countStyle),
      tracksPresence: Value(tracksPresence),
      assumeAbsent: Value(assumeAbsent),
      perOccurrenceDescriptions: Value(perOccurrenceDescriptions),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory EventTemplateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventTemplateRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      category: serializer.fromJson<String>(json['category']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      ruleKind: serializer.fromJson<String>(json['ruleKind']),
      rulePayload: serializer.fromJson<String?>(json['rulePayload']),
      startMinute: serializer.fromJson<int?>(json['startMinute']),
      durationMinutes: serializer.fromJson<int?>(json['durationMinutes']),
      description: serializer.fromJson<String?>(json['description']),
      iconKey: serializer.fromJson<String?>(json['iconKey']),
      colorValue: serializer.fromJson<int?>(json['colorValue']),
      tintIcon: serializer.fromJson<bool>(json['tintIcon']),
      priority: serializer.fromJson<int>(json['priority']),
      retroactive: serializer.fromJson<bool>(json['retroactive']),
      countOccurrences: serializer.fromJson<bool>(json['countOccurrences']),
      countStyle: serializer.fromJson<String>(json['countStyle']),
      tracksPresence: serializer.fromJson<bool>(json['tracksPresence']),
      assumeAbsent: serializer.fromJson<bool>(json['assumeAbsent']),
      perOccurrenceDescriptions: serializer.fromJson<bool>(
        json['perOccurrenceDescriptions'],
      ),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'category': serializer.toJson<String>(category),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'ruleKind': serializer.toJson<String>(ruleKind),
      'rulePayload': serializer.toJson<String?>(rulePayload),
      'startMinute': serializer.toJson<int?>(startMinute),
      'durationMinutes': serializer.toJson<int?>(durationMinutes),
      'description': serializer.toJson<String?>(description),
      'iconKey': serializer.toJson<String?>(iconKey),
      'colorValue': serializer.toJson<int?>(colorValue),
      'tintIcon': serializer.toJson<bool>(tintIcon),
      'priority': serializer.toJson<int>(priority),
      'retroactive': serializer.toJson<bool>(retroactive),
      'countOccurrences': serializer.toJson<bool>(countOccurrences),
      'countStyle': serializer.toJson<String>(countStyle),
      'tracksPresence': serializer.toJson<bool>(tracksPresence),
      'assumeAbsent': serializer.toJson<bool>(assumeAbsent),
      'perOccurrenceDescriptions': serializer.toJson<bool>(
        perOccurrenceDescriptions,
      ),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  EventTemplateRow copyWith({
    String? id,
    String? name,
    String? category,
    int? sortOrder,
    String? ruleKind,
    Value<String?> rulePayload = const Value.absent(),
    Value<int?> startMinute = const Value.absent(),
    Value<int?> durationMinutes = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> iconKey = const Value.absent(),
    Value<int?> colorValue = const Value.absent(),
    bool? tintIcon,
    int? priority,
    bool? retroactive,
    bool? countOccurrences,
    String? countStyle,
    bool? tracksPresence,
    bool? assumeAbsent,
    bool? perOccurrenceDescriptions,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => EventTemplateRow(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    sortOrder: sortOrder ?? this.sortOrder,
    ruleKind: ruleKind ?? this.ruleKind,
    rulePayload: rulePayload.present ? rulePayload.value : this.rulePayload,
    startMinute: startMinute.present ? startMinute.value : this.startMinute,
    durationMinutes: durationMinutes.present
        ? durationMinutes.value
        : this.durationMinutes,
    description: description.present ? description.value : this.description,
    iconKey: iconKey.present ? iconKey.value : this.iconKey,
    colorValue: colorValue.present ? colorValue.value : this.colorValue,
    tintIcon: tintIcon ?? this.tintIcon,
    priority: priority ?? this.priority,
    retroactive: retroactive ?? this.retroactive,
    countOccurrences: countOccurrences ?? this.countOccurrences,
    countStyle: countStyle ?? this.countStyle,
    tracksPresence: tracksPresence ?? this.tracksPresence,
    assumeAbsent: assumeAbsent ?? this.assumeAbsent,
    perOccurrenceDescriptions:
        perOccurrenceDescriptions ?? this.perOccurrenceDescriptions,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  EventTemplateRow copyWithCompanion(EventTemplatesCompanion data) {
    return EventTemplateRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      category: data.category.present ? data.category.value : this.category,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      ruleKind: data.ruleKind.present ? data.ruleKind.value : this.ruleKind,
      rulePayload: data.rulePayload.present
          ? data.rulePayload.value
          : this.rulePayload,
      startMinute: data.startMinute.present
          ? data.startMinute.value
          : this.startMinute,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      description: data.description.present
          ? data.description.value
          : this.description,
      iconKey: data.iconKey.present ? data.iconKey.value : this.iconKey,
      colorValue: data.colorValue.present
          ? data.colorValue.value
          : this.colorValue,
      tintIcon: data.tintIcon.present ? data.tintIcon.value : this.tintIcon,
      priority: data.priority.present ? data.priority.value : this.priority,
      retroactive: data.retroactive.present
          ? data.retroactive.value
          : this.retroactive,
      countOccurrences: data.countOccurrences.present
          ? data.countOccurrences.value
          : this.countOccurrences,
      countStyle: data.countStyle.present
          ? data.countStyle.value
          : this.countStyle,
      tracksPresence: data.tracksPresence.present
          ? data.tracksPresence.value
          : this.tracksPresence,
      assumeAbsent: data.assumeAbsent.present
          ? data.assumeAbsent.value
          : this.assumeAbsent,
      perOccurrenceDescriptions: data.perOccurrenceDescriptions.present
          ? data.perOccurrenceDescriptions.value
          : this.perOccurrenceDescriptions,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventTemplateRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('ruleKind: $ruleKind, ')
          ..write('rulePayload: $rulePayload, ')
          ..write('startMinute: $startMinute, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('description: $description, ')
          ..write('iconKey: $iconKey, ')
          ..write('colorValue: $colorValue, ')
          ..write('tintIcon: $tintIcon, ')
          ..write('priority: $priority, ')
          ..write('retroactive: $retroactive, ')
          ..write('countOccurrences: $countOccurrences, ')
          ..write('countStyle: $countStyle, ')
          ..write('tracksPresence: $tracksPresence, ')
          ..write('assumeAbsent: $assumeAbsent, ')
          ..write('perOccurrenceDescriptions: $perOccurrenceDescriptions, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    category,
    sortOrder,
    ruleKind,
    rulePayload,
    startMinute,
    durationMinutes,
    description,
    iconKey,
    colorValue,
    tintIcon,
    priority,
    retroactive,
    countOccurrences,
    countStyle,
    tracksPresence,
    assumeAbsent,
    perOccurrenceDescriptions,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventTemplateRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.category == this.category &&
          other.sortOrder == this.sortOrder &&
          other.ruleKind == this.ruleKind &&
          other.rulePayload == this.rulePayload &&
          other.startMinute == this.startMinute &&
          other.durationMinutes == this.durationMinutes &&
          other.description == this.description &&
          other.iconKey == this.iconKey &&
          other.colorValue == this.colorValue &&
          other.tintIcon == this.tintIcon &&
          other.priority == this.priority &&
          other.retroactive == this.retroactive &&
          other.countOccurrences == this.countOccurrences &&
          other.countStyle == this.countStyle &&
          other.tracksPresence == this.tracksPresence &&
          other.assumeAbsent == this.assumeAbsent &&
          other.perOccurrenceDescriptions == this.perOccurrenceDescriptions &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class EventTemplatesCompanion extends UpdateCompanion<EventTemplateRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> category;
  final Value<int> sortOrder;
  final Value<String> ruleKind;
  final Value<String?> rulePayload;
  final Value<int?> startMinute;
  final Value<int?> durationMinutes;
  final Value<String?> description;
  final Value<String?> iconKey;
  final Value<int?> colorValue;
  final Value<bool> tintIcon;
  final Value<int> priority;
  final Value<bool> retroactive;
  final Value<bool> countOccurrences;
  final Value<String> countStyle;
  final Value<bool> tracksPresence;
  final Value<bool> assumeAbsent;
  final Value<bool> perOccurrenceDescriptions;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const EventTemplatesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.category = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.ruleKind = const Value.absent(),
    this.rulePayload = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.description = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.tintIcon = const Value.absent(),
    this.priority = const Value.absent(),
    this.retroactive = const Value.absent(),
    this.countOccurrences = const Value.absent(),
    this.countStyle = const Value.absent(),
    this.tracksPresence = const Value.absent(),
    this.assumeAbsent = const Value.absent(),
    this.perOccurrenceDescriptions = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventTemplatesCompanion.insert({
    required String id,
    required String name,
    required String category,
    this.sortOrder = const Value.absent(),
    this.ruleKind = const Value.absent(),
    this.rulePayload = const Value.absent(),
    this.startMinute = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.description = const Value.absent(),
    this.iconKey = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.tintIcon = const Value.absent(),
    this.priority = const Value.absent(),
    this.retroactive = const Value.absent(),
    this.countOccurrences = const Value.absent(),
    this.countStyle = const Value.absent(),
    this.tracksPresence = const Value.absent(),
    this.assumeAbsent = const Value.absent(),
    this.perOccurrenceDescriptions = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       category = Value(category),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<EventTemplateRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? category,
    Expression<int>? sortOrder,
    Expression<String>? ruleKind,
    Expression<String>? rulePayload,
    Expression<int>? startMinute,
    Expression<int>? durationMinutes,
    Expression<String>? description,
    Expression<String>? iconKey,
    Expression<int>? colorValue,
    Expression<bool>? tintIcon,
    Expression<int>? priority,
    Expression<bool>? retroactive,
    Expression<bool>? countOccurrences,
    Expression<String>? countStyle,
    Expression<bool>? tracksPresence,
    Expression<bool>? assumeAbsent,
    Expression<bool>? perOccurrenceDescriptions,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (category != null) 'category': category,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (ruleKind != null) 'rule_kind': ruleKind,
      if (rulePayload != null) 'rule_payload': rulePayload,
      if (startMinute != null) 'start_minute': startMinute,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (description != null) 'description': description,
      if (iconKey != null) 'icon_key': iconKey,
      if (colorValue != null) 'color_value': colorValue,
      if (tintIcon != null) 'tint_icon': tintIcon,
      if (priority != null) 'priority': priority,
      if (retroactive != null) 'retroactive': retroactive,
      if (countOccurrences != null) 'count_occurrences': countOccurrences,
      if (countStyle != null) 'count_style': countStyle,
      if (tracksPresence != null) 'tracks_presence': tracksPresence,
      if (assumeAbsent != null) 'assume_absent': assumeAbsent,
      if (perOccurrenceDescriptions != null)
        'per_occurrence_descriptions': perOccurrenceDescriptions,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventTemplatesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? category,
    Value<int>? sortOrder,
    Value<String>? ruleKind,
    Value<String?>? rulePayload,
    Value<int?>? startMinute,
    Value<int?>? durationMinutes,
    Value<String?>? description,
    Value<String?>? iconKey,
    Value<int?>? colorValue,
    Value<bool>? tintIcon,
    Value<int>? priority,
    Value<bool>? retroactive,
    Value<bool>? countOccurrences,
    Value<String>? countStyle,
    Value<bool>? tracksPresence,
    Value<bool>? assumeAbsent,
    Value<bool>? perOccurrenceDescriptions,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return EventTemplatesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      sortOrder: sortOrder ?? this.sortOrder,
      ruleKind: ruleKind ?? this.ruleKind,
      rulePayload: rulePayload ?? this.rulePayload,
      startMinute: startMinute ?? this.startMinute,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      description: description ?? this.description,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      tintIcon: tintIcon ?? this.tintIcon,
      priority: priority ?? this.priority,
      retroactive: retroactive ?? this.retroactive,
      countOccurrences: countOccurrences ?? this.countOccurrences,
      countStyle: countStyle ?? this.countStyle,
      tracksPresence: tracksPresence ?? this.tracksPresence,
      assumeAbsent: assumeAbsent ?? this.assumeAbsent,
      perOccurrenceDescriptions:
          perOccurrenceDescriptions ?? this.perOccurrenceDescriptions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (ruleKind.present) {
      map['rule_kind'] = Variable<String>(ruleKind.value);
    }
    if (rulePayload.present) {
      map['rule_payload'] = Variable<String>(rulePayload.value);
    }
    if (startMinute.present) {
      map['start_minute'] = Variable<int>(startMinute.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (iconKey.present) {
      map['icon_key'] = Variable<String>(iconKey.value);
    }
    if (colorValue.present) {
      map['color_value'] = Variable<int>(colorValue.value);
    }
    if (tintIcon.present) {
      map['tint_icon'] = Variable<bool>(tintIcon.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (retroactive.present) {
      map['retroactive'] = Variable<bool>(retroactive.value);
    }
    if (countOccurrences.present) {
      map['count_occurrences'] = Variable<bool>(countOccurrences.value);
    }
    if (countStyle.present) {
      map['count_style'] = Variable<String>(countStyle.value);
    }
    if (tracksPresence.present) {
      map['tracks_presence'] = Variable<bool>(tracksPresence.value);
    }
    if (assumeAbsent.present) {
      map['assume_absent'] = Variable<bool>(assumeAbsent.value);
    }
    if (perOccurrenceDescriptions.present) {
      map['per_occurrence_descriptions'] = Variable<bool>(
        perOccurrenceDescriptions.value,
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventTemplatesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('category: $category, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('ruleKind: $ruleKind, ')
          ..write('rulePayload: $rulePayload, ')
          ..write('startMinute: $startMinute, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('description: $description, ')
          ..write('iconKey: $iconKey, ')
          ..write('colorValue: $colorValue, ')
          ..write('tintIcon: $tintIcon, ')
          ..write('priority: $priority, ')
          ..write('retroactive: $retroactive, ')
          ..write('countOccurrences: $countOccurrences, ')
          ..write('countStyle: $countStyle, ')
          ..write('tracksPresence: $tracksPresence, ')
          ..write('assumeAbsent: $assumeAbsent, ')
          ..write('perOccurrenceDescriptions: $perOccurrenceDescriptions, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarFilterPresetsTable extends CalendarFilterPresets
    with TableInfo<$CalendarFilterPresetsTable, CalendarFilterPresetRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarFilterPresetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filtersMeta = const VerificationMeta(
    'filters',
  );
  @override
  late final GeneratedColumn<String> filters = GeneratedColumn<String>(
    'filters',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    filters,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_filter_presets';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalendarFilterPresetRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('filters')) {
      context.handle(
        _filtersMeta,
        filters.isAcceptableOrUnknown(data['filters']!, _filtersMeta),
      );
    } else if (isInserting) {
      context.missing(_filtersMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CalendarFilterPresetRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarFilterPresetRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      filters: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}filters'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $CalendarFilterPresetsTable createAlias(String alias) {
    return $CalendarFilterPresetsTable(attachedDatabase, alias);
  }
}

class CalendarFilterPresetRow extends DataClass
    implements Insertable<CalendarFilterPresetRow> {
  final String id;
  final String name;

  /// `CalendarGridFilters.encode()` output — see the class doc.
  final String filters;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const CalendarFilterPresetRow({
    required this.id,
    required this.name,
    required this.filters,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['filters'] = Variable<String>(filters);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  CalendarFilterPresetsCompanion toCompanion(bool nullToAbsent) {
    return CalendarFilterPresetsCompanion(
      id: Value(id),
      name: Value(name),
      filters: Value(filters),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory CalendarFilterPresetRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarFilterPresetRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      filters: serializer.fromJson<String>(json['filters']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'filters': serializer.toJson<String>(filters),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  CalendarFilterPresetRow copyWith({
    String? id,
    String? name,
    String? filters,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => CalendarFilterPresetRow(
    id: id ?? this.id,
    name: name ?? this.name,
    filters: filters ?? this.filters,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  CalendarFilterPresetRow copyWithCompanion(
    CalendarFilterPresetsCompanion data,
  ) {
    return CalendarFilterPresetRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      filters: data.filters.present ? data.filters.value : this.filters,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarFilterPresetRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('filters: $filters, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    filters,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarFilterPresetRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.filters == this.filters &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class CalendarFilterPresetsCompanion
    extends UpdateCompanion<CalendarFilterPresetRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> filters;
  final Value<int> sortOrder;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const CalendarFilterPresetsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.filters = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarFilterPresetsCompanion.insert({
    required String id,
    required String name,
    required String filters,
    this.sortOrder = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       filters = Value(filters),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<CalendarFilterPresetRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? filters,
    Expression<int>? sortOrder,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (filters != null) 'filters': filters,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarFilterPresetsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? filters,
    Value<int>? sortOrder,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return CalendarFilterPresetsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      filters: filters ?? this.filters,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (filters.present) {
      map['filters'] = Variable<String>(filters.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarFilterPresetsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('filters: $filters, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OverviewViewsTable extends OverviewViews
    with TableInfo<$OverviewViewsTable, OverviewViewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OverviewViewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    payload,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'overview_views';
  @override
  VerificationContext validateIntegrity(
    Insertable<OverviewViewRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OverviewViewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OverviewViewRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $OverviewViewsTable createAlias(String alias) {
    return $OverviewViewsTable(attachedDatabase, alias);
  }
}

class OverviewViewRow extends DataClass implements Insertable<OverviewViewRow> {
  final String id;
  final String name;

  /// `jsonEncode(OverviewView.toJson())` — see the class doc.
  final String payload;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const OverviewViewRow({
    required this.id,
    required this.name,
    required this.payload,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['payload'] = Variable<String>(payload);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  OverviewViewsCompanion toCompanion(bool nullToAbsent) {
    return OverviewViewsCompanion(
      id: Value(id),
      name: Value(name),
      payload: Value(payload),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory OverviewViewRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OverviewViewRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      payload: serializer.fromJson<String>(json['payload']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'payload': serializer.toJson<String>(payload),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  OverviewViewRow copyWith({
    String? id,
    String? name,
    String? payload,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => OverviewViewRow(
    id: id ?? this.id,
    name: name ?? this.name,
    payload: payload ?? this.payload,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  OverviewViewRow copyWithCompanion(OverviewViewsCompanion data) {
    return OverviewViewRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      payload: data.payload.present ? data.payload.value : this.payload,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OverviewViewRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('payload: $payload, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    payload,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OverviewViewRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.payload == this.payload &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class OverviewViewsCompanion extends UpdateCompanion<OverviewViewRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> payload;
  final Value<int> sortOrder;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const OverviewViewsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.payload = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OverviewViewsCompanion.insert({
    required String id,
    required String name,
    required String payload,
    this.sortOrder = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       payload = Value(payload),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<OverviewViewRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? payload,
    Expression<int>? sortOrder,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (payload != null) 'payload': payload,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OverviewViewsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? payload,
    Value<int>? sortOrder,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return OverviewViewsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      payload: payload ?? this.payload,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OverviewViewsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('payload: $payload, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventSkipsTable extends EventSkips
    with TableInfo<$EventSkipsTable, EventSkipRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventSkipsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    eventId,
    day,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_event_skips';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventSkipRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId, day};
  @override
  EventSkipRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventSkipRow(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $EventSkipsTable createAlias(String alias) {
    return $EventSkipsTable(attachedDatabase, alias);
  }
}

class EventSkipRow extends DataClass implements Insertable<EventSkipRow> {
  final String eventId;

  /// UTC date-only (year, month, day).
  final DateTime day;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const EventSkipRow({
    required this.eventId,
    required this.day,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<String>(eventId);
    map['day'] = Variable<DateTime>(day);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  EventSkipsCompanion toCompanion(bool nullToAbsent) {
    return EventSkipsCompanion(
      eventId: Value(eventId),
      day: Value(day),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory EventSkipRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventSkipRow(
      eventId: serializer.fromJson<String>(json['eventId']),
      day: serializer.fromJson<DateTime>(json['day']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'eventId': serializer.toJson<String>(eventId),
      'day': serializer.toJson<DateTime>(day),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  EventSkipRow copyWith({
    String? eventId,
    DateTime? day,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => EventSkipRow(
    eventId: eventId ?? this.eventId,
    day: day ?? this.day,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  EventSkipRow copyWithCompanion(EventSkipsCompanion data) {
    return EventSkipRow(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      day: data.day.present ? data.day.value : this.day,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventSkipRow(')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    eventId,
    day,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventSkipRow &&
          other.eventId == this.eventId &&
          other.day == this.day &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class EventSkipsCompanion extends UpdateCompanion<EventSkipRow> {
  final Value<String> eventId;
  final Value<DateTime> day;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const EventSkipsCompanion({
    this.eventId = const Value.absent(),
    this.day = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventSkipsCompanion.insert({
    required String eventId,
    required DateTime day,
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : eventId = Value(eventId),
       day = Value(day),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<EventSkipRow> custom({
    Expression<String>? eventId,
    Expression<DateTime>? day,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (eventId != null) 'event_id': eventId,
      if (day != null) 'day': day,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventSkipsCompanion copyWith({
    Value<String>? eventId,
    Value<DateTime>? day,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return EventSkipsCompanion(
      eventId: eventId ?? this.eventId,
      day: day ?? this.day,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventSkipsCompanion(')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventAlertsTable extends EventAlerts
    with TableInfo<$EventAlertsTable, EventAlertRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventAlertsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('notify'),
  );
  static const VerificationMeta _offsetMinutesMeta = const VerificationMeta(
    'offsetMinutes',
  );
  @override
  late final GeneratedColumn<int> offsetMinutes = GeneratedColumn<int>(
    'offset_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _daysBeforeMeta = const VerificationMeta(
    'daysBefore',
  );
  @override
  late final GeneratedColumn<int> daysBefore = GeneratedColumn<int>(
    'days_before',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dayMinuteMeta = const VerificationMeta(
    'dayMinute',
  );
  @override
  late final GeneratedColumn<int> dayMinute = GeneratedColumn<int>(
    'day_minute',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _soundMeta = const VerificationMeta('sound');
  @override
  late final GeneratedColumn<String> sound = GeneratedColumn<String>(
    'sound',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    eventId,
    mode,
    offsetMinutes,
    daysBefore,
    dayMinute,
    sound,
    enabled,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_event_alerts';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventAlertRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    }
    if (data.containsKey('offset_minutes')) {
      context.handle(
        _offsetMinutesMeta,
        offsetMinutes.isAcceptableOrUnknown(
          data['offset_minutes']!,
          _offsetMinutesMeta,
        ),
      );
    }
    if (data.containsKey('days_before')) {
      context.handle(
        _daysBeforeMeta,
        daysBefore.isAcceptableOrUnknown(data['days_before']!, _daysBeforeMeta),
      );
    }
    if (data.containsKey('day_minute')) {
      context.handle(
        _dayMinuteMeta,
        dayMinute.isAcceptableOrUnknown(data['day_minute']!, _dayMinuteMeta),
      );
    }
    if (data.containsKey('sound')) {
      context.handle(
        _soundMeta,
        sound.isAcceptableOrUnknown(data['sound']!, _soundMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventAlertRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventAlertRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      offsetMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}offset_minutes'],
      )!,
      daysBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}days_before'],
      )!,
      dayMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day_minute'],
      ),
      sound: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sound'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $EventAlertsTable createAlias(String alias) {
    return $EventAlertsTable(attachedDatabase, alias);
  }
}

class EventAlertRow extends DataClass implements Insertable<EventAlertRow> {
  final String id;
  final String eventId;

  /// `notify` | `ring` — see `AlertMode`. Unknown values decode to `notify`,
  /// the quieter of the two, so a row written by a newer build can never
  /// surprise an older one with noise.
  final String mode;

  /// Minutes before the occurrence's start, for a **timed** event. `0` is
  /// "at start"; negative offsets (after start) are deliberately not modelled.
  final int offsetMinutes;

  /// Whole days before the occurrence, for an **all-day** event. `0` is
  /// "on the day".
  final int daysBefore;

  /// Minute of day the all-day alert fires at. `NULL` means the Calendar
  /// settings default.
  final int? dayMinute;

  /// Alarm sound id; `NULL` is the default sound. Meaningless for `notify`,
  /// which plays whatever its notification channel plays.
  final String? sound;

  /// The hub switch. A disabled alert is **kept** and never registered, so
  /// turning it back on restores exactly what it said.
  final bool enabled;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const EventAlertRow({
    required this.id,
    required this.eventId,
    required this.mode,
    required this.offsetMinutes,
    required this.daysBefore,
    this.dayMinute,
    this.sound,
    required this.enabled,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['event_id'] = Variable<String>(eventId);
    map['mode'] = Variable<String>(mode);
    map['offset_minutes'] = Variable<int>(offsetMinutes);
    map['days_before'] = Variable<int>(daysBefore);
    if (!nullToAbsent || dayMinute != null) {
      map['day_minute'] = Variable<int>(dayMinute);
    }
    if (!nullToAbsent || sound != null) {
      map['sound'] = Variable<String>(sound);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  EventAlertsCompanion toCompanion(bool nullToAbsent) {
    return EventAlertsCompanion(
      id: Value(id),
      eventId: Value(eventId),
      mode: Value(mode),
      offsetMinutes: Value(offsetMinutes),
      daysBefore: Value(daysBefore),
      dayMinute: dayMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(dayMinute),
      sound: sound == null && nullToAbsent
          ? const Value.absent()
          : Value(sound),
      enabled: Value(enabled),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory EventAlertRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventAlertRow(
      id: serializer.fromJson<String>(json['id']),
      eventId: serializer.fromJson<String>(json['eventId']),
      mode: serializer.fromJson<String>(json['mode']),
      offsetMinutes: serializer.fromJson<int>(json['offsetMinutes']),
      daysBefore: serializer.fromJson<int>(json['daysBefore']),
      dayMinute: serializer.fromJson<int?>(json['dayMinute']),
      sound: serializer.fromJson<String?>(json['sound']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'eventId': serializer.toJson<String>(eventId),
      'mode': serializer.toJson<String>(mode),
      'offsetMinutes': serializer.toJson<int>(offsetMinutes),
      'daysBefore': serializer.toJson<int>(daysBefore),
      'dayMinute': serializer.toJson<int?>(dayMinute),
      'sound': serializer.toJson<String?>(sound),
      'enabled': serializer.toJson<bool>(enabled),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  EventAlertRow copyWith({
    String? id,
    String? eventId,
    String? mode,
    int? offsetMinutes,
    int? daysBefore,
    Value<int?> dayMinute = const Value.absent(),
    Value<String?> sound = const Value.absent(),
    bool? enabled,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => EventAlertRow(
    id: id ?? this.id,
    eventId: eventId ?? this.eventId,
    mode: mode ?? this.mode,
    offsetMinutes: offsetMinutes ?? this.offsetMinutes,
    daysBefore: daysBefore ?? this.daysBefore,
    dayMinute: dayMinute.present ? dayMinute.value : this.dayMinute,
    sound: sound.present ? sound.value : this.sound,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  EventAlertRow copyWithCompanion(EventAlertsCompanion data) {
    return EventAlertRow(
      id: data.id.present ? data.id.value : this.id,
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      mode: data.mode.present ? data.mode.value : this.mode,
      offsetMinutes: data.offsetMinutes.present
          ? data.offsetMinutes.value
          : this.offsetMinutes,
      daysBefore: data.daysBefore.present
          ? data.daysBefore.value
          : this.daysBefore,
      dayMinute: data.dayMinute.present ? data.dayMinute.value : this.dayMinute,
      sound: data.sound.present ? data.sound.value : this.sound,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventAlertRow(')
          ..write('id: $id, ')
          ..write('eventId: $eventId, ')
          ..write('mode: $mode, ')
          ..write('offsetMinutes: $offsetMinutes, ')
          ..write('daysBefore: $daysBefore, ')
          ..write('dayMinute: $dayMinute, ')
          ..write('sound: $sound, ')
          ..write('enabled: $enabled, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    eventId,
    mode,
    offsetMinutes,
    daysBefore,
    dayMinute,
    sound,
    enabled,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventAlertRow &&
          other.id == this.id &&
          other.eventId == this.eventId &&
          other.mode == this.mode &&
          other.offsetMinutes == this.offsetMinutes &&
          other.daysBefore == this.daysBefore &&
          other.dayMinute == this.dayMinute &&
          other.sound == this.sound &&
          other.enabled == this.enabled &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class EventAlertsCompanion extends UpdateCompanion<EventAlertRow> {
  final Value<String> id;
  final Value<String> eventId;
  final Value<String> mode;
  final Value<int> offsetMinutes;
  final Value<int> daysBefore;
  final Value<int?> dayMinute;
  final Value<String?> sound;
  final Value<bool> enabled;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const EventAlertsCompanion({
    this.id = const Value.absent(),
    this.eventId = const Value.absent(),
    this.mode = const Value.absent(),
    this.offsetMinutes = const Value.absent(),
    this.daysBefore = const Value.absent(),
    this.dayMinute = const Value.absent(),
    this.sound = const Value.absent(),
    this.enabled = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventAlertsCompanion.insert({
    required String id,
    required String eventId,
    this.mode = const Value.absent(),
    this.offsetMinutes = const Value.absent(),
    this.daysBefore = const Value.absent(),
    this.dayMinute = const Value.absent(),
    this.sound = const Value.absent(),
    this.enabled = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       eventId = Value(eventId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<EventAlertRow> custom({
    Expression<String>? id,
    Expression<String>? eventId,
    Expression<String>? mode,
    Expression<int>? offsetMinutes,
    Expression<int>? daysBefore,
    Expression<int>? dayMinute,
    Expression<String>? sound,
    Expression<bool>? enabled,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (eventId != null) 'event_id': eventId,
      if (mode != null) 'mode': mode,
      if (offsetMinutes != null) 'offset_minutes': offsetMinutes,
      if (daysBefore != null) 'days_before': daysBefore,
      if (dayMinute != null) 'day_minute': dayMinute,
      if (sound != null) 'sound': sound,
      if (enabled != null) 'enabled': enabled,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventAlertsCompanion copyWith({
    Value<String>? id,
    Value<String>? eventId,
    Value<String>? mode,
    Value<int>? offsetMinutes,
    Value<int>? daysBefore,
    Value<int?>? dayMinute,
    Value<String?>? sound,
    Value<bool>? enabled,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return EventAlertsCompanion(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      mode: mode ?? this.mode,
      offsetMinutes: offsetMinutes ?? this.offsetMinutes,
      daysBefore: daysBefore ?? this.daysBefore,
      dayMinute: dayMinute ?? this.dayMinute,
      sound: sound ?? this.sound,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (offsetMinutes.present) {
      map['offset_minutes'] = Variable<int>(offsetMinutes.value);
    }
    if (daysBefore.present) {
      map['days_before'] = Variable<int>(daysBefore.value);
    }
    if (dayMinute.present) {
      map['day_minute'] = Variable<int>(dayMinute.value);
    }
    if (sound.present) {
      map['sound'] = Variable<String>(sound.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventAlertsCompanion(')
          ..write('id: $id, ')
          ..write('eventId: $eventId, ')
          ..write('mode: $mode, ')
          ..write('offsetMinutes: $offsetMinutes, ')
          ..write('daysBefore: $daysBefore, ')
          ..write('dayMinute: $dayMinute, ')
          ..write('sound: $sound, ')
          ..write('enabled: $enabled, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlertRegistrationsTable extends AlertRegistrations
    with TableInfo<$AlertRegistrationsTable, AlertRegistrationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlertRegistrationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _osIdMeta = const VerificationMeta('osId');
  @override
  late final GeneratedColumn<int> osId = GeneratedColumn<int>(
    'os_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _alertIdMeta = const VerificationMeta(
    'alertId',
  );
  @override
  late final GeneratedColumn<String> alertId = GeneratedColumn<String>(
    'alert_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<String> eventId = GeneratedColumn<String>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fireAtMeta = const VerificationMeta('fireAt');
  @override
  late final GeneratedColumn<int> fireAt = GeneratedColumn<int>(
    'fire_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('scheduled'),
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _backendMeta = const VerificationMeta(
    'backend',
  );
  @override
  late final GeneratedColumn<String> backend = GeneratedColumn<String>(
    'backend',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('event'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    osId,
    alertId,
    eventId,
    day,
    fireAt,
    kind,
    state,
    backend,
    createdAt,
    updatedAt,
    source,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'alert_registrations';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlertRegistrationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('os_id')) {
      context.handle(
        _osIdMeta,
        osId.isAcceptableOrUnknown(data['os_id']!, _osIdMeta),
      );
    }
    if (data.containsKey('alert_id')) {
      context.handle(
        _alertIdMeta,
        alertId.isAcceptableOrUnknown(data['alert_id']!, _alertIdMeta),
      );
    } else if (isInserting) {
      context.missing(_alertIdMeta);
    }
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    } else if (isInserting) {
      context.missing(_eventIdMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('fire_at')) {
      context.handle(
        _fireAtMeta,
        fireAt.isAcceptableOrUnknown(data['fire_at']!, _fireAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fireAtMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    }
    if (data.containsKey('backend')) {
      context.handle(
        _backendMeta,
        backend.isAcceptableOrUnknown(data['backend']!, _backendMeta),
      );
    } else if (isInserting) {
      context.missing(_backendMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {osId};
  @override
  AlertRegistrationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlertRegistrationRow(
      osId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}os_id'],
      )!,
      alertId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}alert_id'],
      )!,
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}event_id'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day'],
      )!,
      fireAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fire_at'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      backend: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}backend'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $AlertRegistrationsTable createAlias(String alias) {
    return $AlertRegistrationsTable(attachedDatabase, alias);
  }
}

class AlertRegistrationRow extends DataClass
    implements Insertable<AlertRegistrationRow> {
  /// The 31-bit id handed to the platform, derived deterministically from the
  /// database name, the alert id, the occurrence day and the kind — so
  /// reconcile is idempotent across process deaths, and two databases can
  /// never cancel each other's alarms.
  final int osId;
  final String alertId;
  final String eventId;

  /// Occurrence day, date-only UTC, epoch milliseconds.
  final int day;

  /// The local instant the platform was asked to fire at, epoch milliseconds.
  final int fireAt;

  /// `scheduled` | `snooze` | `digest`. A snooze is its own registration, so an
  /// unrelated reconcile of the same event leaves it alone.
  final String kind;

  /// `pending` | `fired` | `stopped` | `cancelled`.
  final String state;

  /// The **arm signature** this entry was scheduled under — the gateway
  /// backend that holds it (`alarm` | `notification`) plus whatever else about
  /// the ring the instant does not describe: the phone's volume bucket, and the
  /// alarm's effective sound when it has one. Written and compared as one
  /// opaque token by `alertArmSignature`, which is what re-arms an entry whose
  /// fire instant never moved. Free-form on purpose — this table is
  /// device-local and rebuilt by any reconcile, so an older row's shorter
  /// spelling simply re-arms once.
  final String backend;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// What the entry was armed for — `event` | `category` | `digest`, see
  /// `AlertRegistrationSource` (**v42**). Declared last because the v42 step
  /// appends it with `ALTER TABLE`, so a fresh table and an upgraded one list
  /// their columns in the same order. Every row older than v42 was an event's
  /// own alert, which is what the default says.
  final String source;
  const AlertRegistrationRow({
    required this.osId,
    required this.alertId,
    required this.eventId,
    required this.day,
    required this.fireAt,
    required this.kind,
    required this.state,
    required this.backend,
    required this.createdAt,
    required this.updatedAt,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['os_id'] = Variable<int>(osId);
    map['alert_id'] = Variable<String>(alertId);
    map['event_id'] = Variable<String>(eventId);
    map['day'] = Variable<int>(day);
    map['fire_at'] = Variable<int>(fireAt);
    map['kind'] = Variable<String>(kind);
    map['state'] = Variable<String>(state);
    map['backend'] = Variable<String>(backend);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['source'] = Variable<String>(source);
    return map;
  }

  AlertRegistrationsCompanion toCompanion(bool nullToAbsent) {
    return AlertRegistrationsCompanion(
      osId: Value(osId),
      alertId: Value(alertId),
      eventId: Value(eventId),
      day: Value(day),
      fireAt: Value(fireAt),
      kind: Value(kind),
      state: Value(state),
      backend: Value(backend),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      source: Value(source),
    );
  }

  factory AlertRegistrationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlertRegistrationRow(
      osId: serializer.fromJson<int>(json['osId']),
      alertId: serializer.fromJson<String>(json['alertId']),
      eventId: serializer.fromJson<String>(json['eventId']),
      day: serializer.fromJson<int>(json['day']),
      fireAt: serializer.fromJson<int>(json['fireAt']),
      kind: serializer.fromJson<String>(json['kind']),
      state: serializer.fromJson<String>(json['state']),
      backend: serializer.fromJson<String>(json['backend']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'osId': serializer.toJson<int>(osId),
      'alertId': serializer.toJson<String>(alertId),
      'eventId': serializer.toJson<String>(eventId),
      'day': serializer.toJson<int>(day),
      'fireAt': serializer.toJson<int>(fireAt),
      'kind': serializer.toJson<String>(kind),
      'state': serializer.toJson<String>(state),
      'backend': serializer.toJson<String>(backend),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'source': serializer.toJson<String>(source),
    };
  }

  AlertRegistrationRow copyWith({
    int? osId,
    String? alertId,
    String? eventId,
    int? day,
    int? fireAt,
    String? kind,
    String? state,
    String? backend,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? source,
  }) => AlertRegistrationRow(
    osId: osId ?? this.osId,
    alertId: alertId ?? this.alertId,
    eventId: eventId ?? this.eventId,
    day: day ?? this.day,
    fireAt: fireAt ?? this.fireAt,
    kind: kind ?? this.kind,
    state: state ?? this.state,
    backend: backend ?? this.backend,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    source: source ?? this.source,
  );
  AlertRegistrationRow copyWithCompanion(AlertRegistrationsCompanion data) {
    return AlertRegistrationRow(
      osId: data.osId.present ? data.osId.value : this.osId,
      alertId: data.alertId.present ? data.alertId.value : this.alertId,
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
      day: data.day.present ? data.day.value : this.day,
      fireAt: data.fireAt.present ? data.fireAt.value : this.fireAt,
      kind: data.kind.present ? data.kind.value : this.kind,
      state: data.state.present ? data.state.value : this.state,
      backend: data.backend.present ? data.backend.value : this.backend,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlertRegistrationRow(')
          ..write('osId: $osId, ')
          ..write('alertId: $alertId, ')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('fireAt: $fireAt, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('backend: $backend, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    osId,
    alertId,
    eventId,
    day,
    fireAt,
    kind,
    state,
    backend,
    createdAt,
    updatedAt,
    source,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlertRegistrationRow &&
          other.osId == this.osId &&
          other.alertId == this.alertId &&
          other.eventId == this.eventId &&
          other.day == this.day &&
          other.fireAt == this.fireAt &&
          other.kind == this.kind &&
          other.state == this.state &&
          other.backend == this.backend &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.source == this.source);
}

class AlertRegistrationsCompanion
    extends UpdateCompanion<AlertRegistrationRow> {
  final Value<int> osId;
  final Value<String> alertId;
  final Value<String> eventId;
  final Value<int> day;
  final Value<int> fireAt;
  final Value<String> kind;
  final Value<String> state;
  final Value<String> backend;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> source;
  const AlertRegistrationsCompanion({
    this.osId = const Value.absent(),
    this.alertId = const Value.absent(),
    this.eventId = const Value.absent(),
    this.day = const Value.absent(),
    this.fireAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.state = const Value.absent(),
    this.backend = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.source = const Value.absent(),
  });
  AlertRegistrationsCompanion.insert({
    this.osId = const Value.absent(),
    required String alertId,
    required String eventId,
    required int day,
    required int fireAt,
    this.kind = const Value.absent(),
    this.state = const Value.absent(),
    required String backend,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.source = const Value.absent(),
  }) : alertId = Value(alertId),
       eventId = Value(eventId),
       day = Value(day),
       fireAt = Value(fireAt),
       backend = Value(backend),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<AlertRegistrationRow> custom({
    Expression<int>? osId,
    Expression<String>? alertId,
    Expression<String>? eventId,
    Expression<int>? day,
    Expression<int>? fireAt,
    Expression<String>? kind,
    Expression<String>? state,
    Expression<String>? backend,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? source,
  }) {
    return RawValuesInsertable({
      if (osId != null) 'os_id': osId,
      if (alertId != null) 'alert_id': alertId,
      if (eventId != null) 'event_id': eventId,
      if (day != null) 'day': day,
      if (fireAt != null) 'fire_at': fireAt,
      if (kind != null) 'kind': kind,
      if (state != null) 'state': state,
      if (backend != null) 'backend': backend,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (source != null) 'source': source,
    });
  }

  AlertRegistrationsCompanion copyWith({
    Value<int>? osId,
    Value<String>? alertId,
    Value<String>? eventId,
    Value<int>? day,
    Value<int>? fireAt,
    Value<String>? kind,
    Value<String>? state,
    Value<String>? backend,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? source,
  }) {
    return AlertRegistrationsCompanion(
      osId: osId ?? this.osId,
      alertId: alertId ?? this.alertId,
      eventId: eventId ?? this.eventId,
      day: day ?? this.day,
      fireAt: fireAt ?? this.fireAt,
      kind: kind ?? this.kind,
      state: state ?? this.state,
      backend: backend ?? this.backend,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      source: source ?? this.source,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (osId.present) {
      map['os_id'] = Variable<int>(osId.value);
    }
    if (alertId.present) {
      map['alert_id'] = Variable<String>(alertId.value);
    }
    if (eventId.present) {
      map['event_id'] = Variable<String>(eventId.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (fireAt.present) {
      map['fire_at'] = Variable<int>(fireAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (backend.present) {
      map['backend'] = Variable<String>(backend.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlertRegistrationsCompanion(')
          ..write('osId: $osId, ')
          ..write('alertId: $alertId, ')
          ..write('eventId: $eventId, ')
          ..write('day: $day, ')
          ..write('fireAt: $fireAt, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('backend: $backend, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }
}

class $VocabulariesTable extends Vocabularies
    with TableInfo<$VocabulariesTable, VocabularyRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VocabulariesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _byNameOnlyMeta = const VerificationMeta(
    'byNameOnly',
  );
  @override
  late final GeneratedColumn<bool> byNameOnly = GeneratedColumn<bool>(
    'by_name_only',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("by_name_only" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    isEnabled,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    byNameOnly,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vocabularies';
  @override
  VerificationContext validateIntegrity(
    Insertable<VocabularyRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    if (data.containsKey('by_name_only')) {
      context.handle(
        _byNameOnlyMeta,
        byNameOnly.isAcceptableOrUnknown(
          data['by_name_only']!,
          _byNameOnlyMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VocabularyRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VocabularyRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
      byNameOnly: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}by_name_only'],
      )!,
    );
  }

  @override
  $VocabulariesTable createAlias(String alias) {
    return $VocabulariesTable(attachedDatabase, alias);
  }
}

class VocabularyRow extends DataClass implements Insertable<VocabularyRow> {
  final String id;
  final String name;
  final bool isEnabled;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;

  /// A list offered only when a placeholder or a scope names it (**v58**),
  /// so a list of numbers or people stays out of every plain query's pills.
  /// A property of the list like [isEnabled], so it syncs and is backed up
  /// with it; false on every row the step found, which is how they behaved.
  final bool byNameOnly;
  const VocabularyRow({
    required this.id,
    required this.name,
    required this.isEnabled,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
    required this.byNameOnly,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['is_enabled'] = Variable<bool>(isEnabled);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    map['by_name_only'] = Variable<bool>(byNameOnly);
    return map;
  }

  VocabulariesCompanion toCompanion(bool nullToAbsent) {
    return VocabulariesCompanion(
      id: Value(id),
      name: Value(name),
      isEnabled: Value(isEnabled),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
      byNameOnly: Value(byNameOnly),
    );
  }

  factory VocabularyRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VocabularyRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      byNameOnly: serializer.fromJson<bool>(json['byNameOnly']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
      'byNameOnly': serializer.toJson<bool>(byNameOnly),
    };
  }

  VocabularyRow copyWith({
    String? id,
    String? name,
    bool? isEnabled,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
    bool? byNameOnly,
  }) => VocabularyRow(
    id: id ?? this.id,
    name: name ?? this.name,
    isEnabled: isEnabled ?? this.isEnabled,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    byNameOnly: byNameOnly ?? this.byNameOnly,
  );
  VocabularyRow copyWithCompanion(VocabulariesCompanion data) {
    return VocabularyRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      byNameOnly: data.byNameOnly.present
          ? data.byNameOnly.value
          : this.byNameOnly,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VocabularyRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('byNameOnly: $byNameOnly')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    isEnabled,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
    byNameOnly,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VocabularyRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.isEnabled == this.isEnabled &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId &&
          other.byNameOnly == this.byNameOnly);
}

class VocabulariesCompanion extends UpdateCompanion<VocabularyRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<bool> isEnabled;
  final Value<int> sortOrder;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<bool> byNameOnly;
  final Value<int> rowid;
  const VocabulariesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.byNameOnly = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VocabulariesCompanion.insert({
    required String id,
    required String name,
    this.isEnabled = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.byNameOnly = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<VocabularyRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<bool>? isEnabled,
    Expression<int>? sortOrder,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<bool>? byNameOnly,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (byNameOnly != null) 'by_name_only': byNameOnly,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VocabulariesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<bool>? isEnabled,
    Value<int>? sortOrder,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<bool>? byNameOnly,
    Value<int>? rowid,
  }) {
    return VocabulariesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      isEnabled: isEnabled ?? this.isEnabled,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      byNameOnly: byNameOnly ?? this.byNameOnly,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (byNameOnly.present) {
      map['by_name_only'] = Variable<bool>(byNameOnly.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VocabulariesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('byNameOnly: $byNameOnly, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VocabularyItemsTable extends VocabularyItems
    with TableInfo<$VocabularyItemsTable, VocabularyItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VocabularyItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _vocabularyIdMeta = const VerificationMeta(
    'vocabularyId',
  );
  @override
  late final GeneratedColumn<String> vocabularyId = GeneratedColumn<String>(
    'vocabulary_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _termMeta = const VerificationMeta('term');
  @override
  late final GeneratedColumn<String> term = GeneratedColumn<String>(
    'term',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    vocabularyId,
    term,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vocabulary_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<VocabularyItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('vocabulary_id')) {
      context.handle(
        _vocabularyIdMeta,
        vocabularyId.isAcceptableOrUnknown(
          data['vocabulary_id']!,
          _vocabularyIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_vocabularyIdMeta);
    }
    if (data.containsKey('term')) {
      context.handle(
        _termMeta,
        term.isAcceptableOrUnknown(data['term']!, _termMeta),
      );
    } else if (isInserting) {
      context.missing(_termMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VocabularyItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VocabularyItemRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      vocabularyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}vocabulary_id'],
      )!,
      term: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}term'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $VocabularyItemsTable createAlias(String alias) {
    return $VocabularyItemsTable(attachedDatabase, alias);
  }
}

class VocabularyItemRow extends DataClass
    implements Insertable<VocabularyItemRow> {
  final String id;
  final String vocabularyId;
  final String term;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const VocabularyItemRow({
    required this.id,
    required this.vocabularyId,
    required this.term,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['vocabulary_id'] = Variable<String>(vocabularyId);
    map['term'] = Variable<String>(term);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  VocabularyItemsCompanion toCompanion(bool nullToAbsent) {
    return VocabularyItemsCompanion(
      id: Value(id),
      vocabularyId: Value(vocabularyId),
      term: Value(term),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory VocabularyItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VocabularyItemRow(
      id: serializer.fromJson<String>(json['id']),
      vocabularyId: serializer.fromJson<String>(json['vocabularyId']),
      term: serializer.fromJson<String>(json['term']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'vocabularyId': serializer.toJson<String>(vocabularyId),
      'term': serializer.toJson<String>(term),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  VocabularyItemRow copyWith({
    String? id,
    String? vocabularyId,
    String? term,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => VocabularyItemRow(
    id: id ?? this.id,
    vocabularyId: vocabularyId ?? this.vocabularyId,
    term: term ?? this.term,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  VocabularyItemRow copyWithCompanion(VocabularyItemsCompanion data) {
    return VocabularyItemRow(
      id: data.id.present ? data.id.value : this.id,
      vocabularyId: data.vocabularyId.present
          ? data.vocabularyId.value
          : this.vocabularyId,
      term: data.term.present ? data.term.value : this.term,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VocabularyItemRow(')
          ..write('id: $id, ')
          ..write('vocabularyId: $vocabularyId, ')
          ..write('term: $term, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    vocabularyId,
    term,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VocabularyItemRow &&
          other.id == this.id &&
          other.vocabularyId == this.vocabularyId &&
          other.term == this.term &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class VocabularyItemsCompanion extends UpdateCompanion<VocabularyItemRow> {
  final Value<String> id;
  final Value<String> vocabularyId;
  final Value<String> term;
  final Value<int> sortOrder;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const VocabularyItemsCompanion({
    this.id = const Value.absent(),
    this.vocabularyId = const Value.absent(),
    this.term = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VocabularyItemsCompanion.insert({
    required String id,
    required String vocabularyId,
    required String term,
    this.sortOrder = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       vocabularyId = Value(vocabularyId),
       term = Value(term),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<VocabularyItemRow> custom({
    Expression<String>? id,
    Expression<String>? vocabularyId,
    Expression<String>? term,
    Expression<int>? sortOrder,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vocabularyId != null) 'vocabulary_id': vocabularyId,
      if (term != null) 'term': term,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VocabularyItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? vocabularyId,
    Value<String>? term,
    Value<int>? sortOrder,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return VocabularyItemsCompanion(
      id: id ?? this.id,
      vocabularyId: vocabularyId ?? this.vocabularyId,
      term: term ?? this.term,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (vocabularyId.present) {
      map['vocabulary_id'] = Variable<String>(vocabularyId.value);
    }
    if (term.present) {
      map['term'] = Variable<String>(term.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VocabularyItemsCompanion(')
          ..write('id: $id, ')
          ..write('vocabularyId: $vocabularyId, ')
          ..write('term: $term, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarCategoryAlertsTable extends CalendarCategoryAlerts
    with TableInfo<$CalendarCategoryAlertsTable, CategoryAlertRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarCategoryAlertsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('notify'),
  );
  static const VerificationMeta _offsetMinutesMeta = const VerificationMeta(
    'offsetMinutes',
  );
  @override
  late final GeneratedColumn<int> offsetMinutes = GeneratedColumn<int>(
    'offset_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _daysBeforeMeta = const VerificationMeta(
    'daysBefore',
  );
  @override
  late final GeneratedColumn<int> daysBefore = GeneratedColumn<int>(
    'days_before',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dayMinuteMeta = const VerificationMeta(
    'dayMinute',
  );
  @override
  late final GeneratedColumn<int> dayMinute = GeneratedColumn<int>(
    'day_minute',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _soundMeta = const VerificationMeta('sound');
  @override
  late final GeneratedColumn<String> sound = GeneratedColumn<String>(
    'sound',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    categoryId,
    mode,
    offsetMinutes,
    daysBefore,
    dayMinute,
    sound,
    enabled,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_category_alerts';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryAlertRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    }
    if (data.containsKey('offset_minutes')) {
      context.handle(
        _offsetMinutesMeta,
        offsetMinutes.isAcceptableOrUnknown(
          data['offset_minutes']!,
          _offsetMinutesMeta,
        ),
      );
    }
    if (data.containsKey('days_before')) {
      context.handle(
        _daysBeforeMeta,
        daysBefore.isAcceptableOrUnknown(data['days_before']!, _daysBeforeMeta),
      );
    }
    if (data.containsKey('day_minute')) {
      context.handle(
        _dayMinuteMeta,
        dayMinute.isAcceptableOrUnknown(data['day_minute']!, _dayMinuteMeta),
      );
    }
    if (data.containsKey('sound')) {
      context.handle(
        _soundMeta,
        sound.isAcceptableOrUnknown(data['sound']!, _soundMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryAlertRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryAlertRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      offsetMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}offset_minutes'],
      )!,
      daysBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}days_before'],
      )!,
      dayMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day_minute'],
      ),
      sound: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sound'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $CalendarCategoryAlertsTable createAlias(String alias) {
    return $CalendarCategoryAlertsTable(attachedDatabase, alias);
  }
}

class CategoryAlertRow extends DataClass
    implements Insertable<CategoryAlertRow> {
  final String id;
  final String categoryId;

  /// `notify` | `ring` — see `AlertMode`; unknown decodes to `notify`.
  final String mode;

  /// Minutes before a timed event's start. `0` is "at start".
  final int offsetMinutes;

  /// Whole days before an all-day event. `0` is "on the day".
  final int daysBefore;

  /// Minute of day an all-day alert fires at; `NULL` is the settings default.
  final int? dayMinute;

  /// Alarm sound id; `NULL` is the default sound. Alarm tier only.
  final String? sound;

  /// The category's own switch for this alert, across every event in it.
  final bool enabled;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const CategoryAlertRow({
    required this.id,
    required this.categoryId,
    required this.mode,
    required this.offsetMinutes,
    required this.daysBefore,
    this.dayMinute,
    this.sound,
    required this.enabled,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category_id'] = Variable<String>(categoryId);
    map['mode'] = Variable<String>(mode);
    map['offset_minutes'] = Variable<int>(offsetMinutes);
    map['days_before'] = Variable<int>(daysBefore);
    if (!nullToAbsent || dayMinute != null) {
      map['day_minute'] = Variable<int>(dayMinute);
    }
    if (!nullToAbsent || sound != null) {
      map['sound'] = Variable<String>(sound);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  CalendarCategoryAlertsCompanion toCompanion(bool nullToAbsent) {
    return CalendarCategoryAlertsCompanion(
      id: Value(id),
      categoryId: Value(categoryId),
      mode: Value(mode),
      offsetMinutes: Value(offsetMinutes),
      daysBefore: Value(daysBefore),
      dayMinute: dayMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(dayMinute),
      sound: sound == null && nullToAbsent
          ? const Value.absent()
          : Value(sound),
      enabled: Value(enabled),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory CategoryAlertRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryAlertRow(
      id: serializer.fromJson<String>(json['id']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      mode: serializer.fromJson<String>(json['mode']),
      offsetMinutes: serializer.fromJson<int>(json['offsetMinutes']),
      daysBefore: serializer.fromJson<int>(json['daysBefore']),
      dayMinute: serializer.fromJson<int?>(json['dayMinute']),
      sound: serializer.fromJson<String?>(json['sound']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'categoryId': serializer.toJson<String>(categoryId),
      'mode': serializer.toJson<String>(mode),
      'offsetMinutes': serializer.toJson<int>(offsetMinutes),
      'daysBefore': serializer.toJson<int>(daysBefore),
      'dayMinute': serializer.toJson<int?>(dayMinute),
      'sound': serializer.toJson<String?>(sound),
      'enabled': serializer.toJson<bool>(enabled),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  CategoryAlertRow copyWith({
    String? id,
    String? categoryId,
    String? mode,
    int? offsetMinutes,
    int? daysBefore,
    Value<int?> dayMinute = const Value.absent(),
    Value<String?> sound = const Value.absent(),
    bool? enabled,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => CategoryAlertRow(
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    mode: mode ?? this.mode,
    offsetMinutes: offsetMinutes ?? this.offsetMinutes,
    daysBefore: daysBefore ?? this.daysBefore,
    dayMinute: dayMinute.present ? dayMinute.value : this.dayMinute,
    sound: sound.present ? sound.value : this.sound,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  CategoryAlertRow copyWithCompanion(CalendarCategoryAlertsCompanion data) {
    return CategoryAlertRow(
      id: data.id.present ? data.id.value : this.id,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      mode: data.mode.present ? data.mode.value : this.mode,
      offsetMinutes: data.offsetMinutes.present
          ? data.offsetMinutes.value
          : this.offsetMinutes,
      daysBefore: data.daysBefore.present
          ? data.daysBefore.value
          : this.daysBefore,
      dayMinute: data.dayMinute.present ? data.dayMinute.value : this.dayMinute,
      sound: data.sound.present ? data.sound.value : this.sound,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryAlertRow(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('mode: $mode, ')
          ..write('offsetMinutes: $offsetMinutes, ')
          ..write('daysBefore: $daysBefore, ')
          ..write('dayMinute: $dayMinute, ')
          ..write('sound: $sound, ')
          ..write('enabled: $enabled, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    categoryId,
    mode,
    offsetMinutes,
    daysBefore,
    dayMinute,
    sound,
    enabled,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryAlertRow &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.mode == this.mode &&
          other.offsetMinutes == this.offsetMinutes &&
          other.daysBefore == this.daysBefore &&
          other.dayMinute == this.dayMinute &&
          other.sound == this.sound &&
          other.enabled == this.enabled &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class CalendarCategoryAlertsCompanion
    extends UpdateCompanion<CategoryAlertRow> {
  final Value<String> id;
  final Value<String> categoryId;
  final Value<String> mode;
  final Value<int> offsetMinutes;
  final Value<int> daysBefore;
  final Value<int?> dayMinute;
  final Value<String?> sound;
  final Value<bool> enabled;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const CalendarCategoryAlertsCompanion({
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.mode = const Value.absent(),
    this.offsetMinutes = const Value.absent(),
    this.daysBefore = const Value.absent(),
    this.dayMinute = const Value.absent(),
    this.sound = const Value.absent(),
    this.enabled = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarCategoryAlertsCompanion.insert({
    required String id,
    required String categoryId,
    this.mode = const Value.absent(),
    this.offsetMinutes = const Value.absent(),
    this.daysBefore = const Value.absent(),
    this.dayMinute = const Value.absent(),
    this.sound = const Value.absent(),
    this.enabled = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       categoryId = Value(categoryId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<CategoryAlertRow> custom({
    Expression<String>? id,
    Expression<String>? categoryId,
    Expression<String>? mode,
    Expression<int>? offsetMinutes,
    Expression<int>? daysBefore,
    Expression<int>? dayMinute,
    Expression<String>? sound,
    Expression<bool>? enabled,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (mode != null) 'mode': mode,
      if (offsetMinutes != null) 'offset_minutes': offsetMinutes,
      if (daysBefore != null) 'days_before': daysBefore,
      if (dayMinute != null) 'day_minute': dayMinute,
      if (sound != null) 'sound': sound,
      if (enabled != null) 'enabled': enabled,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarCategoryAlertsCompanion copyWith({
    Value<String>? id,
    Value<String>? categoryId,
    Value<String>? mode,
    Value<int>? offsetMinutes,
    Value<int>? daysBefore,
    Value<int?>? dayMinute,
    Value<String?>? sound,
    Value<bool>? enabled,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return CalendarCategoryAlertsCompanion(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      mode: mode ?? this.mode,
      offsetMinutes: offsetMinutes ?? this.offsetMinutes,
      daysBefore: daysBefore ?? this.daysBefore,
      dayMinute: dayMinute ?? this.dayMinute,
      sound: sound ?? this.sound,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (offsetMinutes.present) {
      map['offset_minutes'] = Variable<int>(offsetMinutes.value);
    }
    if (daysBefore.present) {
      map['days_before'] = Variable<int>(daysBefore.value);
    }
    if (dayMinute.present) {
      map['day_minute'] = Variable<int>(dayMinute.value);
    }
    if (sound.present) {
      map['sound'] = Variable<String>(sound.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarCategoryAlertsCompanion(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('mode: $mode, ')
          ..write('offsetMinutes: $offsetMinutes, ')
          ..write('daysBefore: $daysBefore, ')
          ..write('dayMinute: $dayMinute, ')
          ..write('sound: $sound, ')
          ..write('enabled: $enabled, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarCategoryProfilesTable extends CalendarCategoryProfiles
    with TableInfo<$CalendarCategoryProfilesTable, CategoryProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarCategoryProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('custom'),
  );
  static const VerificationMeta _areaMeta = const VerificationMeta('area');
  @override
  late final GeneratedColumn<String> area = GeneratedColumn<String>(
    'area',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _measureMeta = const VerificationMeta(
    'measure',
  );
  @override
  late final GeneratedColumn<String> measure = GeneratedColumn<String>(
    'measure',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nominalMinutesMeta = const VerificationMeta(
    'nominalMinutes',
  );
  @override
  late final GeneratedColumn<int> nominalMinutes = GeneratedColumn<int>(
    'nominal_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _markVerbMeta = const VerificationMeta(
    'markVerb',
  );
  @override
  late final GeneratedColumn<String> markVerb = GeneratedColumn<String>(
    'mark_verb',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _marksNewMeta = const VerificationMeta(
    'marksNew',
  );
  @override
  late final GeneratedColumn<bool> marksNew = GeneratedColumn<bool>(
    'marks_new',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("marks_new" IN (0, 1))',
    ),
  );
  static const VerificationMeta _assumeAbsentNewMeta = const VerificationMeta(
    'assumeAbsentNew',
  );
  @override
  late final GeneratedColumn<bool> assumeAbsentNew = GeneratedColumn<bool>(
    'assume_absent_new',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("assume_absent_new" IN (0, 1))',
    ),
  );
  static const VerificationMeta _countsHoursMeta = const VerificationMeta(
    'countsHours',
  );
  @override
  late final GeneratedColumn<bool> countsHours = GeneratedColumn<bool>(
    'counts_hours',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("counts_hours" IN (0, 1))',
    ),
  );
  static const VerificationMeta _targetKindMeta = const VerificationMeta(
    'targetKind',
  );
  @override
  late final GeneratedColumn<String> targetKind = GeneratedColumn<String>(
    'target_kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetValueMeta = const VerificationMeta(
    'targetValue',
  );
  @override
  late final GeneratedColumn<int> targetValue = GeneratedColumn<int>(
    'target_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetPeriodMeta = const VerificationMeta(
    'targetPeriod',
  );
  @override
  late final GeneratedColumn<String> targetPeriod = GeneratedColumn<String>(
    'target_period',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    categoryId,
    kind,
    area,
    measure,
    nominalMinutes,
    markVerb,
    marksNew,
    assumeAbsentNew,
    countsHours,
    targetKind,
    targetValue,
    targetPeriod,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_category_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('area')) {
      context.handle(
        _areaMeta,
        area.isAcceptableOrUnknown(data['area']!, _areaMeta),
      );
    }
    if (data.containsKey('measure')) {
      context.handle(
        _measureMeta,
        measure.isAcceptableOrUnknown(data['measure']!, _measureMeta),
      );
    }
    if (data.containsKey('nominal_minutes')) {
      context.handle(
        _nominalMinutesMeta,
        nominalMinutes.isAcceptableOrUnknown(
          data['nominal_minutes']!,
          _nominalMinutesMeta,
        ),
      );
    }
    if (data.containsKey('mark_verb')) {
      context.handle(
        _markVerbMeta,
        markVerb.isAcceptableOrUnknown(data['mark_verb']!, _markVerbMeta),
      );
    }
    if (data.containsKey('marks_new')) {
      context.handle(
        _marksNewMeta,
        marksNew.isAcceptableOrUnknown(data['marks_new']!, _marksNewMeta),
      );
    }
    if (data.containsKey('assume_absent_new')) {
      context.handle(
        _assumeAbsentNewMeta,
        assumeAbsentNew.isAcceptableOrUnknown(
          data['assume_absent_new']!,
          _assumeAbsentNewMeta,
        ),
      );
    }
    if (data.containsKey('counts_hours')) {
      context.handle(
        _countsHoursMeta,
        countsHours.isAcceptableOrUnknown(
          data['counts_hours']!,
          _countsHoursMeta,
        ),
      );
    }
    if (data.containsKey('target_kind')) {
      context.handle(
        _targetKindMeta,
        targetKind.isAcceptableOrUnknown(data['target_kind']!, _targetKindMeta),
      );
    }
    if (data.containsKey('target_value')) {
      context.handle(
        _targetValueMeta,
        targetValue.isAcceptableOrUnknown(
          data['target_value']!,
          _targetValueMeta,
        ),
      );
    }
    if (data.containsKey('target_period')) {
      context.handle(
        _targetPeriodMeta,
        targetPeriod.isAcceptableOrUnknown(
          data['target_period']!,
          _targetPeriodMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      area: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}area'],
      ),
      measure: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}measure'],
      ),
      nominalMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}nominal_minutes'],
      ),
      markVerb: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mark_verb'],
      ),
      marksNew: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}marks_new'],
      ),
      assumeAbsentNew: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}assume_absent_new'],
      ),
      countsHours: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}counts_hours'],
      ),
      targetKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_kind'],
      ),
      targetValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_value'],
      ),
      targetPeriod: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_period'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $CalendarCategoryProfilesTable createAlias(String alias) {
    return $CalendarCategoryProfilesTable(attachedDatabase, alias);
  }
}

class CategoryProfileRow extends DataClass
    implements Insertable<CategoryProfileRow> {
  final String id;
  final String categoryId;

  /// The catalogue key; `custom` when the owner never picked one.
  final String kind;
  final String? area;

  /// Override of the kind's primary measure.
  final String? measure;

  /// The confirmed "counts as" length an untimed occurrence earns; `NULL` is
  /// none.
  final int? nominalMinutes;

  /// Override of the kind's mark verb; `''` turns marking off.
  final String? markVerb;

  /// Whether new events in the category track presence.
  final bool? marksNew;

  /// Whether new events in the category assume absent.
  final bool? assumeAbsentNew;
  final bool? countsHours;

  /// `atLeast` | `atMost` | `maxGap` | `budget`; `NULL` is no goal.
  final String? targetKind;
  final int? targetValue;

  /// `day` | `week` | `month` | `year`.
  final String? targetPeriod;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one; NULL until then.
  final String? ownerId;
  const CategoryProfileRow({
    required this.id,
    required this.categoryId,
    required this.kind,
    this.area,
    this.measure,
    this.nominalMinutes,
    this.markVerb,
    this.marksNew,
    this.assumeAbsentNew,
    this.countsHours,
    this.targetKind,
    this.targetValue,
    this.targetPeriod,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category_id'] = Variable<String>(categoryId);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || area != null) {
      map['area'] = Variable<String>(area);
    }
    if (!nullToAbsent || measure != null) {
      map['measure'] = Variable<String>(measure);
    }
    if (!nullToAbsent || nominalMinutes != null) {
      map['nominal_minutes'] = Variable<int>(nominalMinutes);
    }
    if (!nullToAbsent || markVerb != null) {
      map['mark_verb'] = Variable<String>(markVerb);
    }
    if (!nullToAbsent || marksNew != null) {
      map['marks_new'] = Variable<bool>(marksNew);
    }
    if (!nullToAbsent || assumeAbsentNew != null) {
      map['assume_absent_new'] = Variable<bool>(assumeAbsentNew);
    }
    if (!nullToAbsent || countsHours != null) {
      map['counts_hours'] = Variable<bool>(countsHours);
    }
    if (!nullToAbsent || targetKind != null) {
      map['target_kind'] = Variable<String>(targetKind);
    }
    if (!nullToAbsent || targetValue != null) {
      map['target_value'] = Variable<int>(targetValue);
    }
    if (!nullToAbsent || targetPeriod != null) {
      map['target_period'] = Variable<String>(targetPeriod);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  CalendarCategoryProfilesCompanion toCompanion(bool nullToAbsent) {
    return CalendarCategoryProfilesCompanion(
      id: Value(id),
      categoryId: Value(categoryId),
      kind: Value(kind),
      area: area == null && nullToAbsent ? const Value.absent() : Value(area),
      measure: measure == null && nullToAbsent
          ? const Value.absent()
          : Value(measure),
      nominalMinutes: nominalMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(nominalMinutes),
      markVerb: markVerb == null && nullToAbsent
          ? const Value.absent()
          : Value(markVerb),
      marksNew: marksNew == null && nullToAbsent
          ? const Value.absent()
          : Value(marksNew),
      assumeAbsentNew: assumeAbsentNew == null && nullToAbsent
          ? const Value.absent()
          : Value(assumeAbsentNew),
      countsHours: countsHours == null && nullToAbsent
          ? const Value.absent()
          : Value(countsHours),
      targetKind: targetKind == null && nullToAbsent
          ? const Value.absent()
          : Value(targetKind),
      targetValue: targetValue == null && nullToAbsent
          ? const Value.absent()
          : Value(targetValue),
      targetPeriod: targetPeriod == null && nullToAbsent
          ? const Value.absent()
          : Value(targetPeriod),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory CategoryProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryProfileRow(
      id: serializer.fromJson<String>(json['id']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      kind: serializer.fromJson<String>(json['kind']),
      area: serializer.fromJson<String?>(json['area']),
      measure: serializer.fromJson<String?>(json['measure']),
      nominalMinutes: serializer.fromJson<int?>(json['nominalMinutes']),
      markVerb: serializer.fromJson<String?>(json['markVerb']),
      marksNew: serializer.fromJson<bool?>(json['marksNew']),
      assumeAbsentNew: serializer.fromJson<bool?>(json['assumeAbsentNew']),
      countsHours: serializer.fromJson<bool?>(json['countsHours']),
      targetKind: serializer.fromJson<String?>(json['targetKind']),
      targetValue: serializer.fromJson<int?>(json['targetValue']),
      targetPeriod: serializer.fromJson<String?>(json['targetPeriod']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'categoryId': serializer.toJson<String>(categoryId),
      'kind': serializer.toJson<String>(kind),
      'area': serializer.toJson<String?>(area),
      'measure': serializer.toJson<String?>(measure),
      'nominalMinutes': serializer.toJson<int?>(nominalMinutes),
      'markVerb': serializer.toJson<String?>(markVerb),
      'marksNew': serializer.toJson<bool?>(marksNew),
      'assumeAbsentNew': serializer.toJson<bool?>(assumeAbsentNew),
      'countsHours': serializer.toJson<bool?>(countsHours),
      'targetKind': serializer.toJson<String?>(targetKind),
      'targetValue': serializer.toJson<int?>(targetValue),
      'targetPeriod': serializer.toJson<String?>(targetPeriod),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  CategoryProfileRow copyWith({
    String? id,
    String? categoryId,
    String? kind,
    Value<String?> area = const Value.absent(),
    Value<String?> measure = const Value.absent(),
    Value<int?> nominalMinutes = const Value.absent(),
    Value<String?> markVerb = const Value.absent(),
    Value<bool?> marksNew = const Value.absent(),
    Value<bool?> assumeAbsentNew = const Value.absent(),
    Value<bool?> countsHours = const Value.absent(),
    Value<String?> targetKind = const Value.absent(),
    Value<int?> targetValue = const Value.absent(),
    Value<String?> targetPeriod = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => CategoryProfileRow(
    id: id ?? this.id,
    categoryId: categoryId ?? this.categoryId,
    kind: kind ?? this.kind,
    area: area.present ? area.value : this.area,
    measure: measure.present ? measure.value : this.measure,
    nominalMinutes: nominalMinutes.present
        ? nominalMinutes.value
        : this.nominalMinutes,
    markVerb: markVerb.present ? markVerb.value : this.markVerb,
    marksNew: marksNew.present ? marksNew.value : this.marksNew,
    assumeAbsentNew: assumeAbsentNew.present
        ? assumeAbsentNew.value
        : this.assumeAbsentNew,
    countsHours: countsHours.present ? countsHours.value : this.countsHours,
    targetKind: targetKind.present ? targetKind.value : this.targetKind,
    targetValue: targetValue.present ? targetValue.value : this.targetValue,
    targetPeriod: targetPeriod.present ? targetPeriod.value : this.targetPeriod,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  CategoryProfileRow copyWithCompanion(CalendarCategoryProfilesCompanion data) {
    return CategoryProfileRow(
      id: data.id.present ? data.id.value : this.id,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      kind: data.kind.present ? data.kind.value : this.kind,
      area: data.area.present ? data.area.value : this.area,
      measure: data.measure.present ? data.measure.value : this.measure,
      nominalMinutes: data.nominalMinutes.present
          ? data.nominalMinutes.value
          : this.nominalMinutes,
      markVerb: data.markVerb.present ? data.markVerb.value : this.markVerb,
      marksNew: data.marksNew.present ? data.marksNew.value : this.marksNew,
      assumeAbsentNew: data.assumeAbsentNew.present
          ? data.assumeAbsentNew.value
          : this.assumeAbsentNew,
      countsHours: data.countsHours.present
          ? data.countsHours.value
          : this.countsHours,
      targetKind: data.targetKind.present
          ? data.targetKind.value
          : this.targetKind,
      targetValue: data.targetValue.present
          ? data.targetValue.value
          : this.targetValue,
      targetPeriod: data.targetPeriod.present
          ? data.targetPeriod.value
          : this.targetPeriod,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryProfileRow(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('kind: $kind, ')
          ..write('area: $area, ')
          ..write('measure: $measure, ')
          ..write('nominalMinutes: $nominalMinutes, ')
          ..write('markVerb: $markVerb, ')
          ..write('marksNew: $marksNew, ')
          ..write('assumeAbsentNew: $assumeAbsentNew, ')
          ..write('countsHours: $countsHours, ')
          ..write('targetKind: $targetKind, ')
          ..write('targetValue: $targetValue, ')
          ..write('targetPeriod: $targetPeriod, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    categoryId,
    kind,
    area,
    measure,
    nominalMinutes,
    markVerb,
    marksNew,
    assumeAbsentNew,
    countsHours,
    targetKind,
    targetValue,
    targetPeriod,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryProfileRow &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.kind == this.kind &&
          other.area == this.area &&
          other.measure == this.measure &&
          other.nominalMinutes == this.nominalMinutes &&
          other.markVerb == this.markVerb &&
          other.marksNew == this.marksNew &&
          other.assumeAbsentNew == this.assumeAbsentNew &&
          other.countsHours == this.countsHours &&
          other.targetKind == this.targetKind &&
          other.targetValue == this.targetValue &&
          other.targetPeriod == this.targetPeriod &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class CalendarCategoryProfilesCompanion
    extends UpdateCompanion<CategoryProfileRow> {
  final Value<String> id;
  final Value<String> categoryId;
  final Value<String> kind;
  final Value<String?> area;
  final Value<String?> measure;
  final Value<int?> nominalMinutes;
  final Value<String?> markVerb;
  final Value<bool?> marksNew;
  final Value<bool?> assumeAbsentNew;
  final Value<bool?> countsHours;
  final Value<String?> targetKind;
  final Value<int?> targetValue;
  final Value<String?> targetPeriod;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const CalendarCategoryProfilesCompanion({
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.kind = const Value.absent(),
    this.area = const Value.absent(),
    this.measure = const Value.absent(),
    this.nominalMinutes = const Value.absent(),
    this.markVerb = const Value.absent(),
    this.marksNew = const Value.absent(),
    this.assumeAbsentNew = const Value.absent(),
    this.countsHours = const Value.absent(),
    this.targetKind = const Value.absent(),
    this.targetValue = const Value.absent(),
    this.targetPeriod = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarCategoryProfilesCompanion.insert({
    required String id,
    required String categoryId,
    this.kind = const Value.absent(),
    this.area = const Value.absent(),
    this.measure = const Value.absent(),
    this.nominalMinutes = const Value.absent(),
    this.markVerb = const Value.absent(),
    this.marksNew = const Value.absent(),
    this.assumeAbsentNew = const Value.absent(),
    this.countsHours = const Value.absent(),
    this.targetKind = const Value.absent(),
    this.targetValue = const Value.absent(),
    this.targetPeriod = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       categoryId = Value(categoryId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<CategoryProfileRow> custom({
    Expression<String>? id,
    Expression<String>? categoryId,
    Expression<String>? kind,
    Expression<String>? area,
    Expression<String>? measure,
    Expression<int>? nominalMinutes,
    Expression<String>? markVerb,
    Expression<bool>? marksNew,
    Expression<bool>? assumeAbsentNew,
    Expression<bool>? countsHours,
    Expression<String>? targetKind,
    Expression<int>? targetValue,
    Expression<String>? targetPeriod,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (kind != null) 'kind': kind,
      if (area != null) 'area': area,
      if (measure != null) 'measure': measure,
      if (nominalMinutes != null) 'nominal_minutes': nominalMinutes,
      if (markVerb != null) 'mark_verb': markVerb,
      if (marksNew != null) 'marks_new': marksNew,
      if (assumeAbsentNew != null) 'assume_absent_new': assumeAbsentNew,
      if (countsHours != null) 'counts_hours': countsHours,
      if (targetKind != null) 'target_kind': targetKind,
      if (targetValue != null) 'target_value': targetValue,
      if (targetPeriod != null) 'target_period': targetPeriod,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarCategoryProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? categoryId,
    Value<String>? kind,
    Value<String?>? area,
    Value<String?>? measure,
    Value<int?>? nominalMinutes,
    Value<String?>? markVerb,
    Value<bool?>? marksNew,
    Value<bool?>? assumeAbsentNew,
    Value<bool?>? countsHours,
    Value<String?>? targetKind,
    Value<int?>? targetValue,
    Value<String?>? targetPeriod,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return CalendarCategoryProfilesCompanion(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      kind: kind ?? this.kind,
      area: area ?? this.area,
      measure: measure ?? this.measure,
      nominalMinutes: nominalMinutes ?? this.nominalMinutes,
      markVerb: markVerb ?? this.markVerb,
      marksNew: marksNew ?? this.marksNew,
      assumeAbsentNew: assumeAbsentNew ?? this.assumeAbsentNew,
      countsHours: countsHours ?? this.countsHours,
      targetKind: targetKind ?? this.targetKind,
      targetValue: targetValue ?? this.targetValue,
      targetPeriod: targetPeriod ?? this.targetPeriod,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (area.present) {
      map['area'] = Variable<String>(area.value);
    }
    if (measure.present) {
      map['measure'] = Variable<String>(measure.value);
    }
    if (nominalMinutes.present) {
      map['nominal_minutes'] = Variable<int>(nominalMinutes.value);
    }
    if (markVerb.present) {
      map['mark_verb'] = Variable<String>(markVerb.value);
    }
    if (marksNew.present) {
      map['marks_new'] = Variable<bool>(marksNew.value);
    }
    if (assumeAbsentNew.present) {
      map['assume_absent_new'] = Variable<bool>(assumeAbsentNew.value);
    }
    if (countsHours.present) {
      map['counts_hours'] = Variable<bool>(countsHours.value);
    }
    if (targetKind.present) {
      map['target_kind'] = Variable<String>(targetKind.value);
    }
    if (targetValue.present) {
      map['target_value'] = Variable<int>(targetValue.value);
    }
    if (targetPeriod.present) {
      map['target_period'] = Variable<String>(targetPeriod.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarCategoryProfilesCompanion(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('kind: $kind, ')
          ..write('area: $area, ')
          ..write('measure: $measure, ')
          ..write('nominalMinutes: $nominalMinutes, ')
          ..write('markVerb: $markVerb, ')
          ..write('marksNew: $marksNew, ')
          ..write('assumeAbsentNew: $assumeAbsentNew, ')
          ..write('countsHours: $countsHours, ')
          ..write('targetKind: $targetKind, ')
          ..write('targetValue: $targetValue, ')
          ..write('targetPeriod: $targetPeriod, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EventDigestsTable extends EventDigests
    with TableInfo<$EventDigestsTable, EventDigestRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventDigestsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    payload,
    enabled,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'event_digests';
  @override
  VerificationContext validateIntegrity(
    Insertable<EventDigestRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EventDigestRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EventDigestRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $EventDigestsTable createAlias(String alias) {
    return $EventDigestsTable(attachedDatabase, alias);
  }
}

class EventDigestRow extends DataClass implements Insertable<EventDigestRow> {
  final String id;
  final String name;

  /// `EventDigest.encodePayload()` — see the class doc.
  final String payload;

  /// The hub switch. A disabled digest is kept and arms nothing.
  final bool enabled;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;

  /// The owning account once sync binds one (**v43**); NULL until then.
  final String? ownerId;
  const EventDigestRow({
    required this.id,
    required this.name,
    required this.payload,
    required this.enabled,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['payload'] = Variable<String>(payload);
    map['enabled'] = Variable<bool>(enabled);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  EventDigestsCompanion toCompanion(bool nullToAbsent) {
    return EventDigestsCompanion(
      id: Value(id),
      name: Value(name),
      payload: Value(payload),
      enabled: Value(enabled),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory EventDigestRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EventDigestRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      payload: serializer.fromJson<String>(json['payload']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'payload': serializer.toJson<String>(payload),
      'enabled': serializer.toJson<bool>(enabled),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  EventDigestRow copyWith({
    String? id,
    String? name,
    String? payload,
    bool? enabled,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => EventDigestRow(
    id: id ?? this.id,
    name: name ?? this.name,
    payload: payload ?? this.payload,
    enabled: enabled ?? this.enabled,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  EventDigestRow copyWithCompanion(EventDigestsCompanion data) {
    return EventDigestRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      payload: data.payload.present ? data.payload.value : this.payload,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EventDigestRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('payload: $payload, ')
          ..write('enabled: $enabled, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    payload,
    enabled,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EventDigestRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.payload == this.payload &&
          other.enabled == this.enabled &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class EventDigestsCompanion extends UpdateCompanion<EventDigestRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> payload;
  final Value<bool> enabled;
  final Value<int> sortOrder;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const EventDigestsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.payload = const Value.absent(),
    this.enabled = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventDigestsCompanion.insert({
    required String id,
    this.name = const Value.absent(),
    required String payload,
    this.enabled = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       payload = Value(payload),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<EventDigestRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? payload,
    Expression<bool>? enabled,
    Expression<int>? sortOrder,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (payload != null) 'payload': payload,
      if (enabled != null) 'enabled': enabled,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventDigestsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? payload,
    Value<bool>? enabled,
    Value<int>? sortOrder,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return EventDigestsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      payload: payload ?? this.payload,
      enabled: enabled ?? this.enabled,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventDigestsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('payload: $payload, ')
          ..write('enabled: $enabled, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CalendarChecksTable extends CalendarChecks
    with TableInfo<$CalendarChecksTable, CalendarCheckRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CalendarChecksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _notifiesMeta = const VerificationMeta(
    'notifies',
  );
  @override
  late final GeneratedColumn<bool> notifies = GeneratedColumn<bool>(
    'notifies',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("notifies" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcTimestampMeta = const VerificationMeta(
    'hlcTimestamp',
  );
  @override
  late final GeneratedColumn<String> hlcTimestamp = GeneratedColumn<String>(
    'hlc_timestamp',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    payload,
    enabled,
    notifies,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'calendar_checks';
  @override
  VerificationContext validateIntegrity(
    Insertable<CalendarCheckRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('notifies')) {
      context.handle(
        _notifiesMeta,
        notifies.isAcceptableOrUnknown(data['notifies']!, _notifiesMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('hlc_timestamp')) {
      context.handle(
        _hlcTimestampMeta,
        hlcTimestamp.isAcceptableOrUnknown(
          data['hlc_timestamp']!,
          _hlcTimestampMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_hlcTimestampMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CalendarCheckRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CalendarCheckRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      notifies: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notifies'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      hlcTimestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc_timestamp'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}deleted_at'],
      ),
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      ),
    );
  }

  @override
  $CalendarChecksTable createAlias(String alias) {
    return $CalendarChecksTable(attachedDatabase, alias);
  }
}

class CalendarCheckRow extends DataClass
    implements Insertable<CalendarCheckRow> {
  final String id;
  final String name;

  /// `CalendarCheck.encodePayload()` — see the class doc.
  final String payload;

  /// False is paused: kept, judged in its history, notifying nothing.
  final bool enabled;

  /// Whether the stored check has a notice on, derived by the service on
  /// every write, so the scheduler's launch fast path asks one `EXISTS`
  /// instead of decoding every payload.
  final bool notifies;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String hlcTimestamp;
  final String deviceId;
  final int version;
  final bool isDeleted;
  final DateTime? deletedAt;
  final String? ownerId;
  const CalendarCheckRow({
    required this.id,
    required this.name,
    required this.payload,
    required this.enabled,
    required this.notifies,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    required this.hlcTimestamp,
    required this.deviceId,
    required this.version,
    required this.isDeleted,
    this.deletedAt,
    this.ownerId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['payload'] = Variable<String>(payload);
    map['enabled'] = Variable<bool>(enabled);
    map['notifies'] = Variable<bool>(notifies);
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    map['hlc_timestamp'] = Variable<String>(hlcTimestamp);
    map['device_id'] = Variable<String>(deviceId);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    return map;
  }

  CalendarChecksCompanion toCompanion(bool nullToAbsent) {
    return CalendarChecksCompanion(
      id: Value(id),
      name: Value(name),
      payload: Value(payload),
      enabled: Value(enabled),
      notifies: Value(notifies),
      sortOrder: Value(sortOrder),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      hlcTimestamp: Value(hlcTimestamp),
      deviceId: Value(deviceId),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      ownerId: ownerId == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerId),
    );
  }

  factory CalendarCheckRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CalendarCheckRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      payload: serializer.fromJson<String>(json['payload']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      notifies: serializer.fromJson<bool>(json['notifies']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      hlcTimestamp: serializer.fromJson<String>(json['hlcTimestamp']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'payload': serializer.toJson<String>(payload),
      'enabled': serializer.toJson<bool>(enabled),
      'notifies': serializer.toJson<bool>(notifies),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'hlcTimestamp': serializer.toJson<String>(hlcTimestamp),
      'deviceId': serializer.toJson<String>(deviceId),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'ownerId': serializer.toJson<String?>(ownerId),
    };
  }

  CalendarCheckRow copyWith({
    String? id,
    String? name,
    String? payload,
    bool? enabled,
    bool? notifies,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? hlcTimestamp,
    String? deviceId,
    int? version,
    bool? isDeleted,
    Value<DateTime?> deletedAt = const Value.absent(),
    Value<String?> ownerId = const Value.absent(),
  }) => CalendarCheckRow(
    id: id ?? this.id,
    name: name ?? this.name,
    payload: payload ?? this.payload,
    enabled: enabled ?? this.enabled,
    notifies: notifies ?? this.notifies,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
    deviceId: deviceId ?? this.deviceId,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
  );
  CalendarCheckRow copyWithCompanion(CalendarChecksCompanion data) {
    return CalendarCheckRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      payload: data.payload.present ? data.payload.value : this.payload,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      notifies: data.notifies.present ? data.notifies.value : this.notifies,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      hlcTimestamp: data.hlcTimestamp.present
          ? data.hlcTimestamp.value
          : this.hlcTimestamp,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CalendarCheckRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('payload: $payload, ')
          ..write('enabled: $enabled, ')
          ..write('notifies: $notifies, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    payload,
    enabled,
    notifies,
    sortOrder,
    createdAt,
    updatedAt,
    hlcTimestamp,
    deviceId,
    version,
    isDeleted,
    deletedAt,
    ownerId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CalendarCheckRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.payload == this.payload &&
          other.enabled == this.enabled &&
          other.notifies == this.notifies &&
          other.sortOrder == this.sortOrder &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.hlcTimestamp == this.hlcTimestamp &&
          other.deviceId == this.deviceId &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.ownerId == this.ownerId);
}

class CalendarChecksCompanion extends UpdateCompanion<CalendarCheckRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> payload;
  final Value<bool> enabled;
  final Value<bool> notifies;
  final Value<int> sortOrder;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String> hlcTimestamp;
  final Value<String> deviceId;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<DateTime?> deletedAt;
  final Value<String?> ownerId;
  final Value<int> rowid;
  const CalendarChecksCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.payload = const Value.absent(),
    this.enabled = const Value.absent(),
    this.notifies = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.hlcTimestamp = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CalendarChecksCompanion.insert({
    required String id,
    this.name = const Value.absent(),
    required String payload,
    this.enabled = const Value.absent(),
    this.notifies = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    required String hlcTimestamp,
    required String deviceId,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       payload = Value(payload),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       hlcTimestamp = Value(hlcTimestamp),
       deviceId = Value(deviceId);
  static Insertable<CalendarCheckRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? payload,
    Expression<bool>? enabled,
    Expression<bool>? notifies,
    Expression<int>? sortOrder,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? hlcTimestamp,
    Expression<String>? deviceId,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<DateTime>? deletedAt,
    Expression<String>? ownerId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (payload != null) 'payload': payload,
      if (enabled != null) 'enabled': enabled,
      if (notifies != null) 'notifies': notifies,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (hlcTimestamp != null) 'hlc_timestamp': hlcTimestamp,
      if (deviceId != null) 'device_id': deviceId,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (ownerId != null) 'owner_id': ownerId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CalendarChecksCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? payload,
    Value<bool>? enabled,
    Value<bool>? notifies,
    Value<int>? sortOrder,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String>? hlcTimestamp,
    Value<String>? deviceId,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<DateTime?>? deletedAt,
    Value<String?>? ownerId,
    Value<int>? rowid,
  }) {
    return CalendarChecksCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      payload: payload ?? this.payload,
      enabled: enabled ?? this.enabled,
      notifies: notifies ?? this.notifies,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hlcTimestamp: hlcTimestamp ?? this.hlcTimestamp,
      deviceId: deviceId ?? this.deviceId,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      ownerId: ownerId ?? this.ownerId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (notifies.present) {
      map['notifies'] = Variable<bool>(notifies.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (hlcTimestamp.present) {
      map['hlc_timestamp'] = Variable<String>(hlcTimestamp.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CalendarChecksCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('payload: $payload, ')
          ..write('enabled: $enabled, ')
          ..write('notifies: $notifies, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('hlcTimestamp: $hlcTimestamp, ')
          ..write('deviceId: $deviceId, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('ownerId: $ownerId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox
    with TableInfo<$SyncOutboxTable, SyncOutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _syncedTableMeta = const VerificationMeta(
    'syncedTable',
  );
  @override
  late final GeneratedColumn<String> syncedTable = GeneratedColumn<String>(
    'table_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowKeyMeta = const VerificationMeta('rowKey');
  @override
  late final GeneratedColumn<String> rowKey = GeneratedColumn<String>(
    'row_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _opMeta = const VerificationMeta('op');
  @override
  late final GeneratedColumn<String> op = GeneratedColumn<String>(
    'op',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enqueuedAtMeta = const VerificationMeta(
    'enqueuedAt',
  );
  @override
  late final GeneratedColumn<DateTime> enqueuedAt = GeneratedColumn<DateTime>(
    'enqueued_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _republishMeta = const VerificationMeta(
    'republish',
  );
  @override
  late final GeneratedColumn<bool> republish = GeneratedColumn<bool>(
    'republish',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("republish" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    syncedTable,
    rowKey,
    hlc,
    op,
    enqueuedAt,
    republish,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('table_name')) {
      context.handle(
        _syncedTableMeta,
        syncedTable.isAcceptableOrUnknown(
          data['table_name']!,
          _syncedTableMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_syncedTableMeta);
    }
    if (data.containsKey('row_key')) {
      context.handle(
        _rowKeyMeta,
        rowKey.isAcceptableOrUnknown(data['row_key']!, _rowKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_rowKeyMeta);
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    if (data.containsKey('op')) {
      context.handle(_opMeta, op.isAcceptableOrUnknown(data['op']!, _opMeta));
    } else if (isInserting) {
      context.missing(_opMeta);
    }
    if (data.containsKey('enqueued_at')) {
      context.handle(
        _enqueuedAtMeta,
        enqueuedAt.isAcceptableOrUnknown(data['enqueued_at']!, _enqueuedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_enqueuedAtMeta);
    }
    if (data.containsKey('republish')) {
      context.handle(
        _republishMeta,
        republish.isAcceptableOrUnknown(data['republish']!, _republishMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {syncedTable, rowKey};
  @override
  SyncOutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxRow(
      syncedTable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}table_name'],
      )!,
      rowKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_key'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
      op: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op'],
      )!,
      enqueuedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}enqueued_at'],
      )!,
      republish: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}republish'],
      )!,
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class SyncOutboxRow extends DataClass implements Insertable<SyncOutboxRow> {
  /// The SQL name of the changed row's table. Not `tableName` in Dart, which
  /// [Table] already owns.
  final String syncedTable;
  final String rowKey;

  /// The HLC the row was written at, so a push can tell whether the row moved
  /// again after it was read.
  final String hlc;

  /// `upsert` or `tombstone` (`OutboxOp`). `tombstone` means the write
  /// soft-deleted the row: it is pushed as the tombstone row, so the delete
  /// merges by HLC like any other write.
  final String op;
  final DateTime enqueuedAt;

  /// Whether the entry re-sends a version the space already holds — the wire
  /// cutover's re-queue of every note, and the re-queue of a note the space
  /// holds in an older build's shape (**v51**) — rather than a write this
  /// device has not pushed. A remote that overwrites such a row loses no
  /// text, so the conflict check (`NoteDao.mergeNoteDocument`) reads the
  /// entry as nothing pending. Every real write resets it; the drain, the
  /// acks, the parks and the queue's order ignore it.
  final bool republish;
  const SyncOutboxRow({
    required this.syncedTable,
    required this.rowKey,
    required this.hlc,
    required this.op,
    required this.enqueuedAt,
    required this.republish,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['table_name'] = Variable<String>(syncedTable);
    map['row_key'] = Variable<String>(rowKey);
    map['hlc'] = Variable<String>(hlc);
    map['op'] = Variable<String>(op);
    map['enqueued_at'] = Variable<DateTime>(enqueuedAt);
    map['republish'] = Variable<bool>(republish);
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      syncedTable: Value(syncedTable),
      rowKey: Value(rowKey),
      hlc: Value(hlc),
      op: Value(op),
      enqueuedAt: Value(enqueuedAt),
      republish: Value(republish),
    );
  }

  factory SyncOutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxRow(
      syncedTable: serializer.fromJson<String>(json['syncedTable']),
      rowKey: serializer.fromJson<String>(json['rowKey']),
      hlc: serializer.fromJson<String>(json['hlc']),
      op: serializer.fromJson<String>(json['op']),
      enqueuedAt: serializer.fromJson<DateTime>(json['enqueuedAt']),
      republish: serializer.fromJson<bool>(json['republish']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'syncedTable': serializer.toJson<String>(syncedTable),
      'rowKey': serializer.toJson<String>(rowKey),
      'hlc': serializer.toJson<String>(hlc),
      'op': serializer.toJson<String>(op),
      'enqueuedAt': serializer.toJson<DateTime>(enqueuedAt),
      'republish': serializer.toJson<bool>(republish),
    };
  }

  SyncOutboxRow copyWith({
    String? syncedTable,
    String? rowKey,
    String? hlc,
    String? op,
    DateTime? enqueuedAt,
    bool? republish,
  }) => SyncOutboxRow(
    syncedTable: syncedTable ?? this.syncedTable,
    rowKey: rowKey ?? this.rowKey,
    hlc: hlc ?? this.hlc,
    op: op ?? this.op,
    enqueuedAt: enqueuedAt ?? this.enqueuedAt,
    republish: republish ?? this.republish,
  );
  SyncOutboxRow copyWithCompanion(SyncOutboxCompanion data) {
    return SyncOutboxRow(
      syncedTable: data.syncedTable.present
          ? data.syncedTable.value
          : this.syncedTable,
      rowKey: data.rowKey.present ? data.rowKey.value : this.rowKey,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
      op: data.op.present ? data.op.value : this.op,
      enqueuedAt: data.enqueuedAt.present
          ? data.enqueuedAt.value
          : this.enqueuedAt,
      republish: data.republish.present ? data.republish.value : this.republish,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxRow(')
          ..write('syncedTable: $syncedTable, ')
          ..write('rowKey: $rowKey, ')
          ..write('hlc: $hlc, ')
          ..write('op: $op, ')
          ..write('enqueuedAt: $enqueuedAt, ')
          ..write('republish: $republish')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(syncedTable, rowKey, hlc, op, enqueuedAt, republish);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxRow &&
          other.syncedTable == this.syncedTable &&
          other.rowKey == this.rowKey &&
          other.hlc == this.hlc &&
          other.op == this.op &&
          other.enqueuedAt == this.enqueuedAt &&
          other.republish == this.republish);
}

class SyncOutboxCompanion extends UpdateCompanion<SyncOutboxRow> {
  final Value<String> syncedTable;
  final Value<String> rowKey;
  final Value<String> hlc;
  final Value<String> op;
  final Value<DateTime> enqueuedAt;
  final Value<bool> republish;
  final Value<int> rowid;
  const SyncOutboxCompanion({
    this.syncedTable = const Value.absent(),
    this.rowKey = const Value.absent(),
    this.hlc = const Value.absent(),
    this.op = const Value.absent(),
    this.enqueuedAt = const Value.absent(),
    this.republish = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    required String syncedTable,
    required String rowKey,
    required String hlc,
    required String op,
    required DateTime enqueuedAt,
    this.republish = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : syncedTable = Value(syncedTable),
       rowKey = Value(rowKey),
       hlc = Value(hlc),
       op = Value(op),
       enqueuedAt = Value(enqueuedAt);
  static Insertable<SyncOutboxRow> custom({
    Expression<String>? syncedTable,
    Expression<String>? rowKey,
    Expression<String>? hlc,
    Expression<String>? op,
    Expression<DateTime>? enqueuedAt,
    Expression<bool>? republish,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (syncedTable != null) 'table_name': syncedTable,
      if (rowKey != null) 'row_key': rowKey,
      if (hlc != null) 'hlc': hlc,
      if (op != null) 'op': op,
      if (enqueuedAt != null) 'enqueued_at': enqueuedAt,
      if (republish != null) 'republish': republish,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<String>? syncedTable,
    Value<String>? rowKey,
    Value<String>? hlc,
    Value<String>? op,
    Value<DateTime>? enqueuedAt,
    Value<bool>? republish,
    Value<int>? rowid,
  }) {
    return SyncOutboxCompanion(
      syncedTable: syncedTable ?? this.syncedTable,
      rowKey: rowKey ?? this.rowKey,
      hlc: hlc ?? this.hlc,
      op: op ?? this.op,
      enqueuedAt: enqueuedAt ?? this.enqueuedAt,
      republish: republish ?? this.republish,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (syncedTable.present) {
      map['table_name'] = Variable<String>(syncedTable.value);
    }
    if (rowKey.present) {
      map['row_key'] = Variable<String>(rowKey.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (op.present) {
      map['op'] = Variable<String>(op.value);
    }
    if (enqueuedAt.present) {
      map['enqueued_at'] = Variable<DateTime>(enqueuedAt.value);
    }
    if (republish.present) {
      map['republish'] = Variable<bool>(republish.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('syncedTable: $syncedTable, ')
          ..write('rowKey: $rowKey, ')
          ..write('hlc: $hlc, ')
          ..write('op: $op, ')
          ..write('enqueuedAt: $enqueuedAt, ')
          ..write('republish: $republish, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $FoldersTable folders = $FoldersTable(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $ContentChunksTable contentChunks = $ContentChunksTable(this);
  late final $SyncMetadataTable syncMetadata = $SyncMetadataTable(this);
  late final $UserSettingsTable userSettings = $UserSettingsTable(this);
  late final $CountersTable counters = $CountersTable(this);
  late final $CounterValuesTable counterValues = $CounterValuesTable(this);
  late final $CalendarEventsTable calendarEvents = $CalendarEventsTable(this);
  late final $PublicHolidaysTableTable publicHolidaysTable =
      $PublicHolidaysTableTable(this);
  late final $CalendarCategoriesTable calendarCategories =
      $CalendarCategoriesTable(this);
  late final $EventOccurrenceDescriptionsTable eventOccurrenceDescriptions =
      $EventOccurrenceDescriptionsTable(this);
  late final $EventAbsencesTable eventAbsences = $EventAbsencesTable(this);
  late final $EventTemplatesTable eventTemplates = $EventTemplatesTable(this);
  late final $CalendarFilterPresetsTable calendarFilterPresets =
      $CalendarFilterPresetsTable(this);
  late final $OverviewViewsTable overviewViews = $OverviewViewsTable(this);
  late final $EventSkipsTable eventSkips = $EventSkipsTable(this);
  late final $EventAlertsTable eventAlerts = $EventAlertsTable(this);
  late final $AlertRegistrationsTable alertRegistrations =
      $AlertRegistrationsTable(this);
  late final $VocabulariesTable vocabularies = $VocabulariesTable(this);
  late final $VocabularyItemsTable vocabularyItems = $VocabularyItemsTable(
    this,
  );
  late final $CalendarCategoryAlertsTable calendarCategoryAlerts =
      $CalendarCategoryAlertsTable(this);
  late final $CalendarCategoryProfilesTable calendarCategoryProfiles =
      $CalendarCategoryProfilesTable(this);
  late final $EventDigestsTable eventDigests = $EventDigestsTable(this);
  late final $CalendarChecksTable calendarChecks = $CalendarChecksTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final FolderDao folderDao = FolderDao(this as AppDatabase);
  late final NoteDao noteDao = NoteDao(this as AppDatabase);
  late final ContentChunkDao contentChunkDao = ContentChunkDao(
    this as AppDatabase,
  );
  late final SyncDao syncDao = SyncDao(this as AppDatabase);
  late final UserSettingsDao userSettingsDao = UserSettingsDao(
    this as AppDatabase,
  );
  late final CounterDao counterDao = CounterDao(this as AppDatabase);
  late final CalendarEventDao calendarEventDao = CalendarEventDao(
    this as AppDatabase,
  );
  late final PublicHolidayDao publicHolidayDao = PublicHolidayDao(
    this as AppDatabase,
  );
  late final CalendarCategoryDao calendarCategoryDao = CalendarCategoryDao(
    this as AppDatabase,
  );
  late final EventOccurrenceDao eventOccurrenceDao = EventOccurrenceDao(
    this as AppDatabase,
  );
  late final EventAbsenceDao eventAbsenceDao = EventAbsenceDao(
    this as AppDatabase,
  );
  late final EventTemplateDao eventTemplateDao = EventTemplateDao(
    this as AppDatabase,
  );
  late final FilterPresetDao filterPresetDao = FilterPresetDao(
    this as AppDatabase,
  );
  late final OverviewViewDao overviewViewDao = OverviewViewDao(
    this as AppDatabase,
  );
  late final EventSkipDao eventSkipDao = EventSkipDao(this as AppDatabase);
  late final EventAlertDao eventAlertDao = EventAlertDao(this as AppDatabase);
  late final AlertRegistrationDao alertRegistrationDao = AlertRegistrationDao(
    this as AppDatabase,
  );
  late final VocabularyDao vocabularyDao = VocabularyDao(this as AppDatabase);
  late final CategoryAlertDao categoryAlertDao = CategoryAlertDao(
    this as AppDatabase,
  );
  late final CategoryProfileDao categoryProfileDao = CategoryProfileDao(
    this as AppDatabase,
  );
  late final EventDigestDao eventDigestDao = EventDigestDao(
    this as AppDatabase,
  );
  late final CalendarCheckDao calendarCheckDao = CalendarCheckDao(
    this as AppDatabase,
  );
  late final SyncOutboxDao syncOutboxDao = SyncOutboxDao(this as AppDatabase);
  late final SharedRowDao sharedRowDao = SharedRowDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    folders,
    notes,
    contentChunks,
    syncMetadata,
    userSettings,
    counters,
    counterValues,
    calendarEvents,
    publicHolidaysTable,
    calendarCategories,
    eventOccurrenceDescriptions,
    eventAbsences,
    eventTemplates,
    calendarFilterPresets,
    overviewViews,
    eventSkips,
    eventAlerts,
    alertRegistrations,
    vocabularies,
    vocabularyItems,
    calendarCategoryAlerts,
    calendarCategoryProfiles,
    eventDigests,
    calendarChecks,
    syncOutbox,
  ];
}

typedef $$FoldersTableCreateCompanionBuilder =
    FoldersCompanion Function({
      required String id,
      required String name,
      Value<String?> parentId,
      Value<int> position,
      Value<int> label,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<String?> noteSortOrder,
      Value<String?> subfolderSortOrder,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String?> sharedPair,
      Value<String?> sharedStamp,
      Value<int> rowid,
    });
typedef $$FoldersTableUpdateCompanionBuilder =
    FoldersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String?> parentId,
      Value<int> position,
      Value<int> label,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String?> noteSortOrder,
      Value<String?> subfolderSortOrder,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String?> sharedPair,
      Value<String?> sharedStamp,
      Value<int> rowid,
    });

class $$FoldersTableFilterComposer
    extends Composer<_$AppDatabase, $FoldersTable> {
  $$FoldersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteSortOrder => $composableBuilder(
    column: $table.noteSortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subfolderSortOrder => $composableBuilder(
    column: $table.subfolderSortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FoldersTableOrderingComposer
    extends Composer<_$AppDatabase, $FoldersTable> {
  $$FoldersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteSortOrder => $composableBuilder(
    column: $table.noteSortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subfolderSortOrder => $composableBuilder(
    column: $table.subfolderSortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FoldersTableAnnotationComposer
    extends Composer<_$AppDatabase, $FoldersTable> {
  $$FoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get noteSortOrder => $composableBuilder(
    column: $table.noteSortOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get subfolderSortOrder => $composableBuilder(
    column: $table.subfolderSortOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => column,
  );
}

class $$FoldersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FoldersTable,
          Folder,
          $$FoldersTableFilterComposer,
          $$FoldersTableOrderingComposer,
          $$FoldersTableAnnotationComposer,
          $$FoldersTableCreateCompanionBuilder,
          $$FoldersTableUpdateCompanionBuilder,
          (Folder, BaseReferences<_$AppDatabase, $FoldersTable, Folder>),
          Folder,
          PrefetchHooks Function()
        > {
  $$FoldersTableTableManager(_$AppDatabase db, $FoldersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> label = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String?> noteSortOrder = const Value.absent(),
                Value<String?> subfolderSortOrder = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> sharedPair = const Value.absent(),
                Value<String?> sharedStamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FoldersCompanion(
                id: id,
                name: name,
                parentId: parentId,
                position: position,
                label: label,
                createdAt: createdAt,
                updatedAt: updatedAt,
                noteSortOrder: noteSortOrder,
                subfolderSortOrder: subfolderSortOrder,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                sharedPair: sharedPair,
                sharedStamp: sharedStamp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> parentId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> label = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String?> noteSortOrder = const Value.absent(),
                Value<String?> subfolderSortOrder = const Value.absent(),
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> sharedPair = const Value.absent(),
                Value<String?> sharedStamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FoldersCompanion.insert(
                id: id,
                name: name,
                parentId: parentId,
                position: position,
                label: label,
                createdAt: createdAt,
                updatedAt: updatedAt,
                noteSortOrder: noteSortOrder,
                subfolderSortOrder: subfolderSortOrder,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                sharedPair: sharedPair,
                sharedStamp: sharedStamp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FoldersTable, Folder>(table),
                  BaseReferences<_$AppDatabase, $FoldersTable, Folder>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FoldersTable,
      Folder,
      $$FoldersTableFilterComposer,
      $$FoldersTableOrderingComposer,
      $$FoldersTableAnnotationComposer,
      $$FoldersTableCreateCompanionBuilder,
      $$FoldersTableUpdateCompanionBuilder,
      (Folder, BaseReferences<_$AppDatabase, $FoldersTable, Folder>),
      Folder,
      PrefetchHooks Function()
    >;
typedef $$NotesTableCreateCompanionBuilder =
    NotesCompanion Function({
      required String id,
      required String folderId,
      required String title,
      Value<String> preview,
      Value<int> contentLength,
      Value<int> chunkCount,
      Value<bool> isCompressed,
      Value<int> position,
      Value<int> label,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$NotesTableUpdateCompanionBuilder =
    NotesCompanion Function({
      Value<String> id,
      Value<String> folderId,
      Value<String> title,
      Value<String> preview,
      Value<int> contentLength,
      Value<int> chunkCount,
      Value<bool> isCompressed,
      Value<int> position,
      Value<int> label,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get preview => $composableBuilder(
    column: $table.preview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get contentLength => $composableBuilder(
    column: $table.contentLength,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chunkCount => $composableBuilder(
    column: $table.chunkCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompressed => $composableBuilder(
    column: $table.isCompressed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotesTableOrderingComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get preview => $composableBuilder(
    column: $table.preview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get contentLength => $composableBuilder(
    column: $table.contentLength,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chunkCount => $composableBuilder(
    column: $table.chunkCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompressed => $composableBuilder(
    column: $table.isCompressed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get preview =>
      $composableBuilder(column: $table.preview, builder: (column) => column);

  GeneratedColumn<int> get contentLength => $composableBuilder(
    column: $table.contentLength,
    builder: (column) => column,
  );

  GeneratedColumn<int> get chunkCount => $composableBuilder(
    column: $table.chunkCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCompressed => $composableBuilder(
    column: $table.isCompressed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotesTable,
          Note,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
          Note,
          PrefetchHooks Function()
        > {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> preview = const Value.absent(),
                Value<int> contentLength = const Value.absent(),
                Value<int> chunkCount = const Value.absent(),
                Value<bool> isCompressed = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> label = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion(
                id: id,
                folderId: folderId,
                title: title,
                preview: preview,
                contentLength: contentLength,
                chunkCount: chunkCount,
                isCompressed: isCompressed,
                position: position,
                label: label,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String folderId,
                required String title,
                Value<String> preview = const Value.absent(),
                Value<int> contentLength = const Value.absent(),
                Value<int> chunkCount = const Value.absent(),
                Value<bool> isCompressed = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> label = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion.insert(
                id: id,
                folderId: folderId,
                title: title,
                preview: preview,
                contentLength: contentLength,
                chunkCount: chunkCount,
                isCompressed: isCompressed,
                position: position,
                label: label,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotesTable, Note>(table),
                  BaseReferences<_$AppDatabase, $NotesTable, Note>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotesTable,
      Note,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
      Note,
      PrefetchHooks Function()
    >;
typedef $$ContentChunksTableCreateCompanionBuilder =
    ContentChunksCompanion Function({
      required String id,
      required String noteId,
      required int chunkIndex,
      required String content,
      Value<bool> isCompressed,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<String?> ownerId,
      Value<String?> contentHash,
      Value<int> rowid,
    });
typedef $$ContentChunksTableUpdateCompanionBuilder =
    ContentChunksCompanion Function({
      Value<String> id,
      Value<String> noteId,
      Value<int> chunkIndex,
      Value<String> content,
      Value<bool> isCompressed,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<String?> ownerId,
      Value<String?> contentHash,
      Value<int> rowid,
    });

class $$ContentChunksTableFilterComposer
    extends Composer<_$AppDatabase, $ContentChunksTable> {
  $$ContentChunksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chunkIndex => $composableBuilder(
    column: $table.chunkIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompressed => $composableBuilder(
    column: $table.isCompressed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ContentChunksTableOrderingComposer
    extends Composer<_$AppDatabase, $ContentChunksTable> {
  $$ContentChunksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chunkIndex => $composableBuilder(
    column: $table.chunkIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompressed => $composableBuilder(
    column: $table.isCompressed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ContentChunksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ContentChunksTable> {
  $$ContentChunksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<int> get chunkIndex => $composableBuilder(
    column: $table.chunkIndex,
    builder: (column) => column,
  );

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<bool> get isCompressed => $composableBuilder(
    column: $table.isCompressed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => column,
  );
}

class $$ContentChunksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ContentChunksTable,
          ContentChunk,
          $$ContentChunksTableFilterComposer,
          $$ContentChunksTableOrderingComposer,
          $$ContentChunksTableAnnotationComposer,
          $$ContentChunksTableCreateCompanionBuilder,
          $$ContentChunksTableUpdateCompanionBuilder,
          (
            ContentChunk,
            BaseReferences<_$AppDatabase, $ContentChunksTable, ContentChunk>,
          ),
          ContentChunk,
          PrefetchHooks Function()
        > {
  $$ContentChunksTableTableManager(_$AppDatabase db, $ContentChunksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ContentChunksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ContentChunksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ContentChunksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> noteId = const Value.absent(),
                Value<int> chunkIndex = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<bool> isCompressed = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> contentHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ContentChunksCompanion(
                id: id,
                noteId: noteId,
                chunkIndex: chunkIndex,
                content: content,
                isCompressed: isCompressed,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                ownerId: ownerId,
                contentHash: contentHash,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String noteId,
                required int chunkIndex,
                required String content,
                Value<bool> isCompressed = const Value.absent(),
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> contentHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ContentChunksCompanion.insert(
                id: id,
                noteId: noteId,
                chunkIndex: chunkIndex,
                content: content,
                isCompressed: isCompressed,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                ownerId: ownerId,
                contentHash: contentHash,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ContentChunksTable, ContentChunk>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ContentChunksTable,
                    ContentChunk
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ContentChunksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ContentChunksTable,
      ContentChunk,
      $$ContentChunksTableFilterComposer,
      $$ContentChunksTableOrderingComposer,
      $$ContentChunksTableAnnotationComposer,
      $$ContentChunksTableCreateCompanionBuilder,
      $$ContentChunksTableUpdateCompanionBuilder,
      (
        ContentChunk,
        BaseReferences<_$AppDatabase, $ContentChunksTable, ContentChunk>,
      ),
      ContentChunk,
      PrefetchHooks Function()
    >;
typedef $$SyncMetadataTableCreateCompanionBuilder =
    SyncMetadataCompanion Function({
      required String key,
      required String value,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$SyncMetadataTableUpdateCompanionBuilder =
    SyncMetadataCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$SyncMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncMetadataTable> {
  $$SyncMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SyncMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncMetadataTable,
          SyncMetadataData,
          $$SyncMetadataTableFilterComposer,
          $$SyncMetadataTableOrderingComposer,
          $$SyncMetadataTableAnnotationComposer,
          $$SyncMetadataTableCreateCompanionBuilder,
          $$SyncMetadataTableUpdateCompanionBuilder,
          (
            SyncMetadataData,
            BaseReferences<_$AppDatabase, $SyncMetadataTable, SyncMetadataData>,
          ),
          SyncMetadataData,
          PrefetchHooks Function()
        > {
  $$SyncMetadataTableTableManager(_$AppDatabase db, $SyncMetadataTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncMetadataCompanion(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncMetadataCompanion.insert(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncMetadataTable, SyncMetadataData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncMetadataTable,
                    SyncMetadataData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncMetadataTable,
      SyncMetadataData,
      $$SyncMetadataTableFilterComposer,
      $$SyncMetadataTableOrderingComposer,
      $$SyncMetadataTableAnnotationComposer,
      $$SyncMetadataTableCreateCompanionBuilder,
      $$SyncMetadataTableUpdateCompanionBuilder,
      (
        SyncMetadataData,
        BaseReferences<_$AppDatabase, $SyncMetadataTable, SyncMetadataData>,
      ),
      SyncMetadataData,
      PrefetchHooks Function()
    >;
typedef $$UserSettingsTableCreateCompanionBuilder =
    UserSettingsCompanion Function({
      required String key,
      required String value,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$UserSettingsTableUpdateCompanionBuilder =
    UserSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$UserSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserSettingsTable> {
  $$UserSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$UserSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserSettingsTable,
          UserSetting,
          $$UserSettingsTableFilterComposer,
          $$UserSettingsTableOrderingComposer,
          $$UserSettingsTableAnnotationComposer,
          $$UserSettingsTableCreateCompanionBuilder,
          $$UserSettingsTableUpdateCompanionBuilder,
          (
            UserSetting,
            BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
          ),
          UserSetting,
          PrefetchHooks Function()
        > {
  $$UserSettingsTableTableManager(_$AppDatabase db, $UserSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => UserSettingsCompanion.insert(
                key: key,
                value: value,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserSettingsTable, UserSetting>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $UserSettingsTable,
                    UserSetting
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserSettingsTable,
      UserSetting,
      $$UserSettingsTableFilterComposer,
      $$UserSettingsTableOrderingComposer,
      $$UserSettingsTableAnnotationComposer,
      $$UserSettingsTableCreateCompanionBuilder,
      $$UserSettingsTableUpdateCompanionBuilder,
      (
        UserSetting,
        BaseReferences<_$AppDatabase, $UserSettingsTable, UserSetting>,
      ),
      UserSetting,
      PrefetchHooks Function()
    >;
typedef $$CountersTableCreateCompanionBuilder =
    CountersCompanion Function({
      required String id,
      required String name,
      Value<int> startValue,
      Value<int> step,
      Value<String> scope,
      Value<int> position,
      Value<bool> isPinned,
      required DateTime createdAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$CountersTableUpdateCompanionBuilder =
    CountersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<int> startValue,
      Value<int> step,
      Value<String> scope,
      Value<int> position,
      Value<bool> isPinned,
      Value<DateTime> createdAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$CountersTableFilterComposer
    extends Composer<_$AppDatabase, $CountersTable> {
  $$CountersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startValue => $composableBuilder(
    column: $table.startValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CountersTableOrderingComposer
    extends Composer<_$AppDatabase, $CountersTable> {
  $$CountersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startValue => $composableBuilder(
    column: $table.startValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get step => $composableBuilder(
    column: $table.step,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CountersTableAnnotationComposer
    extends Composer<_$AppDatabase, $CountersTable> {
  $$CountersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get startValue => $composableBuilder(
    column: $table.startValue,
    builder: (column) => column,
  );

  GeneratedColumn<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$CountersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CountersTable,
          CounterRow,
          $$CountersTableFilterComposer,
          $$CountersTableOrderingComposer,
          $$CountersTableAnnotationComposer,
          $$CountersTableCreateCompanionBuilder,
          $$CountersTableUpdateCompanionBuilder,
          (
            CounterRow,
            BaseReferences<_$AppDatabase, $CountersTable, CounterRow>,
          ),
          CounterRow,
          PrefetchHooks Function()
        > {
  $$CountersTableTableManager(_$AppDatabase db, $CountersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CountersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CountersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CountersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> startValue = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountersCompanion(
                id: id,
                name: name,
                startValue: startValue,
                step: step,
                scope: scope,
                position: position,
                isPinned: isPinned,
                createdAt: createdAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<int> startValue = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<String> scope = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                required DateTime createdAt,
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountersCompanion.insert(
                id: id,
                name: name,
                startValue: startValue,
                step: step,
                scope: scope,
                position: position,
                isPinned: isPinned,
                createdAt: createdAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CountersTable, CounterRow>(table),
                  BaseReferences<_$AppDatabase, $CountersTable, CounterRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CountersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CountersTable,
      CounterRow,
      $$CountersTableFilterComposer,
      $$CountersTableOrderingComposer,
      $$CountersTableAnnotationComposer,
      $$CountersTableCreateCompanionBuilder,
      $$CountersTableUpdateCompanionBuilder,
      (CounterRow, BaseReferences<_$AppDatabase, $CountersTable, CounterRow>),
      CounterRow,
      PrefetchHooks Function()
    >;
typedef $$CounterValuesTableCreateCompanionBuilder =
    CounterValuesCompanion Function({
      required String counterId,
      Value<String> noteId,
      required int value,
      Value<int> position,
      Value<bool> isPinned,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String> epochHlc,
      Value<int> epochValue,
      Value<String> shards,
      Value<int> rowid,
    });
typedef $$CounterValuesTableUpdateCompanionBuilder =
    CounterValuesCompanion Function({
      Value<String> counterId,
      Value<String> noteId,
      Value<int> value,
      Value<int> position,
      Value<bool> isPinned,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String> epochHlc,
      Value<int> epochValue,
      Value<String> shards,
      Value<int> rowid,
    });

class $$CounterValuesTableFilterComposer
    extends Composer<_$AppDatabase, $CounterValuesTable> {
  $$CounterValuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get counterId => $composableBuilder(
    column: $table.counterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get epochHlc => $composableBuilder(
    column: $table.epochHlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get epochValue => $composableBuilder(
    column: $table.epochValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shards => $composableBuilder(
    column: $table.shards,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CounterValuesTableOrderingComposer
    extends Composer<_$AppDatabase, $CounterValuesTable> {
  $$CounterValuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get counterId => $composableBuilder(
    column: $table.counterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinned => $composableBuilder(
    column: $table.isPinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get epochHlc => $composableBuilder(
    column: $table.epochHlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get epochValue => $composableBuilder(
    column: $table.epochValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shards => $composableBuilder(
    column: $table.shards,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CounterValuesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CounterValuesTable> {
  $$CounterValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get counterId =>
      $composableBuilder(column: $table.counterId, builder: (column) => column);

  GeneratedColumn<String> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<int> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get epochHlc =>
      $composableBuilder(column: $table.epochHlc, builder: (column) => column);

  GeneratedColumn<int> get epochValue => $composableBuilder(
    column: $table.epochValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get shards =>
      $composableBuilder(column: $table.shards, builder: (column) => column);
}

class $$CounterValuesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CounterValuesTable,
          CounterValueRow,
          $$CounterValuesTableFilterComposer,
          $$CounterValuesTableOrderingComposer,
          $$CounterValuesTableAnnotationComposer,
          $$CounterValuesTableCreateCompanionBuilder,
          $$CounterValuesTableUpdateCompanionBuilder,
          (
            CounterValueRow,
            BaseReferences<_$AppDatabase, $CounterValuesTable, CounterValueRow>,
          ),
          CounterValueRow,
          PrefetchHooks Function()
        > {
  $$CounterValuesTableTableManager(_$AppDatabase db, $CounterValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CounterValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CounterValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CounterValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> counterId = const Value.absent(),
                Value<String> noteId = const Value.absent(),
                Value<int> value = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String> epochHlc = const Value.absent(),
                Value<int> epochValue = const Value.absent(),
                Value<String> shards = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CounterValuesCompanion(
                counterId: counterId,
                noteId: noteId,
                value: value,
                position: position,
                isPinned: isPinned,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                epochHlc: epochHlc,
                epochValue: epochValue,
                shards: shards,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String counterId,
                Value<String> noteId = const Value.absent(),
                required int value,
                Value<int> position = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String> epochHlc = const Value.absent(),
                Value<int> epochValue = const Value.absent(),
                Value<String> shards = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CounterValuesCompanion.insert(
                counterId: counterId,
                noteId: noteId,
                value: value,
                position: position,
                isPinned: isPinned,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                epochHlc: epochHlc,
                epochValue: epochValue,
                shards: shards,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CounterValuesTable, CounterValueRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CounterValuesTable,
                    CounterValueRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CounterValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CounterValuesTable,
      CounterValueRow,
      $$CounterValuesTableFilterComposer,
      $$CounterValuesTableOrderingComposer,
      $$CounterValuesTableAnnotationComposer,
      $$CounterValuesTableCreateCompanionBuilder,
      $$CounterValuesTableUpdateCompanionBuilder,
      (
        CounterValueRow,
        BaseReferences<_$AppDatabase, $CounterValuesTable, CounterValueRow>,
      ),
      CounterValueRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarEventsTableCreateCompanionBuilder =
    CalendarEventsCompanion Function({
      required String id,
      required String title,
      required String category,
      required DateTime startDate,
      Value<bool> allDay,
      Value<String?> iconKey,
      required String ruleKind,
      Value<String?> rulePayload,
      Value<DateTime?> endDate,
      Value<int?> startMinute,
      Value<int?> durationMinutes,
      Value<String?> description,
      Value<String?> noteId,
      Value<int?> colorValue,
      Value<bool> tintIcon,
      Value<int> priority,
      Value<bool> retroactive,
      Value<bool> countOccurrences,
      Value<String> countStyle,
      Value<bool> tracksPresence,
      Value<bool> perOccurrenceDescriptions,
      Value<bool?> showInDayRail,
      Value<bool> assumeAbsent,
      Value<DateTime?> assumeAbsentFrom,
      Value<bool> removeAfterAlert,
      Value<bool> categoryAlerts,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String?> sharedPair,
      Value<String?> sharedStamp,
      Value<int> rowid,
    });
typedef $$CalendarEventsTableUpdateCompanionBuilder =
    CalendarEventsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> category,
      Value<DateTime> startDate,
      Value<bool> allDay,
      Value<String?> iconKey,
      Value<String> ruleKind,
      Value<String?> rulePayload,
      Value<DateTime?> endDate,
      Value<int?> startMinute,
      Value<int?> durationMinutes,
      Value<String?> description,
      Value<String?> noteId,
      Value<int?> colorValue,
      Value<bool> tintIcon,
      Value<int> priority,
      Value<bool> retroactive,
      Value<bool> countOccurrences,
      Value<String> countStyle,
      Value<bool> tracksPresence,
      Value<bool> perOccurrenceDescriptions,
      Value<bool?> showInDayRail,
      Value<bool> assumeAbsent,
      Value<DateTime?> assumeAbsentFrom,
      Value<bool> removeAfterAlert,
      Value<bool> categoryAlerts,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String?> sharedPair,
      Value<String?> sharedStamp,
      Value<int> rowid,
    });

class $$CalendarEventsTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarEventsTable> {
  $$CalendarEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleKind => $composableBuilder(
    column: $table.ruleKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get tintIcon => $composableBuilder(
    column: $table.tintIcon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get retroactive => $composableBuilder(
    column: $table.retroactive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get countOccurrences => $composableBuilder(
    column: $table.countOccurrences,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get countStyle => $composableBuilder(
    column: $table.countStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get tracksPresence => $composableBuilder(
    column: $table.tracksPresence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get perOccurrenceDescriptions => $composableBuilder(
    column: $table.perOccurrenceDescriptions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showInDayRail => $composableBuilder(
    column: $table.showInDayRail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get assumeAbsent => $composableBuilder(
    column: $table.assumeAbsent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get assumeAbsentFrom => $composableBuilder(
    column: $table.assumeAbsentFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get removeAfterAlert => $composableBuilder(
    column: $table.removeAfterAlert,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get categoryAlerts => $composableBuilder(
    column: $table.categoryAlerts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarEventsTable> {
  $$CalendarEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get allDay => $composableBuilder(
    column: $table.allDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleKind => $composableBuilder(
    column: $table.ruleKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noteId => $composableBuilder(
    column: $table.noteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get tintIcon => $composableBuilder(
    column: $table.tintIcon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get retroactive => $composableBuilder(
    column: $table.retroactive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get countOccurrences => $composableBuilder(
    column: $table.countOccurrences,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get countStyle => $composableBuilder(
    column: $table.countStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get tracksPresence => $composableBuilder(
    column: $table.tracksPresence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get perOccurrenceDescriptions => $composableBuilder(
    column: $table.perOccurrenceDescriptions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showInDayRail => $composableBuilder(
    column: $table.showInDayRail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get assumeAbsent => $composableBuilder(
    column: $table.assumeAbsent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get assumeAbsentFrom => $composableBuilder(
    column: $table.assumeAbsentFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get removeAfterAlert => $composableBuilder(
    column: $table.removeAfterAlert,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get categoryAlerts => $composableBuilder(
    column: $table.categoryAlerts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarEventsTable> {
  $$CalendarEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<DateTime> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<bool> get allDay =>
      $composableBuilder(column: $table.allDay, builder: (column) => column);

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<String> get ruleKind =>
      $composableBuilder(column: $table.ruleKind, builder: (column) => column);

  GeneratedColumn<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumn<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get tintIcon =>
      $composableBuilder(column: $table.tintIcon, builder: (column) => column);

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<bool> get retroactive => $composableBuilder(
    column: $table.retroactive,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get countOccurrences => $composableBuilder(
    column: $table.countOccurrences,
    builder: (column) => column,
  );

  GeneratedColumn<String> get countStyle => $composableBuilder(
    column: $table.countStyle,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get tracksPresence => $composableBuilder(
    column: $table.tracksPresence,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get perOccurrenceDescriptions => $composableBuilder(
    column: $table.perOccurrenceDescriptions,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showInDayRail => $composableBuilder(
    column: $table.showInDayRail,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get assumeAbsent => $composableBuilder(
    column: $table.assumeAbsent,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get assumeAbsentFrom => $composableBuilder(
    column: $table.assumeAbsentFrom,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get removeAfterAlert => $composableBuilder(
    column: $table.removeAfterAlert,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get categoryAlerts => $composableBuilder(
    column: $table.categoryAlerts,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => column,
  );
}

class $$CalendarEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarEventsTable,
          CalendarEventRow,
          $$CalendarEventsTableFilterComposer,
          $$CalendarEventsTableOrderingComposer,
          $$CalendarEventsTableAnnotationComposer,
          $$CalendarEventsTableCreateCompanionBuilder,
          $$CalendarEventsTableUpdateCompanionBuilder,
          (
            CalendarEventRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarEventsTable,
              CalendarEventRow
            >,
          ),
          CalendarEventRow,
          PrefetchHooks Function()
        > {
  $$CalendarEventsTableTableManager(
    _$AppDatabase db,
    $CalendarEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalendarEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalendarEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<DateTime> startDate = const Value.absent(),
                Value<bool> allDay = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                Value<String> ruleKind = const Value.absent(),
                Value<String?> rulePayload = const Value.absent(),
                Value<DateTime?> endDate = const Value.absent(),
                Value<int?> startMinute = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> noteId = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<bool> tintIcon = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<bool> retroactive = const Value.absent(),
                Value<bool> countOccurrences = const Value.absent(),
                Value<String> countStyle = const Value.absent(),
                Value<bool> tracksPresence = const Value.absent(),
                Value<bool> perOccurrenceDescriptions = const Value.absent(),
                Value<bool?> showInDayRail = const Value.absent(),
                Value<bool> assumeAbsent = const Value.absent(),
                Value<DateTime?> assumeAbsentFrom = const Value.absent(),
                Value<bool> removeAfterAlert = const Value.absent(),
                Value<bool> categoryAlerts = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> sharedPair = const Value.absent(),
                Value<String?> sharedStamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarEventsCompanion(
                id: id,
                title: title,
                category: category,
                startDate: startDate,
                allDay: allDay,
                iconKey: iconKey,
                ruleKind: ruleKind,
                rulePayload: rulePayload,
                endDate: endDate,
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                description: description,
                noteId: noteId,
                colorValue: colorValue,
                tintIcon: tintIcon,
                priority: priority,
                retroactive: retroactive,
                countOccurrences: countOccurrences,
                countStyle: countStyle,
                tracksPresence: tracksPresence,
                perOccurrenceDescriptions: perOccurrenceDescriptions,
                showInDayRail: showInDayRail,
                assumeAbsent: assumeAbsent,
                assumeAbsentFrom: assumeAbsentFrom,
                removeAfterAlert: removeAfterAlert,
                categoryAlerts: categoryAlerts,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                sharedPair: sharedPair,
                sharedStamp: sharedStamp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String category,
                required DateTime startDate,
                Value<bool> allDay = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                required String ruleKind,
                Value<String?> rulePayload = const Value.absent(),
                Value<DateTime?> endDate = const Value.absent(),
                Value<int?> startMinute = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> noteId = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<bool> tintIcon = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<bool> retroactive = const Value.absent(),
                Value<bool> countOccurrences = const Value.absent(),
                Value<String> countStyle = const Value.absent(),
                Value<bool> tracksPresence = const Value.absent(),
                Value<bool> perOccurrenceDescriptions = const Value.absent(),
                Value<bool?> showInDayRail = const Value.absent(),
                Value<bool> assumeAbsent = const Value.absent(),
                Value<DateTime?> assumeAbsentFrom = const Value.absent(),
                Value<bool> removeAfterAlert = const Value.absent(),
                Value<bool> categoryAlerts = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> sharedPair = const Value.absent(),
                Value<String?> sharedStamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarEventsCompanion.insert(
                id: id,
                title: title,
                category: category,
                startDate: startDate,
                allDay: allDay,
                iconKey: iconKey,
                ruleKind: ruleKind,
                rulePayload: rulePayload,
                endDate: endDate,
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                description: description,
                noteId: noteId,
                colorValue: colorValue,
                tintIcon: tintIcon,
                priority: priority,
                retroactive: retroactive,
                countOccurrences: countOccurrences,
                countStyle: countStyle,
                tracksPresence: tracksPresence,
                perOccurrenceDescriptions: perOccurrenceDescriptions,
                showInDayRail: showInDayRail,
                assumeAbsent: assumeAbsent,
                assumeAbsentFrom: assumeAbsentFrom,
                removeAfterAlert: removeAfterAlert,
                categoryAlerts: categoryAlerts,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                sharedPair: sharedPair,
                sharedStamp: sharedStamp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CalendarEventsTable, CalendarEventRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CalendarEventsTable,
                    CalendarEventRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarEventsTable,
      CalendarEventRow,
      $$CalendarEventsTableFilterComposer,
      $$CalendarEventsTableOrderingComposer,
      $$CalendarEventsTableAnnotationComposer,
      $$CalendarEventsTableCreateCompanionBuilder,
      $$CalendarEventsTableUpdateCompanionBuilder,
      (
        CalendarEventRow,
        BaseReferences<_$AppDatabase, $CalendarEventsTable, CalendarEventRow>,
      ),
      CalendarEventRow,
      PrefetchHooks Function()
    >;
typedef $$PublicHolidaysTableTableCreateCompanionBuilder =
    PublicHolidaysTableCompanion Function({
      required DateTime date,
      required String nameKey,
      Value<String> profile,
      Value<String?> customLabel,
      Value<bool> suppressed,
      Value<int> rowid,
    });
typedef $$PublicHolidaysTableTableUpdateCompanionBuilder =
    PublicHolidaysTableCompanion Function({
      Value<DateTime> date,
      Value<String> nameKey,
      Value<String> profile,
      Value<String?> customLabel,
      Value<bool> suppressed,
      Value<int> rowid,
    });

class $$PublicHolidaysTableTableFilterComposer
    extends Composer<_$AppDatabase, $PublicHolidaysTableTable> {
  $$PublicHolidaysTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profile => $composableBuilder(
    column: $table.profile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customLabel => $composableBuilder(
    column: $table.customLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get suppressed => $composableBuilder(
    column: $table.suppressed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PublicHolidaysTableTableOrderingComposer
    extends Composer<_$AppDatabase, $PublicHolidaysTableTable> {
  $$PublicHolidaysTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profile => $composableBuilder(
    column: $table.profile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customLabel => $composableBuilder(
    column: $table.customLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get suppressed => $composableBuilder(
    column: $table.suppressed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PublicHolidaysTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $PublicHolidaysTableTable> {
  $$PublicHolidaysTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);

  GeneratedColumn<String> get profile =>
      $composableBuilder(column: $table.profile, builder: (column) => column);

  GeneratedColumn<String> get customLabel => $composableBuilder(
    column: $table.customLabel,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get suppressed => $composableBuilder(
    column: $table.suppressed,
    builder: (column) => column,
  );
}

class $$PublicHolidaysTableTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PublicHolidaysTableTable,
          PublicHolidayRow,
          $$PublicHolidaysTableTableFilterComposer,
          $$PublicHolidaysTableTableOrderingComposer,
          $$PublicHolidaysTableTableAnnotationComposer,
          $$PublicHolidaysTableTableCreateCompanionBuilder,
          $$PublicHolidaysTableTableUpdateCompanionBuilder,
          (
            PublicHolidayRow,
            BaseReferences<
              _$AppDatabase,
              $PublicHolidaysTableTable,
              PublicHolidayRow
            >,
          ),
          PublicHolidayRow,
          PrefetchHooks Function()
        > {
  $$PublicHolidaysTableTableTableManager(
    _$AppDatabase db,
    $PublicHolidaysTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PublicHolidaysTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PublicHolidaysTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PublicHolidaysTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<DateTime> date = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<String> profile = const Value.absent(),
                Value<String?> customLabel = const Value.absent(),
                Value<bool> suppressed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PublicHolidaysTableCompanion(
                date: date,
                nameKey: nameKey,
                profile: profile,
                customLabel: customLabel,
                suppressed: suppressed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required DateTime date,
                required String nameKey,
                Value<String> profile = const Value.absent(),
                Value<String?> customLabel = const Value.absent(),
                Value<bool> suppressed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PublicHolidaysTableCompanion.insert(
                date: date,
                nameKey: nameKey,
                profile: profile,
                customLabel: customLabel,
                suppressed: suppressed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PublicHolidaysTableTable, PublicHolidayRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PublicHolidaysTableTable,
                    PublicHolidayRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PublicHolidaysTableTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PublicHolidaysTableTable,
      PublicHolidayRow,
      $$PublicHolidaysTableTableFilterComposer,
      $$PublicHolidaysTableTableOrderingComposer,
      $$PublicHolidaysTableTableAnnotationComposer,
      $$PublicHolidaysTableTableCreateCompanionBuilder,
      $$PublicHolidaysTableTableUpdateCompanionBuilder,
      (
        PublicHolidayRow,
        BaseReferences<
          _$AppDatabase,
          $PublicHolidaysTableTable,
          PublicHolidayRow
        >,
      ),
      PublicHolidayRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarCategoriesTableCreateCompanionBuilder =
    CalendarCategoriesCompanion Function({
      required String id,
      required String name,
      required int colorValue,
      required String iconKey,
      Value<int> sortOrder,
      Value<bool> isBuiltIn,
      Value<bool> isHidden,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String?> sharedPair,
      Value<String?> sharedStamp,
      Value<int> rowid,
    });
typedef $$CalendarCategoriesTableUpdateCompanionBuilder =
    CalendarCategoriesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<int> colorValue,
      Value<String> iconKey,
      Value<int> sortOrder,
      Value<bool> isBuiltIn,
      Value<bool> isHidden,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<String?> sharedPair,
      Value<String?> sharedStamp,
      Value<int> rowid,
    });

class $$CalendarCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarCategoriesTable> {
  $$CalendarCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isBuiltIn => $composableBuilder(
    column: $table.isBuiltIn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isHidden => $composableBuilder(
    column: $table.isHidden,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarCategoriesTable> {
  $$CalendarCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isBuiltIn => $composableBuilder(
    column: $table.isBuiltIn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isHidden => $composableBuilder(
    column: $table.isHidden,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarCategoriesTable> {
  $$CalendarCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isBuiltIn =>
      $composableBuilder(column: $table.isBuiltIn, builder: (column) => column);

  GeneratedColumn<bool> get isHidden =>
      $composableBuilder(column: $table.isHidden, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get sharedPair => $composableBuilder(
    column: $table.sharedPair,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sharedStamp => $composableBuilder(
    column: $table.sharedStamp,
    builder: (column) => column,
  );
}

class $$CalendarCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarCategoriesTable,
          CalendarCategoryRow,
          $$CalendarCategoriesTableFilterComposer,
          $$CalendarCategoriesTableOrderingComposer,
          $$CalendarCategoriesTableAnnotationComposer,
          $$CalendarCategoriesTableCreateCompanionBuilder,
          $$CalendarCategoriesTableUpdateCompanionBuilder,
          (
            CalendarCategoryRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarCategoriesTable,
              CalendarCategoryRow
            >,
          ),
          CalendarCategoryRow,
          PrefetchHooks Function()
        > {
  $$CalendarCategoriesTableTableManager(
    _$AppDatabase db,
    $CalendarCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalendarCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalendarCategoriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> colorValue = const Value.absent(),
                Value<String> iconKey = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isBuiltIn = const Value.absent(),
                Value<bool> isHidden = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> sharedPair = const Value.absent(),
                Value<String?> sharedStamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarCategoriesCompanion(
                id: id,
                name: name,
                colorValue: colorValue,
                iconKey: iconKey,
                sortOrder: sortOrder,
                isBuiltIn: isBuiltIn,
                isHidden: isHidden,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                sharedPair: sharedPair,
                sharedStamp: sharedStamp,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required int colorValue,
                required String iconKey,
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isBuiltIn = const Value.absent(),
                Value<bool> isHidden = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> sharedPair = const Value.absent(),
                Value<String?> sharedStamp = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarCategoriesCompanion.insert(
                id: id,
                name: name,
                colorValue: colorValue,
                iconKey: iconKey,
                sortOrder: sortOrder,
                isBuiltIn: isBuiltIn,
                isHidden: isHidden,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                sharedPair: sharedPair,
                sharedStamp: sharedStamp,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CalendarCategoriesTable, CalendarCategoryRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $CalendarCategoriesTable,
                    CalendarCategoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarCategoriesTable,
      CalendarCategoryRow,
      $$CalendarCategoriesTableFilterComposer,
      $$CalendarCategoriesTableOrderingComposer,
      $$CalendarCategoriesTableAnnotationComposer,
      $$CalendarCategoriesTableCreateCompanionBuilder,
      $$CalendarCategoriesTableUpdateCompanionBuilder,
      (
        CalendarCategoryRow,
        BaseReferences<
          _$AppDatabase,
          $CalendarCategoriesTable,
          CalendarCategoryRow
        >,
      ),
      CalendarCategoryRow,
      PrefetchHooks Function()
    >;
typedef $$EventOccurrenceDescriptionsTableCreateCompanionBuilder =
    EventOccurrenceDescriptionsCompanion Function({
      required String eventId,
      required DateTime day,
      required String description,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$EventOccurrenceDescriptionsTableUpdateCompanionBuilder =
    EventOccurrenceDescriptionsCompanion Function({
      Value<String> eventId,
      Value<DateTime> day,
      Value<String> description,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$EventOccurrenceDescriptionsTableFilterComposer
    extends Composer<_$AppDatabase, $EventOccurrenceDescriptionsTable> {
  $$EventOccurrenceDescriptionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventOccurrenceDescriptionsTableOrderingComposer
    extends Composer<_$AppDatabase, $EventOccurrenceDescriptionsTable> {
  $$EventOccurrenceDescriptionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventOccurrenceDescriptionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventOccurrenceDescriptionsTable> {
  $$EventOccurrenceDescriptionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$EventOccurrenceDescriptionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventOccurrenceDescriptionsTable,
          EventOccurrenceRow,
          $$EventOccurrenceDescriptionsTableFilterComposer,
          $$EventOccurrenceDescriptionsTableOrderingComposer,
          $$EventOccurrenceDescriptionsTableAnnotationComposer,
          $$EventOccurrenceDescriptionsTableCreateCompanionBuilder,
          $$EventOccurrenceDescriptionsTableUpdateCompanionBuilder,
          (
            EventOccurrenceRow,
            BaseReferences<
              _$AppDatabase,
              $EventOccurrenceDescriptionsTable,
              EventOccurrenceRow
            >,
          ),
          EventOccurrenceRow,
          PrefetchHooks Function()
        > {
  $$EventOccurrenceDescriptionsTableTableManager(
    _$AppDatabase db,
    $EventOccurrenceDescriptionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventOccurrenceDescriptionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$EventOccurrenceDescriptionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$EventOccurrenceDescriptionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventOccurrenceDescriptionsCompanion(
                eventId: eventId,
                day: day,
                description: description,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required DateTime day,
                required String description,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventOccurrenceDescriptionsCompanion.insert(
                eventId: eventId,
                day: day,
                description: description,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $EventOccurrenceDescriptionsTable,
                    EventOccurrenceRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EventOccurrenceDescriptionsTable,
                    EventOccurrenceRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventOccurrenceDescriptionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventOccurrenceDescriptionsTable,
      EventOccurrenceRow,
      $$EventOccurrenceDescriptionsTableFilterComposer,
      $$EventOccurrenceDescriptionsTableOrderingComposer,
      $$EventOccurrenceDescriptionsTableAnnotationComposer,
      $$EventOccurrenceDescriptionsTableCreateCompanionBuilder,
      $$EventOccurrenceDescriptionsTableUpdateCompanionBuilder,
      (
        EventOccurrenceRow,
        BaseReferences<
          _$AppDatabase,
          $EventOccurrenceDescriptionsTable,
          EventOccurrenceRow
        >,
      ),
      EventOccurrenceRow,
      PrefetchHooks Function()
    >;
typedef $$EventAbsencesTableCreateCompanionBuilder =
    EventAbsencesCompanion Function({
      required String eventId,
      required DateTime day,
      Value<String> status,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$EventAbsencesTableUpdateCompanionBuilder =
    EventAbsencesCompanion Function({
      Value<String> eventId,
      Value<DateTime> day,
      Value<String> status,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$EventAbsencesTableFilterComposer
    extends Composer<_$AppDatabase, $EventAbsencesTable> {
  $$EventAbsencesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventAbsencesTableOrderingComposer
    extends Composer<_$AppDatabase, $EventAbsencesTable> {
  $$EventAbsencesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventAbsencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventAbsencesTable> {
  $$EventAbsencesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$EventAbsencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventAbsencesTable,
          EventAbsenceRow,
          $$EventAbsencesTableFilterComposer,
          $$EventAbsencesTableOrderingComposer,
          $$EventAbsencesTableAnnotationComposer,
          $$EventAbsencesTableCreateCompanionBuilder,
          $$EventAbsencesTableUpdateCompanionBuilder,
          (
            EventAbsenceRow,
            BaseReferences<_$AppDatabase, $EventAbsencesTable, EventAbsenceRow>,
          ),
          EventAbsenceRow,
          PrefetchHooks Function()
        > {
  $$EventAbsencesTableTableManager(_$AppDatabase db, $EventAbsencesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventAbsencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventAbsencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventAbsencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventAbsencesCompanion(
                eventId: eventId,
                day: day,
                status: status,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required DateTime day,
                Value<String> status = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventAbsencesCompanion.insert(
                eventId: eventId,
                day: day,
                status: status,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventAbsencesTable, EventAbsenceRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EventAbsencesTable,
                    EventAbsenceRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventAbsencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventAbsencesTable,
      EventAbsenceRow,
      $$EventAbsencesTableFilterComposer,
      $$EventAbsencesTableOrderingComposer,
      $$EventAbsencesTableAnnotationComposer,
      $$EventAbsencesTableCreateCompanionBuilder,
      $$EventAbsencesTableUpdateCompanionBuilder,
      (
        EventAbsenceRow,
        BaseReferences<_$AppDatabase, $EventAbsencesTable, EventAbsenceRow>,
      ),
      EventAbsenceRow,
      PrefetchHooks Function()
    >;
typedef $$EventTemplatesTableCreateCompanionBuilder =
    EventTemplatesCompanion Function({
      required String id,
      required String name,
      required String category,
      Value<int> sortOrder,
      Value<String> ruleKind,
      Value<String?> rulePayload,
      Value<int?> startMinute,
      Value<int?> durationMinutes,
      Value<String?> description,
      Value<String?> iconKey,
      Value<int?> colorValue,
      Value<bool> tintIcon,
      Value<int> priority,
      Value<bool> retroactive,
      Value<bool> countOccurrences,
      Value<String> countStyle,
      Value<bool> tracksPresence,
      Value<bool> assumeAbsent,
      Value<bool> perOccurrenceDescriptions,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$EventTemplatesTableUpdateCompanionBuilder =
    EventTemplatesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> category,
      Value<int> sortOrder,
      Value<String> ruleKind,
      Value<String?> rulePayload,
      Value<int?> startMinute,
      Value<int?> durationMinutes,
      Value<String?> description,
      Value<String?> iconKey,
      Value<int?> colorValue,
      Value<bool> tintIcon,
      Value<int> priority,
      Value<bool> retroactive,
      Value<bool> countOccurrences,
      Value<String> countStyle,
      Value<bool> tracksPresence,
      Value<bool> assumeAbsent,
      Value<bool> perOccurrenceDescriptions,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$EventTemplatesTableFilterComposer
    extends Composer<_$AppDatabase, $EventTemplatesTable> {
  $$EventTemplatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleKind => $composableBuilder(
    column: $table.ruleKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get tintIcon => $composableBuilder(
    column: $table.tintIcon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get retroactive => $composableBuilder(
    column: $table.retroactive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get countOccurrences => $composableBuilder(
    column: $table.countOccurrences,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get countStyle => $composableBuilder(
    column: $table.countStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get tracksPresence => $composableBuilder(
    column: $table.tracksPresence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get assumeAbsent => $composableBuilder(
    column: $table.assumeAbsent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get perOccurrenceDescriptions => $composableBuilder(
    column: $table.perOccurrenceDescriptions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventTemplatesTableOrderingComposer
    extends Composer<_$AppDatabase, $EventTemplatesTable> {
  $$EventTemplatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleKind => $composableBuilder(
    column: $table.ruleKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconKey => $composableBuilder(
    column: $table.iconKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get tintIcon => $composableBuilder(
    column: $table.tintIcon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get retroactive => $composableBuilder(
    column: $table.retroactive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get countOccurrences => $composableBuilder(
    column: $table.countOccurrences,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get countStyle => $composableBuilder(
    column: $table.countStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get tracksPresence => $composableBuilder(
    column: $table.tracksPresence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get assumeAbsent => $composableBuilder(
    column: $table.assumeAbsent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get perOccurrenceDescriptions => $composableBuilder(
    column: $table.perOccurrenceDescriptions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventTemplatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventTemplatesTable> {
  $$EventTemplatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get ruleKind =>
      $composableBuilder(column: $table.ruleKind, builder: (column) => column);

  GeneratedColumn<String> get rulePayload => $composableBuilder(
    column: $table.rulePayload,
    builder: (column) => column,
  );

  GeneratedColumn<int> get startMinute => $composableBuilder(
    column: $table.startMinute,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
    column: $table.durationMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get iconKey =>
      $composableBuilder(column: $table.iconKey, builder: (column) => column);

  GeneratedColumn<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get tintIcon =>
      $composableBuilder(column: $table.tintIcon, builder: (column) => column);

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<bool> get retroactive => $composableBuilder(
    column: $table.retroactive,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get countOccurrences => $composableBuilder(
    column: $table.countOccurrences,
    builder: (column) => column,
  );

  GeneratedColumn<String> get countStyle => $composableBuilder(
    column: $table.countStyle,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get tracksPresence => $composableBuilder(
    column: $table.tracksPresence,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get assumeAbsent => $composableBuilder(
    column: $table.assumeAbsent,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get perOccurrenceDescriptions => $composableBuilder(
    column: $table.perOccurrenceDescriptions,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$EventTemplatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventTemplatesTable,
          EventTemplateRow,
          $$EventTemplatesTableFilterComposer,
          $$EventTemplatesTableOrderingComposer,
          $$EventTemplatesTableAnnotationComposer,
          $$EventTemplatesTableCreateCompanionBuilder,
          $$EventTemplatesTableUpdateCompanionBuilder,
          (
            EventTemplateRow,
            BaseReferences<
              _$AppDatabase,
              $EventTemplatesTable,
              EventTemplateRow
            >,
          ),
          EventTemplateRow,
          PrefetchHooks Function()
        > {
  $$EventTemplatesTableTableManager(
    _$AppDatabase db,
    $EventTemplatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventTemplatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventTemplatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventTemplatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> ruleKind = const Value.absent(),
                Value<String?> rulePayload = const Value.absent(),
                Value<int?> startMinute = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<bool> tintIcon = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<bool> retroactive = const Value.absent(),
                Value<bool> countOccurrences = const Value.absent(),
                Value<String> countStyle = const Value.absent(),
                Value<bool> tracksPresence = const Value.absent(),
                Value<bool> assumeAbsent = const Value.absent(),
                Value<bool> perOccurrenceDescriptions = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventTemplatesCompanion(
                id: id,
                name: name,
                category: category,
                sortOrder: sortOrder,
                ruleKind: ruleKind,
                rulePayload: rulePayload,
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                description: description,
                iconKey: iconKey,
                colorValue: colorValue,
                tintIcon: tintIcon,
                priority: priority,
                retroactive: retroactive,
                countOccurrences: countOccurrences,
                countStyle: countStyle,
                tracksPresence: tracksPresence,
                assumeAbsent: assumeAbsent,
                perOccurrenceDescriptions: perOccurrenceDescriptions,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String category,
                Value<int> sortOrder = const Value.absent(),
                Value<String> ruleKind = const Value.absent(),
                Value<String?> rulePayload = const Value.absent(),
                Value<int?> startMinute = const Value.absent(),
                Value<int?> durationMinutes = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> iconKey = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<bool> tintIcon = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<bool> retroactive = const Value.absent(),
                Value<bool> countOccurrences = const Value.absent(),
                Value<String> countStyle = const Value.absent(),
                Value<bool> tracksPresence = const Value.absent(),
                Value<bool> assumeAbsent = const Value.absent(),
                Value<bool> perOccurrenceDescriptions = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventTemplatesCompanion.insert(
                id: id,
                name: name,
                category: category,
                sortOrder: sortOrder,
                ruleKind: ruleKind,
                rulePayload: rulePayload,
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                description: description,
                iconKey: iconKey,
                colorValue: colorValue,
                tintIcon: tintIcon,
                priority: priority,
                retroactive: retroactive,
                countOccurrences: countOccurrences,
                countStyle: countStyle,
                tracksPresence: tracksPresence,
                assumeAbsent: assumeAbsent,
                perOccurrenceDescriptions: perOccurrenceDescriptions,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventTemplatesTable, EventTemplateRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EventTemplatesTable,
                    EventTemplateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventTemplatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventTemplatesTable,
      EventTemplateRow,
      $$EventTemplatesTableFilterComposer,
      $$EventTemplatesTableOrderingComposer,
      $$EventTemplatesTableAnnotationComposer,
      $$EventTemplatesTableCreateCompanionBuilder,
      $$EventTemplatesTableUpdateCompanionBuilder,
      (
        EventTemplateRow,
        BaseReferences<_$AppDatabase, $EventTemplatesTable, EventTemplateRow>,
      ),
      EventTemplateRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarFilterPresetsTableCreateCompanionBuilder =
    CalendarFilterPresetsCompanion Function({
      required String id,
      required String name,
      required String filters,
      Value<int> sortOrder,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$CalendarFilterPresetsTableUpdateCompanionBuilder =
    CalendarFilterPresetsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> filters,
      Value<int> sortOrder,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$CalendarFilterPresetsTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarFilterPresetsTable> {
  $$CalendarFilterPresetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filters => $composableBuilder(
    column: $table.filters,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarFilterPresetsTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarFilterPresetsTable> {
  $$CalendarFilterPresetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filters => $composableBuilder(
    column: $table.filters,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarFilterPresetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarFilterPresetsTable> {
  $$CalendarFilterPresetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get filters =>
      $composableBuilder(column: $table.filters, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$CalendarFilterPresetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarFilterPresetsTable,
          CalendarFilterPresetRow,
          $$CalendarFilterPresetsTableFilterComposer,
          $$CalendarFilterPresetsTableOrderingComposer,
          $$CalendarFilterPresetsTableAnnotationComposer,
          $$CalendarFilterPresetsTableCreateCompanionBuilder,
          $$CalendarFilterPresetsTableUpdateCompanionBuilder,
          (
            CalendarFilterPresetRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarFilterPresetsTable,
              CalendarFilterPresetRow
            >,
          ),
          CalendarFilterPresetRow,
          PrefetchHooks Function()
        > {
  $$CalendarFilterPresetsTableTableManager(
    _$AppDatabase db,
    $CalendarFilterPresetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarFilterPresetsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CalendarFilterPresetsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CalendarFilterPresetsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> filters = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarFilterPresetsCompanion(
                id: id,
                name: name,
                filters: filters,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String filters,
                Value<int> sortOrder = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarFilterPresetsCompanion.insert(
                id: id,
                name: name,
                filters: filters,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CalendarFilterPresetsTable,
                    CalendarFilterPresetRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CalendarFilterPresetsTable,
                    CalendarFilterPresetRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarFilterPresetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarFilterPresetsTable,
      CalendarFilterPresetRow,
      $$CalendarFilterPresetsTableFilterComposer,
      $$CalendarFilterPresetsTableOrderingComposer,
      $$CalendarFilterPresetsTableAnnotationComposer,
      $$CalendarFilterPresetsTableCreateCompanionBuilder,
      $$CalendarFilterPresetsTableUpdateCompanionBuilder,
      (
        CalendarFilterPresetRow,
        BaseReferences<
          _$AppDatabase,
          $CalendarFilterPresetsTable,
          CalendarFilterPresetRow
        >,
      ),
      CalendarFilterPresetRow,
      PrefetchHooks Function()
    >;
typedef $$OverviewViewsTableCreateCompanionBuilder =
    OverviewViewsCompanion Function({
      required String id,
      required String name,
      required String payload,
      Value<int> sortOrder,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$OverviewViewsTableUpdateCompanionBuilder =
    OverviewViewsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> payload,
      Value<int> sortOrder,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$OverviewViewsTableFilterComposer
    extends Composer<_$AppDatabase, $OverviewViewsTable> {
  $$OverviewViewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OverviewViewsTableOrderingComposer
    extends Composer<_$AppDatabase, $OverviewViewsTable> {
  $$OverviewViewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OverviewViewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OverviewViewsTable> {
  $$OverviewViewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$OverviewViewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OverviewViewsTable,
          OverviewViewRow,
          $$OverviewViewsTableFilterComposer,
          $$OverviewViewsTableOrderingComposer,
          $$OverviewViewsTableAnnotationComposer,
          $$OverviewViewsTableCreateCompanionBuilder,
          $$OverviewViewsTableUpdateCompanionBuilder,
          (
            OverviewViewRow,
            BaseReferences<_$AppDatabase, $OverviewViewsTable, OverviewViewRow>,
          ),
          OverviewViewRow,
          PrefetchHooks Function()
        > {
  $$OverviewViewsTableTableManager(_$AppDatabase db, $OverviewViewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OverviewViewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OverviewViewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OverviewViewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OverviewViewsCompanion(
                id: id,
                name: name,
                payload: payload,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String payload,
                Value<int> sortOrder = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OverviewViewsCompanion.insert(
                id: id,
                name: name,
                payload: payload,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OverviewViewsTable, OverviewViewRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $OverviewViewsTable,
                    OverviewViewRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OverviewViewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OverviewViewsTable,
      OverviewViewRow,
      $$OverviewViewsTableFilterComposer,
      $$OverviewViewsTableOrderingComposer,
      $$OverviewViewsTableAnnotationComposer,
      $$OverviewViewsTableCreateCompanionBuilder,
      $$OverviewViewsTableUpdateCompanionBuilder,
      (
        OverviewViewRow,
        BaseReferences<_$AppDatabase, $OverviewViewsTable, OverviewViewRow>,
      ),
      OverviewViewRow,
      PrefetchHooks Function()
    >;
typedef $$EventSkipsTableCreateCompanionBuilder =
    EventSkipsCompanion Function({
      required String eventId,
      required DateTime day,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$EventSkipsTableUpdateCompanionBuilder =
    EventSkipsCompanion Function({
      Value<String> eventId,
      Value<DateTime> day,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$EventSkipsTableFilterComposer
    extends Composer<_$AppDatabase, $EventSkipsTable> {
  $$EventSkipsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventSkipsTableOrderingComposer
    extends Composer<_$AppDatabase, $EventSkipsTable> {
  $$EventSkipsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventSkipsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventSkipsTable> {
  $$EventSkipsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$EventSkipsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventSkipsTable,
          EventSkipRow,
          $$EventSkipsTableFilterComposer,
          $$EventSkipsTableOrderingComposer,
          $$EventSkipsTableAnnotationComposer,
          $$EventSkipsTableCreateCompanionBuilder,
          $$EventSkipsTableUpdateCompanionBuilder,
          (
            EventSkipRow,
            BaseReferences<_$AppDatabase, $EventSkipsTable, EventSkipRow>,
          ),
          EventSkipRow,
          PrefetchHooks Function()
        > {
  $$EventSkipsTableTableManager(_$AppDatabase db, $EventSkipsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventSkipsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventSkipsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventSkipsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> eventId = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventSkipsCompanion(
                eventId: eventId,
                day: day,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String eventId,
                required DateTime day,
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventSkipsCompanion.insert(
                eventId: eventId,
                day: day,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventSkipsTable, EventSkipRow>(table),
                  BaseReferences<_$AppDatabase, $EventSkipsTable, EventSkipRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventSkipsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventSkipsTable,
      EventSkipRow,
      $$EventSkipsTableFilterComposer,
      $$EventSkipsTableOrderingComposer,
      $$EventSkipsTableAnnotationComposer,
      $$EventSkipsTableCreateCompanionBuilder,
      $$EventSkipsTableUpdateCompanionBuilder,
      (
        EventSkipRow,
        BaseReferences<_$AppDatabase, $EventSkipsTable, EventSkipRow>,
      ),
      EventSkipRow,
      PrefetchHooks Function()
    >;
typedef $$EventAlertsTableCreateCompanionBuilder =
    EventAlertsCompanion Function({
      required String id,
      required String eventId,
      Value<String> mode,
      Value<int> offsetMinutes,
      Value<int> daysBefore,
      Value<int?> dayMinute,
      Value<String?> sound,
      Value<bool> enabled,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$EventAlertsTableUpdateCompanionBuilder =
    EventAlertsCompanion Function({
      Value<String> id,
      Value<String> eventId,
      Value<String> mode,
      Value<int> offsetMinutes,
      Value<int> daysBefore,
      Value<int?> dayMinute,
      Value<String?> sound,
      Value<bool> enabled,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$EventAlertsTableFilterComposer
    extends Composer<_$AppDatabase, $EventAlertsTable> {
  $$EventAlertsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get offsetMinutes => $composableBuilder(
    column: $table.offsetMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dayMinute => $composableBuilder(
    column: $table.dayMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sound => $composableBuilder(
    column: $table.sound,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventAlertsTableOrderingComposer
    extends Composer<_$AppDatabase, $EventAlertsTable> {
  $$EventAlertsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get offsetMinutes => $composableBuilder(
    column: $table.offsetMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dayMinute => $composableBuilder(
    column: $table.dayMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sound => $composableBuilder(
    column: $table.sound,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventAlertsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventAlertsTable> {
  $$EventAlertsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get offsetMinutes => $composableBuilder(
    column: $table.offsetMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dayMinute =>
      $composableBuilder(column: $table.dayMinute, builder: (column) => column);

  GeneratedColumn<String> get sound =>
      $composableBuilder(column: $table.sound, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$EventAlertsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventAlertsTable,
          EventAlertRow,
          $$EventAlertsTableFilterComposer,
          $$EventAlertsTableOrderingComposer,
          $$EventAlertsTableAnnotationComposer,
          $$EventAlertsTableCreateCompanionBuilder,
          $$EventAlertsTableUpdateCompanionBuilder,
          (
            EventAlertRow,
            BaseReferences<_$AppDatabase, $EventAlertsTable, EventAlertRow>,
          ),
          EventAlertRow,
          PrefetchHooks Function()
        > {
  $$EventAlertsTableTableManager(_$AppDatabase db, $EventAlertsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventAlertsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventAlertsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventAlertsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> eventId = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int> offsetMinutes = const Value.absent(),
                Value<int> daysBefore = const Value.absent(),
                Value<int?> dayMinute = const Value.absent(),
                Value<String?> sound = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventAlertsCompanion(
                id: id,
                eventId: eventId,
                mode: mode,
                offsetMinutes: offsetMinutes,
                daysBefore: daysBefore,
                dayMinute: dayMinute,
                sound: sound,
                enabled: enabled,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String eventId,
                Value<String> mode = const Value.absent(),
                Value<int> offsetMinutes = const Value.absent(),
                Value<int> daysBefore = const Value.absent(),
                Value<int?> dayMinute = const Value.absent(),
                Value<String?> sound = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventAlertsCompanion.insert(
                id: id,
                eventId: eventId,
                mode: mode,
                offsetMinutes: offsetMinutes,
                daysBefore: daysBefore,
                dayMinute: dayMinute,
                sound: sound,
                enabled: enabled,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventAlertsTable, EventAlertRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EventAlertsTable,
                    EventAlertRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventAlertsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventAlertsTable,
      EventAlertRow,
      $$EventAlertsTableFilterComposer,
      $$EventAlertsTableOrderingComposer,
      $$EventAlertsTableAnnotationComposer,
      $$EventAlertsTableCreateCompanionBuilder,
      $$EventAlertsTableUpdateCompanionBuilder,
      (
        EventAlertRow,
        BaseReferences<_$AppDatabase, $EventAlertsTable, EventAlertRow>,
      ),
      EventAlertRow,
      PrefetchHooks Function()
    >;
typedef $$AlertRegistrationsTableCreateCompanionBuilder =
    AlertRegistrationsCompanion Function({
      Value<int> osId,
      required String alertId,
      required String eventId,
      required int day,
      required int fireAt,
      Value<String> kind,
      Value<String> state,
      required String backend,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<String> source,
    });
typedef $$AlertRegistrationsTableUpdateCompanionBuilder =
    AlertRegistrationsCompanion Function({
      Value<int> osId,
      Value<String> alertId,
      Value<String> eventId,
      Value<int> day,
      Value<int> fireAt,
      Value<String> kind,
      Value<String> state,
      Value<String> backend,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> source,
    });

class $$AlertRegistrationsTableFilterComposer
    extends Composer<_$AppDatabase, $AlertRegistrationsTable> {
  $$AlertRegistrationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get osId => $composableBuilder(
    column: $table.osId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get alertId => $composableBuilder(
    column: $table.alertId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fireAt => $composableBuilder(
    column: $table.fireAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get backend => $composableBuilder(
    column: $table.backend,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlertRegistrationsTableOrderingComposer
    extends Composer<_$AppDatabase, $AlertRegistrationsTable> {
  $$AlertRegistrationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get osId => $composableBuilder(
    column: $table.osId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get alertId => $composableBuilder(
    column: $table.alertId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get eventId => $composableBuilder(
    column: $table.eventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fireAt => $composableBuilder(
    column: $table.fireAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get backend => $composableBuilder(
    column: $table.backend,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlertRegistrationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AlertRegistrationsTable> {
  $$AlertRegistrationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get osId =>
      $composableBuilder(column: $table.osId, builder: (column) => column);

  GeneratedColumn<String> get alertId =>
      $composableBuilder(column: $table.alertId, builder: (column) => column);

  GeneratedColumn<String> get eventId =>
      $composableBuilder(column: $table.eventId, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get fireAt =>
      $composableBuilder(column: $table.fireAt, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get backend =>
      $composableBuilder(column: $table.backend, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$AlertRegistrationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AlertRegistrationsTable,
          AlertRegistrationRow,
          $$AlertRegistrationsTableFilterComposer,
          $$AlertRegistrationsTableOrderingComposer,
          $$AlertRegistrationsTableAnnotationComposer,
          $$AlertRegistrationsTableCreateCompanionBuilder,
          $$AlertRegistrationsTableUpdateCompanionBuilder,
          (
            AlertRegistrationRow,
            BaseReferences<
              _$AppDatabase,
              $AlertRegistrationsTable,
              AlertRegistrationRow
            >,
          ),
          AlertRegistrationRow,
          PrefetchHooks Function()
        > {
  $$AlertRegistrationsTableTableManager(
    _$AppDatabase db,
    $AlertRegistrationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlertRegistrationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlertRegistrationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlertRegistrationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> osId = const Value.absent(),
                Value<String> alertId = const Value.absent(),
                Value<String> eventId = const Value.absent(),
                Value<int> day = const Value.absent(),
                Value<int> fireAt = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String> backend = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> source = const Value.absent(),
              }) => AlertRegistrationsCompanion(
                osId: osId,
                alertId: alertId,
                eventId: eventId,
                day: day,
                fireAt: fireAt,
                kind: kind,
                state: state,
                backend: backend,
                createdAt: createdAt,
                updatedAt: updatedAt,
                source: source,
              ),
          createCompanionCallback:
              ({
                Value<int> osId = const Value.absent(),
                required String alertId,
                required String eventId,
                required int day,
                required int fireAt,
                Value<String> kind = const Value.absent(),
                Value<String> state = const Value.absent(),
                required String backend,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String> source = const Value.absent(),
              }) => AlertRegistrationsCompanion.insert(
                osId: osId,
                alertId: alertId,
                eventId: eventId,
                day: day,
                fireAt: fireAt,
                kind: kind,
                state: state,
                backend: backend,
                createdAt: createdAt,
                updatedAt: updatedAt,
                source: source,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlertRegistrationsTable, AlertRegistrationRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $AlertRegistrationsTable,
                    AlertRegistrationRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlertRegistrationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AlertRegistrationsTable,
      AlertRegistrationRow,
      $$AlertRegistrationsTableFilterComposer,
      $$AlertRegistrationsTableOrderingComposer,
      $$AlertRegistrationsTableAnnotationComposer,
      $$AlertRegistrationsTableCreateCompanionBuilder,
      $$AlertRegistrationsTableUpdateCompanionBuilder,
      (
        AlertRegistrationRow,
        BaseReferences<
          _$AppDatabase,
          $AlertRegistrationsTable,
          AlertRegistrationRow
        >,
      ),
      AlertRegistrationRow,
      PrefetchHooks Function()
    >;
typedef $$VocabulariesTableCreateCompanionBuilder =
    VocabulariesCompanion Function({
      required String id,
      required String name,
      Value<bool> isEnabled,
      Value<int> sortOrder,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<bool> byNameOnly,
      Value<int> rowid,
    });
typedef $$VocabulariesTableUpdateCompanionBuilder =
    VocabulariesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<bool> isEnabled,
      Value<int> sortOrder,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<bool> byNameOnly,
      Value<int> rowid,
    });

class $$VocabulariesTableFilterComposer
    extends Composer<_$AppDatabase, $VocabulariesTable> {
  $$VocabulariesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get byNameOnly => $composableBuilder(
    column: $table.byNameOnly,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VocabulariesTableOrderingComposer
    extends Composer<_$AppDatabase, $VocabulariesTable> {
  $$VocabulariesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get byNameOnly => $composableBuilder(
    column: $table.byNameOnly,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VocabulariesTableAnnotationComposer
    extends Composer<_$AppDatabase, $VocabulariesTable> {
  $$VocabulariesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<bool> get byNameOnly => $composableBuilder(
    column: $table.byNameOnly,
    builder: (column) => column,
  );
}

class $$VocabulariesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VocabulariesTable,
          VocabularyRow,
          $$VocabulariesTableFilterComposer,
          $$VocabulariesTableOrderingComposer,
          $$VocabulariesTableAnnotationComposer,
          $$VocabulariesTableCreateCompanionBuilder,
          $$VocabulariesTableUpdateCompanionBuilder,
          (
            VocabularyRow,
            BaseReferences<_$AppDatabase, $VocabulariesTable, VocabularyRow>,
          ),
          VocabularyRow,
          PrefetchHooks Function()
        > {
  $$VocabulariesTableTableManager(_$AppDatabase db, $VocabulariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VocabulariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VocabulariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VocabulariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<bool> byNameOnly = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VocabulariesCompanion(
                id: id,
                name: name,
                isEnabled: isEnabled,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                byNameOnly: byNameOnly,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<bool> isEnabled = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<bool> byNameOnly = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VocabulariesCompanion.insert(
                id: id,
                name: name,
                isEnabled: isEnabled,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                byNameOnly: byNameOnly,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VocabulariesTable, VocabularyRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $VocabulariesTable,
                    VocabularyRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VocabulariesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VocabulariesTable,
      VocabularyRow,
      $$VocabulariesTableFilterComposer,
      $$VocabulariesTableOrderingComposer,
      $$VocabulariesTableAnnotationComposer,
      $$VocabulariesTableCreateCompanionBuilder,
      $$VocabulariesTableUpdateCompanionBuilder,
      (
        VocabularyRow,
        BaseReferences<_$AppDatabase, $VocabulariesTable, VocabularyRow>,
      ),
      VocabularyRow,
      PrefetchHooks Function()
    >;
typedef $$VocabularyItemsTableCreateCompanionBuilder =
    VocabularyItemsCompanion Function({
      required String id,
      required String vocabularyId,
      required String term,
      Value<int> sortOrder,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$VocabularyItemsTableUpdateCompanionBuilder =
    VocabularyItemsCompanion Function({
      Value<String> id,
      Value<String> vocabularyId,
      Value<String> term,
      Value<int> sortOrder,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$VocabularyItemsTableFilterComposer
    extends Composer<_$AppDatabase, $VocabularyItemsTable> {
  $$VocabularyItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get vocabularyId => $composableBuilder(
    column: $table.vocabularyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get term => $composableBuilder(
    column: $table.term,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VocabularyItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $VocabularyItemsTable> {
  $$VocabularyItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get vocabularyId => $composableBuilder(
    column: $table.vocabularyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get term => $composableBuilder(
    column: $table.term,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VocabularyItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $VocabularyItemsTable> {
  $$VocabularyItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get vocabularyId => $composableBuilder(
    column: $table.vocabularyId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get term =>
      $composableBuilder(column: $table.term, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$VocabularyItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $VocabularyItemsTable,
          VocabularyItemRow,
          $$VocabularyItemsTableFilterComposer,
          $$VocabularyItemsTableOrderingComposer,
          $$VocabularyItemsTableAnnotationComposer,
          $$VocabularyItemsTableCreateCompanionBuilder,
          $$VocabularyItemsTableUpdateCompanionBuilder,
          (
            VocabularyItemRow,
            BaseReferences<
              _$AppDatabase,
              $VocabularyItemsTable,
              VocabularyItemRow
            >,
          ),
          VocabularyItemRow,
          PrefetchHooks Function()
        > {
  $$VocabularyItemsTableTableManager(
    _$AppDatabase db,
    $VocabularyItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VocabularyItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VocabularyItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VocabularyItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> vocabularyId = const Value.absent(),
                Value<String> term = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VocabularyItemsCompanion(
                id: id,
                vocabularyId: vocabularyId,
                term: term,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String vocabularyId,
                required String term,
                Value<int> sortOrder = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VocabularyItemsCompanion.insert(
                id: id,
                vocabularyId: vocabularyId,
                term: term,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VocabularyItemsTable, VocabularyItemRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $VocabularyItemsTable,
                    VocabularyItemRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VocabularyItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $VocabularyItemsTable,
      VocabularyItemRow,
      $$VocabularyItemsTableFilterComposer,
      $$VocabularyItemsTableOrderingComposer,
      $$VocabularyItemsTableAnnotationComposer,
      $$VocabularyItemsTableCreateCompanionBuilder,
      $$VocabularyItemsTableUpdateCompanionBuilder,
      (
        VocabularyItemRow,
        BaseReferences<_$AppDatabase, $VocabularyItemsTable, VocabularyItemRow>,
      ),
      VocabularyItemRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarCategoryAlertsTableCreateCompanionBuilder =
    CalendarCategoryAlertsCompanion Function({
      required String id,
      required String categoryId,
      Value<String> mode,
      Value<int> offsetMinutes,
      Value<int> daysBefore,
      Value<int?> dayMinute,
      Value<String?> sound,
      Value<bool> enabled,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$CalendarCategoryAlertsTableUpdateCompanionBuilder =
    CalendarCategoryAlertsCompanion Function({
      Value<String> id,
      Value<String> categoryId,
      Value<String> mode,
      Value<int> offsetMinutes,
      Value<int> daysBefore,
      Value<int?> dayMinute,
      Value<String?> sound,
      Value<bool> enabled,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$CalendarCategoryAlertsTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarCategoryAlertsTable> {
  $$CalendarCategoryAlertsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get offsetMinutes => $composableBuilder(
    column: $table.offsetMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dayMinute => $composableBuilder(
    column: $table.dayMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sound => $composableBuilder(
    column: $table.sound,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarCategoryAlertsTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarCategoryAlertsTable> {
  $$CalendarCategoryAlertsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get offsetMinutes => $composableBuilder(
    column: $table.offsetMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dayMinute => $composableBuilder(
    column: $table.dayMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sound => $composableBuilder(
    column: $table.sound,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarCategoryAlertsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarCategoryAlertsTable> {
  $$CalendarCategoryAlertsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<int> get offsetMinutes => $composableBuilder(
    column: $table.offsetMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dayMinute =>
      $composableBuilder(column: $table.dayMinute, builder: (column) => column);

  GeneratedColumn<String> get sound =>
      $composableBuilder(column: $table.sound, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$CalendarCategoryAlertsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarCategoryAlertsTable,
          CategoryAlertRow,
          $$CalendarCategoryAlertsTableFilterComposer,
          $$CalendarCategoryAlertsTableOrderingComposer,
          $$CalendarCategoryAlertsTableAnnotationComposer,
          $$CalendarCategoryAlertsTableCreateCompanionBuilder,
          $$CalendarCategoryAlertsTableUpdateCompanionBuilder,
          (
            CategoryAlertRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarCategoryAlertsTable,
              CategoryAlertRow
            >,
          ),
          CategoryAlertRow,
          PrefetchHooks Function()
        > {
  $$CalendarCategoryAlertsTableTableManager(
    _$AppDatabase db,
    $CalendarCategoryAlertsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarCategoryAlertsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CalendarCategoryAlertsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CalendarCategoryAlertsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<int> offsetMinutes = const Value.absent(),
                Value<int> daysBefore = const Value.absent(),
                Value<int?> dayMinute = const Value.absent(),
                Value<String?> sound = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarCategoryAlertsCompanion(
                id: id,
                categoryId: categoryId,
                mode: mode,
                offsetMinutes: offsetMinutes,
                daysBefore: daysBefore,
                dayMinute: dayMinute,
                sound: sound,
                enabled: enabled,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String categoryId,
                Value<String> mode = const Value.absent(),
                Value<int> offsetMinutes = const Value.absent(),
                Value<int> daysBefore = const Value.absent(),
                Value<int?> dayMinute = const Value.absent(),
                Value<String?> sound = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarCategoryAlertsCompanion.insert(
                id: id,
                categoryId: categoryId,
                mode: mode,
                offsetMinutes: offsetMinutes,
                daysBefore: daysBefore,
                dayMinute: dayMinute,
                sound: sound,
                enabled: enabled,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CalendarCategoryAlertsTable, CategoryAlertRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $CalendarCategoryAlertsTable,
                    CategoryAlertRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarCategoryAlertsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarCategoryAlertsTable,
      CategoryAlertRow,
      $$CalendarCategoryAlertsTableFilterComposer,
      $$CalendarCategoryAlertsTableOrderingComposer,
      $$CalendarCategoryAlertsTableAnnotationComposer,
      $$CalendarCategoryAlertsTableCreateCompanionBuilder,
      $$CalendarCategoryAlertsTableUpdateCompanionBuilder,
      (
        CategoryAlertRow,
        BaseReferences<
          _$AppDatabase,
          $CalendarCategoryAlertsTable,
          CategoryAlertRow
        >,
      ),
      CategoryAlertRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarCategoryProfilesTableCreateCompanionBuilder =
    CalendarCategoryProfilesCompanion Function({
      required String id,
      required String categoryId,
      Value<String> kind,
      Value<String?> area,
      Value<String?> measure,
      Value<int?> nominalMinutes,
      Value<String?> markVerb,
      Value<bool?> marksNew,
      Value<bool?> assumeAbsentNew,
      Value<bool?> countsHours,
      Value<String?> targetKind,
      Value<int?> targetValue,
      Value<String?> targetPeriod,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$CalendarCategoryProfilesTableUpdateCompanionBuilder =
    CalendarCategoryProfilesCompanion Function({
      Value<String> id,
      Value<String> categoryId,
      Value<String> kind,
      Value<String?> area,
      Value<String?> measure,
      Value<int?> nominalMinutes,
      Value<String?> markVerb,
      Value<bool?> marksNew,
      Value<bool?> assumeAbsentNew,
      Value<bool?> countsHours,
      Value<String?> targetKind,
      Value<int?> targetValue,
      Value<String?> targetPeriod,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$CalendarCategoryProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarCategoryProfilesTable> {
  $$CalendarCategoryProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get area => $composableBuilder(
    column: $table.area,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get measure => $composableBuilder(
    column: $table.measure,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nominalMinutes => $composableBuilder(
    column: $table.nominalMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get markVerb => $composableBuilder(
    column: $table.markVerb,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get marksNew => $composableBuilder(
    column: $table.marksNew,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get assumeAbsentNew => $composableBuilder(
    column: $table.assumeAbsentNew,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get countsHours => $composableBuilder(
    column: $table.countsHours,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetKind => $composableBuilder(
    column: $table.targetKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetPeriod => $composableBuilder(
    column: $table.targetPeriod,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarCategoryProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarCategoryProfilesTable> {
  $$CalendarCategoryProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get area => $composableBuilder(
    column: $table.area,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get measure => $composableBuilder(
    column: $table.measure,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nominalMinutes => $composableBuilder(
    column: $table.nominalMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get markVerb => $composableBuilder(
    column: $table.markVerb,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get marksNew => $composableBuilder(
    column: $table.marksNew,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get assumeAbsentNew => $composableBuilder(
    column: $table.assumeAbsentNew,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get countsHours => $composableBuilder(
    column: $table.countsHours,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetKind => $composableBuilder(
    column: $table.targetKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetPeriod => $composableBuilder(
    column: $table.targetPeriod,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarCategoryProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarCategoryProfilesTable> {
  $$CalendarCategoryProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get area =>
      $composableBuilder(column: $table.area, builder: (column) => column);

  GeneratedColumn<String> get measure =>
      $composableBuilder(column: $table.measure, builder: (column) => column);

  GeneratedColumn<int> get nominalMinutes => $composableBuilder(
    column: $table.nominalMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get markVerb =>
      $composableBuilder(column: $table.markVerb, builder: (column) => column);

  GeneratedColumn<bool> get marksNew =>
      $composableBuilder(column: $table.marksNew, builder: (column) => column);

  GeneratedColumn<bool> get assumeAbsentNew => $composableBuilder(
    column: $table.assumeAbsentNew,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get countsHours => $composableBuilder(
    column: $table.countsHours,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetKind => $composableBuilder(
    column: $table.targetKind,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetValue => $composableBuilder(
    column: $table.targetValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get targetPeriod => $composableBuilder(
    column: $table.targetPeriod,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$CalendarCategoryProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarCategoryProfilesTable,
          CategoryProfileRow,
          $$CalendarCategoryProfilesTableFilterComposer,
          $$CalendarCategoryProfilesTableOrderingComposer,
          $$CalendarCategoryProfilesTableAnnotationComposer,
          $$CalendarCategoryProfilesTableCreateCompanionBuilder,
          $$CalendarCategoryProfilesTableUpdateCompanionBuilder,
          (
            CategoryProfileRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarCategoryProfilesTable,
              CategoryProfileRow
            >,
          ),
          CategoryProfileRow,
          PrefetchHooks Function()
        > {
  $$CalendarCategoryProfilesTableTableManager(
    _$AppDatabase db,
    $CalendarCategoryProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarCategoryProfilesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$CalendarCategoryProfilesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$CalendarCategoryProfilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> area = const Value.absent(),
                Value<String?> measure = const Value.absent(),
                Value<int?> nominalMinutes = const Value.absent(),
                Value<String?> markVerb = const Value.absent(),
                Value<bool?> marksNew = const Value.absent(),
                Value<bool?> assumeAbsentNew = const Value.absent(),
                Value<bool?> countsHours = const Value.absent(),
                Value<String?> targetKind = const Value.absent(),
                Value<int?> targetValue = const Value.absent(),
                Value<String?> targetPeriod = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarCategoryProfilesCompanion(
                id: id,
                categoryId: categoryId,
                kind: kind,
                area: area,
                measure: measure,
                nominalMinutes: nominalMinutes,
                markVerb: markVerb,
                marksNew: marksNew,
                assumeAbsentNew: assumeAbsentNew,
                countsHours: countsHours,
                targetKind: targetKind,
                targetValue: targetValue,
                targetPeriod: targetPeriod,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String categoryId,
                Value<String> kind = const Value.absent(),
                Value<String?> area = const Value.absent(),
                Value<String?> measure = const Value.absent(),
                Value<int?> nominalMinutes = const Value.absent(),
                Value<String?> markVerb = const Value.absent(),
                Value<bool?> marksNew = const Value.absent(),
                Value<bool?> assumeAbsentNew = const Value.absent(),
                Value<bool?> countsHours = const Value.absent(),
                Value<String?> targetKind = const Value.absent(),
                Value<int?> targetValue = const Value.absent(),
                Value<String?> targetPeriod = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarCategoryProfilesCompanion.insert(
                id: id,
                categoryId: categoryId,
                kind: kind,
                area: area,
                measure: measure,
                nominalMinutes: nominalMinutes,
                markVerb: markVerb,
                marksNew: marksNew,
                assumeAbsentNew: assumeAbsentNew,
                countsHours: countsHours,
                targetKind: targetKind,
                targetValue: targetValue,
                targetPeriod: targetPeriod,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $CalendarCategoryProfilesTable,
                    CategoryProfileRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CalendarCategoryProfilesTable,
                    CategoryProfileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarCategoryProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarCategoryProfilesTable,
      CategoryProfileRow,
      $$CalendarCategoryProfilesTableFilterComposer,
      $$CalendarCategoryProfilesTableOrderingComposer,
      $$CalendarCategoryProfilesTableAnnotationComposer,
      $$CalendarCategoryProfilesTableCreateCompanionBuilder,
      $$CalendarCategoryProfilesTableUpdateCompanionBuilder,
      (
        CategoryProfileRow,
        BaseReferences<
          _$AppDatabase,
          $CalendarCategoryProfilesTable,
          CategoryProfileRow
        >,
      ),
      CategoryProfileRow,
      PrefetchHooks Function()
    >;
typedef $$EventDigestsTableCreateCompanionBuilder =
    EventDigestsCompanion Function({
      required String id,
      Value<String> name,
      required String payload,
      Value<bool> enabled,
      Value<int> sortOrder,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$EventDigestsTableUpdateCompanionBuilder =
    EventDigestsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> payload,
      Value<bool> enabled,
      Value<int> sortOrder,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$EventDigestsTableFilterComposer
    extends Composer<_$AppDatabase, $EventDigestsTable> {
  $$EventDigestsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EventDigestsTableOrderingComposer
    extends Composer<_$AppDatabase, $EventDigestsTable> {
  $$EventDigestsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EventDigestsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventDigestsTable> {
  $$EventDigestsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$EventDigestsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EventDigestsTable,
          EventDigestRow,
          $$EventDigestsTableFilterComposer,
          $$EventDigestsTableOrderingComposer,
          $$EventDigestsTableAnnotationComposer,
          $$EventDigestsTableCreateCompanionBuilder,
          $$EventDigestsTableUpdateCompanionBuilder,
          (
            EventDigestRow,
            BaseReferences<_$AppDatabase, $EventDigestsTable, EventDigestRow>,
          ),
          EventDigestRow,
          PrefetchHooks Function()
        > {
  $$EventDigestsTableTableManager(_$AppDatabase db, $EventDigestsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventDigestsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventDigestsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventDigestsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventDigestsCompanion(
                id: id,
                name: name,
                payload: payload,
                enabled: enabled,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> name = const Value.absent(),
                required String payload,
                Value<bool> enabled = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EventDigestsCompanion.insert(
                id: id,
                name: name,
                payload: payload,
                enabled: enabled,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EventDigestsTable, EventDigestRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EventDigestsTable,
                    EventDigestRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EventDigestsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EventDigestsTable,
      EventDigestRow,
      $$EventDigestsTableFilterComposer,
      $$EventDigestsTableOrderingComposer,
      $$EventDigestsTableAnnotationComposer,
      $$EventDigestsTableCreateCompanionBuilder,
      $$EventDigestsTableUpdateCompanionBuilder,
      (
        EventDigestRow,
        BaseReferences<_$AppDatabase, $EventDigestsTable, EventDigestRow>,
      ),
      EventDigestRow,
      PrefetchHooks Function()
    >;
typedef $$CalendarChecksTableCreateCompanionBuilder =
    CalendarChecksCompanion Function({
      required String id,
      Value<String> name,
      required String payload,
      Value<bool> enabled,
      Value<bool> notifies,
      Value<int> sortOrder,
      required DateTime createdAt,
      required DateTime updatedAt,
      required String hlcTimestamp,
      required String deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });
typedef $$CalendarChecksTableUpdateCompanionBuilder =
    CalendarChecksCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> payload,
      Value<bool> enabled,
      Value<bool> notifies,
      Value<int> sortOrder,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<String> hlcTimestamp,
      Value<String> deviceId,
      Value<int> version,
      Value<bool> isDeleted,
      Value<DateTime?> deletedAt,
      Value<String?> ownerId,
      Value<int> rowid,
    });

class $$CalendarChecksTableFilterComposer
    extends Composer<_$AppDatabase, $CalendarChecksTable> {
  $$CalendarChecksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notifies => $composableBuilder(
    column: $table.notifies,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CalendarChecksTableOrderingComposer
    extends Composer<_$AppDatabase, $CalendarChecksTable> {
  $$CalendarChecksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notifies => $composableBuilder(
    column: $table.notifies,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CalendarChecksTableAnnotationComposer
    extends Composer<_$AppDatabase, $CalendarChecksTable> {
  $$CalendarChecksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<bool> get notifies =>
      $composableBuilder(column: $table.notifies, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get hlcTimestamp => $composableBuilder(
    column: $table.hlcTimestamp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);
}

class $$CalendarChecksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CalendarChecksTable,
          CalendarCheckRow,
          $$CalendarChecksTableFilterComposer,
          $$CalendarChecksTableOrderingComposer,
          $$CalendarChecksTableAnnotationComposer,
          $$CalendarChecksTableCreateCompanionBuilder,
          $$CalendarChecksTableUpdateCompanionBuilder,
          (
            CalendarCheckRow,
            BaseReferences<
              _$AppDatabase,
              $CalendarChecksTable,
              CalendarCheckRow
            >,
          ),
          CalendarCheckRow,
          PrefetchHooks Function()
        > {
  $$CalendarChecksTableTableManager(
    _$AppDatabase db,
    $CalendarChecksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CalendarChecksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CalendarChecksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CalendarChecksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> notifies = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String> hlcTimestamp = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarChecksCompanion(
                id: id,
                name: name,
                payload: payload,
                enabled: enabled,
                notifies: notifies,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> name = const Value.absent(),
                required String payload,
                Value<bool> enabled = const Value.absent(),
                Value<bool> notifies = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                required String hlcTimestamp,
                required String deviceId,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CalendarChecksCompanion.insert(
                id: id,
                name: name,
                payload: payload,
                enabled: enabled,
                notifies: notifies,
                sortOrder: sortOrder,
                createdAt: createdAt,
                updatedAt: updatedAt,
                hlcTimestamp: hlcTimestamp,
                deviceId: deviceId,
                version: version,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                ownerId: ownerId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CalendarChecksTable, CalendarCheckRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CalendarChecksTable,
                    CalendarCheckRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CalendarChecksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CalendarChecksTable,
      CalendarCheckRow,
      $$CalendarChecksTableFilterComposer,
      $$CalendarChecksTableOrderingComposer,
      $$CalendarChecksTableAnnotationComposer,
      $$CalendarChecksTableCreateCompanionBuilder,
      $$CalendarChecksTableUpdateCompanionBuilder,
      (
        CalendarCheckRow,
        BaseReferences<_$AppDatabase, $CalendarChecksTable, CalendarCheckRow>,
      ),
      CalendarCheckRow,
      PrefetchHooks Function()
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder =
    SyncOutboxCompanion Function({
      required String syncedTable,
      required String rowKey,
      required String hlc,
      required String op,
      required DateTime enqueuedAt,
      Value<bool> republish,
      Value<int> rowid,
    });
typedef $$SyncOutboxTableUpdateCompanionBuilder =
    SyncOutboxCompanion Function({
      Value<String> syncedTable,
      Value<String> rowKey,
      Value<String> hlc,
      Value<String> op,
      Value<DateTime> enqueuedAt,
      Value<bool> republish,
      Value<int> rowid,
    });

class $$SyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get syncedTable => $composableBuilder(
    column: $table.syncedTable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowKey => $composableBuilder(
    column: $table.rowKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get enqueuedAt => $composableBuilder(
    column: $table.enqueuedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get republish => $composableBuilder(
    column: $table.republish,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get syncedTable => $composableBuilder(
    column: $table.syncedTable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowKey => $composableBuilder(
    column: $table.rowKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get op => $composableBuilder(
    column: $table.op,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get enqueuedAt => $composableBuilder(
    column: $table.enqueuedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get republish => $composableBuilder(
    column: $table.republish,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get syncedTable => $composableBuilder(
    column: $table.syncedTable,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rowKey =>
      $composableBuilder(column: $table.rowKey, builder: (column) => column);

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  GeneratedColumn<String> get op =>
      $composableBuilder(column: $table.op, builder: (column) => column);

  GeneratedColumn<DateTime> get enqueuedAt => $composableBuilder(
    column: $table.enqueuedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get republish =>
      $composableBuilder(column: $table.republish, builder: (column) => column);
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          SyncOutboxRow,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (
            SyncOutboxRow,
            BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxRow>,
          ),
          SyncOutboxRow,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> syncedTable = const Value.absent(),
                Value<String> rowKey = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<String> op = const Value.absent(),
                Value<DateTime> enqueuedAt = const Value.absent(),
                Value<bool> republish = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion(
                syncedTable: syncedTable,
                rowKey: rowKey,
                hlc: hlc,
                op: op,
                enqueuedAt: enqueuedAt,
                republish: republish,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String syncedTable,
                required String rowKey,
                required String hlc,
                required String op,
                required DateTime enqueuedAt,
                Value<bool> republish = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                syncedTable: syncedTable,
                rowKey: rowKey,
                hlc: hlc,
                op: op,
                enqueuedAt: enqueuedAt,
                republish: republish,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, SyncOutboxRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncOutboxTable,
                    SyncOutboxRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      SyncOutboxRow,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (
        SyncOutboxRow,
        BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxRow>,
      ),
      SyncOutboxRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$FoldersTableTableManager get folders =>
      $$FoldersTableTableManager(_db, _db.folders);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$ContentChunksTableTableManager get contentChunks =>
      $$ContentChunksTableTableManager(_db, _db.contentChunks);
  $$SyncMetadataTableTableManager get syncMetadata =>
      $$SyncMetadataTableTableManager(_db, _db.syncMetadata);
  $$UserSettingsTableTableManager get userSettings =>
      $$UserSettingsTableTableManager(_db, _db.userSettings);
  $$CountersTableTableManager get counters =>
      $$CountersTableTableManager(_db, _db.counters);
  $$CounterValuesTableTableManager get counterValues =>
      $$CounterValuesTableTableManager(_db, _db.counterValues);
  $$CalendarEventsTableTableManager get calendarEvents =>
      $$CalendarEventsTableTableManager(_db, _db.calendarEvents);
  $$PublicHolidaysTableTableTableManager get publicHolidaysTable =>
      $$PublicHolidaysTableTableTableManager(_db, _db.publicHolidaysTable);
  $$CalendarCategoriesTableTableManager get calendarCategories =>
      $$CalendarCategoriesTableTableManager(_db, _db.calendarCategories);
  $$EventOccurrenceDescriptionsTableTableManager
  get eventOccurrenceDescriptions =>
      $$EventOccurrenceDescriptionsTableTableManager(
        _db,
        _db.eventOccurrenceDescriptions,
      );
  $$EventAbsencesTableTableManager get eventAbsences =>
      $$EventAbsencesTableTableManager(_db, _db.eventAbsences);
  $$EventTemplatesTableTableManager get eventTemplates =>
      $$EventTemplatesTableTableManager(_db, _db.eventTemplates);
  $$CalendarFilterPresetsTableTableManager get calendarFilterPresets =>
      $$CalendarFilterPresetsTableTableManager(_db, _db.calendarFilterPresets);
  $$OverviewViewsTableTableManager get overviewViews =>
      $$OverviewViewsTableTableManager(_db, _db.overviewViews);
  $$EventSkipsTableTableManager get eventSkips =>
      $$EventSkipsTableTableManager(_db, _db.eventSkips);
  $$EventAlertsTableTableManager get eventAlerts =>
      $$EventAlertsTableTableManager(_db, _db.eventAlerts);
  $$AlertRegistrationsTableTableManager get alertRegistrations =>
      $$AlertRegistrationsTableTableManager(_db, _db.alertRegistrations);
  $$VocabulariesTableTableManager get vocabularies =>
      $$VocabulariesTableTableManager(_db, _db.vocabularies);
  $$VocabularyItemsTableTableManager get vocabularyItems =>
      $$VocabularyItemsTableTableManager(_db, _db.vocabularyItems);
  $$CalendarCategoryAlertsTableTableManager get calendarCategoryAlerts =>
      $$CalendarCategoryAlertsTableTableManager(
        _db,
        _db.calendarCategoryAlerts,
      );
  $$CalendarCategoryProfilesTableTableManager get calendarCategoryProfiles =>
      $$CalendarCategoryProfilesTableTableManager(
        _db,
        _db.calendarCategoryProfiles,
      );
  $$EventDigestsTableTableManager get eventDigests =>
      $$EventDigestsTableTableManager(_db, _db.eventDigests);
  $$CalendarChecksTableTableManager get calendarChecks =>
      $$CalendarChecksTableTableManager(_db, _db.calendarChecks);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
}
