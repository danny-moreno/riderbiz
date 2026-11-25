// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'postal_configuration_database.dart';

// ignore_for_file: type=lint
class $PostalReferenceVersionsTable extends PostalReferenceVersions
    with TableInfo<$PostalReferenceVersionsTable, PostalReferenceVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PostalReferenceVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metadataJsonMeta = const VerificationMeta(
    'metadataJson',
  );
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
    'metadata_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordCountMeta = const VerificationMeta(
    'recordCount',
  );
  @override
  late final GeneratedColumn<int> recordCount = GeneratedColumn<int>(
    'record_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [version, metadataJson, recordCount];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'postal_reference_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<PostalReferenceVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
        _metadataJsonMeta,
        metadataJson.isAcceptableOrUnknown(
          data['metadata_json']!,
          _metadataJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_metadataJsonMeta);
    }
    if (data.containsKey('record_count')) {
      context.handle(
        _recordCountMeta,
        recordCount.isAcceptableOrUnknown(
          data['record_count']!,
          _recordCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordCountMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {version};
  @override
  PostalReferenceVersion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PostalReferenceVersion(
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      )!,
      metadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_json'],
      )!,
      recordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}record_count'],
      )!,
    );
  }

  @override
  $PostalReferenceVersionsTable createAlias(String alias) {
    return $PostalReferenceVersionsTable(attachedDatabase, alias);
  }
}

