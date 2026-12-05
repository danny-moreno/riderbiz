import 'dart:isolate';
import 'dart:math' as math;

import 'dart:typed_data';

import '../label_models/label_model.dart';
import '../label_models/template_nv21_input.dart';

/// Long side of the operator-context crop (pixels).
const guidedContextLongSide = 720;

/// Keeps the recipient crop at native resolution. A second, smaller image
/// masks that crop and is used exclusively to identify current operator text.
class GuidedRecipientInput {
  const GuidedRecipientInput(this.recipient, this.operatorContext);
  final TemplateNv21Input recipient, operatorContext;

  void clear() {
    recipient.clear();
    operatorContext.clear();
  }

  static Future<GuidedRecipientInput> prepareOffThread(Uint8List bytes, {
    required int width, required int height, required int rowStride,
    required int rotation, required LabelRegion region, required bool enhance,
    int contextLongSide = guidedContextLongSide,
  }) => Isolate.run(() {
    try {
      return prepare(bytes, width: width, height: height, rowStride: rowStride,
          rotation: rotation, region: region, enhance: enhance, contextLongSide: contextLongSide);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  });

  static GuidedRecipientInput prepare(Uint8List bytes, {
    required int width, required int height, required int rowStride,
    required int rotation, required LabelRegion region, bool enhance = false,
    int contextLongSide = guidedContextLongSide,
  }) {
    if (width < 2 || height < 2 || width.isOdd || height.isOdd ||
        rowStride < width || rowStride.isOdd || math.max(width, height) > 1920 ||
        !region.valid || !const [0, 90, 180, 270].contains(rotation) ||
        bytes.length < rowStride * height * 3 ~/ 2) {
      throw ArgumentError('Unsupported guided NV21 geometry.');
    }
    final needsPacking = rowStride != width;
    final packed = needsPacking ? Uint8List(width * height * 3 ~/ 2) : bytes;
    TemplateNv21Input? recipient;
    Uint8List? context;
    try {
      if (needsPacking) {
        for (var y = 0; y < height; y++) {
          packed.setRange(y * width, (y + 1) * width, bytes, y * rowStride);
        }
        for (var y = 0; y < height ~/ 2; y++) {
          packed.setRange(width * height + y * width,
              width * height + (y + 1) * width,
              bytes, rowStride * height + y * rowStride);
        }
      }
      recipient = TemplateNv21Input.prepare(packed, width: width,
          height: height, rotation: rotation, region: region, enhance: enhance);
      // The context only looks for the carrier's name or logo line. ML Kit
      // runs the recipient and context passes one after the other, so this
      // crop's size adds directly to every frame: 720 px instead of 960 px
      // (about 44 % fewer pixels).
      final scale = math.min(1.0, contextLongSide / math.max(width, height));
      final w = math.max(2, (width * scale).floor() ~/ 2 * 2);
      final h = math.max(2, (height * scale).floor() ~/ 2 * 2);
      context = Uint8List(w * h * 3 ~/ 2)..fillRange(w * h, w * h * 3 ~/ 2, 128);
      // Expand the mask by a source pixel to cover the same rounded-even crop
      // boundaries used for NV21 chroma. Destination text never identifies a carrier.
      final rawBounds = switch (rotation) {
        90 => (region.y, 1 - region.right, region.bottom, 1 - region.x),
        180 => (1 - region.right, 1 - region.bottom, 1 - region.x, 1 - region.y),
        270 => (1 - region.bottom, region.x, 1 - region.y, region.right),
        _ => (region.x, region.y, region.right, region.bottom),
      };
      final left = (rawBounds.$1 * width).floor() ~/ 2 * 2;
      final top = (rawBounds.$2 * height).floor() ~/ 2 * 2;
      final right = ((rawBounds.$3 * width).ceil() + 1) ~/ 2 * 2;
      final bottom = ((rawBounds.$4 * height).ceil() + 1) ~/ 2 * 2;
      // Nearest-neighbour source coordinates are the same for every row.
      final columns = w == width ? null : Uint16List(w);
      if (columns != null) {
        for (var x = 0; x < w; x++) {
          columns[x] = x * width ~/ w;
        }
      }
      // First output column sampling at or beyond each source boundary.
      final maskStart = (left.clamp(0, width) * w + width - 1) ~/ width;
      final maskEnd = (right.clamp(0, width) * w + width - 1) ~/ width;
      for (var y = 0; y < h; y++) {
        final sy = y * height ~/ h;
        final sourceRow = sy * width;
        final outputRow = y * w;
        if (columns == null) {
          context.setRange(outputRow, outputRow + w, packed, sourceRow);
        } else {
          for (var x = 0; x < w; x++) {
            context[outputRow + x] = packed[sourceRow + columns[x]];
          }
        }
        if (sy >= top && sy < bottom) {
          context.fillRange(outputRow + maskStart, outputRow + maskEnd, 255);
        }
      }
      return GuidedRecipientInput(recipient,
          TemplateNv21Input(context, w, h, rotation));
    } catch (_) {
      recipient?.clear();
      if (context != null) context.fillRange(0, context.length, 0);
      rethrow;
    } finally {
      if (needsPacking) packed.fillRange(0, packed.length, 0);
    }
  }
}
