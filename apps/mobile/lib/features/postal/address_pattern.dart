import 'postal_resolver.dart';

/// Spanish delivery addresses follow one pattern: street name, portal number
/// and then floor/door, separated by commas, spaces or «·». The portal is the
/// first number that is followed only by floor or door tokens, so a number
/// inside the street name ("Calle 2 de Mayo 5") is not taken as the portal.
/// Numbers are only split here, never corrected.
({String name, String portal, String floor}) addressPattern(String address) {
  // «n°7», «nº 7», «n.º 7», «núm. 7» and a bare «n7» / «N 7» (the degree
  // sign lost by OCR): the number marker belongs to the portal. Only a lone
  // «n» directly before digits counts, so street names starting with N
  // («Navas 7», «Noain 3») are never touched.
  final unmarked = address.trim().replaceAll(
      RegExp(r'(?<![A-Za-zÁÉÍÓÚÑáéíóúñ])(?:n\.?\s?[º°oª]\.?|num\.?|núm\.?|numero|número|n)\s*(?=\d)',
          caseSensitive: false), ' ');
  final tokens = unmarked.split(RegExp(r'[\s,·]+')).where((t) => t.isNotEmpty).toList();
  String plain(String t) => normalizePostalName(t).toUpperCase();
  final portal = RegExp(r'^\d{1,4}[A-Z]?$');
  final unit = RegExp(r'^(?:\d{1,3}[ºª°.]?[A-Z]?|[ºª°]?[A-Z]|\d{1,3}[ºª°][A-Z]?|'
      r'PISO|PLANTA|PL|PTA|PUERTA|PT|DCHA|DCHO|DERECHA|IZDA|IZDO|IZQ|IZQUIERDA|BAJO|BAJA|'
      r'ATICO|ESC|ESCALERA|BLOQUE|BL|LOCAL|ENTREPLANTA|EXT|INT|CENTRO|DPTO|PRAL|PRINCIPAL)\.?$');
  for (var i = 1; i < tokens.length; i++) {
    final raw = tokens[i].toUpperCase();
    if (!portal.hasMatch(plain(tokens[i]))) continue;
    final rest = tokens.sublist(i + 1);
    bool isUnit(String t) {
      final u = t.toUpperCase().replaceAll('-', '');
      return unit.hasMatch(u) || unit.hasMatch(plain(t)) || unit.hasMatch(plain(u));
    }
    if (rest.every(isUnit)) {
      return (name: tokens.sublist(0, i).join(' '), portal: raw, floor: rest.join(' '));
    }
  }
  return (name: tokens.join(' '), portal: '', floor: '');
}

/// True when a read street cannot be routed: there is no portal number, or
/// the "street" is only the locality (a label printed without its street).
/// The rider must correct it while the label is still in hand.
bool streetNeedsReview(String street, String locality) {
  final p = addressPattern(street);
  if (p.portal.isEmpty) return true;
  final name = normalizePostalName(p.name).toUpperCase().trim();
  final place = normalizePostalName(locality).toUpperCase().trim();
  if (RegExp(r'\p{L}', unicode: true).allMatches(name).length < 3) return true;
  return place.isNotEmpty && (name == place || place.split('/').map((s) => s.trim()).contains(name));
}

/// Floor/door printed after a locality that took the place of the street.
String printedUnit(String printed, String locality) {
  final place = normalizePostalName(locality).toUpperCase();
  final tokens = printed.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  while (tokens.isNotEmpty &&
      place.split(RegExp(r'[\s/]+')).contains(normalizePostalName(tokens.first).toUpperCase())) {
    tokens.removeAt(0);
  }
  return tokens.join(' ');
}

const _provinces = {
  'A CORUNA', 'CORUNA', 'ALAVA', 'ARABA', 'ALBACETE', 'ALICANTE', 'ALACANT', 'ALMERIA', 'ASTURIAS', 'AVILA', 'BADAJOZ',
  'BALEARES', 'ILLES BALEARS', 'BARCELONA', 'BIZKAIA', 'VIZCAYA', 'BURGOS', 'CACERES', 'CADIZ', 'CANTABRIA',
  'CASTELLON', 'CASTELLO', 'CEUTA', 'CIUDAD REAL', 'CORDOBA', 'CUENCA', 'GIPUZKOA', 'GUIPUZCOA', 'GIRONA', 'GERONA',
  'GRANADA', 'GUADALAJARA', 'HUELVA', 'HUESCA', 'JAEN', 'LA RIOJA', 'RIOJA', 'LAS PALMAS', 'LEON', 'LLEIDA', 'LERIDA',
  'LUGO', 'MADRID', 'MALAGA', 'MELILLA', 'MURCIA', 'NAVARRA', 'NAFARROA', 'OURENSE', 'ORENSE', 'PALENCIA',
  'PONTEVEDRA', 'SALAMANCA', 'SANTA CRUZ DE TENERIFE', 'TENERIFE', 'SEGOVIA', 'SEVILLA', 'SORIA', 'TARRAGONA',
  'TERUEL', 'TOLEDO', 'VALENCIA', 'VALLADOLID', 'ZAMORA', 'ZARAGOZA',
};

/// Locality and province printed after the street when the label has no
/// postcode («Villava / NAVARRA», «Navarra España»). Country words are
/// ignored. Only text from the recipient block is used.
({String locality, String province}) placeAfterStreet(String text, String street) {
  final lines = text.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final at = lines.indexWhere((l) => normalizePostalName(l) == normalizePostalName(street) ||
      normalizePostalName(l).contains(normalizePostalName(street)));
  if (at < 0) return (locality: '', province: '');
  var locality = '', province = '';
  for (final line in lines.skip(at + 1).take(3)) {
    if (RegExp(r'\d').hasMatch(line)) break;
    var plain = normalizePostalName(line).toUpperCase()
        .replaceAll(RegExp(r'\b(ESPANA|SPAIN|ES)\b'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (plain.isEmpty) continue;
    final found = _provinces.where((p) => plain == p || plain.endsWith(' $p')).firstOrNull;
    if (found != null) {
      province = found;
      final rest = plain.substring(0, plain.length - found.length).trim();
      if (rest.isNotEmpty && locality.isEmpty) locality = rest;
      break;
    }
    if (locality.isEmpty) locality = line.replaceAll(RegExp(r'\s*-\s*$'), '').trim();
  }
  return (locality: locality, province: province);
}

/// A floor read as a digit and a 0 («10», «20») is often a misread door
/// letter: «1D» printed in small type reads «10». RiderBiz never takes it as
/// certain: it returns the likely alternative to show beside it, so the
/// rider checks it on the label. Null when the floor is not in doubt.
String? doubtfulFloor(String floor) {
  final f = floor.trim().toUpperCase().replaceAll(RegExp(r'[ºª°.\s-]'), '');
  final m = RegExp(r'^([1-9])0$').firstMatch(f);
  return m == null ? null : '${m[1]}D';
}

/// The street line with its floor/door replaced (street name and portal kept).
String streetWithFloor(String street, String floor) {
  final p = addressPattern(street);
  if (p.portal.isEmpty) return street;
  return '${p.name} ${p.portal}, ${floor.trim()}';
}
