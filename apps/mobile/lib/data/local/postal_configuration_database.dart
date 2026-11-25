import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'postal_configuration_database.g.dart';

class PostalReferenceVersions extends Table {
  TextColumn get version => text()();
  TextColumn get metadataJson => text()();
  IntColumn get recordCount => integer()();
  @override
  Set<Column<Object>> get primaryKey => {version};
}

class PostalLocalityRows extends Table {
  TextColumn get version =>
      text().references(PostalReferenceVersions, #version)();
  TextColumn get countryCode => text().withLength(min: 2, max: 2)();
  TextColumn get postalCode => text().customConstraint(
    "NOT NULL CHECK(length(postal_code)=5 AND postal_code NOT GLOB '*[^0-9]*')",
  )();
  TextColumn get placeId => text()();
  TextColumn get placeJson => text()();
  @override
  Set<Column<Object>> get primaryKey => {
    version,
    countryCode,
    postalCode,
    placeId,
  };
}

class PostalAreaProfiles extends Table {
  TextColumn get profileId => text()();
  TextColumn get version =>
      text().references(PostalReferenceVersions, #version)();
  TextColumn get contextJson => text()();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

/// Shared reference/preferences database. Delivery scenarios keep their own
/// existing database names and schema; no package or accepted route is copied.
@DriftDatabase(
  tables: [PostalReferenceVersions, PostalLocalityRows, PostalAreaProfiles],
)
class PostalConfigurationDatabase extends _$PostalConfigurationDatabase {
  PostalConfigurationDatabase()
    : super(driftDatabase(name: 'riderbiz_postal_configuration_v1'));

  PostalConfigurationDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (_) async => customStatement('PRAGMA foreign_keys = ON'),
  );
}
