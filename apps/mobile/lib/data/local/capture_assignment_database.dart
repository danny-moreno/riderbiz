import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'capture_assignment_database.g.dart';

class CaptureZones extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 24)();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {name},
  ];
}

class CaptureZonePlaces extends Table {
  TextColumn get placeKey => text()();
  TextColumn get zoneId =>
      text().references(CaptureZones, #id, onDelete: KeyAction.restrict)();
  TextColumn get countryCode => text().withLength(min: 2, max: 2)();
  TextColumn get postalCode => text().withLength(min: 5, max: 5)();
  TextColumn get placeId => text()();
  @override
  Set<Column<Object>> get primaryKey => {placeKey};
}

class CaptureLoads extends Table {
  TextColumn get id => text()();
  BoolColumn get active => boolean()();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// A capture record is not a delivered parcel, tariff or invoicing event.
/// The identifier is internal until an external shipment code is read.
class CaptureParcels extends Table {
  TextColumn get id => text()();
  TextColumn get loadId =>
      text().references(CaptureLoads, #id, onDelete: KeyAction.restrict)();
  TextColumn get zoneId =>
      text().references(CaptureZones, #id, onDelete: KeyAction.restrict)();
  TextColumn get zoneName => text()();
  TextColumn get recipient => text()();
  TextColumn get street => text()();
  TextColumn get countryCode => text()();
  TextColumn get postalCode => text()();
  TextColumn get placeId => text()();
  TextColumn get locality => text()();
  TextColumn get province => text().nullable()();
  TextColumn get visibleBrandId => text()();
  TextColumn get visibleBrandName => text()();
  TextColumn get addressFingerprint => text()();
  DateTimeColumn get capturedAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [CaptureZones, CaptureZonePlaces, CaptureLoads, CaptureParcels],
)
class CaptureAssignmentDatabase extends _$CaptureAssignmentDatabase {
  CaptureAssignmentDatabase()
    : super(driftDatabase(name: 'riderbiz_capture_assignments_v1'));
  CaptureAssignmentDatabase.forTesting(super.executor);
  @override
  int get schemaVersion => 3;

  Future<void> retireClosedLoad(Set<String> closedRouteIds) async {
    if (closedRouteIds.isEmpty) return;
    await transaction(() async {
      final load = await (select(captureLoads)..where((r) => r.active.equals(true))).getSingleOrNull();
      if (load == null || !closedRouteIds.contains('OCR-LOAD-${load.id}')) return;
      await (update(captureLoads)..where((r) => r.id.equals(load.id)))
          .write(const CaptureLoadsCompanion(active: Value(false)));
    });
  }

  /// Includes an empty active load, and follows both inserts and load changes.
  Stream<List<CaptureParcel>> watchActiveParcels() {
    final query = select(captureParcels).join([
      innerJoin(captureLoads, captureLoads.id.equalsExp(captureParcels.loadId)),
    ])..where(captureLoads.active.equals(true));
    return query.watch().map((rows) => [
      for (final row in rows) row.readTable(captureParcels),
    ]);
  }

  Future<void> _createPieceKeys() => customStatement(
    'CREATE TABLE capture_piece_keys (load_id TEXT NOT NULL, brand_id TEXT NOT NULL, '
    'piece_key TEXT NOT NULL, parcel_id TEXT NOT NULL UNIQUE REFERENCES capture_parcels(id) '
    'ON DELETE CASCADE, PRIMARY KEY (load_id, brand_id, piece_key))',
  );
  /// Delivery area of each operator (Danny, 27/11/2026): the localities
  /// where the rider delivers for it. No row for an operator means the
  /// rider's usual area (every locality of the load zones).
  Future<void> _createOperatorAreas() => customStatement(
    'CREATE TABLE IF NOT EXISTS capture_operator_areas (operator_key TEXT NOT NULL, '
    'place_key TEXT NOT NULL, PRIMARY KEY (operator_key, place_key))',
  );
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createPieceKeys();
      await _createOperatorAreas();
      await customStatement(
        'CREATE UNIQUE INDEX one_active_capture_load ON capture_loads(active) WHERE active = 1',
      );
      await customStatement(
        'CREATE INDEX capture_parcel_address ON capture_parcels(load_id, address_fingerprint)',
      );
    },
    onUpgrade: (_, from, to) async {
      if (from < 2) await _createPieceKeys();
      if (from < 3) await _createOperatorAreas();
    },
    beforeOpen: (_) async => customStatement('PRAGMA foreign_keys = ON'),
  );
}
