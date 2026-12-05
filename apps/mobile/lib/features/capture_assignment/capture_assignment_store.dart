import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import '../postal/street_rule_e.dart';
import '../postal/address_pattern.dart';

import '../../data/local/capture_assignment_database.dart';
import '../label_ocr/real_label_probe_session.dart';
import '../postal/postal_resolver.dart';

String newCaptureId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

String capturePlaceKey(PostalPlace p) =>
    '${p.countryCode}:${p.postalCode}:${p.id}';

enum CaptureAssignmentProblem {
  unconfirmed,
  missingRecipient,
  operatorUnconfirmed,
  postalReview,
  noZone,
  duplicateAddress,
  duplicatePiece,
  inactiveLoad,
  changedAttempt,
  invalidZone,
  overlappingZone,
}

class CaptureAssignmentException implements Exception {
  const CaptureAssignmentException(this.problem);
  final CaptureAssignmentProblem problem;
  String get message => switch (problem) {
    CaptureAssignmentProblem.unconfirmed =>
      'Esperando dos lecturas coincidentes.',
    CaptureAssignmentProblem.missingRecipient => 'Falta leer el destinatario.',
    CaptureAssignmentProblem.operatorUnconfirmed =>
      'Falta confirmar la marca visible.',
    CaptureAssignmentProblem.postalReview =>
      'La localidad necesita revisión antes de asignar una zona.',
    CaptureAssignmentProblem.noZone =>
      'Esta localidad y código postal no tienen zona. Configúrala en Ajustes.',
    CaptureAssignmentProblem.duplicatePiece => 'Paquete ya leído',
    CaptureAssignmentProblem.duplicateAddress => 'Ya hay un paquete con estos datos en esta carga. Comprueba si es otro paquete.',
    CaptureAssignmentProblem.inactiveLoad =>
      'La carga cambió. Repite la lectura.',
    CaptureAssignmentProblem.changedAttempt =>
      'La lectura cambió. Repite el escaneo.',
    CaptureAssignmentProblem.invalidZone =>
      'Indica un nombre de zona y al menos una localidad válida.',
    CaptureAssignmentProblem.overlappingZone =>
      'Una localidad seleccionada ya pertenece a otra zona.',
  };
  @override
  String toString() => 'CaptureAssignmentException(${problem.name})';
}

class CaptureZoneDefinition {
  CaptureZoneDefinition(this.zone, Iterable<String> places)
    : placeKeys = Set.unmodifiable(places);
  final CaptureZone zone;
  final Set<String> placeKeys;
}

