/// A locality is distinct from a municipality and from a postal delivery area.
class PostalPlace {
  const PostalPlace({
    required this.id,
    required this.countryCode,
    required this.postalCode,
    required this.locality,
    required this.municipality,
    required this.province,
    required this.source,
    this.aliases = const [],
    this.provinceAliases = const [],
    this.streetNames = const [],
    this.requiresAddressReview = false,
  });
  final String id,
      countryCode,
      postalCode,
      locality,
      municipality,
      province,
      source;
  final List<String> aliases, provinceAliases;
  final List<String> streetNames;
  final bool requiresAddressReview;
}

class PostalCatalog {
  PostalCatalog({
    required this.version,
    required Iterable<PostalPlace> places,
    this.completePostalKeys = const {},
  }) {
    for (final place in places) {
      if (!RegExp(r'^[A-Z]{2}$').hasMatch(place.countryCode) ||
          !RegExp(r'^\d{5}$').hasMatch(place.postalCode) ||
          place.id.isEmpty ||
          place.locality.isEmpty ||
          place.province.isEmpty ||
          place.source.isEmpty) {
        throw ArgumentError('Invalid postal catalog record.');
      }
      final key = '${place.countryCode}:${place.postalCode}';
      final rows = _index.putIfAbsent(key, () => <PostalPlace>[]);
      if (rows.any((p) => p.id == place.id)) {
        throw ArgumentError('Duplicate locality/postcode association.');
      }
      rows.add(place);
    }
  }
  final String version;

  /// Only keys whose provider certifies complete locality coverage belong here.
  final Set<String> completePostalKeys;
  final _index = <String, List<PostalPlace>>{};
  List<PostalPlace> lookup(String country, String code) =>
      List.unmodifiable(_index['$country:$code'] ?? const <PostalPlace>[]);
  List<PostalPlace> get places =>
      List.unmodifiable(_index.values.expand((p) => p));
  Set<String> get placeIds => Set.unmodifiable(places.map((p) => p.id));
}

enum PostalResolutionStatus {
  notAttempted,
  notCovered,
  proposal,
  ambiguous,
  conflict,
}

class PostalResolution {
  const PostalResolution({
    this.status = PostalResolutionStatus.notAttempted,
    this.place,
    this.candidates = const [],
    this.sourceCandidates = const [],
    this.excludedByRouteCount = 0,
    this.catalogVersion,
    this.completeForCode = false,
    this.usedRoute = false,
    this.usedStreet = false,
  });
  final PostalResolutionStatus status;
  final PostalPlace? place;
  final List<PostalPlace> candidates, sourceCandidates;
  final int excludedByRouteCount;
  int get reviewCandidateCount =>
      sourceCandidates.where((p) => p.requiresAddressReview).length;
  final String? catalogVersion;
  final bool completeForCode, usedRoute, usedStreet;
  bool get inferred => place != null;
  bool get blocksAddress =>
      status == PostalResolutionStatus.ambiguous ||
      status == PostalResolutionStatus.conflict;
}

