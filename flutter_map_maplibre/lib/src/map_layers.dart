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

/// The color of the feature property [_color].
final Expression<Color> _colorOfFeature = Expression.get(_color)
    .convertToColor();

/// The width in pixels of the feature property [_width]: pixels, or meters
/// on the ground at the zoom of the map if [meters].
Expression<num> _widthOfFeature({required bool meters}) {
  final width = Expression.get(_width).asNumber();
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

Feature<LineString> _line(List<LatLng> points, Color color, double width) =>
    Feature(
      geometry: LineString.from([
        for (final point in points) point.toPosition(),
      ]),
      properties: {_color: _css(color), _width: width},
    );

/// The dashes of [pattern] in line widths, as MapLibre takes them, for a
/// line [width] pixels wide, or null for a solid line.
List<num>? _dashes(fm.StrokePattern pattern, double width) {
  if (pattern.segments case final segments?) {
    return [for (final segment in segments) segment / max(width, 1)];
  }
  if (pattern.spacingFactor case final spacing?) return [1, spacing];
  return null;
}

/// Lines that MapLibre draws with one layer.
typedef _LineGroup = ({bool meters, List<num>? dashes});

/// Polylines in layers of the same dashes and units, borders below lines.
List<Layer> _lineLayers(
  Iterable<(_LineGroup, Feature<LineString> line, Feature<LineString>? border)>
  lines,
) {
  final groups =
      <
        String,
        (_LineGroup, List<Feature<LineString>>, List<Feature<LineString>>)
      >{};
  for (final (group, line, border) in lines) {
    final (_, groupLines, borders) = groups.putIfAbsent(
      '${group.meters} ${group.dashes}',
      () => (group, [], []),
    );
    groupLines.add(line);
    if (border != null) borders.add(border);
  }
  return [
    for (final (group, lines, borders) in groups.values) ...[
      if (borders.isNotEmpty)
        PolylineLayer(
          polylines: borders,
          color: _colorOfFeature,
          width: _widthOfFeature(meters: group.meters),
        ),
      PolylineLayer(
        polylines: lines,
        color: _colorOfFeature,
        width: _widthOfFeature(meters: group.meters),
        dashArray: switch (group.dashes) {
          final dashes? => Expression.literal(dashes),
          null => null,
        },
      ),
    ],
  ];
}

List<Layer> _polylines(List<fm.Polyline> polylines) => _lineLayers([
  for (final polyline in polylines)
    if (polyline.points.length > 1)
      () {
        final meters = polyline.useStrokeWidthInMeter;
        double width(double w) =>
            meters ? _pixelsAtZoom0(w, polyline.points.first.latitude) : w;
        return (
          (
            meters: meters,
            dashes: _dashes(polyline.pattern, polyline.strokeWidth),
          ),
          _line(polyline.points, polyline.color, width(polyline.strokeWidth)),
          polyline.borderStrokeWidth > 0
              ? _line(
                  polyline.points,
                  polyline.borderColor,
                  width(polyline.strokeWidth + polyline.borderStrokeWidth),
                )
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
        dashes: _dashes(polygon.pattern, polygon.borderStrokeWidth),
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
    // flutter_map strokes the border on the edge, MapLibre outside of it.
    final border = circle.borderStrokeWidth;
    final radius = circle.useRadiusInMeter
        ? _pixelsAtZoom0(circle.radius, circle.point.latitude)
        : max(circle.radius - border / 2, 0);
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
          radius: _widthOfFeature(meters: inMeters),
          strokeWidth: Expression.get('border').asNumber(),
          strokeColor: Expression.get('borderColor').convertToColor(),
        ),
  ];
}
