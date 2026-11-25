import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../data/local/postal_configuration_database.dart';
import 'postal_resolver.dart';
import 'postal_route_context.dart';

class PostalConfigurationStore {
  PostalConfigurationStore({
    required this.database,
    required this.reference,
    required Map<String, dynamic> metadata,
  }) : _metadataJson = jsonEncode(metadata);

  final PostalConfigurationDatabase database;
  final PostalCatalog reference;
  final String _metadataJson;
  static const profileId = 'usual-delivery-area';
  Future<PostalCatalog>? _ready;

  /// Install all associations atomically. A known version is read and compared
  /// in full, never repaired silently or treated as complete national coverage.
  Future<PostalCatalog> prepare() {
    return _ready ??= _prepare().catchError((Object error, StackTrace stack) {
      _ready = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<PostalCatalog> _prepare() => database.transaction(() async {
    final version = await (database.select(
      database.postalReferenceVersions,
    )..where((r) => r.version.equals(reference.version))).getSingleOrNull();
    if (version == null) {
      await database
          .into(database.postalReferenceVersions)
          .insert(
            PostalReferenceVersionsCompanion.insert(
              version: reference.version,
              metadataJson: _metadataJson,
              recordCount: reference.places.length,
            ),
          );
      await database.batch((batch) {
        batch.insertAll(database.postalLocalityRows, [
          for (final p in reference.places)
            PostalLocalityRowsCompanion.insert(
              version: reference.version,
              countryCode: p.countryCode,
              postalCode: p.postalCode,
              placeId: p.id,
              placeJson: jsonEncode(_placeJson(p)),
            ),
        ]);
      });
    } else if (version.metadataJson != _metadataJson ||
        version.recordCount != reference.places.length) {
      throw const FormatException('Postal reference version mismatch.');
    }
    final rows = await (database.select(
      database.postalLocalityRows,
    )..where((r) => r.version.equals(reference.version))).get();
    final expected = {
      for (final p in reference.places)
        '${p.countryCode}:${p.postalCode}:${p.id}': jsonEncode(_placeJson(p)),
    };
    if (rows.length != expected.length ||
        rows.any(
          (r) =>
              expected['${r.countryCode}:${r.postalCode}:${r.placeId}'] !=
              r.placeJson,
        )) {
      throw const FormatException('Incomplete or changed postal reference.');
    }
    return PostalCatalog(
      version: reference.version,
      completePostalKeys: reference.completePostalKeys,
      places: rows.map((r) => _readPlace(r.placeJson)),
    );
  });

  /// An explicit first-run context is used only when no phone profile exists.
  /// Invalid saved data blocks loading instead of widening the delivery area.
  Future<PostalRouteContext> loadOrCreate({PostalRouteContext? initial}) async {
    final catalog = await prepare();
    return database.transaction(() async {
      final saved = await (database.select(
        database.postalAreaProfiles,
      )..where((r) => r.profileId.equals(profileId))).getSingleOrNull();
      if (saved != null) {
        if (saved.version != catalog.version) {
          throw const FormatException(
            'Postal profile requires a version review.',
          );
        }
        return PostalRouteContext.fromJson(saved.contextJson, catalog);
      }
      final chosen = initial ?? PostalRouteContext(countryCode: 'ES');
      chosen.validate(catalog);
      await _write(chosen);
      return chosen;
    });
  }

  Future<void> save(PostalRouteContext chosen) async {
    final catalog = await prepare();
    chosen.validate(catalog);
    await database.transaction(() => _write(chosen));
  }

  Future<void> _write(PostalRouteContext chosen) async {
    await database
        .into(database.postalAreaProfiles)
        .insertOnConflictUpdate(
          PostalAreaProfilesCompanion(
            profileId: const Value(profileId),
            version: Value(reference.version),
            contextJson: Value(chosen.toJson()),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  static Map<String, Object> _placeJson(PostalPlace p) => {
    'id': p.id,
    'countryCode': p.countryCode,
    'postalCode': p.postalCode,
    'locality': p.locality,
    'municipality': p.municipality,
    'province': p.province,
    'source': p.source,
    'aliases': p.aliases,
    'provinceAliases': p.provinceAliases,
    'streetNames': p.streetNames,
    'requiresAddressReview': p.requiresAddressReview,
  };

  static PostalPlace _readPlace(String value) {
    final p = jsonDecode(value) as Map<String, dynamic>;
    return PostalPlace(
      id: p['id'] as String,
      countryCode: p['countryCode'] as String,
      postalCode: p['postalCode'] as String,
      locality: p['locality'] as String,
      municipality: p['municipality'] as String,
      province: p['province'] as String,
      source: p['source'] as String,
      aliases: (p['aliases'] as List).cast<String>(),
      provinceAliases: (p['provinceAliases'] as List).cast<String>(),
      streetNames: (p['streetNames'] as List).cast<String>(),
      requiresAddressReview: p['requiresAddressReview'] as bool,
    );
  }
}