class PostalReferenceVersion extends DataClass
    implements Insertable<PostalReferenceVersion> {
  final String version;
  final String metadataJson;
  final int recordCount;
  const PostalReferenceVersion({
    required this.version,
    required this.metadataJson,
    required this.recordCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['version'] = Variable<String>(version);
    map['metadata_json'] = Variable<String>(metadataJson);
    map['record_count'] = Variable<int>(recordCount);
    return map;
  }

  PostalReferenceVersionsCompanion toCompanion(bool nullToAbsent) {
    return PostalReferenceVersionsCompanion(
      version: Value(version),
      metadataJson: Value(metadataJson),
      recordCount: Value(recordCount),
    );
  }

  factory PostalReferenceVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PostalReferenceVersion(
      version: serializer.fromJson<String>(json['version']),
      metadataJson: serializer.fromJson<String>(json['metadataJson']),
      recordCount: serializer.fromJson<int>(json['recordCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'version': serializer.toJson<String>(version),
      'metadataJson': serializer.toJson<String>(metadataJson),
      'recordCount': serializer.toJson<int>(recordCount),
    };
  }

  PostalReferenceVersion copyWith({
    String? version,
    String? metadataJson,
    int? recordCount,
  }) => PostalReferenceVersion(
    version: version ?? this.version,
    metadataJson: metadataJson ?? this.metadataJson,
    recordCount: recordCount ?? this.recordCount,
  );
  PostalReferenceVersion copyWithCompanion(
    PostalReferenceVersionsCompanion data,
  ) {
    return PostalReferenceVersion(
      version: data.version.present ? data.version.value : this.version,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      recordCount: data.recordCount.present
          ? data.recordCount.value
          : this.recordCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PostalReferenceVersion(')
          ..write('version: $version, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('recordCount: $recordCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(version, metadataJson, recordCount);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PostalReferenceVersion &&
          other.version == this.version &&
          other.metadataJson == this.metadataJson &&
          other.recordCount == this.recordCount);
}

class PostalReferenceVersionsCompanion
    extends UpdateCompanion<PostalReferenceVersion> {
  final Value<String> version;
  final Value<String> metadataJson;
  final Value<int> recordCount;
  final Value<int> rowid;
  const PostalReferenceVersionsCompanion({
    this.version = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.recordCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PostalReferenceVersionsCompanion.insert({
    required String version,
    required String metadataJson,
    required int recordCount,
    this.rowid = const Value.absent(),
  }) : version = Value(version),
       metadataJson = Value(metadataJson),
       recordCount = Value(recordCount);
  static Insertable<PostalReferenceVersion> custom({
    Expression<String>? version,
    Expression<String>? metadataJson,
    Expression<int>? recordCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (version != null) 'version': version,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (recordCount != null) 'record_count': recordCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PostalReferenceVersionsCompanion copyWith({
    Value<String>? version,
    Value<String>? metadataJson,
    Value<int>? recordCount,
    Value<int>? rowid,
  }) {
    return PostalReferenceVersionsCompanion(
      version: version ?? this.version,
      metadataJson: metadataJson ?? this.metadataJson,
      recordCount: recordCount ?? this.recordCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (recordCount.present) {
      map['record_count'] = Variable<int>(recordCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PostalReferenceVersionsCompanion(')
          ..write('version: $version, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('recordCount: $recordCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PostalLocalityRowsTable extends PostalLocalityRows
    with TableInfo<$PostalLocalityRowsTable, PostalLocalityRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PostalLocalityRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES postal_reference_versions (version)',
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
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK(length(postal_code)=5 AND postal_code NOT GLOB \'*[^0-9]*\')',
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
  static const VerificationMeta _placeJsonMeta = const VerificationMeta(
    'placeJson',
  );
  @override
  late final GeneratedColumn<String> placeJson = GeneratedColumn<String>(
    'place_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    version,
    countryCode,
    postalCode,
    placeId,
    placeJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'postal_locality_rows';
  @override
  VerificationContext validateIntegrity(
    Insertable<PostalLocalityRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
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
    if (data.containsKey('place_json')) {
      context.handle(
        _placeJsonMeta,
        placeJson.isAcceptableOrUnknown(data['place_json']!, _placeJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_placeJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    version,
    countryCode,
    postalCode,
    placeId,
  };
  @override
  PostalLocalityRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PostalLocalityRow(
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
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
      placeJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}place_json'],
      )!,
    );
  }

  @override
  $PostalLocalityRowsTable createAlias(String alias) {
    return $PostalLocalityRowsTable(attachedDatabase, alias);
  }
}

class PostalLocalityRow extends DataClass
    implements Insertable<PostalLocalityRow> {
  final String version;
  final String countryCode;
  final String postalCode;
  final String placeId;
  final String placeJson;
  const PostalLocalityRow({
    required this.version,
    required this.countryCode,
    required this.postalCode,
    required this.placeId,
    required this.placeJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['version'] = Variable<String>(version);
    map['country_code'] = Variable<String>(countryCode);
    map['postal_code'] = Variable<String>(postalCode);
    map['place_id'] = Variable<String>(placeId);
    map['place_json'] = Variable<String>(placeJson);
    return map;
  }

  PostalLocalityRowsCompanion toCompanion(bool nullToAbsent) {
    return PostalLocalityRowsCompanion(
      version: Value(version),
      countryCode: Value(countryCode),
      postalCode: Value(postalCode),
      placeId: Value(placeId),
      placeJson: Value(placeJson),
    );
  }

  factory PostalLocalityRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PostalLocalityRow(
      version: serializer.fromJson<String>(json['version']),
      countryCode: serializer.fromJson<String>(json['countryCode']),
      postalCode: serializer.fromJson<String>(json['postalCode']),
      placeId: serializer.fromJson<String>(json['placeId']),
      placeJson: serializer.fromJson<String>(json['placeJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'version': serializer.toJson<String>(version),
      'countryCode': serializer.toJson<String>(countryCode),
      'postalCode': serializer.toJson<String>(postalCode),
      'placeId': serializer.toJson<String>(placeId),
      'placeJson': serializer.toJson<String>(placeJson),
    };
  }

  PostalLocalityRow copyWith({
    String? version,
    String? countryCode,
    String? postalCode,
    String? placeId,
    String? placeJson,
  }) => PostalLocalityRow(
    version: version ?? this.version,
    countryCode: countryCode ?? this.countryCode,
    postalCode: postalCode ?? this.postalCode,
    placeId: placeId ?? this.placeId,
    placeJson: placeJson ?? this.placeJson,
  );
  PostalLocalityRow copyWithCompanion(PostalLocalityRowsCompanion data) {
    return PostalLocalityRow(
      version: data.version.present ? data.version.value : this.version,
      countryCode: data.countryCode.present
          ? data.countryCode.value
          : this.countryCode,
      postalCode: data.postalCode.present
          ? data.postalCode.value
          : this.postalCode,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      placeJson: data.placeJson.present ? data.placeJson.value : this.placeJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PostalLocalityRow(')
          ..write('version: $version, ')
          ..write('countryCode: $countryCode, ')
          ..write('postalCode: $postalCode, ')
          ..write('placeId: $placeId, ')
          ..write('placeJson: $placeJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(version, countryCode, postalCode, placeId, placeJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PostalLocalityRow &&
          other.version == this.version &&
          other.countryCode == this.countryCode &&
          other.postalCode == this.postalCode &&
          other.placeId == this.placeId &&
          other.placeJson == this.placeJson);
}

class PostalLocalityRowsCompanion extends UpdateCompanion<PostalLocalityRow> {
  final Value<String> version;
  final Value<String> countryCode;
  final Value<String> postalCode;
  final Value<String> placeId;
  final Value<String> placeJson;
  final Value<int> rowid;
  const PostalLocalityRowsCompanion({
    this.version = const Value.absent(),
    this.countryCode = const Value.absent(),
    this.postalCode = const Value.absent(),
    this.placeId = const Value.absent(),
    this.placeJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PostalLocalityRowsCompanion.insert({
    required String version,
    required String countryCode,
    required String postalCode,
    required String placeId,
    required String placeJson,
    this.rowid = const Value.absent(),
  }) : version = Value(version),
       countryCode = Value(countryCode),
       postalCode = Value(postalCode),
       placeId = Value(placeId),
       placeJson = Value(placeJson);
  static Insertable<PostalLocalityRow> custom({
    Expression<String>? version,
    Expression<String>? countryCode,
    Expression<String>? postalCode,
    Expression<String>? placeId,
    Expression<String>? placeJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (version != null) 'version': version,
      if (countryCode != null) 'country_code': countryCode,
      if (postalCode != null) 'postal_code': postalCode,
      if (placeId != null) 'place_id': placeId,
      if (placeJson != null) 'place_json': placeJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PostalLocalityRowsCompanion copyWith({
    Value<String>? version,
    Value<String>? countryCode,
    Value<String>? postalCode,
    Value<String>? placeId,
    Value<String>? placeJson,
    Value<int>? rowid,
  }) {
    return PostalLocalityRowsCompanion(
      version: version ?? this.version,
      countryCode: countryCode ?? this.countryCode,
      postalCode: postalCode ?? this.postalCode,
      placeId: placeId ?? this.placeId,
      placeJson: placeJson ?? this.placeJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (version.present) {
      map['version'] = Variable<String>(version.value);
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
    if (placeJson.present) {
      map['place_json'] = Variable<String>(placeJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PostalLocalityRowsCompanion(')
          ..write('version: $version, ')
          ..write('countryCode: $countryCode, ')
          ..write('postalCode: $postalCode, ')
          ..write('placeId: $placeId, ')
          ..write('placeJson: $placeJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PostalAreaProfilesTable extends PostalAreaProfiles
    with TableInfo<$PostalAreaProfilesTable, PostalAreaProfile> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PostalAreaProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<String> profileId = GeneratedColumn<String>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES postal_reference_versions (version)',
    ),
  );
  static const VerificationMeta _contextJsonMeta = const VerificationMeta(
    'contextJson',
  );
  @override
  late final GeneratedColumn<String> contextJson = GeneratedColumn<String>(
    'context_json',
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
  List<GeneratedColumn> get $columns => [
    profileId,
    version,
    contextJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'postal_area_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<PostalAreaProfile> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('context_json')) {
      context.handle(
        _contextJsonMeta,
        contextJson.isAcceptableOrUnknown(
          data['context_json']!,
          _contextJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contextJsonMeta);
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
  Set<GeneratedColumn> get $primaryKey => {profileId};
  @override
  PostalAreaProfile map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PostalAreaProfile(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      )!,
      contextJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}context_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PostalAreaProfilesTable createAlias(String alias) {
    return $PostalAreaProfilesTable(attachedDatabase, alias);
  }
}

class PostalAreaProfile extends DataClass
    implements Insertable<PostalAreaProfile> {
  final String profileId;
  final String version;
  final String contextJson;
  final DateTime updatedAt;
  const PostalAreaProfile({
    required this.profileId,
    required this.version,
    required this.contextJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<String>(profileId);
    map['version'] = Variable<String>(version);
    map['context_json'] = Variable<String>(contextJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PostalAreaProfilesCompanion toCompanion(bool nullToAbsent) {
    return PostalAreaProfilesCompanion(
      profileId: Value(profileId),
      version: Value(version),
      contextJson: Value(contextJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory PostalAreaProfile.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PostalAreaProfile(
      profileId: serializer.fromJson<String>(json['profileId']),
      version: serializer.fromJson<String>(json['version']),
      contextJson: serializer.fromJson<String>(json['contextJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<String>(profileId),
      'version': serializer.toJson<String>(version),
      'contextJson': serializer.toJson<String>(contextJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PostalAreaProfile copyWith({
    String? profileId,
    String? version,
    String? contextJson,
    DateTime? updatedAt,
  }) => PostalAreaProfile(
    profileId: profileId ?? this.profileId,
    version: version ?? this.version,
    contextJson: contextJson ?? this.contextJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PostalAreaProfile copyWithCompanion(PostalAreaProfilesCompanion data) {
    return PostalAreaProfile(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      version: data.version.present ? data.version.value : this.version,
      contextJson: data.contextJson.present
          ? data.contextJson.value
          : this.contextJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PostalAreaProfile(')
          ..write('profileId: $profileId, ')
          ..write('version: $version, ')
          ..write('contextJson: $contextJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(profileId, version, contextJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PostalAreaProfile &&
          other.profileId == this.profileId &&
          other.version == this.version &&
          other.contextJson == this.contextJson &&
          other.updatedAt == this.updatedAt);
}

class PostalAreaProfilesCompanion extends UpdateCompanion<PostalAreaProfile> {
  final Value<String> profileId;
  final Value<String> version;
  final Value<String> contextJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PostalAreaProfilesCompanion({
    this.profileId = const Value.absent(),
    this.version = const Value.absent(),
    this.contextJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PostalAreaProfilesCompanion.insert({
    required String profileId,
    required String version,
    required String contextJson,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       version = Value(version),
       contextJson = Value(contextJson),
       updatedAt = Value(updatedAt);
  static Insertable<PostalAreaProfile> custom({
    Expression<String>? profileId,
    Expression<String>? version,
    Expression<String>? contextJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (version != null) 'version': version,
      if (contextJson != null) 'context_json': contextJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PostalAreaProfilesCompanion copyWith({
    Value<String>? profileId,
    Value<String>? version,
    Value<String>? contextJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PostalAreaProfilesCompanion(
      profileId: profileId ?? this.profileId,
      version: version ?? this.version,
      contextJson: contextJson ?? this.contextJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<String>(profileId.value);
    }
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (contextJson.present) {
      map['context_json'] = Variable<String>(contextJson.value);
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
    return (StringBuffer('PostalAreaProfilesCompanion(')
          ..write('profileId: $profileId, ')
          ..write('version: $version, ')
          ..write('contextJson: $contextJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$PostalConfigurationDatabase extends GeneratedDatabase {
  _$PostalConfigurationDatabase(QueryExecutor e) : super(e);
  $PostalConfigurationDatabaseManager get managers =>
      $PostalConfigurationDatabaseManager(this);
  late final $PostalReferenceVersionsTable postalReferenceVersions =
      $PostalReferenceVersionsTable(this);
  late final $PostalLocalityRowsTable postalLocalityRows =
      $PostalLocalityRowsTable(this);
  late final $PostalAreaProfilesTable postalAreaProfiles =
      $PostalAreaProfilesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    postalReferenceVersions,
    postalLocalityRows,
    postalAreaProfiles,
  ];
}

typedef $$PostalReferenceVersionsTableCreateCompanionBuilder =
    PostalReferenceVersionsCompanion Function({
      required String version,
      required String metadataJson,
      required int recordCount,
      Value<int> rowid,
    });
typedef $$PostalReferenceVersionsTableUpdateCompanionBuilder =
    PostalReferenceVersionsCompanion Function({
      Value<String> version,
      Value<String> metadataJson,
      Value<int> recordCount,
      Value<int> rowid,
    });

final class $$PostalReferenceVersionsTableReferences
    extends
        BaseReferences<
          _$PostalConfigurationDatabase,
          $PostalReferenceVersionsTable,
          PostalReferenceVersion
        > {
  $$PostalReferenceVersionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$PostalLocalityRowsTable, List<PostalLocalityRow>>
  _postalLocalityRowsRefsTable(_$PostalConfigurationDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.postalLocalityRows,
        aliasName:
            'postal_reference_versions__version__postal_locality_rows__version',
      );

  $$PostalLocalityRowsTableProcessedTableManager get postalLocalityRowsRefs {
    final manager =
        $$PostalLocalityRowsTableTableManager(
          $_db,
          $_db.postalLocalityRows,
        ).filter(
          (f) => f.version.version.sqlEquals($_itemColumn<String>('version')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _postalLocalityRowsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PostalAreaProfilesTable, List<PostalAreaProfile>>
  _postalAreaProfilesRefsTable(_$PostalConfigurationDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.postalAreaProfiles,
        aliasName:
            'postal_reference_versions__version__postal_area_profiles__version',
      );

  $$PostalAreaProfilesTableProcessedTableManager get postalAreaProfilesRefs {
    final manager =
        $$PostalAreaProfilesTableTableManager(
          $_db,
          $_db.postalAreaProfiles,
        ).filter(
          (f) => f.version.version.sqlEquals($_itemColumn<String>('version')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _postalAreaProfilesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PostalReferenceVersionsTableFilterComposer
    extends
        Composer<_$PostalConfigurationDatabase, $PostalReferenceVersionsTable> {
  $$PostalReferenceVersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recordCount => $composableBuilder(
    column: $table.recordCount,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> postalLocalityRowsRefs(
    Expression<bool> Function($$PostalLocalityRowsTableFilterComposer f) f,
  ) {
    final $$PostalLocalityRowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.version,
      referencedTable: $db.postalLocalityRows,
      getReferencedColumn: (t) => t.version,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PostalLocalityRowsTableFilterComposer(
            $db: $db,
            $table: $db.postalLocalityRows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> postalAreaProfilesRefs(
    Expression<bool> Function($$PostalAreaProfilesTableFilterComposer f) f,
  ) {
    final $$PostalAreaProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.version,
      referencedTable: $db.postalAreaProfiles,
      getReferencedColumn: (t) => t.version,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PostalAreaProfilesTableFilterComposer(
            $db: $db,
            $table: $db.postalAreaProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PostalReferenceVersionsTableOrderingComposer
    extends
        Composer<_$PostalConfigurationDatabase, $PostalReferenceVersionsTable> {
  $$PostalReferenceVersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recordCount => $composableBuilder(
    column: $table.recordCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PostalReferenceVersionsTableAnnotationComposer
    extends
        Composer<_$PostalConfigurationDatabase, $PostalReferenceVersionsTable> {
  $$PostalReferenceVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get recordCount => $composableBuilder(
    column: $table.recordCount,
    builder: (column) => column,
  );

  Expression<T> postalLocalityRowsRefs<T extends Object>(
    Expression<T> Function($$PostalLocalityRowsTableAnnotationComposer a) f,
  ) {
    final $$PostalLocalityRowsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalLocalityRows,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalLocalityRowsTableAnnotationComposer(
                $db: $db,
                $table: $db.postalLocalityRows,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> postalAreaProfilesRefs<T extends Object>(
    Expression<T> Function($$PostalAreaProfilesTableAnnotationComposer a) f,
  ) {
    final $$PostalAreaProfilesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalAreaProfiles,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalAreaProfilesTableAnnotationComposer(
                $db: $db,
                $table: $db.postalAreaProfiles,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PostalReferenceVersionsTableTableManager
    extends
        RootTableManager<
          _$PostalConfigurationDatabase,
          $PostalReferenceVersionsTable,
          PostalReferenceVersion,
          $$PostalReferenceVersionsTableFilterComposer,
          $$PostalReferenceVersionsTableOrderingComposer,
          $$PostalReferenceVersionsTableAnnotationComposer,
          $$PostalReferenceVersionsTableCreateCompanionBuilder,
          $$PostalReferenceVersionsTableUpdateCompanionBuilder,
          (PostalReferenceVersion, $$PostalReferenceVersionsTableReferences),
          PostalReferenceVersion,
          PrefetchHooks Function({
            bool postalLocalityRowsRefs,
            bool postalAreaProfilesRefs,
          })
        > {
  $$PostalReferenceVersionsTableTableManager(
    _$PostalConfigurationDatabase db,
    $PostalReferenceVersionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PostalReferenceVersionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PostalReferenceVersionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PostalReferenceVersionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> version = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                Value<int> recordCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PostalReferenceVersionsCompanion(
                version: version,
                metadataJson: metadataJson,
                recordCount: recordCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String version,
                required String metadataJson,
                required int recordCount,
                Value<int> rowid = const Value.absent(),
              }) => PostalReferenceVersionsCompanion.insert(
                version: version,
                metadataJson: metadataJson,
                recordCount: recordCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PostalReferenceVersionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                postalLocalityRowsRefs = false,
                postalAreaProfilesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (postalLocalityRowsRefs) db.postalLocalityRows,
                    if (postalAreaProfilesRefs) db.postalAreaProfiles,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (postalLocalityRowsRefs)
                        await $_getPrefetchedData<
                          PostalReferenceVersion,
                          $PostalReferenceVersionsTable,
                          PostalLocalityRow
                        >(
                          currentTable: table,
                          referencedTable:
                              $$PostalReferenceVersionsTableReferences
                                  ._postalLocalityRowsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PostalReferenceVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).postalLocalityRowsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.version == item.version,
                              ),
                          typedResults: items,
                        ),
                      if (postalAreaProfilesRefs)
                        await $_getPrefetchedData<
                          PostalReferenceVersion,
                          $PostalReferenceVersionsTable,
                          PostalAreaProfile
                        >(
                          currentTable: table,
                          referencedTable:
                              $$PostalReferenceVersionsTableReferences
                                  ._postalAreaProfilesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PostalReferenceVersionsTableReferences(
                                db,
                                table,
                                p0,
                              ).postalAreaProfilesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.version == item.version,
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

typedef $$PostalReferenceVersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$PostalConfigurationDatabase,
      $PostalReferenceVersionsTable,
      PostalReferenceVersion,
      $$PostalReferenceVersionsTableFilterComposer,
      $$PostalReferenceVersionsTableOrderingComposer,
      $$PostalReferenceVersionsTableAnnotationComposer,
      $$PostalReferenceVersionsTableCreateCompanionBuilder,
      $$PostalReferenceVersionsTableUpdateCompanionBuilder,
      (PostalReferenceVersion, $$PostalReferenceVersionsTableReferences),
      PostalReferenceVersion,
      PrefetchHooks Function({
        bool postalLocalityRowsRefs,
        bool postalAreaProfilesRefs,
      })
    >;
typedef $$PostalLocalityRowsTableCreateCompanionBuilder =
    PostalLocalityRowsCompanion Function({
      required String version,
      required String countryCode,
      required String postalCode,
      required String placeId,
      required String placeJson,
      Value<int> rowid,
    });
typedef $$PostalLocalityRowsTableUpdateCompanionBuilder =
    PostalLocalityRowsCompanion Function({
      Value<String> version,
      Value<String> countryCode,
      Value<String> postalCode,
      Value<String> placeId,
      Value<String> placeJson,
      Value<int> rowid,
    });

final class $$PostalLocalityRowsTableReferences
    extends
        BaseReferences<
          _$PostalConfigurationDatabase,
          $PostalLocalityRowsTable,
          PostalLocalityRow
        > {
  $$PostalLocalityRowsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PostalReferenceVersionsTable _versionTable(
    _$PostalConfigurationDatabase db,
  ) => db.postalReferenceVersions.createAlias(
    'postal_locality_rows__version__postal_reference_versions__version',
  );

  $$PostalReferenceVersionsTableProcessedTableManager get version {
    final $_column = $_itemColumn<String>('version')!;

    final manager = $$PostalReferenceVersionsTableTableManager(
      $_db,
      $_db.postalReferenceVersions,
    ).filter((f) => f.version.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PostalLocalityRowsTableFilterComposer
    extends Composer<_$PostalConfigurationDatabase, $PostalLocalityRowsTable> {
  $$PostalLocalityRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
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

  ColumnFilters<String> get placeJson => $composableBuilder(
    column: $table.placeJson,
    builder: (column) => ColumnFilters(column),
  );

  $$PostalReferenceVersionsTableFilterComposer get version {
    final $$PostalReferenceVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalReferenceVersions,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalReferenceVersionsTableFilterComposer(
                $db: $db,
                $table: $db.postalReferenceVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PostalLocalityRowsTableOrderingComposer
    extends Composer<_$PostalConfigurationDatabase, $PostalLocalityRowsTable> {
  $$PostalLocalityRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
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

  ColumnOrderings<String> get placeJson => $composableBuilder(
    column: $table.placeJson,
    builder: (column) => ColumnOrderings(column),
  );

  $$PostalReferenceVersionsTableOrderingComposer get version {
    final $$PostalReferenceVersionsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalReferenceVersions,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalReferenceVersionsTableOrderingComposer(
                $db: $db,
                $table: $db.postalReferenceVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PostalLocalityRowsTableAnnotationComposer
    extends Composer<_$PostalConfigurationDatabase, $PostalLocalityRowsTable> {
  $$PostalLocalityRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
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

  GeneratedColumn<String> get placeJson =>
      $composableBuilder(column: $table.placeJson, builder: (column) => column);

  $$PostalReferenceVersionsTableAnnotationComposer get version {
    final $$PostalReferenceVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalReferenceVersions,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalReferenceVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.postalReferenceVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PostalLocalityRowsTableTableManager
    extends
        RootTableManager<
          _$PostalConfigurationDatabase,
          $PostalLocalityRowsTable,
          PostalLocalityRow,
          $$PostalLocalityRowsTableFilterComposer,
          $$PostalLocalityRowsTableOrderingComposer,
          $$PostalLocalityRowsTableAnnotationComposer,
          $$PostalLocalityRowsTableCreateCompanionBuilder,
          $$PostalLocalityRowsTableUpdateCompanionBuilder,
          (PostalLocalityRow, $$PostalLocalityRowsTableReferences),
          PostalLocalityRow,
          PrefetchHooks Function({bool version})
        > {
  $$PostalLocalityRowsTableTableManager(
    _$PostalConfigurationDatabase db,
    $PostalLocalityRowsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PostalLocalityRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PostalLocalityRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PostalLocalityRowsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> version = const Value.absent(),
                Value<String> countryCode = const Value.absent(),
                Value<String> postalCode = const Value.absent(),
                Value<String> placeId = const Value.absent(),
                Value<String> placeJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PostalLocalityRowsCompanion(
                version: version,
                countryCode: countryCode,
                postalCode: postalCode,
                placeId: placeId,
                placeJson: placeJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String version,
                required String countryCode,
                required String postalCode,
                required String placeId,
                required String placeJson,
                Value<int> rowid = const Value.absent(),
              }) => PostalLocalityRowsCompanion.insert(
                version: version,
                countryCode: countryCode,
                postalCode: postalCode,
                placeId: placeId,
                placeJson: placeJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PostalLocalityRowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({version = false}) {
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
                    if (version) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.version,
                        referencedTable: $$PostalLocalityRowsTableReferences
                            ._versionTable(db),
                        referencedColumn: $$PostalLocalityRowsTableReferences
                            ._versionTable(db)
                            .version,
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

typedef $$PostalLocalityRowsTableProcessedTableManager =
    ProcessedTableManager<
      _$PostalConfigurationDatabase,
      $PostalLocalityRowsTable,
      PostalLocalityRow,
      $$PostalLocalityRowsTableFilterComposer,
      $$PostalLocalityRowsTableOrderingComposer,
      $$PostalLocalityRowsTableAnnotationComposer,
      $$PostalLocalityRowsTableCreateCompanionBuilder,
      $$PostalLocalityRowsTableUpdateCompanionBuilder,
      (PostalLocalityRow, $$PostalLocalityRowsTableReferences),
      PostalLocalityRow,
      PrefetchHooks Function({bool version})
    >;
typedef $$PostalAreaProfilesTableCreateCompanionBuilder =
    PostalAreaProfilesCompanion Function({
      required String profileId,
      required String version,
      required String contextJson,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$PostalAreaProfilesTableUpdateCompanionBuilder =
    PostalAreaProfilesCompanion Function({
      Value<String> profileId,
      Value<String> version,
      Value<String> contextJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

final class $$PostalAreaProfilesTableReferences
    extends
        BaseReferences<
          _$PostalConfigurationDatabase,
          $PostalAreaProfilesTable,
          PostalAreaProfile
        > {
  $$PostalAreaProfilesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PostalReferenceVersionsTable _versionTable(
    _$PostalConfigurationDatabase db,
  ) => db.postalReferenceVersions.createAlias(
    'postal_area_profiles__version__postal_reference_versions__version',
  );

  $$PostalReferenceVersionsTableProcessedTableManager get version {
    final $_column = $_itemColumn<String>('version')!;

    final manager = $$PostalReferenceVersionsTableTableManager(
      $_db,
      $_db.postalReferenceVersions,
    ).filter((f) => f.version.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versionTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PostalAreaProfilesTableFilterComposer
    extends Composer<_$PostalConfigurationDatabase, $PostalAreaProfilesTable> {
  $$PostalAreaProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contextJson => $composableBuilder(
    column: $table.contextJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$PostalReferenceVersionsTableFilterComposer get version {
    final $$PostalReferenceVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalReferenceVersions,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalReferenceVersionsTableFilterComposer(
                $db: $db,
                $table: $db.postalReferenceVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PostalAreaProfilesTableOrderingComposer
    extends Composer<_$PostalConfigurationDatabase, $PostalAreaProfilesTable> {
  $$PostalAreaProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get profileId => $composableBuilder(
    column: $table.profileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contextJson => $composableBuilder(
    column: $table.contextJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$PostalReferenceVersionsTableOrderingComposer get version {
    final $$PostalReferenceVersionsTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalReferenceVersions,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalReferenceVersionsTableOrderingComposer(
                $db: $db,
                $table: $db.postalReferenceVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PostalAreaProfilesTableAnnotationComposer
    extends Composer<_$PostalConfigurationDatabase, $PostalAreaProfilesTable> {
  $$PostalAreaProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get profileId =>
      $composableBuilder(column: $table.profileId, builder: (column) => column);

  GeneratedColumn<String> get contextJson => $composableBuilder(
    column: $table.contextJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$PostalReferenceVersionsTableAnnotationComposer get version {
    final $$PostalReferenceVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.version,
          referencedTable: $db.postalReferenceVersions,
          getReferencedColumn: (t) => t.version,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PostalReferenceVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.postalReferenceVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PostalAreaProfilesTableTableManager
    extends
        RootTableManager<
          _$PostalConfigurationDatabase,
          $PostalAreaProfilesTable,
          PostalAreaProfile,
          $$PostalAreaProfilesTableFilterComposer,
          $$PostalAreaProfilesTableOrderingComposer,
          $$PostalAreaProfilesTableAnnotationComposer,
          $$PostalAreaProfilesTableCreateCompanionBuilder,
          $$PostalAreaProfilesTableUpdateCompanionBuilder,
          (PostalAreaProfile, $$PostalAreaProfilesTableReferences),
          PostalAreaProfile,
          PrefetchHooks Function({bool version})
        > {
  $$PostalAreaProfilesTableTableManager(
    _$PostalConfigurationDatabase db,
    $PostalAreaProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PostalAreaProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PostalAreaProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PostalAreaProfilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> profileId = const Value.absent(),
                Value<String> version = const Value.absent(),
                Value<String> contextJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PostalAreaProfilesCompanion(
                profileId: profileId,
                version: version,
                contextJson: contextJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String profileId,
                required String version,
                required String contextJson,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PostalAreaProfilesCompanion.insert(
                profileId: profileId,
                version: version,
                contextJson: contextJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PostalAreaProfilesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({version = false}) {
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
                    if (version) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.version,
                        referencedTable: $$PostalAreaProfilesTableReferences
                            ._versionTable(db),
                        referencedColumn: $$PostalAreaProfilesTableReferences
                            ._versionTable(db)
                            .version,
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

typedef $$PostalAreaProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$PostalConfigurationDatabase,
      $PostalAreaProfilesTable,
      PostalAreaProfile,
      $$PostalAreaProfilesTableFilterComposer,
      $$PostalAreaProfilesTableOrderingComposer,
      $$PostalAreaProfilesTableAnnotationComposer,
      $$PostalAreaProfilesTableCreateCompanionBuilder,
      $$PostalAreaProfilesTableUpdateCompanionBuilder,
      (PostalAreaProfile, $$PostalAreaProfilesTableReferences),
      PostalAreaProfile,
      PrefetchHooks Function({bool version})
    >;

class $PostalConfigurationDatabaseManager {
  final _$PostalConfigurationDatabase _db;
  $PostalConfigurationDatabaseManager(this._db);
  $$PostalReferenceVersionsTableTableManager get postalReferenceVersions =>
      $$PostalReferenceVersionsTableTableManager(
        _db,
        _db.postalReferenceVersions,
      );
  $$PostalLocalityRowsTableTableManager get postalLocalityRows =>
      $$PostalLocalityRowsTableTableManager(_db, _db.postalLocalityRows);
  $$PostalAreaProfilesTableTableManager get postalAreaProfiles =>
      $$PostalAreaProfilesTableTableManager(_db, _db.postalAreaProfiles);
}
