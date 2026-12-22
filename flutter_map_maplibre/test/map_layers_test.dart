import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_map_maplibre/src/map_layers.dart';
import 'package:flutter_map_maplibre/src/style_layers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre/maplibre.dart';

const _a = LatLng(47.1, 12.7);
const _b = LatLng(47.2, 12.8);
const _c = LatLng(47.1, 12.9);

void main() {
  group('mapLibreLayers', () {
    test('ignores other layers', () {
      expect(mapLibreLayers(const SizedBox()), isNull);
    });

    test('draws polylines with their style and a border below', () {
      final layers = mapLibreLayers(
        fm.PolylineLayer(
          polylines: [
            fm.Polyline(
              points: const [_a, _b],
              color: const Color(0xFFFF0000),
              strokeWidth: 4,
              borderColor: const Color(0xFF000000),
              borderStrokeWidth: 2,
            ),
            fm.Polyline(
              points: const [_b, _c],
              color: const Color(0x800000FF),
              strokeWidth: 3,
              pattern: fm.StrokePattern.dashed(segments: const [6, 3]),
            ),
          ],
        ),
      )!;
      expect(layers, hasLength(3));
      final [border, solid, dashed] = layers.cast<PolylineLayer>();
      // The border runs on both sides of a gap as wide as the line.
      expect(border.list.single.properties, {
        'color': 'rgba(0, 0, 0, 1.0)',
        'width': 1.0,
        'gap': 4.0,
      });
      expect(border.gapWidth.toJson(), [
        'number',
        ['get', 'gap'],
      ]);
      expect(solid.list.single.properties, {
        'color': 'rgba(255, 0, 0, 1.0)',
        'width': 4.0,
      });
      expect(solid.dashArray, isNull);
      expect(dashed.list.single.properties['width'], 3.0);
      expect(dashed.dashArray?.toJson(), [
        'literal',
        [2.0, 1.0],
      ]);
      expect(
        dashed.list.single.geometry!.chain.positions.map((p) => (p.y, p.x)),
        [(_b.latitude, _b.longitude), (_c.latitude, _c.longitude)],
      );
    });

    test('draws a width in meters that doubles with each zoom level', () {
      final [layer] = mapLibreLayers(
        fm.PolylineLayer(
          polylines: [
            fm.Polyline(
              points: const [_a, _b],
              strokeWidth: 100,
              useStrokeWidthInMeter: true,
            ),
          ],
        ),
      )!.cast<PolylineLayer>();
      final width = layer.width.toJson()! as List;
      expect(width.take(3), [
        'interpolate',
        ['exponential', 2],
        ['zoom'],
      ]);
    });

    test('keeps the order of the lines and dashes their borders', () {
      fm.Polyline line(List<LatLng> points, {bool dashed = false}) =>
          fm.Polyline(
            points: points,
            strokeWidth: 4,
            borderStrokeWidth: 2,
            pattern: dashed
                ? fm.StrokePattern.dashed(segments: const [8, 4])
                : const fm.StrokePattern.solid(),
          );
      final layers = mapLibreLayers(
        fm.PolylineLayer(
          polylines: [
            line(const [_a, _b]),
            line(const [_b, _c], dashed: true),
            line(const [_c, _a]),
          ],
        ),
      )!.cast<PolylineLayer>();
      // A border and a line for each, in the order of flutter_map.
      expect(layers, hasLength(6));
      expect(
        [
          for (final layer in layers)
            layer.list.single.geometry!.chain.positions.first.y,
        ],
        [
          _a.latitude,
          _a.latitude,
          _b.latitude,
          _b.latitude,
          _c.latitude,
          _c.latitude,
        ],
      );
      // The dashes of the border are as long as those of the line.
      expect(layers[2].dashArray?.toJson(), [
        'literal',
        [8.0, 4.0],
      ]);
      expect(layers[3].dashArray?.toJson(), [
        'literal',
        [2.0, 1.0],
      ]);
    });

    test('dashes a border narrower than a pixel as long as its line', () {
      final [border, _] = mapLibreLayers(
        fm.PolylineLayer(
          polylines: [
            fm.Polyline(
              points: const [_a, _b],
              strokeWidth: 4,
              borderStrokeWidth: 1,
              pattern: fm.StrokePattern.dashed(segments: const [8, 4]),
            ),
          ],
        ),
      )!.cast<PolylineLayer>();
      // The border is 0.5 pixels wide on each side of the line.
      expect(border.dashArray?.toJson(), [
        'literal',
        [16.0, 8.0],
      ]);
    });

    test('draws the border of a line in meters in pixels', () {
      final [border, line] = mapLibreLayers(
        fm.PolylineLayer(
          polylines: [
            fm.Polyline(
              points: const [_a, _b],
              strokeWidth: 100,
              useStrokeWidthInMeter: true,
              borderStrokeWidth: 4,
            ),
          ],
        ),
      )!.cast<PolylineLayer>();
      expect(border.width.toJson(), [
        'number',
        ['get', 'width'],
      ]);
      expect((border.gapWidth.toJson()! as List).first, 'interpolate');
      expect((line.width.toJson()! as List).first, 'interpolate');
    });

    test('spaces dots as flutter_map does', () {
      final [layer] = mapLibreLayers(
        fm.PolylineLayer(
          polylines: [
            fm.Polyline(
              points: const [_a, _b],
              strokeWidth: 4,
              pattern: const fm.StrokePattern.dotted(spacingFactor: 3),
            ),
          ],
        ),
      )!.cast<PolylineLayer>();
      // Dot centers three widths apart.
      expect(layer.dashArray?.toJson(), [
        'literal',
        [1.0, 2.0],
      ]);
    });

    test('draws polygons with holes, fills and borders', () {
      final layers = mapLibreLayers(
        fm.PolygonLayer(
          polygons: [
            fm.Polygon(
              points: const [LatLng(0, 0), LatLng(0, 10), LatLng(10, 10)],
              holePointsList: const [
                [LatLng(1, 8), LatLng(1, 9), LatLng(2, 9)],
              ],
              color: const Color(0xFF00FF00),
              borderColor: const Color(0xFF000000),
              borderStrokeWidth: 2,
            ),
            fm.Polygon(
              points: const [LatLng(20, 20), LatLng(20, 30), LatLng(30, 30)],
              borderColor: const Color(0xFF0000FF),
              borderStrokeWidth: 1,
            ),
          ],
        ),
      )!;
      final [fill, borders] = layers;
      expect((fill as PolygonLayer).list.single.geometry!.rings, hasLength(2));
      // Every ring gets a border, the outline of the second polygon too.
      expect((borders as PolylineLayer).list, hasLength(3));
      for (final line in borders.list) {
        final positions = line.geometry!.chain.positions.toList();
        expect(positions.first, positions.last);
      }
    });

    test('draws circles with the border on their edge', () {
      final [layer] = mapLibreLayers(
        const fm.CircleLayer(
          circles: [
            fm.CircleMarker(
              point: _a,
              radius: 10,
              color: Color(0xFFFFFFFF),
              borderColor: Color(0xFF000000),
              borderStrokeWidth: 4,
            ),
          ],
        ),
      )!.cast<CircleLayer>();
      expect(layer.list.single.properties, {
        'color': 'rgba(255, 255, 255, 1.0)',
        'width': 10.0,
        'border': 2.0,
        'borderColor': 'rgba(0, 0, 0, 1.0)',
      });
    });
  });

  group('mapLibreWidgetLayer', () {
    test('ignores other layers', () {
      expect(mapLibreWidgetLayer(const SizedBox(), 10), isNull);
    });

    test('keeps the size, alignment and rotation of the markers', () {
      final layer = mapLibreWidgetLayer(
        const fm.MarkerLayer(
          rotate: true,
          markers: [
            fm.Marker(point: _a, width: 20, height: 40, child: SizedBox()),
            fm.Marker(
              point: _b,
              alignment: Alignment.topCenter,
              rotate: false,
              child: SizedBox(),
            ),
          ],
        ),
        10,
      )!;
      final [a, b] = layer.markers;
      expect(a.point, _a.toPositionForTest());
      expect(a.size, const Size(20, 40));
      expect(a.alignment, Alignment.center);
      expect(a.rotate, isFalse);
      // A flutter_map marker aligned to the top center stands on its point.
      expect(b.alignment, Alignment.bottomCenter);
      expect(b.rotate, isTrue);
      expect(a.flat, isFalse);
    });

    test('lays a marker sized in meters flat at its size', () {
      Size sizeAt(double zoom) => mapLibreWidgetLayer(
        const fm.MarkerLayer(
          markers: [
            fm.Marker(
              point: LatLng(0, 0),
              width: 100,
              height: 50,
              useDimensionsInMeters: BoxConstraints(),
              child: SizedBox(),
            ),
          ],
        ),
        zoom,
      )!.markers.single.size;
      // 512 pixels span the equator at zoom 0.
      const pixelsPerMeter = 512 / earthCircumferenceWgs84;
      expect(sizeAt(0).width, closeTo(100 * pixelsPerMeter, 1e-9));
      expect(sizeAt(1), sizeAt(0) * 2);
      expect(
        mapLibreWidgetLayer(
          const fm.MarkerLayer(
            markers: [
              fm.Marker(
                point: LatLng(0, 0),
                useDimensionsInMeters: BoxConstraints(),
                child: SizedBox(),
              ),
            ],
          ),
          0,
        )!.markers.single.flat,
        isTrue,
      );
    });
  });

  group('styleSourcesOf', () {
    test('ignores other layers', () {
      expect(styleSourcesOf(const SizedBox(), 'id'), isEmpty);
    });

    test('loads the tiles of a URL template in MapLibre', () {
      final [source] = styleSourcesOf(
        fm.TileLayer(
          urlTemplate: 'https://{s}.tiles.example/{z}/{x}/{y}{r}.png?k={key}',
          subdomains: const ['a', 'b'],
          additionalOptions: const {'key': 'secret'},
          maxNativeZoom: 17,
        ),
        'tiles',
      )!;
      source as RasterSourceTiles;
      expect(source.id, 'tiles');
      expect(source.tiles, [
        'https://a.tiles.example/{z}/{x}/{y}.png?k=secret',
        'https://b.tiles.example/{z}/{x}/{y}.png?k=secret',
      ]);
      expect(source.maxZoom, 17);
      expect(source.tileSize, 256);
      expect(source.scheme, TileScheme.xyz);
    });

    test('serves the tiles of another tile provider from Dart', () {
      registerTileProviders();
      final [source] = styleSourcesOf(
        fm.TileLayer(
          urlTemplate: 'tiles/{z}/{x}/{y}.png',
          tileProvider: fm.AssetTileProvider(),
        ),
        'assets',
      )!;
      source as PluginSource;
      expect(source.type, 'flutter-map-tiles');
      expect(source.options['flutterMapTileLayer'], 'assets');
    });

    test('serves the tiles of a network provider with headers from Dart', () {
      registerTileProviders();
      fm.TileLayer layer(Map<String, String> headers) => fm.TileLayer(
        urlTemplate: 'https://tiles.example/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.example',
        tileProvider: fm.NetworkTileProvider(headers: headers),
      );
      // MapLibre sends a user agent itself, but no other header.
      expect(styleSourcesOf(layer({}), 'a')!.single, isA<RasterSourceTiles>());
      expect(
        styleSourcesOf(layer({'Authorization': 'Bearer x'}), 'b')!.single,
        isA<PluginSource>(),
      );
    });

    testWidgets('disposes the tile provider when it leaves the tree', (
      tester,
    ) async {
      final provider = _DisposedProvider();
      await tester.pumpWidget(
        MapLibreStyleLayers(fm.TileLayer(tileProvider: provider)),
      );
      expect(provider.disposed, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(provider.disposed, isTrue);
    });

    test('keeps a tile layer that only gets a new network provider', () {
      fm.TileLayer layer() =>
          fm.TileLayer(urlTemplate: 'https://tiles.example/{z}/{x}/{y}.png');
      expect(sameStyleLayers(layer(), layer()), isTrue);
      expect(
        sameStyleLayers(
          layer(),
          fm.TileLayer(
            urlTemplate: 'https://tiles.example/{z}/{x}/{y}{r}.png',
            retinaMode: true,
          ),
        ),
        isFalse,
      );
      final assets = fm.AssetTileProvider();
      expect(
        sameStyleLayers(
          fm.TileLayer(tileProvider: assets),
          fm.TileLayer(tileProvider: fm.AssetTileProvider()),
        ),
        isFalse,
      );
    });

    test('leaves overlay images of other kinds to flutter_map', () {
      expect(
        isStyleLayer(
          fm.OverlayImageLayer(
            overlayImages: [_CustomOverlayImage(MemoryImage(Uint8List(0)))],
          ),
        ),
        isFalse,
      );
    });

    test('places overlay images on their corners', () {
      final [plain, rotated] = styleSourcesOf(
        fm.OverlayImageLayer(
          overlayImages: [
            fm.OverlayImage(
              bounds: fm.LatLngBounds(const LatLng(0, 0), const LatLng(10, 20)),
              imageProvider: MemoryImage(Uint8List(0)),
            ),
            fm.RotatedOverlayImage(
              topLeftCorner: const LatLng(10, 0),
              bottomLeftCorner: const LatLng(0, 0),
              bottomRightCorner: const LatLng(0, 20),
              imageProvider: MemoryImage(Uint8List(0)),
            ),
          ],
        ),
        'images',
      )!.cast<ImageSource>();
      expect(plain.id, 'images-0');
      expect(plain.coordinates.topRight, const Geographic(lon: 20, lat: 10));
      expect(plain.coordinates.bottomLeft, const Geographic(lon: 0, lat: 0));
      expect(rotated.coordinates.topRight.lon, closeTo(20, 1e-9));
      expect(rotated.coordinates.topRight.lat, closeTo(10, 1e-9));
    });
  });
}

extension on LatLng {
  Geographic toPositionForTest() => Geographic(lon: longitude, lat: latitude);
}

class _DisposedProvider extends fm.TileProvider {
  bool disposed = false;

  @override
  ImageProvider getImage(
    fm.TileCoordinates coordinates,
    fm.TileLayer options,
  ) => MemoryImage(Uint8List(0));

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

class _CustomOverlayImage extends fm.BaseOverlayImage {
  const new(ImageProvider imageProvider) : super(imageProvider: imageProvider);

  @override
  Widget layout(BuildContext context, {required Image child}) => child;
}