String normalizePostalName(String value) {
  var s = value.toUpperCase();
  for (final entry in const {
    '[ÁÀÂÄ]': 'A',
    '[ÉÈÊË]': 'E',
    '[ÍÌÎÏ]': 'I',
    '[ÓÒÔÖ]': 'O',
    '[ÚÙÛÜ]': 'U',
    'Ñ': 'N',
  }.entries) {
    s = s.replaceAll(RegExp(entry.key), entry.value);
  }
  return s
      .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

abstract final class PostalResolver {
  static PostalResolution resolve({
    required PostalCatalog catalog,
    required String? countryCode,
    required String? postalCode,
    String? observedLocality,
    String? observedStreet,
    Set<String> routePlaceIds = const {},
  }) {
    final country = countryCode?.trim().toUpperCase();
    // The pilot parser handles Spanish postal syntax. Never infer country from
    // five digits: another country may use the same numeric postcode.
    if (country != 'ES' ||
        postalCode == null ||
        !RegExp(r'^(?:0[1-9]|[1-4]\d|5[0-2])\d{3}$').hasMatch(postalCode)) {
      return const PostalResolution();
    }
    final all = catalog.lookup(country!, postalCode);
    if (all.isEmpty) {
      return PostalResolution(
        status: PostalResolutionStatus.notCovered,
        catalogVersion: catalog.version,
      );
    }
    var candidates = all;
    final usingRoute = routePlaceIds.isNotEmpty;
    final excluded = usingRoute
        ? all.where((p) => !routePlaceIds.contains(p.id)).length
        : 0;
    if (usingRoute) {
      candidates = all.where((p) => routePlaceIds.contains(p.id)).toList();
      if (candidates.isEmpty) {
        return PostalResolution(
          status: PostalResolutionStatus.conflict,
          candidates: all,
          catalogVersion: catalog.version,
          sourceCandidates: all,
          excludedByRouteCount: excluded,
          usedRoute: true,
        );
      }
    }
    // «Navarra Spain» / «Navarra España»: a trailing country is never part of
    // the locality; without it the line is just the province.
    final observed = normalizePostalName(observedLocality ?? '')
        .replaceFirst(RegExp(r'(?:^|\s+)(?:SPAIN|ESPANA|ESPAÑA)$'), '')
        .trim();
    // Independent evidence must not be hidden by a restrictive route profile.
    final exactAll = observed.isEmpty
        ? <PostalPlace>[]
        : all
              .where(
                (p) => [
                  p.locality,
                  ...p.aliases,
                ].map(normalizePostalName).contains(_localityText(observed, p)),
              )
              .toList();
    if (exactAll.isNotEmpty) {
      final ids = exactAll.map((p) => p.id).toSet();
      candidates = candidates.where((p) => ids.contains(p.id)).toList();
      if (candidates.isEmpty) {
        return PostalResolution(
          status: PostalResolutionStatus.conflict,
          candidates: all,
          catalogVersion: catalog.version,
          sourceCandidates: all,
          excludedByRouteCount: excluded,
          usedRoute: usingRoute,
        );
      }
    }
    final street = normalizePostalStreet(observedStreet ?? '');
    final streetAll = street.isEmpty
        ? <PostalPlace>[]
        : all
              .where(
                (p) => p.streetNames.any(
                  (name) => postalStreetAliases(name).contains(street),
                ),
              )
              .toList();
    var usingStreet = false;
    if (streetAll.isNotEmpty) {
      final ids = streetAll.map((p) => p.id).toSet();
      candidates = candidates.where((p) => ids.contains(p.id)).toList();
      usingStreet = true;
      if (candidates.isEmpty) {
        return PostalResolution(
          status: PostalResolutionStatus.conflict,
          candidates: all,
          catalogVersion: catalog.version,
          sourceCandidates: all,
          excludedByRouteCount: excluded,
          usedRoute: usingRoute,
          usedStreet: true,
        );
      }
    }
    if (candidates.length > 1 && observed.isNotEmpty) {
      final exact = candidates
          .where(
            (p) => [
              p.locality,
              ...p.aliases,
            ].map(normalizePostalName).contains(_localityText(observed, p)),
          )
          .toList();
      if (exact.length == 1) {
        candidates = exact;
      }
    }
    // Preserve the supplied table; disputed associations cannot authorize a
    // correction. A route, exact locality or street can select a clean row,
    // while all source alternatives remain visible in the review screen.
    if (candidates.any((p) => p.requiresAddressReview) ||
        (all.any((p) => p.requiresAddressReview) &&
            !usingRoute &&
            exactAll.isEmpty &&
            !usingStreet)) {
      return PostalResolution(
        status: candidates.length > 1
            ? PostalResolutionStatus.ambiguous
            : PostalResolutionStatus.conflict,
        candidates: List.unmodifiable(candidates),
        sourceCandidates: all,
        excludedByRouteCount: excluded,
        catalogVersion: catalog.version,
        usedRoute: usingRoute,
        usedStreet: usingStreet,
      );
    }
    final complete = catalog.completePostalKeys.contains(
      '$country:$postalCode',
    );
    final samePopulation =
        candidates.isNotEmpty &&
        candidates.every(
          (p) =>
              normalizePostalName(p.locality) ==
                  normalizePostalName(candidates.first.locality) &&
              normalizePostalName(p.province) ==
                  normalizePostalName(candidates.first.province),
        );
    if (candidates.length != 1 && !samePopulation) {
      return PostalResolution(
        status: PostalResolutionStatus.ambiguous,
        candidates: List.unmodifiable(candidates),
        catalogVersion: catalog.version,
        sourceCandidates: all,
        excludedByRouteCount: excluded,
        completeForCode: complete,
        usedRoute: usingRoute,
        usedStreet: usingStreet,
      );
    }
    // Postal population may be unique while municipality is unresolved. Never
    // replace one with the other or invent a municipality from the CP alone.
    final first = candidates.first;
    final municipalities = candidates.map((p) => p.municipality).toSet();
    final selected = candidates.length == 1
        ? first
        : PostalPlace(
            id: first.id,
            countryCode: first.countryCode,
            postalCode: first.postalCode,
            locality: first.locality,
            municipality: municipalities.length == 1
                ? municipalities.single
                : '',
            province: first.province,
            source: first.source,
            aliases: first.aliases,
            provinceAliases: first.provinceAliases,
          );
    final aliases = [
      selected.locality,
      ...selected.aliases,
    ].map(normalizePostalName);
    final provinces = [
      selected.province,
      ...selected.provinceAliases,
    ].map(normalizePostalName);
    final localityText = _localityText(observed, selected);
    // OCR may read only a province, or make a minor error in the locality. The
    // catalogue supplies a proposal, never rewrites the raw OCR. A clearly
    // incompatible locality remains a conflict requiring review.
    if (observed.isNotEmpty &&
        !provinces.contains(observed) &&
        !aliases.any((a) => _compatible(localityText, a))) {
      return PostalResolution(
        status: PostalResolutionStatus.conflict,
        candidates: List.unmodifiable(candidates),
        catalogVersion: catalog.version,
        sourceCandidates: all,
        excludedByRouteCount: excluded,
        completeForCode: complete,
        usedRoute: usingRoute,
        usedStreet: usingStreet,
      );
    }
    return PostalResolution(
      status: PostalResolutionStatus.proposal,
      place: selected,
      candidates: List.unmodifiable(candidates),
      catalogVersion: catalog.version,
      sourceCandidates: all,
      excludedByRouteCount: excluded,
      completeForCode: complete,
      usedRoute: usingRoute,
      usedStreet: usingStreet,
    );
  }

  /// OCR may merge the small locality and province printed on the same line.
  /// Remove at most one exact, whole-token province suffix from this reference.
  /// An official full locality name wins; unsupported provinces and extra text
  /// remain in the evidence and therefore still require conflict review.
  static String _localityText(String observed, PostalPlace place) {
    final localNames = [
      place.locality,
      ...place.aliases,
    ].map(normalizePostalName);
    if (localNames.contains(observed)) {
      return observed;
    }
    final provinces =
        [
            place.province,
            ...place.provinceAliases,
          ].map(normalizePostalName).where((p) => p.isNotEmpty).toSet().toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    for (final province in provinces) {
      final suffix = ' $province';
      if (observed.endsWith(suffix)) {
        return observed.substring(0, observed.length - suffix.length).trim();
      }
    }
    return observed;
  }

  static bool _compatible(String a, String b) {
    if (a == b) {
      return true;
    }
    if (a.length < 6 ||
        b.length < 6 ||
        a.length > 80 ||
        b.length > 80 ||
        (a.length - b.length).abs() > 2) {
      return false;
    }
    var previous = List.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final next = List.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final replace = previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
        final insert = next[j - 1] + 1, delete = previous[j] + 1;
        next[j] = replace < insert
            ? (replace < delete ? replace : delete)
            : (insert < delete ? insert : delete);
      }
      previous = next;
    }
    return previous.last <= 2;
  }
}

