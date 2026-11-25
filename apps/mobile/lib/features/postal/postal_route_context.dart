import 'dart:convert';

import 'postal_resolver.dart';

/// Storage-neutral adapter. The owning route repository may persist toJson().
class PostalRouteContext {
  PostalRouteContext({
    required this.countryCode,
    Set<String> placeIds = const {},
  }) : placeIds = Set.unmodifiable(placeIds);
  final String countryCode;
  final Set<String> placeIds;

  void validate(PostalCatalog catalog) {
    if (countryCode != 'ES' ||
        placeIds.length > 2000 ||
        !catalog.placeIds.containsAll(placeIds)) {
      throw const FormatException('Invalid postal route context.');
    }
  }

  factory PostalRouteContext.fromJson(String text, PostalCatalog catalog) {
    if (text.length > 150000) {
      throw const FormatException('Route context too large.');
    }
    final dynamic raw;
    try {
      raw = jsonDecode(text);
    } catch (_) {
      throw const FormatException('Invalid postal route JSON.');
    }
    if (raw is! Map<String, dynamic> ||
        raw['schema'] != 1 ||
        raw['countryCode'] is! String ||
        raw['placeIds'] is! List ||
        !(raw['placeIds'] as List).every((v) => v is String) ||
        raw.keys.any(
          (k) => !const {'schema', 'countryCode', 'placeIds'}.contains(k),
        )) {
      throw const FormatException('Unsupported postal route schema.');
    }
    final c = PostalRouteContext(
      countryCode: raw['countryCode'] as String,
      placeIds: (raw['placeIds'] as List).cast<String>().toSet(),
    );
    c.validate(catalog);
    return c;
  }

  String toJson() => jsonEncode({
    'schema': 1,
    'countryCode': countryCode,
    'placeIds': placeIds.toList()..sort(),
  });
}
