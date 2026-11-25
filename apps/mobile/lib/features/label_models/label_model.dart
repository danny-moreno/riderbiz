import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../operator_identification/operator_evidence.dart';

class LabelRegion {
  const LabelRegion(this.x, this.y, this.width, this.height);
  final double x, y, width, height;
  double get right => x + width;
  double get bottom => y + height;
  bool get valid =>
      [x, y, width, height].every((v) => v.isFinite) &&
      x >= 0 &&
      y >= 0 &&
      width >= .015 &&
      height >= .015 &&
      right <= 1.000001 &&
      bottom <= 1.000001;
  bool intersects(LabelRegion other) =>
      x < other.right &&
      right > other.x &&
      y < other.bottom &&
      bottom > other.y;
  bool contains(double px, double py) =>
      px >= x && px <= right && py >= y && py <= bottom;
  LabelRegion inside(LabelRegion parent) => LabelRegion(
    parent.x + x * parent.width,
    parent.y + y * parent.height,
    width * parent.width,
    height * parent.height,
  );
  List<double> toJson() => [x, y, width, height];
  static LabelRegion fromJson(dynamic raw) {
    if (raw is! List || raw.length != 4 || raw.any((v) => v is! num)) {
      throw const FormatException('Invalid label region.');
    }
    final r = LabelRegion(
      (raw[0] as num).toDouble(),
      (raw[1] as num).toDouble(),
      (raw[2] as num).toDouble(),
      (raw[3] as num).toDouble(),
    );
    if (!r.valid) throw const FormatException('Invalid label region.');
    return r;
  }

  static LabelRegion union(Iterable<LabelRegion> regions) {
    final list = regions.toList();
    final left = list.map((r) => r.x).reduce(math.min),
        top = list.map((r) => r.y).reduce(math.min);
    final right = list.map((r) => r.right).reduce(math.max),
        bottom = list.map((r) => r.bottom).reduce(math.max);
    final pad = .015;
    final x = math.max(0.0, left - pad), y = math.max(0.0, top - pad);
    return LabelRegion(
      x,
      y,
      math.min(1.0, right + pad) - x,
      math.min(1.0, bottom + pad) - y,
    );
  }
}

class LearnedLabelModel {
  LearnedLabelModel({
    required this.id,
    required this.name,
    required this.brandId,
    required this.aspect,
    required Map<String, LabelRegion> regions,
    required Uint8List signature,
  }) : regions = Map.unmodifiable(regions),
       signature = Uint8List.fromList(signature) {
    validate();
  }
  static const columns = 16, rows = 24, signatureSize = columns * rows;
  final String id, name, brandId;
  final double aspect;
  final Map<String, LabelRegion> regions;
  final Uint8List signature;
  static const deliveryFields = {'recipient', 'street', 'destination'};
  LabelRegion get delivery => LabelRegion.union(
    regions.entries
        .where((e) => deliveryFields.contains(e.key))
        .map((e) => e.value),
  );
  List<LabelRegion> get masks => [
    delivery,
    ...regions.entries
        .where((e) => e.key.startsWith('ignore_'))
        .map((e) => e.value),
  ];
  void validate() {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,80}$').hasMatch(id) ||
        name.trim().isEmpty ||
        name.length > 60 ||
        !visibleOperatorBrands.any((b) => b.id == brandId) ||
        !aspect.isFinite ||
        aspect < .2 ||
        aspect > 5 ||
        signature.length != signatureSize ||
        regions.keys.toSet().difference({
          'recipient',
          'street',
          'destination',
          'ignore_1',
          'ignore_2',
          'ignore_3',
          'ignore_4',
          'ignore_5',
          'ignore_6',
          'ignore_7',
          'ignore_8',
        }).isNotEmpty ||
        !regions.keys.toSet().containsAll({
          'recipient',
          'street',
          'destination',
        }) ||
        regions.values.any((r) => !r.valid)) {
      throw const FormatException('Invalid learned label model.');
    }
    var available = 0, ink = 0;
    final mask = masks;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        final cell = LabelRegion(x / columns, y / rows, 1 / columns, 1 / rows);
        final hidden = mask.any((r) => r.intersects(cell));
        if (hidden && signature[y * columns + x] != 0) {
          throw const FormatException('Private label field in signature.');
        }
        if (!hidden) {
          available++;
          ink += signature[y * columns + x];
        }
      }
    }
    if (available < signatureSize * .2 || ink < 600) {
      throw const FormatException('Insufficient static label design.');
    }
  }

  Map<String, Object> toJson() => {
    'schema': 1,
    'id': id,
    'name': name,
    'brandId': brandId,
    'aspect': aspect,
    'regions': {for (final e in regions.entries) e.key: e.value.toJson()},
    'signature': base64Encode(signature),
  };
  factory LearnedLabelModel.fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic> ||
        raw['schema'] != 1 ||
        raw['id'] is! String ||
        raw['name'] is! String ||
        raw['brandId'] is! String ||
        raw['aspect'] is! num ||
        raw['regions'] is! Map<String, dynamic> ||
        raw['signature'] is! String ||
        (raw['signature'] as String).length > 1024 ||
        raw.keys.toSet().difference({
          'schema',
          'id',
          'name',
          'brandId',
          'aspect',
          'regions',
          'signature',
        }).isNotEmpty) {
      throw const FormatException('Invalid label model JSON.');
    }
    return LearnedLabelModel(
      id: raw['id'] as String,
      name: raw['name'] as String,
      brandId: raw['brandId'] as String,
      aspect: (raw['aspect'] as num).toDouble(),
      regions: {
        for (final e in (raw['regions'] as Map<String, dynamic>).entries)
          e.key: LabelRegion.fromJson(e.value),
      },
      signature: base64Decode(raw['signature'] as String),
    );
  }
}

class LabelModelStore {
  LabelModelStore({required this.read, required this.write});
  final Future<String?> Function() read;
  final Future<void> Function(String) write;
  static const key = 'riderbiz.ocr.learned_label_models.v1';
  static void validateList(List<LearnedLabelModel> models) {
    if (models.length > 16 ||
        models.map((m) => m.id).toSet().length != models.length) {
      throw const FormatException('Label model catalog limit.');
    }
    for (final m in models) {
      m.validate();
    }
  }

  Future<List<LearnedLabelModel>> load() async {
    final text = await read();
    if (text == null) return const [];
    if (text.length > 100000) {
      throw const FormatException('Label catalog too large.');
    }
    final raw = jsonDecode(text);
    if (raw is! Map ||
        raw.length != 2 ||
        raw['schema'] != 1 ||
        raw['models'] is! List ||
        (raw['models'] as List).length > 16) {
      throw const FormatException('Unsupported label catalog.');
    }
    final models = (raw['models'] as List)
        .map(LearnedLabelModel.fromJson)
        .toList();
    validateList(models);
    return List.unmodifiable(models);
  }

  Future<void> save(List<LearnedLabelModel> models) async {
    validateList(models);
    await write(
      jsonEncode({
        'schema': 1,
        'models': models.map((m) => m.toJson()).toList(),
      }),
    );
  }
}
