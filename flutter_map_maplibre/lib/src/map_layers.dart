import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_map_maplibre/src/extensions.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre/maplibre.dart';

/// The MapLibre layers that draw [layer] as `flutter_map` does, or null if
/// [layer] is no polyline, polygon or circle layer of `flutter_map`.
///
/// MapLibre draws them on any ground: pitched, on terrain and on a globe.
List<Layer>? mapLibreLayers(Widget layer) => switch (layer) {
  fm.PolylineLayer(:final polylines) => _polylines(polylines),
  fm.PolygonLayer(:final polygons) => _polygons(polygons),
  fm.CircleLayer(:final circles) => _circles(circles),
  _ => null,
};

/// The [WidgetLayer] that shows the markers of [layer] as `flutter_map`
/// does at [zoom], the MapLibre zoom of the camera, or null if [layer] is no
/// [fm.MarkerLayer].
///
/// A marker sized in meters lies flat on the ground at its size at [zoom].
WidgetLayer? mapLibreWidgetLayer(Widget layer, double zoom) {
  if (layer is! fm.MarkerLayer) return null;
  return WidgetLayer(
    key: layer.key,
    allowInteraction: true,
    markers: [
      for (final marker in layer.markers)
        Marker(
          point: marker.point.toPosition(),
          size: switch (marker.useDimensionsInMeters) {
            final constraints? => () {
              final pixels =
                  _pixelsAtZoom0(1, marker.point.latitude) * pow(2, zoom);
              return constraints.constrain(
                Size(marker.width * pixels, marker.height * pixels),
              );
            }(),
            null => Size(marker.width, marker.height),
          },
          // flutter_map aligns the point to the marker the other way round.
          alignment: -(marker.alignment ?? layer.alignment),
          // A flutter_map marker that doesn't counter-rotate turns with the
          // map.
          rotate: !(marker.rotate ?? layer.rotate),
          flat: marker.useDimensionsInMeters != null,
          child: KeyedSubtree(key: marker.key, child: marker.child),
        ),
    ],
  );
}

const _color = 'color';
const _width = 'width';
const _gap = 'gap';

/// The color of the feature property [_color].
final Expression<Color> _colorOfFeature = Expression.get(_color)
    .convertToColor();

/// The width in pixels of the feature property [property]: pixels, or meters
/// on the ground at the zoom of the map if [meters].
Expression<num> _widthOfFeature(String property, {required bool meters}) {
  final width = Expression.get(property).asNumber();
  if (!meters) return width;
  // The property holds the pixels at zoom 0, which double with each level.
  return Expression.interpolate(
    const Interpolation.exponential(2),
    Expression.zoom(),
    {0: width, 24: width * Expression.literal(pow(2, 24))},
  );
}

/// The pixels of [meters] at [latitude] at zoom 0, on 512 pixel tiles.
double _pixelsAtZoom0(double meters, double latitude) =>
    meters * 512 / (earthCircumferenceWgs84 * cos(latitude * pi / 180));

String _css(Color color) =>
    'rgba(${(color.r * 255).round()}, ${(color.g * 255).round()}, '
    '${(color.b * 255).round()}, ${color.a})';

Feature<LineString> _line(
  List<LatLng> points,
  Color color,
  double width, [
  double? gap,
]) => Feature(
  geometry: LineString.from([for (final point in points) point.toPosition()]),
  properties: {_color: _css(color), _width: width, _gap: ?gap},
);

/// The lengths in pixels of the dashes and gaps of [pattern] on a line
/// [width] pixels wide, or null for a solid line.
List<double>? _dashPixels(fm.StrokePattern pattern, double width) {
  if (pattern.segments case final segments?) return segments;
  if (pattern.spacingFactor case final spacing?) {
    // flutter_map puts the centers of the dots spacing widths apart.
    return [width, width * max(spacing - 1, 0)];
  }
  return null;
}

/// [pixels] in widths of a line [width] pixels wide, as MapLibre takes
/// dashes. A line without width draws nothing, so its dashes stay as they
/// are.
List<num>? _inWidths(List<double>? pixels, double width) => switch (pixels) {
  final pixels? when width > 0 => [for (final pixel in pixels) pixel / width],
  _ => pixels,
};

/// Lines that MapLibre draws with one layer: the units of their widths, and
/// the dashes of the lines and of their borders.
typedef _LineGroup = ({
  bool meters,
  List<num>? dashes,
  List<num>? borderDashes,
});

