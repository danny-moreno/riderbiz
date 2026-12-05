import 'dart:typed_data';

import '../label_models/label_model.dart';

/// Follows the label under the reading box between OCR frames (Danny,
/// 01/12/2026: the outlines did not follow the street and postcode when the
/// phone moved). OCR takes ~0.4 s per frame; this measures, on every camera
/// frame, how far the picture under the box moved, so the outlines of an
/// older OCR frame are drawn where that text is now.
///
/// Cost: a coarse grid of luma samples (no copy of the image) compared at a
/// few shifts, about a millisecond per frame. Only brightness samples are
/// kept, for one frame, and never leave this object.
class BoxMotionTracker {
  BoxMotionTracker({this.cols = 64, this.rows = 32, this.searchX = 8, this.searchY = 6});
  final int cols, rows, searchX, searchY;

  // Shifts are measured against a key frame, not frame to frame, so small
  // per-frame moves (a few pixels) add up instead of rounding to zero.
  Uint8List? _key;
  LabelRegion? _keyArea;
  double _keyX = 0, _keyY = 0; // shift of the key frame
  double _x = 0, _y = 0; // shift of the latest frame, normalized to the upright frame
  int _seq = 0;
  final _history = <int, (double, double)>{};

  int get sequence => _seq;

  /// Accumulated shift between frame [fromSeq] and the latest frame, in the
  /// upright frame's normalized units. Zero when that frame is no longer known.
  (double, double) shiftSince(int fromSeq) {
    final from = _history[fromSeq];
    if (from == null) return (0, 0);
    return (_x - from.$1, _y - from.$2);
  }

  void reset() {
    _key = null;
    _keyArea = null;
    _history.clear();
    _x = _y = _keyX = _keyY = 0;
  }

  /// One camera frame (NV21 luma plane). Returns its sequence number.
  int track(Uint8List luma, {required int width, required int height, required int rowStride,
      required int rotation, required LabelRegion region}) {
    _seq++;
    // The area followed: the box with a margin, inside the picture.
    final left = (region.x - region.width * .1).clamp(0.0, 1.0);
    final top = (region.y - region.height * .2).clamp(0.0, 1.0);
    final right = (region.right + region.width * .1).clamp(0.0, 1.0);
    final bottom = (region.bottom + region.height * .2).clamp(0.0, 1.0);
    final area = LabelRegion(left, top, right - left, bottom - top);
    final uw = rotation % 180 == 0 ? width : height, uh = rotation % 180 == 0 ? height : width;
    int at(double u, double v) {
      final ux = (u * uw).floor().clamp(0, uw - 1), uy = (v * uh).floor().clamp(0, uh - 1);
      final (rx, ry) = switch (rotation) {
        90 => (uy, height - 1 - ux),
        180 => (width - 1 - ux, height - 1 - uy),
        270 => (width - 1 - uy, ux),
        _ => (ux, uy),
      };
      final i = ry * rowStride + rx;
      return i >= 0 && i < luma.length ? luma[i] : 0;
    }
    // Each cell is the mean of 3x3 samples inside it: small print averages
    // out instead of flickering between frames.
    final grid = Uint8List(cols * rows);
    final cw = area.width / cols, ch = area.height / rows;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        var sum = 0;
        for (var j = 0; j < 3; j++) {
          for (var i = 0; i < 3; i++) {
            sum += at(area.x + (c + (i + .5) / 3) * cw, area.y + (r + (j + .5) / 3) * ch);
          }
        }
        grid[r * cols + c] = sum ~/ 9;
      }
    }
    final key = _key, keyArea = _keyArea;
    if (key == null || keyArea == null || keyArea.x != area.x || keyArea.y != area.y ||
        keyArea.width != area.width || keyArea.height != area.height) {
      _key = grid;
      _keyArea = area;
      _keyX = _x;
      _keyY = _y;
    } else {
      final shift = _bestShift(key, grid);
      if (shift != null) {
        _x = _keyX + shift.$1 * cw;
        _y = _keyY + shift.$2 * ch;
        // Far from the key frame: this frame becomes the key.
        if (shift.$1.abs() > searchX * .6 || shift.$2.abs() > searchY * .6) {
          _key = grid;
          _keyX = _x;
          _keyY = _y;
        }
      }
    }
    _history[_seq] = (_x, _y);
    _history.remove(_seq - 90); // about 3 s of frames
    return _seq;
  }

  /// Shift (in cells, with sub-cell precision) that maps [a] onto [b]:
  /// content at (c, r) in [a] is at (c + dx, r + dy) in [b]. Null when the
  /// picture has no texture to follow.
  (double, double)? _bestShift(Uint8List a, Uint8List b) {
    final w = 2 * searchX + 1;
    final costs = List<int>.filled(w * (2 * searchY + 1), 0);
    var best = -1, bx = 0, by = 0;
    for (var dy = -searchY; dy <= searchY; dy++) {
      for (var dx = -searchX; dx <= searchX; dx++) {
        var sum = 0;
        for (var r = searchY; r < rows - searchY; r++) {
          final ra = r * cols, rb = (r + dy) * cols + dx;
          for (var c = searchX; c < cols - searchX; c++) {
            final d = a[ra + c] - b[rb + c];
            sum += d < 0 ? -d : d;
          }
        }
        costs[(dy + searchY) * w + dx + searchX] = sum;
        if (best < 0 || sum < best) {
          best = sum;
          bx = dx;
          by = dy;
        }
      }
    }
    final n = (rows - 2 * searchY) * (cols - 2 * searchX);
    final worst = costs.reduce((p, q) => p > q ? p : q);
    if (n == 0 || worst - best < n * 3) return null; // flat: nothing to follow
    double refine(int m, int c0, int p) {
      final d = m - 2 * c0 + p;
      return d <= 0 ? 0 : ((m - p) / (2 * d)).clamp(-.5, .5);
    }
    final i = (by + searchY) * w + bx + searchX;
    final fx = bx.abs() < searchX ? refine(costs[i - 1], costs[i], costs[i + 1]) : 0.0;
    final fy = by.abs() < searchY ? refine(costs[i - w], costs[i], costs[i + w]) : 0.0;
    return (bx + fx, by + fy);
  }
}
