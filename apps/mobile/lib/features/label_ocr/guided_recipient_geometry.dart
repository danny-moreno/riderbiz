import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../label_models/label_model.dart';

/// The guide is defined in visible screen pixels, then mapped through exactly
/// the same centered BoxFit.cover transform as CoverCameraPreview.
class GuidedRecipientGeometry {
  const GuidedRecipientGeometry(this.viewport, this.previewAspectRatio,
      this.rotation);

  final Size viewport;
  final double previewAspectRatio;
  final int rotation;

  bool get valid => viewport.width.isFinite && viewport.height.isFinite &&
      viewport.width > 0 && viewport.height > 0 &&
      previewAspectRatio.isFinite && previewAspectRatio > 0 &&
      const [0, 90, 180, 270].contains(rotation);

  Rect get frame {
    final width = viewport.width * .88;
    final height = math.min(width * .48, viewport.height * .28);
    return Rect.fromCenter(center: Offset(viewport.width / 2,
        viewport.height * .5), width: width, height: height);
  }

  bool sameView(GuidedRecipientGeometry? other) => other != null &&
      viewport == other.viewport && rotation == other.rotation &&
      (previewAspectRatio - other.previewAspectRatio).abs() < .00001;

  LabelRegion? regionFor({required int width, required int height,
      required int frameRotation}) {
    if (!valid || width < 2 || height < 2 || frameRotation != rotation) {
      return null;
    }
    final upright = frameRotation % 180 == 0
        ? Size(width.toDouble(), height.toDouble())
        : Size(height.toDouble(), width.toDouble());
    // Different preview/analysis crops cannot be aligned from aspect ratios
    // alone. Reject the frame instead of accepting text outside the guide.
    if ((upright.aspectRatio - previewAspectRatio).abs() > .015) return null;
    final scale = math.max(viewport.width / upright.width,
        viewport.height / upright.height);
    final displayed = Size(upright.width * scale, upright.height * scale);
    final dx = (viewport.width - displayed.width) / 2;
    final dy = (viewport.height - displayed.height) / 2;
    final rect = frame;
    final region = LabelRegion((rect.left - dx) / displayed.width,
        (rect.top - dy) / displayed.height,
        rect.width / displayed.width, rect.height / displayed.height);
    return region.valid ? region : null;
  }
}