/// Polylines in layers of the same dashes and units, borders below lines.
///
/// A layer only takes lines that follow each other, so the lines keep the
/// order in which `flutter_map` paints them.
List<Layer> _lineLayers(
  Iterable<(_LineGroup, Feature<LineString> line, Feature<LineString>? border)>
  lines,
) {
  final groups =
      <(_LineGroup, List<Feature<LineString>>, List<Feature<LineString>>)>[];
  String? lastKey;
  for (final (group, line, border) in lines) {
    final key = '${group.meters} ${group.dashes} ${group.borderDashes}';
    if (key != lastKey) groups.add((group, [], []));
    lastKey = key;
    final (_, groupLines, borders) = groups.last;
    groupLines.add(line);
    if (border != null) borders.add(border);
  }
  Expression<List<num>>? dashArray(List<num>? dashes) => switch (dashes) {
    final dashes? => Expression.literal(dashes),
    null => null,
  };
  return [
    for (final (group, lines, borders) in groups) ...[
      // The border runs along both sides of a gap as wide as the line, so
      // that a translucent line doesn't show the border through it, as in
      // flutter_map. Its width is in pixels, also on a line in meters.
      if (borders.isNotEmpty)
        PolylineLayer(
          polylines: borders,
          color: _colorOfFeature,
          width: _widthOfFeature(_width, meters: false),
          gapWidth: _widthOfFeature(_gap, meters: group.meters),
          dashArray: dashArray(group.borderDashes),
        ),
      PolylineLayer(
        polylines: lines,
        color: _colorOfFeature,
        width: _widthOfFeature(_width, meters: group.meters),
        dashArray: dashArray(group.dashes),
      ),
    ],
  ];
}

List<Layer> _polylines(List<fm.Polyline> polylines) => _lineLayers([
  for (final polyline in polylines)
    if (polyline.points.length > 1)
      () {
        final meters = polyline.useStrokeWidthInMeter;
        final width = meters
            ? _pixelsAtZoom0(
                polyline.strokeWidth,
                polyline.points.first.latitude,
              )
            : polyline.strokeWidth;
        // flutter_map adds the border in pixels on both sides together.
        final border = polyline.borderStrokeWidth / 2;
        final dashes = _dashPixels(polyline.pattern, polyline.strokeWidth);
        return (
          (
            meters: meters,
            dashes: _inWidths(dashes, polyline.strokeWidth),
            // The border has the dashes of the line.
            borderDashes: border > 0 ? _inWidths(dashes, border) : null,
          ),
          _line(polyline.points, polyline.color, width),
          border > 0
              ? _line(polyline.points, polyline.borderColor, border, width)
              : null,
        );
      }(),
]);

List<Layer> _polygons(List<fm.Polygon> polygons) {
  final fills = <Feature<Polygon>>[];
  final borders = <(_LineGroup, Feature<LineString>, Null)>[];
  for (final polygon in polygons) {
    if (polygon.points.length < 3) continue;
    final holes = polygon.holePointsList ?? const <List<LatLng>>[];
    final rings = [polygon.points, ...holes.where((hole) => hole.length > 2)];
    // MapLibre closes rings that come back to their start.
    List<Geographic> closed(List<LatLng> ring) => [
      for (final point in ring) point.toPosition(),
      if (ring.first != ring.last) ring.first.toPosition(),
    ];
    if (polygon.color case final color?) {
      fills.add(
        Feature(
          geometry: Polygon.from([for (final ring in rings) closed(ring)]),
          properties: {_color: _css(color)},
        ),
      );
    }
    if (polygon.borderStrokeWidth > 0) {
      final group = (
        meters: false,
        dashes: _inWidths(
          _dashPixels(polygon.pattern, polygon.borderStrokeWidth),
          polygon.borderStrokeWidth,
        ),
        borderDashes: null,
      );
      for (final ring
          in polygon.disableHolesBorder ? [polygon.points] : rings) {
        borders.add((
          group,
          Feature(
            geometry: LineString.from(closed(ring)),
            properties: {
              _color: _css(polygon.borderColor),
              _width: polygon.borderStrokeWidth,
            },
          ),
          null,
        ));
      }
    }
  }
  return [
    if (fills.isNotEmpty)
      PolygonLayer(
        polygons: fills,
        color: _colorOfFeature,
        // The fill shows no outline of its own.
        outlineColor: _colorOfFeature,
      ),
    ..._lineLayers(borders),
  ];
}

List<Layer> _circles(List<fm.CircleMarker> circles) {
  final pixels = <Feature<Point>>[];
  final meters = <Feature<Point>>[];
  for (final circle in circles) {
    // flutter_map draws the border half outside of the disk, on top of it
    // or below it; MapLibre draws it outside of the disk.
    final border = circle.borderStrokeWidth / 2;
    final radius = circle.useRadiusInMeter
        ? _pixelsAtZoom0(circle.radius, circle.point.latitude)
        : circle.radius;
    (circle.useRadiusInMeter ? meters : pixels).add(
      Feature(
        geometry: Point(circle.point.toPosition()),
        properties: {
          _color: _css(circle.color),
          _width: radius,
          'border': border,
          'borderColor': _css(circle.borderColor),
        },
      ),
    );
  }
  return [
    for (final (features, inMeters) in [(pixels, false), (meters, true)])
      if (features.isNotEmpty)
        CircleLayer(
          points: features,
          color: _colorOfFeature,
          radius: _widthOfFeature(_width, meters: inMeters),
          strokeWidth: Expression.get('border').asNumber(),
          strokeColor: Expression.get('borderColor').convertToColor(),
        ),
  ];
}
