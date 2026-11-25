// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'capture_assignment_database.dart';

// ignore_for_file: type=lint
class $CaptureZonesTable extends CaptureZones
    with TableInfo<$CaptureZonesTable, CaptureZone> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CaptureZonesTable(this.attachedDatabase, [this._alias]);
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
      maxTextLength: 24,
    ),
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
  List<GeneratedColumn> get $columns => [id, name, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'capture_zones';
  @override
  VerificationContext validateIntegrity(
    Insertable<CaptureZone> instance, {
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
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {name},
  ];
  @override
  CaptureZone map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CaptureZone(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CaptureZonesTable createAlias(String alias) {
    return $CaptureZonesTable(attachedDatabase, alias);
  }
}

class CaptureZone extends DataClass implements Insertable<CaptureZone> {
  final String id;
  final String name;
  final DateTime updatedAt;
  const CaptureZone({
    required this.id,
    required this.name,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CaptureZonesCompanion toCompanion(bool nullToAbsent) {
    return CaptureZonesCompanion(
      id: Value(id),
      name: Value(name),
      updatedAt: Value(updatedAt),
    );
  }

  factory CaptureZone.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CaptureZone(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CaptureZone copyWith({String? id, String? name, DateTime? updatedAt}) =>
      CaptureZone(
        id: id ?? this.id,
        name: name ?? this.name,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  CaptureZone copyWithCompanion(CaptureZonesCompanion data) {
    return CaptureZone(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CaptureZone(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CaptureZone &&
          other.id == this.id &&
          other.name == this.name &&
          other.updatedAt == this.updatedAt);
}

class CaptureZonesCompanion extends UpdateCompanion<CaptureZone> {
  final Value<String> id;
  final Value<String> name;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CaptureZonesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CaptureZonesCompanion.insert({
    required String id,
    required String name,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       updatedAt = Value(updatedAt);
  static Insertable<CaptureZone> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CaptureZonesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return CaptureZonesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      updatedAt: updatedAt ?? this.updatedAt,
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
    return (StringBuffer('CaptureZonesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CaptureZonePlacesTable extends CaptureZonePlaces
    with TableInfo<$CaptureZonePlacesTable, CaptureZonePlace> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CaptureZonePlacesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _placeKeyMeta = const VerificationMeta(
    'placeKey',
  );
  @override
  late final GeneratedColumn<String> placeKey = GeneratedColumn<String>(
    'place_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _zoneIdMeta = const VerificationMeta('zoneId');
  @override
  late final GeneratedColumn<String> zoneId = GeneratedColumn<String>(
    'zone_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES capture_zones (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _countryCodeMeta = const VerificationMeta(
    'countryCode',
  );
  @override
  late final GeneratedColumn<String> countryCode = GeneratedColumn<String>(
    'country_code',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 2,
      maxTextLength: 2,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _postalCodeMeta = const VerificationMeta(
    'postalCode',
  );
  @override
  late final GeneratedColumn<String> postalCode = GeneratedColumn<String>(
    'postal_code',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 5,
      maxTextLength: 5,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _placeIdMeta = const VerificationMeta(
    'placeId',
  );
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
    'place_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    placeKey,
    zoneId,
    countryCode,
    postalCode,
    placeId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'capture_zone_places';
  @override
  VerificationContext validateIntegrity(
    Insertable<CaptureZonePlace> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('place_key')) {
      context.handle(
        _placeKeyMeta,
        placeKey.isAcceptableOrUnknown(data['place_key']!, _placeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_placeKeyMeta);
    }
    if (data.containsKey('zone_id')) {
      context.handle(
        _zoneIdMeta,
        zoneId.isAcceptableOrUnknown(data['zone_id']!, _zoneIdMeta),
      );
    } else if (isInserting) {
      context.missing(_zoneIdMeta);
    }
    if (data.containsKey('country_code')) {
      context.handle(
        _countryCodeMeta,
        countryCode.isAcceptableOrUnknown(
          data['country_code']!,
          _countryCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_countryCodeMeta);
    }
    if (data.containsKey('postal_code')) {
      context.handle(
        _postalCodeMeta,
        postalCode.isAcceptableOrUnknown(data['postal_code']!, _postalCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_postalCodeMeta);
    }
    if (data.containsKey('place_id')) {
      context.handle(
        _placeIdMeta,
        placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {placeKey};
  @override
  CaptureZonePlace map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CaptureZonePlace(
      placeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}place_key'],
      )!,
      zoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}zone_id'],
      )!,
      countryCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}country_code'],
      )!,
      postalCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}postal_code'],
      )!,
      placeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}place_id'],
      )!,
    );
  }

  @override
  $CaptureZonePlacesTable createAlias(String alias) {
    return $CaptureZonePlacesTable(attachedDatabase, alias);
  }
}

class CaptureZonePlace extends DataClass
    implements Insertable<CaptureZonePlace> {
  final String placeKey;
  final String zoneId;
  final String countryCode;
  final String postalCode;
  final String placeId;
  const CaptureZonePlace({
    required this.placeKey,
    required this.zoneId,
    required this.countryCode,
    required this.postalCode,
    required this.placeId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['place_key'] = Variable<String>(placeKey);
    map['zone_id'] = Variable<String>(zoneId);
    map['country_code'] = Variable<String>(countryCode);
    map['postal_code'] = Variable<String>(postalCode);
    map['place_id'] = Variable<String>(placeId);
    return map;
  }

  CaptureZonePlacesCompanion toCompanion(bool nullToAbsent) {
    return CaptureZonePlacesCompanion(
      placeKey: Value(placeKey),
      zoneId: Value(zoneId),
      countryCode: Value(countryCode),
      postalCode: Value(postalCode),
      placeId: Value(placeId),
    );
  }

  factory CaptureZonePlace.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CaptureZonePlace(
      placeKey: serializer.fromJson<String>(json['placeKey']),
      zoneId: serializer.fromJson<String>(json['zoneId']),
      countryCode: serializer.fromJson<String>(json['countryCode']),
      postalCode: serializer.fromJson<String>(json['postalCode']),
      placeId: serializer.fromJson<String>(json['placeId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'placeKey': serializer.toJson<String>(placeKey),
      'zoneId': serializer.toJson<String>(zoneId),
      'countryCode': serializer.toJson<String>(countryCode),
      'postalCode': serializer.toJson<String>(postalCode),
      'placeId': serializer.toJson<String>(placeId),
    };
  }

  CaptureZonePlace copyWith({
    String? placeKey,
    String? zoneId,
    String? countryCode,
    String? postalCode,
    String? placeId,
  }) => CaptureZonePlace(
    placeKey: placeKey ?? this.placeKey,
    zoneId: zoneId ?? this.zoneId,
    countryCode: countryCode ?? this.countryCode,
    postalCode: postalCode ?? this.postalCode,
    placeId: placeId ?? this.placeId,
  );
  CaptureZonePlace copyWithCompanion(CaptureZonePlacesCompanion data) {
    return CaptureZonePlace(
      placeKey: data.placeKey.present ? data.placeKey.value : this.placeKey,
      zoneId: data.zoneId.present ? data.zoneId.value : this.zoneId,
      countryCode: data.countryCode.present
          ? data.countryCode.value
          : this.countryCode,
      postalCode: data.postalCode.present
          ? data.postalCode.value
          : this.postalCode,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CaptureZonePlace(')
          ..write('placeKey: $placeKey, ')
          ..write('zoneId: $zoneId, ')
          ..write('countryCode: $countryCode, ')
          ..write('postalCode: $postalCode, ')
          ..write('placeId: $placeId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(placeKey, zoneId, countryCode, postalCode, placeId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CaptureZonePlace &&
          other.placeKey == this.placeKey &&
          other.zoneId == this.zoneId &&
          other.countryCode == this.countryCode &&
          other.postalCode == this.postalCode &&
          other.placeId == this.placeId);
}

class CaptureZonePlacesCompanion extends UpdateCompanion<CaptureZonePlace> {
  final Value<String> placeKey;
  final Value<String> zoneId;
  final Value<String> countryCode;
  final Value<String> postalCode;
  final Value<String> placeId;
  final Value<int> rowid;
  const CaptureZonePlacesCompanion({
    this.placeKey = const Value.absent(),
    this.zoneId = const Value.absent(),
    this.countryCode = const Value.absent(),
    this.postalCode = const Value.absent(),
    this.placeId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CaptureZonePlacesCompanion.insert({
    required String placeKey,
    required String zoneId,
    required String countryCode,
    required String postalCode,
    required String placeId,
    this.rowid = const Value.absent(),
  }) : placeKey = Value(placeKey),
       zoneId = Value(zoneId),
       countryCode = Value(countryCode),
       postalCode = Value(postalCode),
       placeId = Value(placeId);
  static Insertable<CaptureZonePlace> custom({
    Expression<String>? placeKey,
    Expression<String>? zoneId,
    Expression<String>? countryCode,
    Expression<String>? postalCode,
    Expression<String>? placeId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (placeKey != null) 'place_key': placeKey,
      if (zoneId != null) 'zone_id': zoneId,
      if (countryCode != null) 'country_code': countryCode,
      if (postalCode != null) 'postal_code': postalCode,
      if (placeId != null) 'place_id': placeId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CaptureZonePlacesCompanion copyWith({
    Value<String>? placeKey,
    Value<String>? zoneId,
    Value<String>? countryCode,
    Value<String>? postalCode,
    Value<String>? placeId,
    Value<int>? rowid,
  }) {
    return CaptureZonePlacesCompanion(
      placeKey: placeKey ?? this.placeKey,
      zoneId: zoneId ?? this.zoneId,
      countryCode: countryCode ?? this.countryCode,
      postalCode: postalCode ?? this.postalCode,
      placeId: placeId ?? this.placeId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (placeKey.present) {
      map['place_key'] = Variable<String>(placeKey.value);
    }
    if (zoneId.present) {
      map['zone_id'] = Variable<String>(zoneId.value);
    }
    if (countryCode.present) {
      map['country_code'] = Variable<String>(countryCode.value);
    }
    if (postalCode.present) {
      map['postal_code'] = Variable<String>(postalCode.value);
    }
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CaptureZonePlacesCompanion(')
          ..write('placeKey: $placeKey, ')
          ..write('zoneId: $zoneId, ')
          ..write('countryCode: $countryCode, ')
          ..write('postalCode: $postalCode, ')
          ..write('placeId: $placeId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CaptureLoadsTable extends CaptureLoads
    with TableInfo<$CaptureLoadsTable, CaptureLoad> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CaptureLoadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _activeMeta = const VerificationMeta('active');
  @override
  late final GeneratedColumn<bool> active = GeneratedColumn<bool>(
    'active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("active" IN (0, 1))',
    ),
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
  @override
  List<GeneratedColumn> get $columns => [id, active, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'capture_loads';
  @override
  VerificationContext validateIntegrity(
    Insertable<CaptureLoad> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('active')) {
      context.handle(
        _activeMeta,
        active.isAcceptableOrUnknown(data['active']!, _activeMeta),
      );
    } else if (isInserting) {
      context.missing(_activeMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CaptureLoad map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CaptureLoad(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      active: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}active'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $CaptureLoadsTable createAlias(String alias) {
    return $CaptureLoadsTable(attachedDatabase, alias);
  }
}

class CaptureLoad extends DataClass implements Insertable<CaptureLoad> {
  final String id;
  final bool active;
  final DateTime createdAt;
  const CaptureLoad({
    required this.id,
    required this.active,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['active'] = Variable<bool>(active);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CaptureLoadsCompanion toCompanion(bool nullToAbsent) {
    return CaptureLoadsCompanion(
      id: Value(id),
      active: Value(active),
      createdAt: Value(createdAt),
    );
  }

  factory CaptureLoad.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CaptureLoad(
      id: serializer.fromJson<String>(json['id']),
      active: serializer.fromJson<bool>(json['active']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'active': serializer.toJson<bool>(active),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CaptureLoad copyWith({String? id, bool? active, DateTime? createdAt}) =>
      CaptureLoad(
        id: id ?? this.id,
        active: active ?? this.active,
        createdAt: createdAt ?? this.createdAt,
      );
  CaptureLoad copyWithCompanion(CaptureLoadsCompanion data) {
    return CaptureLoad(
      id: data.id.present ? data.id.value : this.id,
      active: data.active.present ? data.active.value : this.active,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CaptureLoad(')
          ..write('id: $id, ')
          ..write('active: $active, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, active, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CaptureLoad &&
          other.id == this.id &&
          other.active == this.active &&
          other.createdAt == this.createdAt);
}

class CaptureLoadsCompanion extends UpdateCompanion<CaptureLoad> {
  final Value<String> id;
  final Value<bool> active;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CaptureLoadsCompanion({
    this.id = const Value.absent(),
    this.active = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CaptureLoadsCompanion.insert({
    required String id,
    required bool active,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       active = Value(active),
       createdAt = Value(createdAt);
  static Insertable<CaptureLoad> custom({
    Expression<String>? id,
    Expression<bool>? active,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (active != null) 'active': active,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CaptureLoadsCompanion copyWith({
    Value<String>? id,
    Value<bool>? active,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return CaptureLoadsCompanion(
      id: id ?? this.id,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (active.present) {
      map['active'] = Variable<bool>(active.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CaptureLoadsCompanion(')
          ..write('id: $id, ')
          ..write('active: $active, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CaptureParcelsTable extends CaptureParcels
    with TableInfo<$CaptureParcelsTable, CaptureParcel> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CaptureParcelsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _loadIdMeta = const VerificationMeta('loadId');
  @override
  late final GeneratedColumn<String> loadId = GeneratedColumn<String>(
    'load_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES capture_loads (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _zoneIdMeta = const VerificationMeta('zoneId');
  @override
  late final GeneratedColumn<String> zoneId = GeneratedColumn<String>(
    'zone_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES capture_zones (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _zoneNameMeta = const VerificationMeta(
    'zoneName',
  );
  @override
  late final GeneratedColumn<String> zoneName = GeneratedColumn<String>(
    'zone_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recipientMeta = const VerificationMeta(
    'recipient',
  );
  @override
  late final GeneratedColumn<String> recipient = GeneratedColumn<String>(
    'recipient',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _streetMeta = const VerificationMeta('street');
  @override
  late final GeneratedColumn<String> street = GeneratedColumn<String>(
    'street',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _countryCodeMeta = const VerificationMeta(
    'countryCode',
  );
  @override
  late final GeneratedColumn<String> countryCode = GeneratedColumn<String>(
    'country_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _postalCodeMeta = const VerificationMeta(
    'postalCode',
  );
  @override
  late final GeneratedColumn<String> postalCode = GeneratedColumn<String>(
    'postal_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _placeIdMeta = const VerificationMeta(
    'placeId',
  );
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
    'place_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localityMeta = const VerificationMeta(
    'locality',
  );
  @override
  late final GeneratedColumn<String> locality = GeneratedColumn<String>(
    'locality',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _provinceMeta = const VerificationMeta(
    'province',
  );
  @override
  late final GeneratedColumn<String> province = GeneratedColumn<String>(
    'province',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _visibleBrandIdMeta = const VerificationMeta(
    'visibleBrandId',
  );
  @override
  late final GeneratedColumn<String> visibleBrandId = GeneratedColumn<String>(
    'visible_brand_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _visibleBrandNameMeta = const VerificationMeta(
    'visibleBrandName',
  );
  @override
  late final GeneratedColumn<String> visibleBrandName = GeneratedColumn<String>(
    'visible_brand_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addressFingerprintMeta =
      const VerificationMeta('addressFingerprint');
  @override
  late final GeneratedColumn<String> addressFingerprint =
      GeneratedColumn<String>(
        'address_fingerprint',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<DateTime> capturedAt = GeneratedColumn<DateTime>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    loadId,
    zoneId,
    zoneName,
    recipient,
    street,
    countryCode,
    postalCode,
    placeId,
    locality,
    province,
    visibleBrandId,
    visibleBrandName,
    addressFingerprint,
    capturedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'capture_parcels';
  @override
  VerificationContext validateIntegrity(
    Insertable<CaptureParcel> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('load_id')) {
      context.handle(
        _loadIdMeta,
        loadId.isAcceptableOrUnknown(data['load_id']!, _loadIdMeta),
      );
    } else if (isInserting) {
      context.missing(_loadIdMeta);
    }
    if (data.containsKey('zone_id')) {
      context.handle(
        _zoneIdMeta,
        zoneId.isAcceptableOrUnknown(data['zone_id']!, _zoneIdMeta),
      );
    } else if (isInserting) {
      context.missing(_zoneIdMeta);
    }
    if (data.containsKey('zone_name')) {
      context.handle(
        _zoneNameMeta,
        zoneName.isAcceptableOrUnknown(data['zone_name']!, _zoneNameMeta),
      );
    } else if (isInserting) {
      context.missing(_zoneNameMeta);
    }
    if (data.containsKey('recipient')) {
      context.handle(
        _recipientMeta,
        recipient.isAcceptableOrUnknown(data['recipient']!, _recipientMeta),
      );
    } else if (isInserting) {
      context.missing(_recipientMeta);
    }
    if (data.containsKey('street')) {
      context.handle(
        _streetMeta,
        street.isAcceptableOrUnknown(data['street']!, _streetMeta),
      );
    } else if (isInserting) {
      context.missing(_streetMeta);
    }
    if (data.containsKey('country_code')) {
      context.handle(
        _countryCodeMeta,
        countryCode.isAcceptableOrUnknown(
          data['country_code']!,
          _countryCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_countryCodeMeta);
    }
    if (data.containsKey('postal_code')) {
      context.handle(
        _postalCodeMeta,
        postalCode.isAcceptableOrUnknown(data['postal_code']!, _postalCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_postalCodeMeta);
    }
    if (data.containsKey('place_id')) {
      context.handle(
        _placeIdMeta,
        placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    if (data.containsKey('locality')) {
      context.handle(
        _localityMeta,
        locality.isAcceptableOrUnknown(data['locality']!, _localityMeta),
      );
    } else if (isInserting) {
      context.missing(_localityMeta);
    }
    if (data.containsKey('province')) {
      context.handle(
        _provinceMeta,
        province.isAcceptableOrUnknown(data['province']!, _provinceMeta),
      );
    }
    if (data.containsKey('visible_brand_id')) {
      context.handle(
        _visibleBrandIdMeta,
        visibleBrandId.isAcceptableOrUnknown(
          data['visible_brand_id']!,
          _visibleBrandIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_visibleBrandIdMeta);
    }
    if (data.containsKey('visible_brand_name')) {
      context.handle(
        _visibleBrandNameMeta,
        visibleBrandName.isAcceptableOrUnknown(
          data['visible_brand_name']!,
          _visibleBrandNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_visibleBrandNameMeta);
    }
    if (data.containsKey('address_fingerprint')) {
      context.handle(
        _addressFingerprintMeta,
        addressFingerprint.isAcceptableOrUnknown(
          data['address_fingerprint']!,
          _addressFingerprintMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_addressFingerprintMeta);
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CaptureParcel map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CaptureParcel(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      loadId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}load_id'],
      )!,
      zoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}zone_id'],
      )!,
      zoneName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}zone_name'],
      )!,
      recipient: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recipient'],
      )!,
      street: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}street'],
      )!,
      countryCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}country_code'],
      )!,
      postalCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}postal_code'],
      )!,
      placeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}place_id'],
      )!,
      locality: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}locality'],
      )!,
      province: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}province'],
      ),
      visibleBrandId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}visible_brand_id'],
      )!,
      visibleBrandName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}visible_brand_name'],
      )!,
      addressFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address_fingerprint'],
      )!,
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}captured_at'],
      )!,
    );
  }

  @override
  $CaptureParcelsTable createAlias(String alias) {
    return $CaptureParcelsTable(attachedDatabase, alias);
  }
}

class CaptureParcel extends DataClass implements Insertable<CaptureParcel> {
  final String id;
  final String loadId;
  final String zoneId;
  final String zoneName;
  final String recipient;
  final String street;
  final String countryCode;
  final String postalCode;
  final String placeId;
  final String locality;
  final String? province;
  final String visibleBrandId;
  final String visibleBrandName;
  final String addressFingerprint;
  final DateTime capturedAt;
  const CaptureParcel({
    required this.id,
    required this.loadId,
    required this.zoneId,
    required this.zoneName,
    required this.recipient,
    required this.street,
    required this.countryCode,
    required this.postalCode,
    required this.placeId,
    required this.locality,
    this.province,
    required this.visibleBrandId,
    required this.visibleBrandName,
    required this.addressFingerprint,
    required this.capturedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['load_id'] = Variable<String>(loadId);
    map['zone_id'] = Variable<String>(zoneId);
    map['zone_name'] = Variable<String>(zoneName);
    map['recipient'] = Variable<String>(recipient);
    map['street'] = Variable<String>(street);
    map['country_code'] = Variable<String>(countryCode);
    map['postal_code'] = Variable<String>(postalCode);
    map['place_id'] = Variable<String>(placeId);
    map['locality'] = Variable<String>(locality);
    if (!nullToAbsent || province != null) {
      map['province'] = Variable<String>(province);
    }
    map['visible_brand_id'] = Variable<String>(visibleBrandId);
    map['visible_brand_name'] = Variable<String>(visibleBrandName);
    map['address_fingerprint'] = Variable<String>(addressFingerprint);
    map['captured_at'] = Variable<DateTime>(capturedAt);
    return map;
  }

  CaptureParcelsCompanion toCompanion(bool nullToAbsent) {
    return CaptureParcelsCompanion(
      id: Value(id),
      loadId: Value(loadId),
      zoneId: Value(zoneId),
      zoneName: Value(zoneName),
      recipient: Value(recipient),
      street: Value(street),
      countryCode: Value(countryCode),
      postalCode: Value(postalCode),
      placeId: Value(placeId),
      locality: Value(locality),
      province: province == null && nullToAbsent
          ? const Value.absent()
          : Value(province),
      visibleBrandId: Value(visibleBrandId),
      visibleBrandName: Value(visibleBrandName),
      addressFingerprint: Value(addressFingerprint),
      capturedAt: Value(capturedAt),
    );
  }

  factory CaptureParcel.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CaptureParcel(
      id: serializer.fromJson<String>(json['id']),
      loadId: serializer.fromJson<String>(json['loadId']),
      zoneId: serializer.fromJson<String>(json['zoneId']),
      zoneName: serializer.fromJson<String>(json['zoneName']),
      recipient: serializer.fromJson<String>(json['recipient']),
      street: serializer.fromJson<String>(json['street']),
      countryCode: serializer.fromJson<String>(json['countryCode']),
      postalCode: serializer.fromJson<String>(json['postalCode']),
      placeId: serializer.fromJson<String>(json['placeId']),
      locality: serializer.fromJson<String>(json['locality']),
      province: serializer.fromJson<String?>(json['province']),
      visibleBrandId: serializer.fromJson<String>(json['visibleBrandId']),
      visibleBrandName: serializer.fromJson<String>(json['visibleBrandName']),
      addressFingerprint: serializer.fromJson<String>(
        json['addressFingerprint'],
      ),
      capturedAt: serializer.fromJson<DateTime>(json['capturedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'loadId': serializer.toJson<String>(loadId),
      'zoneId': serializer.toJson<String>(zoneId),
      'zoneName': serializer.toJson<String>(zoneName),
      'recipient': serializer.toJson<String>(recipient),
      'street': serializer.toJson<String>(street),
      'countryCode': serializer.toJson<String>(countryCode),
      'postalCode': serializer.toJson<String>(postalCode),
      'placeId': serializer.toJson<String>(placeId),
      'locality': serializer.toJson<String>(locality),
      'province': serializer.toJson<String?>(province),
      'visibleBrandId': serializer.toJson<String>(visibleBrandId),
      'visibleBrandName': serializer.toJson<String>(visibleBrandName),
      'addressFingerprint': serializer.toJson<String>(addressFingerprint),
      'capturedAt': serializer.toJson<DateTime>(capturedAt),
    };
  }

  CaptureParcel copyWith({
    String? id,
    String? loadId,
    String? zoneId,
    String? zoneName,
    String? recipient,
    String? street,
    String? countryCode,
    String? postalCode,
    String? placeId,
    String? locality,
    Value<String?> province = const Value.absent(),
    String? visibleBrandId,
    String? visibleBrandName,
    String? addressFingerprint,
    DateTime? capturedAt,
  }) => CaptureParcel(
    id: id ?? this.id,
    loadId: loadId ?? this.loadId,
    zoneId: zoneId ?? this.zoneId,
    zoneName: zoneName ?? this.zoneName,
    recipient: recipient ?? this.recipient,
    street: street ?? this.street,
    countryCode: countryCode ?? this.countryCode,
    postalCode: postalCode ?? this.postalCode,
    placeId: placeId ?? this.placeId,
    locality: locality ?? this.locality,
    province: province.present ? province.value : this.province,
    visibleBrandId: visibleBrandId ?? this.visibleBrandId,
    visibleBrandName: visibleBrandName ?? this.visibleBrandName,
    addressFingerprint: addressFingerprint ?? this.addressFingerprint,
    capturedAt: capturedAt ?? this.capturedAt,
  );
  CaptureParcel copyWithCompanion(CaptureParcelsCompanion data) {
    return CaptureParcel(
      id: data.id.present ? data.id.value : this.id,
      loadId: data.loadId.present ? data.loadId.value : this.loadId,
      zoneId: data.zoneId.present ? data.zoneId.value : this.zoneId,
      zoneName: data.zoneName.present ? data.zoneName.value : this.zoneName,
      recipient: data.recipient.present ? data.recipient.value : this.recipient,
      street: data.street.present ? data.street.value : this.street,
      countryCode: data.countryCode.present
          ? data.countryCode.value
          : this.countryCode,
      postalCode: data.postalCode.present
          ? data.postalCode.value
          : this.postalCode,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      locality: data.locality.present ? data.locality.value : this.locality,
      province: data.province.present ? data.province.value : this.province,
      visibleBrandId: data.visibleBrandId.present
          ? data.visibleBrandId.value
          : this.visibleBrandId,
      visibleBrandName: data.visibleBrandName.present
          ? data.visibleBrandName.value
          : this.visibleBrandName,
      addressFingerprint: data.addressFingerprint.present
          ? data.addressFingerprint.value
          : this.addressFingerprint,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CaptureParcel(')
          ..write('id: $id, ')
          ..write('loadId: $loadId, ')
          ..write('zoneId: $zoneId, ')
          ..write('zoneName: $zoneName, ')
          ..write('recipient: $recipient, ')
          ..write('street: $street, ')
          ..write('countryCode: $countryCode, ')
          ..write('postalCode: $postalCode, ')
          ..write('placeId: $placeId, ')
          ..write('locality: $locality, ')
          ..write('province: $province, ')
          ..write('visibleBrandId: $visibleBrandId, ')
          ..write('visibleBrandName: $visibleBrandName, ')
          ..write('addressFingerprint: $addressFingerprint, ')
          ..write('capturedAt: $capturedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    loadId,
    zoneId,
    zoneName,
    recipient,
    street,
    countryCode,
    postalCode,
    placeId,
    locality,
    province,
    visibleBrandId,
    visibleBrandName,
    addressFingerprint,
    capturedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CaptureParcel &&
          other.id == this.id &&
          other.loadId == this.loadId &&
          other.zoneId == this.zoneId &&
          other.zoneName == this.zoneName &&
          other.recipient == this.recipient &&
          other.street == this.street &&
          other.countryCode == this.countryCode &&
          other.postalCode == this.postalCode &&
          other.placeId == this.placeId &&
          other.locality == this.locality &&
          other.province == this.province &&
          other.visibleBrandId == this.visibleBrandId &&
          other.visibleBrandName == this.visibleBrandName &&
          other.addressFingerprint == this.addressFingerprint &&
          other.capturedAt == this.capturedAt);
}

class CaptureParcelsCompanion extends UpdateCompanion<CaptureParcel> {
  final Value<String> id;
  final Value<String> loadId;
  final Value<String> zoneId;
  final Value<String> zoneName;
  final Value<String> recipient;
  final Value<String> street;
  final Value<String> countryCode;
  final Value<String> postalCode;
  final Value<String> placeId;
  final Value<String> locality;
  final Value<String?> province;
  final Value<String> visibleBrandId;
  final Value<String> visibleBrandName;
  final Value<String> addressFingerprint;
  final Value<DateTime> capturedAt;
  final Value<int> rowid;
  const CaptureParcelsCompanion({
    this.id = const Value.absent(),
    this.loadId = const Value.absent(),
    this.zoneId = const Value.absent(),
    this.zoneName = const Value.absent(),
    this.recipient = const Value.absent(),
    this.street = const Value.absent(),
    this.countryCode = const Value.absent(),
    this.postalCode = const Value.absent(),
    this.placeId = const Value.absent(),
    this.locality = const Value.absent(),
    this.province = const Value.absent(),
    this.visibleBrandId = const Value.absent(),
    this.visibleBrandName = const Value.absent(),
    this.addressFingerprint = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CaptureParcelsCompanion.insert({
    required String id,
    required String loadId,
    required String zoneId,
    required String zoneName,
    required String recipient,
    required String street,
    required String countryCode,
    required String postalCode,
    required String placeId,
    required String locality,
    this.province = const Value.absent(),
    required String visibleBrandId,
    required String visibleBrandName,
    required String addressFingerprint,
    required DateTime capturedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       loadId = Value(loadId),
       zoneId = Value(zoneId),
       zoneName = Value(zoneName),
       recipient = Value(recipient),
       street = Value(street),
       countryCode = Value(countryCode),
       postalCode = Value(postalCode),
       placeId = Value(placeId),
       locality = Value(locality),
       visibleBrandId = Value(visibleBrandId),
       visibleBrandName = Value(visibleBrandName),
       addressFingerprint = Value(addressFingerprint),
       capturedAt = Value(capturedAt);
  static Insertable<CaptureParcel> custom({
    Expression<String>? id,
    Expression<String>? loadId,
    Expression<String>? zoneId,
    Expression<String>? zoneName,
    Expression<String>? recipient,
    Expression<String>? street,
    Expression<String>? countryCode,
    Expression<String>? postalCode,
    Expression<String>? placeId,
    Expression<String>? locality,
    Expression<String>? province,
    Expression<String>? visibleBrandId,
    Expression<String>? visibleBrandName,
    Expression<String>? addressFingerprint,
    Expression<DateTime>? capturedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (loadId != null) 'load_id': loadId,
      if (zoneId != null) 'zone_id': zoneId,
      if (zoneName != null) 'zone_name': zoneName,
      if (recipient != null) 'recipient': recipient,
      if (street != null) 'street': street,
      if (countryCode != null) 'country_code': countryCode,
      if (postalCode != null) 'postal_code': postalCode,
      if (placeId != null) 'place_id': placeId,
      if (locality != null) 'locality': locality,
      if (province != null) 'province': province,
      if (visibleBrandId != null) 'visible_brand_id': visibleBrandId,
      if (visibleBrandName != null) 'visible_brand_name': visibleBrandName,
      if (addressFingerprint != null) 'address_fingerprint': addressFingerprint,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CaptureParcelsCompanion copyWith({
    Value<String>? id,
    Value<String>? loadId,
    Value<String>? zoneId,
    Value<String>? zoneName,
    Value<String>? recipient,
    Value<String>? street,
    Value<String>? countryCode,
    Value<String>? postalCode,
    Value<String>? placeId,
    Value<String>? locality,
    Value<String?>? province,
    Value<String>? visibleBrandId,
    Value<String>? visibleBrandName,
    Value<String>? addressFingerprint,
    Value<DateTime>? capturedAt,
    Value<int>? rowid,
  }) {
    return CaptureParcelsCompanion(
      id: id ?? this.id,
      loadId: loadId ?? this.loadId,
      zoneId: zoneId ?? this.zoneId,
      zoneName: zoneName ?? this.zoneName,
      recipient: recipient ?? this.recipient,
      street: street ?? this.street,
      countryCode: countryCode ?? this.countryCode,
      postalCode: postalCode ?? this.postalCode,
      placeId: placeId ?? this.placeId,
      locality: locality ?? this.locality,
      province: province ?? this.province,
      visibleBrandId: visibleBrandId ?? this.visibleBrandId,
      visibleBrandName: visibleBrandName ?? this.visibleBrandName,
      addressFingerprint: addressFingerprint ?? this.addressFingerprint,
      capturedAt: capturedAt ?? this.capturedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (loadId.present) {
      map['load_id'] = Variable<String>(loadId.value);
    }
    if (zoneId.present) {
      map['zone_id'] = Variable<String>(zoneId.value);
    }
    if (zoneName.present) {
      map['zone_name'] = Variable<String>(zoneName.value);
    }
    if (recipient.present) {
      map['recipient'] = Variable<String>(recipient.value);
    }
    if (street.present) {
      map['street'] = Variable<String>(street.value);
    }
    if (countryCode.present) {
      map['country_code'] = Variable<String>(countryCode.value);
    }
    if (postalCode.present) {
      map['postal_code'] = Variable<String>(postalCode.value);
    }
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (locality.present) {
      map['locality'] = Variable<String>(locality.value);
    }
    if (province.present) {
      map['province'] = Variable<String>(province.value);
    }
    if (visibleBrandId.present) {
      map['visible_brand_id'] = Variable<String>(visibleBrandId.value);
    }
    if (visibleBrandName.present) {
      map['visible_brand_name'] = Variable<String>(visibleBrandName.value);
    }
    if (addressFingerprint.present) {
      map['address_fingerprint'] = Variable<String>(addressFingerprint.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<DateTime>(capturedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CaptureParcelsCompanion(')
          ..write('id: $id, ')
          ..write('loadId: $loadId, ')
          ..write('zoneId: $zoneId, ')
          ..write('zoneName: $zoneName, ')
          ..write('recipient: $recipient, ')
          ..write('street: $street, ')
          ..write('countryCode: $countryCode, ')
          ..write('postalCode: $postalCode, ')
          ..write('placeId: $placeId, ')
          ..write('locality: $locality, ')
          ..write('province: $province, ')
          ..write('visibleBrandId: $visibleBrandId, ')
          ..write('visibleBrandName: $visibleBrandName, ')
          ..write('addressFingerprint: $addressFingerprint, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$CaptureAssignmentDatabase extends GeneratedDatabase {
  _$CaptureAssignmentDatabase(QueryExecutor e) : super(e);
  $CaptureAssignmentDatabaseManager get managers =>
      $CaptureAssignmentDatabaseManager(this);
  late final $CaptureZonesTable captureZones = $CaptureZonesTable(this);
  late final $CaptureZonePlacesTable captureZonePlaces =
      $CaptureZonePlacesTable(this);
  late final $CaptureLoadsTable captureLoads = $CaptureLoadsTable(this);
  late final $CaptureParcelsTable captureParcels = $CaptureParcelsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    captureZones,
    captureZonePlaces,
    captureLoads,
    captureParcels,
  ];
}

typedef $$CaptureZonesTableCreateCompanionBuilder =
    CaptureZonesCompanion Function({
      required String id,
      required String name,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$CaptureZonesTableUpdateCompanionBuilder =
    CaptureZonesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$CaptureZonesTableReferences
    extends
        BaseReferences<
          _$CaptureAssignmentDatabase,
          $CaptureZonesTable,
          CaptureZone
        > {
  $$CaptureZonesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CaptureZonePlacesTable, List<CaptureZonePlace>>
  _captureZonePlacesRefsTable(_$CaptureAssignmentDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.captureZonePlaces,
        aliasName: 'capture_zones__id__capture_zone_places__zone_id',
      );

  $$CaptureZonePlacesTableProcessedTableManager get captureZonePlacesRefs {
    final manager = $$CaptureZonePlacesTableTableManager(
      $_db,
      $_db.captureZonePlaces,
    ).filter((f) => f.zoneId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _captureZonePlacesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CaptureParcelsTable, List<CaptureParcel>>
  _captureParcelsRefsTable(_$CaptureAssignmentDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.captureParcels,
        aliasName: 'capture_zones__id__capture_parcels__zone_id',
      );

  $$CaptureParcelsTableProcessedTableManager get captureParcelsRefs {
    final manager = $$CaptureParcelsTableTableManager(
      $_db,
      $_db.captureParcels,
    ).filter((f) => f.zoneId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_captureParcelsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CaptureZonesTableFilterComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureZonesTable> {
  $$CaptureZonesTableFilterComposer({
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

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> captureZonePlacesRefs(
    Expression<bool> Function($$CaptureZonePlacesTableFilterComposer f) f,
  ) {
    final $$CaptureZonePlacesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.captureZonePlaces,
      getReferencedColumn: (t) => t.zoneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonePlacesTableFilterComposer(
            $db: $db,
            $table: $db.captureZonePlaces,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> captureParcelsRefs(
    Expression<bool> Function($$CaptureParcelsTableFilterComposer f) f,
  ) {
    final $$CaptureParcelsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.captureParcels,
      getReferencedColumn: (t) => t.zoneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureParcelsTableFilterComposer(
            $db: $db,
            $table: $db.captureParcels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CaptureZonesTableOrderingComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureZonesTable> {
  $$CaptureZonesTableOrderingComposer({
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

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CaptureZonesTableAnnotationComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureZonesTable> {
  $$CaptureZonesTableAnnotationComposer({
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

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> captureZonePlacesRefs<T extends Object>(
    Expression<T> Function($$CaptureZonePlacesTableAnnotationComposer a) f,
  ) {
    final $$CaptureZonePlacesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.captureZonePlaces,
          getReferencedColumn: (t) => t.zoneId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$CaptureZonePlacesTableAnnotationComposer(
                $db: $db,
                $table: $db.captureZonePlaces,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> captureParcelsRefs<T extends Object>(
    Expression<T> Function($$CaptureParcelsTableAnnotationComposer a) f,
  ) {
    final $$CaptureParcelsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.captureParcels,
      getReferencedColumn: (t) => t.zoneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureParcelsTableAnnotationComposer(
            $db: $db,
            $table: $db.captureParcels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CaptureZonesTableTableManager
    extends
        RootTableManager<
          _$CaptureAssignmentDatabase,
          $CaptureZonesTable,
          CaptureZone,
          $$CaptureZonesTableFilterComposer,
          $$CaptureZonesTableOrderingComposer,
          $$CaptureZonesTableAnnotationComposer,
          $$CaptureZonesTableCreateCompanionBuilder,
          $$CaptureZonesTableUpdateCompanionBuilder,
          (CaptureZone, $$CaptureZonesTableReferences),
          CaptureZone,
          PrefetchHooks Function({
            bool captureZonePlacesRefs,
            bool captureParcelsRefs,
          })
        > {
  $$CaptureZonesTableTableManager(
    _$CaptureAssignmentDatabase db,
    $CaptureZonesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CaptureZonesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CaptureZonesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CaptureZonesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CaptureZonesCompanion(
                id: id,
                name: name,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => CaptureZonesCompanion.insert(
                id: id,
                name: name,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CaptureZonesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({captureZonePlacesRefs = false, captureParcelsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (captureZonePlacesRefs) db.captureZonePlaces,
                    if (captureParcelsRefs) db.captureParcels,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (captureZonePlacesRefs)
                        await $_getPrefetchedData<
                          CaptureZone,
                          $CaptureZonesTable,
                          CaptureZonePlace
                        >(
                          currentTable: table,
                          referencedTable: $$CaptureZonesTableReferences
                              ._captureZonePlacesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CaptureZonesTableReferences(
                                db,
                                table,
                                p0,
                              ).captureZonePlacesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.zoneId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (captureParcelsRefs)
                        await $_getPrefetchedData<
                          CaptureZone,
                          $CaptureZonesTable,
                          CaptureParcel
                        >(
                          currentTable: table,
                          referencedTable: $$CaptureZonesTableReferences
                              ._captureParcelsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CaptureZonesTableReferences(
                                db,
                                table,
                                p0,
                              ).captureParcelsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.zoneId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CaptureZonesTableProcessedTableManager =
    ProcessedTableManager<
      _$CaptureAssignmentDatabase,
      $CaptureZonesTable,
      CaptureZone,
      $$CaptureZonesTableFilterComposer,
      $$CaptureZonesTableOrderingComposer,
      $$CaptureZonesTableAnnotationComposer,
      $$CaptureZonesTableCreateCompanionBuilder,
      $$CaptureZonesTableUpdateCompanionBuilder,
      (CaptureZone, $$CaptureZonesTableReferences),
      CaptureZone,
      PrefetchHooks Function({
        bool captureZonePlacesRefs,
        bool captureParcelsRefs,
      })
    >;
typedef $$CaptureZonePlacesTableCreateCompanionBuilder =
    CaptureZonePlacesCompanion Function({
      required String placeKey,
      required String zoneId,
      required String countryCode,
      required String postalCode,
      required String placeId,
      Value<int> rowid,
    });
typedef $$CaptureZonePlacesTableUpdateCompanionBuilder =
    CaptureZonePlacesCompanion Function({
      Value<String> placeKey,
      Value<String> zoneId,
      Value<String> countryCode,
      Value<String> postalCode,
      Value<String> placeId,
      Value<int> rowid,
    });

final class $$CaptureZonePlacesTableReferences
    extends
        BaseReferences<
          _$CaptureAssignmentDatabase,
          $CaptureZonePlacesTable,
          CaptureZonePlace
        > {
  $$CaptureZonePlacesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CaptureZonesTable _zoneIdTable(_$CaptureAssignmentDatabase db) => db
      .captureZones
      .createAlias('capture_zone_places__zone_id__capture_zones__id');

  $$CaptureZonesTableProcessedTableManager get zoneId {
    final $_column = $_itemColumn<String>('zone_id')!;

    final manager = $$CaptureZonesTableTableManager(
      $_db,
      $_db.captureZones,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_zoneIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CaptureZonePlacesTableFilterComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureZonePlacesTable> {
  $$CaptureZonePlacesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get placeKey => $composableBuilder(
    column: $table.placeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get countryCode => $composableBuilder(
    column: $table.countryCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get postalCode => $composableBuilder(
    column: $table.postalCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get placeId => $composableBuilder(
    column: $table.placeId,
    builder: (column) => ColumnFilters(column),
  );

  $$CaptureZonesTableFilterComposer get zoneId {
    final $$CaptureZonesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.zoneId,
      referencedTable: $db.captureZones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonesTableFilterComposer(
            $db: $db,
            $table: $db.captureZones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CaptureZonePlacesTableOrderingComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureZonePlacesTable> {
  $$CaptureZonePlacesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get placeKey => $composableBuilder(
    column: $table.placeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get countryCode => $composableBuilder(
    column: $table.countryCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get postalCode => $composableBuilder(
    column: $table.postalCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get placeId => $composableBuilder(
    column: $table.placeId,
    builder: (column) => ColumnOrderings(column),
  );

  $$CaptureZonesTableOrderingComposer get zoneId {
    final $$CaptureZonesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.zoneId,
      referencedTable: $db.captureZones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonesTableOrderingComposer(
            $db: $db,
            $table: $db.captureZones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CaptureZonePlacesTableAnnotationComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureZonePlacesTable> {
  $$CaptureZonePlacesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get placeKey =>
      $composableBuilder(column: $table.placeKey, builder: (column) => column);

  GeneratedColumn<String> get countryCode => $composableBuilder(
    column: $table.countryCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get postalCode => $composableBuilder(
    column: $table.postalCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get placeId =>
      $composableBuilder(column: $table.placeId, builder: (column) => column);

  $$CaptureZonesTableAnnotationComposer get zoneId {
    final $$CaptureZonesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.zoneId,
      referencedTable: $db.captureZones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonesTableAnnotationComposer(
            $db: $db,
            $table: $db.captureZones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CaptureZonePlacesTableTableManager
    extends
        RootTableManager<
          _$CaptureAssignmentDatabase,
          $CaptureZonePlacesTable,
          CaptureZonePlace,
          $$CaptureZonePlacesTableFilterComposer,
          $$CaptureZonePlacesTableOrderingComposer,
          $$CaptureZonePlacesTableAnnotationComposer,
          $$CaptureZonePlacesTableCreateCompanionBuilder,
          $$CaptureZonePlacesTableUpdateCompanionBuilder,
          (CaptureZonePlace, $$CaptureZonePlacesTableReferences),
          CaptureZonePlace,
          PrefetchHooks Function({bool zoneId})
        > {
  $$CaptureZonePlacesTableTableManager(
    _$CaptureAssignmentDatabase db,
    $CaptureZonePlacesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CaptureZonePlacesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CaptureZonePlacesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CaptureZonePlacesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> placeKey = const Value.absent(),
                Value<String> zoneId = const Value.absent(),
                Value<String> countryCode = const Value.absent(),
                Value<String> postalCode = const Value.absent(),
                Value<String> placeId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CaptureZonePlacesCompanion(
                placeKey: placeKey,
                zoneId: zoneId,
                countryCode: countryCode,
                postalCode: postalCode,
                placeId: placeId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String placeKey,
                required String zoneId,
                required String countryCode,
                required String postalCode,
                required String placeId,
                Value<int> rowid = const Value.absent(),
              }) => CaptureZonePlacesCompanion.insert(
                placeKey: placeKey,
                zoneId: zoneId,
                countryCode: countryCode,
                postalCode: postalCode,
                placeId: placeId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CaptureZonePlacesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({zoneId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (zoneId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.zoneId,
                        referencedTable: $$CaptureZonePlacesTableReferences
                            ._zoneIdTable(db),
                        referencedColumn: $$CaptureZonePlacesTableReferences
                            ._zoneIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$CaptureZonePlacesTableProcessedTableManager =
    ProcessedTableManager<
      _$CaptureAssignmentDatabase,
      $CaptureZonePlacesTable,
      CaptureZonePlace,
      $$CaptureZonePlacesTableFilterComposer,
      $$CaptureZonePlacesTableOrderingComposer,
      $$CaptureZonePlacesTableAnnotationComposer,
      $$CaptureZonePlacesTableCreateCompanionBuilder,
      $$CaptureZonePlacesTableUpdateCompanionBuilder,
      (CaptureZonePlace, $$CaptureZonePlacesTableReferences),
      CaptureZonePlace,
      PrefetchHooks Function({bool zoneId})
    >;
typedef $$CaptureLoadsTableCreateCompanionBuilder =
    CaptureLoadsCompanion Function({
      required String id,
      required bool active,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$CaptureLoadsTableUpdateCompanionBuilder =
    CaptureLoadsCompanion Function({
      Value<String> id,
      Value<bool> active,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

final class $$CaptureLoadsTableReferences
    extends
        BaseReferences<
          _$CaptureAssignmentDatabase,
          $CaptureLoadsTable,
          CaptureLoad
        > {
  $$CaptureLoadsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CaptureParcelsTable, List<CaptureParcel>>
  _captureParcelsRefsTable(_$CaptureAssignmentDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.captureParcels,
        aliasName: 'capture_loads__id__capture_parcels__load_id',
      );

  $$CaptureParcelsTableProcessedTableManager get captureParcelsRefs {
    final manager = $$CaptureParcelsTableTableManager(
      $_db,
      $_db.captureParcels,
    ).filter((f) => f.loadId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_captureParcelsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CaptureLoadsTableFilterComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureLoadsTable> {
  $$CaptureLoadsTableFilterComposer({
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

  ColumnFilters<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> captureParcelsRefs(
    Expression<bool> Function($$CaptureParcelsTableFilterComposer f) f,
  ) {
    final $$CaptureParcelsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.captureParcels,
      getReferencedColumn: (t) => t.loadId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureParcelsTableFilterComposer(
            $db: $db,
            $table: $db.captureParcels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CaptureLoadsTableOrderingComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureLoadsTable> {
  $$CaptureLoadsTableOrderingComposer({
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

  ColumnOrderings<bool> get active => $composableBuilder(
    column: $table.active,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CaptureLoadsTableAnnotationComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureLoadsTable> {
  $$CaptureLoadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get active =>
      $composableBuilder(column: $table.active, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> captureParcelsRefs<T extends Object>(
    Expression<T> Function($$CaptureParcelsTableAnnotationComposer a) f,
  ) {
    final $$CaptureParcelsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.captureParcels,
      getReferencedColumn: (t) => t.loadId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureParcelsTableAnnotationComposer(
            $db: $db,
            $table: $db.captureParcels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CaptureLoadsTableTableManager
    extends
        RootTableManager<
          _$CaptureAssignmentDatabase,
          $CaptureLoadsTable,
          CaptureLoad,
          $$CaptureLoadsTableFilterComposer,
          $$CaptureLoadsTableOrderingComposer,
          $$CaptureLoadsTableAnnotationComposer,
          $$CaptureLoadsTableCreateCompanionBuilder,
          $$CaptureLoadsTableUpdateCompanionBuilder,
          (CaptureLoad, $$CaptureLoadsTableReferences),
          CaptureLoad,
          PrefetchHooks Function({bool captureParcelsRefs})
        > {
  $$CaptureLoadsTableTableManager(
    _$CaptureAssignmentDatabase db,
    $CaptureLoadsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CaptureLoadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CaptureLoadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CaptureLoadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<bool> active = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CaptureLoadsCompanion(
                id: id,
                active: active,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required bool active,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => CaptureLoadsCompanion.insert(
                id: id,
                active: active,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CaptureLoadsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({captureParcelsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (captureParcelsRefs) db.captureParcels,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (captureParcelsRefs)
                    await $_getPrefetchedData<
                      CaptureLoad,
                      $CaptureLoadsTable,
                      CaptureParcel
                    >(
                      currentTable: table,
                      referencedTable: $$CaptureLoadsTableReferences
                          ._captureParcelsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CaptureLoadsTableReferences(
                            db,
                            table,
                            p0,
                          ).captureParcelsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.loadId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CaptureLoadsTableProcessedTableManager =
    ProcessedTableManager<
      _$CaptureAssignmentDatabase,
      $CaptureLoadsTable,
      CaptureLoad,
      $$CaptureLoadsTableFilterComposer,
      $$CaptureLoadsTableOrderingComposer,
      $$CaptureLoadsTableAnnotationComposer,
      $$CaptureLoadsTableCreateCompanionBuilder,
      $$CaptureLoadsTableUpdateCompanionBuilder,
      (CaptureLoad, $$CaptureLoadsTableReferences),
      CaptureLoad,
      PrefetchHooks Function({bool captureParcelsRefs})
    >;
typedef $$CaptureParcelsTableCreateCompanionBuilder =
    CaptureParcelsCompanion Function({
      required String id,
      required String loadId,
      required String zoneId,
      required String zoneName,
      required String recipient,
      required String street,
      required String countryCode,
      required String postalCode,
      required String placeId,
      required String locality,
      Value<String?> province,
      required String visibleBrandId,
      required String visibleBrandName,
      required String addressFingerprint,
      required DateTime capturedAt,
      Value<int> rowid,
    });
typedef $$CaptureParcelsTableUpdateCompanionBuilder =
    CaptureParcelsCompanion Function({
      Value<String> id,
      Value<String> loadId,
      Value<String> zoneId,
      Value<String> zoneName,
      Value<String> recipient,
      Value<String> street,
      Value<String> countryCode,
      Value<String> postalCode,
      Value<String> placeId,
      Value<String> locality,
      Value<String?> province,
      Value<String> visibleBrandId,
      Value<String> visibleBrandName,
      Value<String> addressFingerprint,
      Value<DateTime> capturedAt,
      Value<int> rowid,
    });

final class $$CaptureParcelsTableReferences
    extends
        BaseReferences<
          _$CaptureAssignmentDatabase,
          $CaptureParcelsTable,
          CaptureParcel
        > {
  $$CaptureParcelsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CaptureLoadsTable _loadIdTable(_$CaptureAssignmentDatabase db) => db
      .captureLoads
      .createAlias('capture_parcels__load_id__capture_loads__id');

  $$CaptureLoadsTableProcessedTableManager get loadId {
    final $_column = $_itemColumn<String>('load_id')!;

    final manager = $$CaptureLoadsTableTableManager(
      $_db,
      $_db.captureLoads,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_loadIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CaptureZonesTable _zoneIdTable(_$CaptureAssignmentDatabase db) => db
      .captureZones
      .createAlias('capture_parcels__zone_id__capture_zones__id');

  $$CaptureZonesTableProcessedTableManager get zoneId {
    final $_column = $_itemColumn<String>('zone_id')!;

    final manager = $$CaptureZonesTableTableManager(
      $_db,
      $_db.captureZones,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_zoneIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CaptureParcelsTableFilterComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureParcelsTable> {
  $$CaptureParcelsTableFilterComposer({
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

  ColumnFilters<String> get zoneName => $composableBuilder(
    column: $table.zoneName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recipient => $composableBuilder(
    column: $table.recipient,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get street => $composableBuilder(
    column: $table.street,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get countryCode => $composableBuilder(
    column: $table.countryCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get postalCode => $composableBuilder(
    column: $table.postalCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get placeId => $composableBuilder(
    column: $table.placeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get locality => $composableBuilder(
    column: $table.locality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get province => $composableBuilder(
    column: $table.province,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get visibleBrandId => $composableBuilder(
    column: $table.visibleBrandId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get visibleBrandName => $composableBuilder(
    column: $table.visibleBrandName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get addressFingerprint => $composableBuilder(
    column: $table.addressFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$CaptureLoadsTableFilterComposer get loadId {
    final $$CaptureLoadsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.loadId,
      referencedTable: $db.captureLoads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureLoadsTableFilterComposer(
            $db: $db,
            $table: $db.captureLoads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CaptureZonesTableFilterComposer get zoneId {
    final $$CaptureZonesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.zoneId,
      referencedTable: $db.captureZones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonesTableFilterComposer(
            $db: $db,
            $table: $db.captureZones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CaptureParcelsTableOrderingComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureParcelsTable> {
  $$CaptureParcelsTableOrderingComposer({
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

  ColumnOrderings<String> get zoneName => $composableBuilder(
    column: $table.zoneName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recipient => $composableBuilder(
    column: $table.recipient,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get street => $composableBuilder(
    column: $table.street,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get countryCode => $composableBuilder(
    column: $table.countryCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get postalCode => $composableBuilder(
    column: $table.postalCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get placeId => $composableBuilder(
    column: $table.placeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get locality => $composableBuilder(
    column: $table.locality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get province => $composableBuilder(
    column: $table.province,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get visibleBrandId => $composableBuilder(
    column: $table.visibleBrandId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get visibleBrandName => $composableBuilder(
    column: $table.visibleBrandName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get addressFingerprint => $composableBuilder(
    column: $table.addressFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$CaptureLoadsTableOrderingComposer get loadId {
    final $$CaptureLoadsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.loadId,
      referencedTable: $db.captureLoads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureLoadsTableOrderingComposer(
            $db: $db,
            $table: $db.captureLoads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CaptureZonesTableOrderingComposer get zoneId {
    final $$CaptureZonesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.zoneId,
      referencedTable: $db.captureZones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonesTableOrderingComposer(
            $db: $db,
            $table: $db.captureZones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CaptureParcelsTableAnnotationComposer
    extends Composer<_$CaptureAssignmentDatabase, $CaptureParcelsTable> {
  $$CaptureParcelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get zoneName =>
      $composableBuilder(column: $table.zoneName, builder: (column) => column);

  GeneratedColumn<String> get recipient =>
      $composableBuilder(column: $table.recipient, builder: (column) => column);

  GeneratedColumn<String> get street =>
      $composableBuilder(column: $table.street, builder: (column) => column);

  GeneratedColumn<String> get countryCode => $composableBuilder(
    column: $table.countryCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get postalCode => $composableBuilder(
    column: $table.postalCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get placeId =>
      $composableBuilder(column: $table.placeId, builder: (column) => column);

  GeneratedColumn<String> get locality =>
      $composableBuilder(column: $table.locality, builder: (column) => column);

  GeneratedColumn<String> get province =>
      $composableBuilder(column: $table.province, builder: (column) => column);

  GeneratedColumn<String> get visibleBrandId => $composableBuilder(
    column: $table.visibleBrandId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get visibleBrandName => $composableBuilder(
    column: $table.visibleBrandName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get addressFingerprint => $composableBuilder(
    column: $table.addressFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  $$CaptureLoadsTableAnnotationComposer get loadId {
    final $$CaptureLoadsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.loadId,
      referencedTable: $db.captureLoads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureLoadsTableAnnotationComposer(
            $db: $db,
            $table: $db.captureLoads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CaptureZonesTableAnnotationComposer get zoneId {
    final $$CaptureZonesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.zoneId,
      referencedTable: $db.captureZones,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CaptureZonesTableAnnotationComposer(
            $db: $db,
            $table: $db.captureZones,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CaptureParcelsTableTableManager
    extends
        RootTableManager<
          _$CaptureAssignmentDatabase,
          $CaptureParcelsTable,
          CaptureParcel,
          $$CaptureParcelsTableFilterComposer,
          $$CaptureParcelsTableOrderingComposer,
          $$CaptureParcelsTableAnnotationComposer,
          $$CaptureParcelsTableCreateCompanionBuilder,
          $$CaptureParcelsTableUpdateCompanionBuilder,
          (CaptureParcel, $$CaptureParcelsTableReferences),
          CaptureParcel,
          PrefetchHooks Function({bool loadId, bool zoneId})
        > {
  $$CaptureParcelsTableTableManager(
    _$CaptureAssignmentDatabase db,
    $CaptureParcelsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CaptureParcelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CaptureParcelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CaptureParcelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> loadId = const Value.absent(),
                Value<String> zoneId = const Value.absent(),
                Value<String> zoneName = const Value.absent(),
                Value<String> recipient = const Value.absent(),
                Value<String> street = const Value.absent(),
                Value<String> countryCode = const Value.absent(),
                Value<String> postalCode = const Value.absent(),
                Value<String> placeId = const Value.absent(),
                Value<String> locality = const Value.absent(),
                Value<String?> province = const Value.absent(),
                Value<String> visibleBrandId = const Value.absent(),
                Value<String> visibleBrandName = const Value.absent(),
                Value<String> addressFingerprint = const Value.absent(),
                Value<DateTime> capturedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CaptureParcelsCompanion(
                id: id,
                loadId: loadId,
                zoneId: zoneId,
                zoneName: zoneName,
                recipient: recipient,
                street: street,
                countryCode: countryCode,
                postalCode: postalCode,
                placeId: placeId,
                locality: locality,
                province: province,
                visibleBrandId: visibleBrandId,
                visibleBrandName: visibleBrandName,
                addressFingerprint: addressFingerprint,
                capturedAt: capturedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String loadId,
                required String zoneId,
                required String zoneName,
                required String recipient,
                required String street,
                required String countryCode,
                required String postalCode,
                required String placeId,
                required String locality,
                Value<String?> province = const Value.absent(),
                required String visibleBrandId,
                required String visibleBrandName,
                required String addressFingerprint,
                required DateTime capturedAt,
                Value<int> rowid = const Value.absent(),
              }) => CaptureParcelsCompanion.insert(
                id: id,
                loadId: loadId,
                zoneId: zoneId,
                zoneName: zoneName,
                recipient: recipient,
                street: street,
                countryCode: countryCode,
                postalCode: postalCode,
                placeId: placeId,
                locality: locality,
                province: province,
                visibleBrandId: visibleBrandId,
                visibleBrandName: visibleBrandName,
                addressFingerprint: addressFingerprint,
                capturedAt: capturedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CaptureParcelsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({loadId = false, zoneId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (loadId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.loadId,
                        referencedTable: $$CaptureParcelsTableReferences
                            ._loadIdTable(db),
                        referencedColumn: $$CaptureParcelsTableReferences
                            ._loadIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (zoneId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.zoneId,
                        referencedTable: $$CaptureParcelsTableReferences
                            ._zoneIdTable(db),
                        referencedColumn: $$CaptureParcelsTableReferences
                            ._zoneIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$CaptureParcelsTableProcessedTableManager =
    ProcessedTableManager<
      _$CaptureAssignmentDatabase,
      $CaptureParcelsTable,
      CaptureParcel,
      $$CaptureParcelsTableFilterComposer,
      $$CaptureParcelsTableOrderingComposer,
      $$CaptureParcelsTableAnnotationComposer,
      $$CaptureParcelsTableCreateCompanionBuilder,
      $$CaptureParcelsTableUpdateCompanionBuilder,
      (CaptureParcel, $$CaptureParcelsTableReferences),
      CaptureParcel,
      PrefetchHooks Function({bool loadId, bool zoneId})
    >;

class $CaptureAssignmentDatabaseManager {
  final _$CaptureAssignmentDatabase _db;
  $CaptureAssignmentDatabaseManager(this._db);
  $$CaptureZonesTableTableManager get captureZones =>
      $$CaptureZonesTableTableManager(_db, _db.captureZones);
  $$CaptureZonePlacesTableTableManager get captureZonePlaces =>
      $$CaptureZonePlacesTableTableManager(_db, _db.captureZonePlaces);
  $$CaptureLoadsTableTableManager get captureLoads =>
      $$CaptureLoadsTableTableManager(_db, _db.captureLoads);
  $$CaptureParcelsTableTableManager get captureParcels =>
      $$CaptureParcelsTableTableManager(_db, _db.captureParcels);
}