/// Exact street-key matching, never fuzzy CP or house-number correction.
/// A number is removed only at the end of a street segment, before floor data.
String normalizePostalStreet(String input) {
  var s = input.split(',').first.trim();
  s = s.replaceFirst(RegExp(r'\s+\d{1,5}[A-Za-z]?\s*$'), '');
  s = s.replaceFirst(RegExp(r'^C\s*/\s*', caseSensitive: false), 'CALLE ');
  s = s.replaceFirst(
    RegExp(r'^(?:AVDA|AV)\.?\s+', caseSensitive: false),
    'AVENIDA ',
  );
  return normalizePostalName(s);
}

Set<String> postalStreetAliases(String source) {
  final result = {normalizePostalStreet(source)};
  // CartoCiudad may publish bilingual type and name independently.
  final parts = source.split(' / ');
  if (parts.length == 4) {
    result.add(normalizePostalStreet('${parts[0]} ${parts[2]}'));
    result.add(normalizePostalStreet('${parts[3]} ${parts[1]}'));
  }
  final bilingual = RegExp(r'^([^/]+?)\s*/\s*(\S+)\s+(.+?)\s*/\s*(.+)$')
      .firstMatch(source);
  if (bilingual != null) {
    result.add(normalizePostalStreet('${bilingual[1]} ${bilingual[3]}'));
    result.add(normalizePostalStreet('${bilingual[4]} ${bilingual[2]}'));
  } else if (parts.length == 2) {
    for (final part in parts) {
      if (normalizePostalName(part).split(' ').length >= 2) {
        result.add(normalizePostalStreet(part));
      }
    }
  }
  return result..remove('');
}