/// Persist only the selected fields and their assigned zone. Never save native
/// OCR transcripts, frame buffers or carrier tariffs. Piece keys come from explicit label markings.
class CaptureAssignmentStore {
  CaptureAssignmentStore({
    required this.database,
    required this.catalog,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;
  final CaptureAssignmentDatabase database;
  final PostalCatalog catalog;
  final DateTime Function() _now;

  Future<List<CaptureZoneDefinition>> zones() async {
    final rows = await (database.select(
      database.captureZones,
    )..orderBy([(r) => OrderingTerm.asc(r.name)])).get();
    final mappings = await database.select(database.captureZonePlaces).get();
    return [
      for (final row in rows)
        CaptureZoneDefinition(
          row,
          mappings.where((m) => m.zoneId == row.id).map((m) => m.placeKey),
        ),
    ];
  }

  /// Operators are matched by name, spacing and case aside.
  static String operatorKey(String name) => name.trim().toLowerCase().replaceAll(RegExp(r'[\s._-]+'), '');

  /// Every locality of the load zones: the rider's usual area.
  Future<Set<String>> usualArea() async =>
      (await database.select(database.captureZonePlaces).get()).map((m) => m.placeKey).toSet();

  /// The delivery area of an operator; its usual area when none was set.
  Future<Set<String>> operatorArea(String operatorName) async {
    final rows = await database.customSelect(
      'SELECT place_key FROM capture_operator_areas WHERE operator_key = ?',
      variables: [Variable.withString(operatorKey(operatorName))],
    ).get();
    return rows.isEmpty ? usualArea() : {for (final r in rows) r.read<String>('place_key')};
  }

  /// Areas set explicitly, by operator key.
  Future<Map<String, Set<String>>> operatorAreas() async {
    final rows = await database.customSelect('SELECT operator_key, place_key FROM capture_operator_areas').get();
    final out = <String, Set<String>>{};
    for (final r in rows) {
      out.putIfAbsent(r.read<String>('operator_key'), () => <String>{}).add(r.read<String>('place_key'));
    }
    return out;
  }

  Future<void> saveOperatorArea(String operatorName, Set<String> placeKeys) async {
    final key = operatorKey(operatorName);
    final known = {for (final p in catalog.places) capturePlaceKey(p)};
    if (key.isEmpty || placeKeys.isEmpty || placeKeys.length > 2000 || !known.containsAll(placeKeys)) {
      throw const CaptureAssignmentException(CaptureAssignmentProblem.invalidZone);
    }
    await database.transaction(() async {
      await database.customStatement('DELETE FROM capture_operator_areas WHERE operator_key = ?', [key]);
      for (final place in placeKeys) {
        await database.customStatement(
            'INSERT INTO capture_operator_areas (operator_key, place_key) VALUES (?, ?)', [key, place]);
      }
    });
  }

  Future<void> saveZone({
    String? id,
    required String name,
    required Set<String> placeKeys,
  }) async {
    final normalized = name.trim().toUpperCase();
    final places = {for (final p in catalog.places) capturePlaceKey(p): p};
    if (!RegExp(r'^[A-ZÀ-Ý0-9][A-ZÀ-Ý0-9 -]{0,23}$').hasMatch(normalized) ||
        (placeKeys.isEmpty && id == null) ||
        placeKeys.length > 2000 ||
        !places.keys.toSet().containsAll(placeKeys)) {
      throw const CaptureAssignmentException(
        CaptureAssignmentProblem.invalidZone,
      );
    }
    await database.transaction(() async {
      final existing = await database.select(database.captureZones).get();
      if (id != null && !existing.any((z) => z.id == id) ||
          existing.any((z) => z.name == normalized && z.id != id)) {
        throw const CaptureAssignmentException(
          CaptureAssignmentProblem.invalidZone,
        );
      }
      final mappings = await database.select(database.captureZonePlaces).get();
      if (mappings.any(
        (m) => placeKeys.contains(m.placeKey) && m.zoneId != id,
      )) {
        throw const CaptureAssignmentException(
          CaptureAssignmentProblem.overlappingZone,
        );
      }
      final zoneId = id ?? newCaptureId();
      await database
          .into(database.captureZones)
          .insertOnConflictUpdate(
            CaptureZonesCompanion.insert(
              id: zoneId,
              name: normalized,
              updatedAt: _now(),
            ),
          );
      await (database.delete(
        database.captureZonePlaces,
      )..where((r) => r.zoneId.equals(zoneId))).go();
      await database.batch(
        (b) => b.insertAll(database.captureZonePlaces, [
          for (final key in placeKeys)
            CaptureZonePlacesCompanion.insert(
              placeKey: key,
              zoneId: zoneId,
              countryCode: places[key]!.countryCode,
              postalCode: places[key]!.postalCode,
              placeId: places[key]!.id,
            ),
        ]),
      );
    });
  }

  /// DEC-2026-008: erases names saved by earlier versions.
  Future<void> eraseRecipientNames() => database.customStatement(
      "UPDATE capture_parcels SET recipient = '' WHERE recipient <> ''");

  /// DEC-2026-009: package fingerprints live only while their load is open.
  /// Raw codes saved by earlier versions are erased too.
  Future<void> purgePieceKeys() => database.customStatement(
      "DELETE FROM capture_piece_keys WHERE load_id NOT IN (SELECT id FROM capture_loads WHERE active = 1) "
      "OR (piece_key NOT LIKE 'A:%' AND piece_key NOT GLOB '*:h[0-9a-f]*')");

  Future<CaptureLoad> activeLoad() => database.transaction(() async {
    await eraseRecipientNames();
    await purgePieceKeys();
    final row = await (database.select(
      database.captureLoads,
    )..where((r) => r.active.equals(true))).getSingleOrNull();
    if (row != null) return row;
    return _createLoad();
  });

  Future<CaptureLoad> startNewLoad() => database.transaction(() async {
    await (database.update(database.captureLoads)
          ..where((r) => r.active.equals(true)))
        .write(const CaptureLoadsCompanion(active: Value(false)));
    await purgePieceKeys();
    return _createLoad();
  });

  Future<CaptureLoad> _createLoad() async {
    final load = CaptureLoad(
      id: newCaptureId(),
      active: true,
      createdAt: _now(),
    );
    await database.into(database.captureLoads).insert(load);
    return load;
  }

  Future<List<CaptureParcel>> parcels(String loadId) =>
      (database.select(database.captureParcels)
            ..where((r) => r.loadId.equals(loadId))
            ..orderBy([
              (_) => OrderingTerm.desc(const CustomExpression<int>('rowid')),
            ]))
          .get();

  Future<Set<(String, String)>> knownPieces(String loadId) async {
    final rows = await database.customSelect(
      'SELECT brand_id, piece_key FROM capture_piece_keys WHERE load_id = ?',
      variables: [Variable.withString(loadId)],
    ).get();
    return {for (final row in rows) (row.read<String>('brand_id'), row.read<String>('piece_key'))};
  }

  Future<int> count(String loadId) async {
    final expression = database.captureParcels.id.count();
    final row =
        await (database.selectOnly(database.captureParcels)
              ..addColumns([expression])
              ..where(database.captureParcels.loadId.equals(loadId)))
            .getSingle();
    return row.read(expression) ?? 0;
  }

  Future<CaptureParcel> assign({
    required RealLabelProbeSnapshot snapshot,
    required String loadId,
    required String attemptId,
    bool anotherParcel = false,
  }) async {
    final draft = snapshot.draft, fields = snapshot.draft.fields;
    if (!snapshot.accepted ||
        attemptId.length != 32 ||
        !RegExp(r'^[0-9a-f]+$').hasMatch(attemptId)) {
      throw const CaptureAssignmentException(
        CaptureAssignmentProblem.unconfirmed,
      );
    }
    // Route data (address, postal code, locality) decides a registration. The
    // recipient name is the last field to be read reliably and may be empty.
    // DEC-2026-008: the recipient's name is never stored (the route only
    // needs the address). The column is kept empty.
    const recipient = '';
    final evidence = snapshot.operatorEvidence;
    if (!evidence.isKnown || evidence.conflict || !snapshot.operatorRepeated) {
      throw const CaptureAssignmentException(
        CaptureAssignmentProblem.operatorUnconfirmed,
      );
    }
    final place = draft.postalResolution.place;
    if (place == null ||
        draft.postalResolution.blocksAddress ||
        place.requiresAddressReview ||
        fields['CP'] != place.postalCode ||
        place.countryCode != 'ES' ||
        !catalog
            .lookup(place.countryCode, place.postalCode)
            .any((p) => p.id == place.id)) {
      throw const CaptureAssignmentException(
        CaptureAssignmentProblem.postalReview,
      );
    }
    final street = fields['DIRECCION']!.trim();
    // The same package read again must give the same fingerprint (RB-OCR-039:
    // counter 1, 2, 2). The recipient name is optional and varies between
    // frames, and so do spacing and punctuation of the street («7, 1D» /
    // «7,1D»): neither may turn a re-read into a new package. Two different
    // packages for one address are told apart by their digits (Amazon) or
    // registered on purpose with «otro paquete».
    final fingerprint = jsonEncode([
      place.countryCode,
      place.postalCode,
      place.id,
      normalizePostalName(street).replaceAll(RegExp(r'[^A-Z0-9]'), ''),
    ]);
    return database.transaction(() async {
      final load = await (database.select(
        database.captureLoads,
      )..where((r) => r.id.equals(loadId))).getSingleOrNull();
      if (load?.active != true) {
        throw const CaptureAssignmentException(
          CaptureAssignmentProblem.inactiveLoad,
        );
      }
      final prior = await (database.select(
        database.captureParcels,
      )..where((r) => r.id.equals(attemptId))).getSingleOrNull();
      if (prior != null) {
        if (prior.loadId != loadId || prior.addressFingerprint != fingerprint) {
          throw const CaptureAssignmentException(
            CaptureAssignmentProblem.changedAttempt,
          );
        }
        return prior;
      }
      final piece = snapshot.pieceKey;
      final brand = evidence.brand!.id;
      if (piece != null) {
        final known = await database.customSelect(
          'SELECT 1 FROM capture_piece_keys WHERE load_id = ? AND brand_id = ? AND piece_key = ?',
          variables: [Variable.withString(loadId), Variable.withString(brand), Variable.withString(piece)],
        ).getSingleOrNull();
        if (known != null) {
          // An equal reference number (not a package code) asks the rider;
          // after «Otro paquete» it is saved.
          if (!piece.startsWith('X:')) {
            throw const CaptureAssignmentException(CaptureAssignmentProblem.duplicatePiece);
          }
          if (!anotherParcel) {
            throw const CaptureAssignmentException(CaptureAssignmentProblem.duplicateAddress);
          }
        }
      }
      final rule =
          await (database.select(database.captureZonePlaces)
                ..where((r) => r.placeKey.equals(capturePlaceKey(place))))
              .getSingleOrNull();
      if (rule == null) {
        throw const CaptureAssignmentException(CaptureAssignmentProblem.noZone);
      }
      final zone = await (database.select(
        database.captureZones,
      )..where((r) => r.id.equals(rule.zoneId))).getSingle();
      if (!anotherParcel) {
        // Older and manually admitted parcels carry no piece key. Where the
        // marking system differs, let the driver decide whether this is new.
        // Test 24/11/2026: another reference number (X) read differently on
        // a re-read GLS saved it twice; it never tells packages apart alone.
        // Danny, 24/11/2026: a label with another printed origin («GLS» and
        // «GLS (Logisfashion)») is another package, without asking.
        final origin = parcelOrigin(evidence.label ?? '');
        final duplicate = (await database.customSelect(
          'SELECT p.visible_brand_name AS name FROM capture_parcels p LEFT JOIN capture_piece_keys k ON k.parcel_id = p.id '
          'WHERE p.load_id = ? AND p.address_fingerprint = ? '
          'AND p.visible_brand_id = ? AND (? = 0 OR '
          'k.parcel_id IS NULL OR substr(k.piece_key, 1, 2) <> substr(?, 1, 2))',
          variables: [Variable.withString(loadId), Variable.withString(fingerprint),
            Variable.withString(brand), Variable.withInt(piece == null || piece.startsWith('X:') ? 0 : 1), Variable.withString(piece ?? '')],
        ).get()).where((row) => parcelOrigin(row.read<String>('name')) == origin).toList();
        // Test 27/11/2026: the same CTT label, read again with one letter of
        // the street different, was saved as a second package. Without a
        // package code, a near-identical address (same postcode, place and
        // portal, street at most 2 letters apart) of the same operator also
        // asks, never adds silently.
        if (duplicate.isEmpty && (piece == null || piece.startsWith('X:'))) {
          final near = await (database.select(database.captureParcels)
                ..where((r) => r.loadId.equals(loadId) & r.visibleBrandId.equals(brand) &
                    r.postalCode.equals(place.postalCode) & r.placeId.equals(place.id)))
              .get();
          final read = addressPattern(street);
          for (final other in near) {
            if (parcelOrigin(other.visibleBrandName) != origin) continue;
            final saved = addressPattern(other.street);
            if (saved.portal.toUpperCase() == read.portal.toUpperCase() && read.portal.isNotEmpty &&
                ruleEDistance(read.name, saved.name) <= 2) {
              throw const CaptureAssignmentException(CaptureAssignmentProblem.duplicateAddress);
            }
          }
        }
        if (duplicate.isNotEmpty) {
          throw const CaptureAssignmentException(
            CaptureAssignmentProblem.duplicateAddress,
          );
        }
      }
      final parcel = CaptureParcel(
        id: attemptId,
        loadId: loadId,
        zoneId: zone.id,
        zoneName: zone.name,
        recipient: recipient,
        street: street,
        countryCode: place.countryCode,
        postalCode: place.postalCode,
        placeId: place.id,
        locality: place.locality,
        province: fields['PROVINCIA'],
        visibleBrandId: evidence.brand!.id,
        visibleBrandName: evidence.label!,
        addressFingerprint: fingerprint,
        capturedAt: _now(),
      );
      await database.into(database.captureParcels).insert(parcel);
      if (piece != null) {
        await database.customStatement(
          'INSERT OR IGNORE INTO capture_piece_keys (load_id, brand_id, piece_key, parcel_id) VALUES (?, ?, ?, ?)',
          [loadId, brand, piece, parcel.id],
        );
      }
      return parcel;
    });
  }
}

/// The origin printed with the operator («GLS (Logisfashion)» → Logisfashion),
/// or '' when there is none. «· elegido» is not an origin.
String parcelOrigin(String label) =>
    RegExp(r'\(([^)]+)\)\s*$').firstMatch(label.trim())?.group(1)?.trim().toLowerCase() ?? '';
