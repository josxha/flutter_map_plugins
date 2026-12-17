import 'dart:math';

import 'package:flutter/widgets.dart';

/// A perspective transform of the plane, as a 3x3 matrix in row order: how a
/// camera that is pitched or rolled draws flat ground.
extension type const Homography._(List<double> _h) {
  /// The transform that moves each of the four [from] points to the [to]
  /// point at the same index, or null if three of them lie on one line.
  static Homography? fromPoints(List<Offset> from, List<Offset> to) {
    assert(from.length == 4 && to.length == 4, 'Four points each');
    // h0 x + h1 y + h2 - h6 x X - h7 y X = X, and the same for Y.
    final rows = <List<double>>[
      for (var i = 0; i < 4; i++) ...[
        [
          from[i].dx,
          from[i].dy,
          1,
          0,
          0,
          0,
          -from[i].dx * to[i].dx,
          -from[i].dy * to[i].dx,
          to[i].dx,
        ],
        [
          0,
          0,
          0,
          from[i].dx,
          from[i].dy,
          1,
          -from[i].dx * to[i].dy,
          -from[i].dy * to[i].dy,
          to[i].dy,
        ],
      ],
    ];
    final solution = _solve(rows);
    return solution == null ? null : Homography._([...solution, 1]);
  }

  /// Where the transform moves [point], or null if it lies on or beyond the
  /// horizon.
  Offset? apply(Offset point) {
    final w = _h[6] * point.dx + _h[7] * point.dy + _h[8];
    if (!(w > 0)) return null;
    return Offset(
      (_h[0] * point.dx + _h[1] * point.dy + _h[2]) / w,
      (_h[3] * point.dx + _h[4] * point.dy + _h[5]) / w,
    );
  }

  /// The inverse transform, or null if there is none.
  Homography? get inverse {
    final [a, b, c, d, e, f, g, h, i] = _h;
    final det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g);
    if (det.abs() < 1e-12) return null;
    final inverse = [
      (e * i - f * h) / det,
      (c * h - b * i) / det,
      (b * f - c * e) / det,
      (f * g - d * i) / det,
      (a * i - c * g) / det,
      (c * d - a * f) / det,
      (d * h - e * g) / det,
      (b * g - a * h) / det,
      (a * e - b * d) / det,
    ];
    // Not scaled to a last entry of 1, which keeps the sign that tells the
    // ground in front of the camera from what lies behind it.
    return Homography._(inverse);
  }

  /// This transform of points moved by [offset] first.
  Homography translated(Offset offset) => Homography._([
    _h[0],
    _h[1],
    _h[0] * offset.dx + _h[1] * offset.dy + _h[2],
    _h[3],
    _h[4],
    _h[3] * offset.dx + _h[4] * offset.dy + _h[5],
    _h[6],
    _h[7],
    _h[6] * offset.dx + _h[7] * offset.dy + _h[8],
  ]);

  /// The transform as a [Matrix4] of Flutter's [Canvas] and `Transform`.
  Matrix4 toMatrix4() => Matrix4.identity()
    ..setEntry(0, 0, _h[0])
    ..setEntry(0, 1, _h[1])
    ..setEntry(0, 3, _h[2])
    ..setEntry(1, 0, _h[3])
    ..setEntry(1, 1, _h[4])
    ..setEntry(1, 3, _h[5])
    ..setEntry(3, 0, _h[6])
    ..setEntry(3, 1, _h[7])
    ..setEntry(3, 3, _h[8]);
}

/// Solves the linear system of the augmented [rows] by Gaussian elimination,
/// or returns null if it has no single solution.
List<double>? _solve(List<List<double>> rows) {
  final n = rows.length;
  for (var col = 0; col < n; col++) {
    var pivot = col;
    for (var row = col + 1; row < n; row++) {
      if (rows[row][col].abs() > rows[pivot][col].abs()) pivot = row;
    }
    if (rows[pivot][col].abs() < 1e-12) return null;
    final swap = rows[col];
    rows[col] = rows[pivot];
    rows[pivot] = swap;
    for (var row = 0; row < n; row++) {
      if (row == col) continue;
      final factor = rows[row][col] / rows[col][col];
      if (factor == 0) continue;
      for (var k = col; k <= n; k++) {
        rows[row][k] -= factor * rows[col][k];
      }
    }
  }
  return [for (var i = 0; i < n; i++) rows[i][n] / rows[i][i]];
}

/// The area of flat ground, in the coordinates that [toScreen] moves to the
/// screen, that a screen of [size] shows: at most [limit] times the size of
/// the screen beyond each of its edges, which also stands for the ground
/// near the horizon.
Rect visibleGround(Homography toScreen, Size size, {double limit = 2}) {
  final screen = Offset.zero & size;
  final bounds = Rect.fromLTRB(
    -limit * size.width,
    -limit * size.height,
    (1 + limit) * size.width,
    (1 + limit) * size.height,
  );
  final toGround = toScreen.inverse;
  if (toGround == null) return bounds;
  final corners = [
    screen.topLeft,
    screen.topRight,
    screen.bottomLeft,
    screen.bottomRight,
  ].map(toGround.apply).toList();
  if (corners.any((corner) => corner == null)) return bounds;
  final xs = corners.map((corner) => corner!.dx);
  final ys = corners.map((corner) => corner!.dy);
  return Rect.fromLTRB(
    max(xs.reduce(min), bounds.left),
    max(ys.reduce(min), bounds.top),
    min(xs.reduce(max), bounds.right),
    min(ys.reduce(max), bounds.bottom),
  );
}
