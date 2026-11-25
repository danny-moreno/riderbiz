import 'dart:math' as math;
import 'dart:ui';

/// Manufacturer load-floor dimensions; no passenger seats or load-through.
/// The outer silhouette and wheel longitudinal positions remain illustrative.
class VehicleReference {
  const VehicleReference(
    this.id,
    this.name,
    this.lengthMm,
    this.widthMm,
    this.wheelGapMm,
    this.source,
  );
  final String id, name, source;
  final int lengthMm, widthMm, wheelGapMm;

  static const fordSource =
      'https://media.ford.com/content/dam/fordmedia/Europe/documents/productReleases/E-TransitCustom/TransitCustom_specsheet_EU_June2024_EU.pdf';
  static const renaultSource =
      'https://empresas.renault.es/comerciales/trafic-furgon/medidas.html';
  static const renaultWidthSource =
      'https://cdn.group.renault.com/ren/es/modelos/trafic-furgon/catalogo/catalogo_trafic.pdf.asset.pdf/5c2cb89bfe.pdf';
  static const presets = [
    VehicleReference(
      'ford-custom-l2',
      'Ford Transit Custom L2H1',
      3002,
      1777,
      1392,
      fordSource,
    ),
    VehicleReference(
      'ford-custom-l1',
      'Ford Transit Custom L1H1',
      2602,
      1777,
      1392,
      fordSource,
    ),
    VehicleReference(
      'renault-trafic-l2',
      'Renault Trafic L2H1',
      2937,
      1662,
      1268,
      renaultSource,
    ),
    VehicleReference(
      'renault-trafic-l1',
      'Renault Trafic L1H1',
      2537,
      1662,
      1268,
      renaultSource,
    ),
  ];
  static VehicleReference fromSetup(Map<String, dynamic> setup) {
    final saved = setup['vehicleLayout'];
    if (saved is! Map) return presets.first;
    final known = presets.where((p) => p.id == saved['model']).firstOrNull;
    if (known != null) return known;
    final length = saved['lengthMm'], width = saved['widthMm'], gap = saved['wheelGapMm'];
    final id = saved['model'];
    if (id is String && id.trim().isNotEmpty &&
        length is num && length.isFinite && length > 0 &&
        width is num && width.isFinite && width > 0 &&
        gap is num && gap.isFinite && gap > 0 && gap <= width &&
        length.round() > 0 && width.round() > 0 && gap.round() > 0) {
      return VehicleReference(id, saved['name'] is String ? saved['name'] as String : id,
        length.round(), width.round(), gap.round(), saved['source'] is String ? saved['source'] as String : '');
    }
    return presets.first;
  }

  static List<VehicleReference> optionsForSetup(Map<String, dynamic> setup) {
    final saved = fromSetup(setup);
    return [ ...presets, if (!presets.any((model) => model.id == saved.id)) saved ];
  }

  Map<String, dynamic> toJson() => {
    'model': id,
    'name': name,
    'source': source,
    'lengthMm': lengthMm,
    'widthMm': widthMm,
    'wheelGapMm': wheelGapMm,
    'referenceOnly': true,
  };

  Rect cargoBounds(Size size) {
    final factor = math.min(size.width / (widthMm * 1.5), size.height * .59 / lengthMm);
    final floorWidth = widthMm * factor, floorHeight = lengthMm * factor;
    final drawingHeight = floorHeight / .59;
    return Rect.fromLTWH((size.width - floorWidth) / 2,
      (size.height - drawingHeight) / 2 + drawingHeight * .29, floorWidth, floorHeight);
  }
}
