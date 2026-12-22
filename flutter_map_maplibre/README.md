# flutter_map_maplibre

This package offers performant Mapbox Vector Tiles (MVT) support
for [flutter_map](https://pub.dev/packages/flutter_map)
powered by [maplibre](https://pub.dev/packages/maplibre), which renders maps
with [mln-rs](https://github.com/maplibre/mln-rs), the official MapLibre map
engine written in Rust.

- `MapLibreLayer`: use a `MapLibreMap` as a layer inside of `FlutterMap`.
- `FlutterMapAdapter`: use `flutter_map` layers (markers, polylines, ...) inside
  of `MapLibreMap`.

[![Pub Version](https://img.shields.io/pub/v/flutter_map_maplibre)](https://pub.dev/packages/flutter_map_maplibre)
[![likes](https://img.shields.io/pub/likes/flutter_map_maplibre?logo=flutter)](https://pub.dev/packages/flutter_map_maplibre)
[![Pub Points](https://img.shields.io/pub/points/flutter_map_maplibre)](https://pub.dev/packages/flutter_map_maplibre/score)
[![Pub Downloads](https://img.shields.io/pub/dm/flutter_map_maplibre)](https://pub.dev/packages/flutter_map_maplibre)

[![GitHub last commit](https://img.shields.io/github/last-commit/josxha/flutter_map_plugins)](https://github.com/josxha/flutter_map_plugins)
[![stars](https://badgen.net/github/stars/josxha/flutter_map_plugins?label=stars&color=green&icon=github)](https://github.com/josxha/flutter_map_plugins/stargazers)
[![GitHub issues](https://img.shields.io/github/issues/josxha/flutter_map_plugins)](https://github.com/josxha/flutter_map_plugins/issues)
[![codecov](https://codecov.io/gh/josxha/flutter_map_plugins/graph/badge.svg?token=5045489G7X)](https://codecov.io/gh/josxha/flutter_map_plugins)

| `MapLibreLayer` in `FlutterMap` | `FlutterMapAdapter` with 3D buildings |
|---|---|
| ![A vector map of Vienna in flutter_map with the Ringstraße, parks, metro stations and landmarks](https://raw.githubusercontent.com/josxha/flutter_map_plugins/main/flutter_map_maplibre/screenshots/maplibre_layer.jpg) | ![Broadway, Bryant Park, metro stations and landmarks of Midtown Manhattan on a pitched map with 3D buildings](https://raw.githubusercontent.com/josxha/flutter_map_plugins/main/flutter_map_maplibre/screenshots/3d_buildings.jpg) |
| **`FlutterMapAdapter` on 3D terrain** | **`FlutterMapAdapter` on a globe** |
| ![The Pasterze glacier, a hiking trail, huts and summits from flutter_map layers on 3D terrain around the Großglockner](https://raw.githubusercontent.com/josxha/flutter_map_plugins/main/flutter_map_maplibre/screenshots/terrain.jpg) | ![The EU member states, their capitals and flights from Frankfurt on a globe](https://raw.githubusercontent.com/josxha/flutter_map_plugins/main/flutter_map_maplibre/screenshots/globe.jpg) |

The data shown is real: OpenStreetMap data from OpenFreeMap tiles, satellite
imagery from VersaTiles, elevation from Mapterhorn and countries and capitals
from Natural Earth.

## Getting started

1. Add the dependencies to your `pubspec.yaml` file.

```yaml
dependencies:
  flutter_map: ^8.4.0
  flutter_map_maplibre: ^0.2.0
  maplibre: ^0.5.0
```

2. Follow the platform specific
   [setup steps](https://maplibre.org/flutter-maplibre/docs/getting-started/platforms/)
   for the `maplibre` package.

3. Import the packages:

```dart
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:latlong2/latlong.dart';
// Use a prefix for maplibre to avoid name clashes with flutter_map.
import 'package:maplibre/maplibre.dart' as ml;
```

## Usage

There are two ways to bridge the gap between `flutter_map` and `maplibre`:

|                | `MapLibreLayer`                          | `FlutterMapAdapter`                  |
|----------------|------------------------------------------|--------------------------------------|
| Root widget    | `FlutterMap`                             | `MapLibreMap`                        |
| Gestures       | handled by `flutter_map`                 | handled by `maplibre`                |
| Camera control | `flutter_map` `MapController`            | `maplibre` `MapController`           |
| Use it to      | add a vector map to an existing FlutterMap | use flutter_map layers in a MapLibre map |

Each solution has its pros and cons. You can check out both implementations in
the [hosted example app](https://flutter-map-plugins.joscha-eckert.workers.dev/).

### Use MapLibre as a vector layer in FlutterMap

Add a `MapLibreLayer` to the `children` of `FlutterMap`. `flutter_map` handles
all gesture inputs and the `MapLibreLayer` follows its camera.

```dart
@override
Widget build(BuildContext context) {
  return FlutterMap(
    mapController: _mapController,
    options: MapOptions(
      initialZoom: 4,
      initialCenter: const LatLng(0, 0),
      maxZoom: 20,
      // maplibre does not support an unbound latitude
      cameraConstraint: CameraConstraint.contain(
        bounds: LatLngBounds(
          const LatLng(-90, -180),
          const LatLng(90, 180),
        ),
      ),
    ),
    children: [
      // uses the OpenFreeMap liberty style by default
      const MapLibreLayer(),
      // add other flutter_map layers here
    ],
  );
}
```

Use another style with the `style` parameter:

```dart
MapLibreLayer(
  style: ml.MapStyle.url('https://tiles.openfreemap.org/styles/liberty'),
)
```

#### MapLibreLayer parameters

| Parameter       | Description                                                                                  |
|-----------------|----------------------------------------------------------------------------------------------|
| `style`         | The map style (`MapStyle.url`, `.json`, `.asset`, `.file`). Defaults to OpenFreeMap liberty. |
| `minZoom`       | Minimum zoom level of the MapLibre map.                                                      |
| `maxZoom`       | Maximum zoom level of the MapLibre map.                                                      |
| `maxBounds`     | Restricts the camera of the MapLibre map to a `GeoBox`.                                      |
| `styleTransitionCurve`, `tiles`, `maxFrameRate`, `loadColor`, `localIdeographs`, `fallbackFonts`, `systemFonts`, `textLanguage`, `globalState` | The `MapOptions` of the same name: style transitions, tile loading, frame rate, the color before the first frame, fonts, label language and the style's global state. |
| `layers`        | MapLibre layers that are rendered on top of the style (`MapLibreMap.layers`).                |
| `children`      | Widgets that are placed on top of the MapLibre map (`MapLibreMap.children`).                 |
| `paused`        | Pauses the rendering of the map.                                                             |
| `onMapCreated`  | Called with the `maplibre` `MapController` when the map got created.                         |
| `onStyleLoaded` | Called with the `StyleController` when the style has been loaded.                            |
| Event callbacks | Individually typed callbacks matching `MapLibreMap`, including clicks, drags, camera changes, and rendering events. |

`MapLibreLayer` exposes each MapLibre event callback as an individual typed
parameter, with the same names as `MapLibreMap`: `onClick`, `onDoubleClick`,
`onSecondaryClick`, `onLongClick`, `onDragStart`, `onDrag`, `onDragEnd`,
`onPointerMove`, `onPointerLeave`, `onCameraMoveStart`, `onCameraMove`,
`onCameraMoveEnd`, `onIdle`, `onError`, `onStyleImageMissing`,
`onLoadingStarted`, `onLoadingFinished`, `onSourceChanged`, `onTile`,
`onRenderFrame`, `onRenderMap`, `onGlyphs`, `onSprite`, `onRenderingChanged`,
`onResize`, and `resolveStyleImage`.

The other options of `MapLibreMap` are not configurable because
`flutter_map` controls the camera: the pitch (tilt) and bearing limits, the
padding, the gestures and their momentum, and the initial camera. The map is
drawn flat in Web Mercator, as `flutter_map` draws its layers, also when its
style asks for a globe or terrain, so the terrain options are left out too.

#### Keep flutter_map layers on the map while it moves

MapLibre renders the map on its own thread. On all platforms except web the
map image trails the `flutter_map` camera by a frame or two while the camera
moves, so `flutter_map` layers placed after the `MapLibreLayer` float above
the map during a pan or zoom. Wrap those layers with a `FlutterMapAdapter` and
add them to the `children` of the `MapLibreLayer` instead. They are then drawn
at the camera of the map frame on screen:

```dart
FlutterMap(
  options: MapOptions(initialCenter: const LatLng(0, 0), initialZoom: 4),
  children: [
    MapLibreLayer(
      children: [
        FlutterMapAdapter(child: MarkerLayer(markers: markers)),
      ],
    ),
    // widgets that don't move with the map, e.g. attributions
    const OsmAttributionWidget(),
  ],
);
```

MapLibre draws tile, overlay image, polyline, polygon and circle layers in
the map frame itself, so they never lag behind it. On web, markers and other
widget layers stay in sync with the map only with the single-threaded
renderer. If you build with `--wasm`, don't serve the app with the
`Cross-Origin-Opener-Policy` and `Cross-Origin-Embedder-Policy` headers. Those
headers enable the multi-threaded renderer, which draws the widgets a frame
or more after the map.

> [!NOTE]
> The zoom levels of MapLibre are one level lower than the zoom levels of
> `flutter_map` (with its default 256px tiles). `MapLibreLayer` converts the
> zoom for you. Keep that in mind when you set `minZoom` and `maxZoom` of the
> `MapLibreLayer`, they use the MapLibre zoom levels. To restrict the camera use the options of
> `FlutterMap`.

### Use FlutterMap layers inside MapLibre

Wrap each `flutter_map` layer with a `FlutterMapAdapter` and add it to
the `children` of `MapLibreMap`. All gesture inputs are handled by `maplibre`.
The layers are drawn at the camera of the map frame on screen, and
`MapController.of(context)` of `flutter_map` returns a controller that moves
the MapLibre camera.

```dart
@override
Widget build(BuildContext context) {
  return ml.MapLibreMap(
    onMapCreated: (controller) => _controller = controller,
    options: ml.MapOptions(
      initCamera: ml.CameraUpdate.position(zoom: 3),
      style: ml.MapStyle.url('https://tiles.openfreemap.org/styles/liberty'),
    ),
    children: [
      // wrap each of your flutter_map layer with a FlutterMapAdapter widget
      const FlutterMapAdapter(
        child: MarkerLayer(
          markers: [
            Marker(
              point: LatLng(15, 5),
              width: 40,
              height: 40,
              child: Icon(Icons.location_on, color: Colors.red, size: 40),
              alignment: Alignment.topCenter,
            ),
          ],
        ),
      ),
    ],
  );
}
```

> [!NOTE]
> In this example `MapOptions`, `CameraUpdate` and `MapLibreMap` come from
> `package:maplibre/maplibre.dart` (imported as `ml` to avoid name clashes).

MapLibre draws the layers of `flutter_map` itself, so they follow a pitched
map, 3D terrain and a globe:

| `flutter_map` layer | Drawn by MapLibre as |
|---|---|
| `TileLayer` | a raster source and layer |
| `OverlayImageLayer` | an image source and raster layer for each `OverlayImage` and `RotatedOverlayImage` |
| `PolylineLayer` | `PolylineLayer`s, with borders, dashes and widths in meters |
| `PolygonLayer` | a `PolygonLayer` with holes, and `PolylineLayer`s for the borders |
| `CircleLayer` | `CircleLayer`s, with borders and radii in meters |
| `MarkerLayer` | a `WidgetLayer`, whose markers stand upright; a marker sized in meters lies flat |

MapLibre loads the tiles of a `TileLayer` with a URL template and the default
`NetworkTileProvider` itself. Every other `TileLayer` gets its tiles from its
tile provider: one with another tile provider, such as a file, an asset, an
MBTiles or PMTiles archive or a cache, with WMS, a `zoomOffset`, `zoomReverse`,
a `fallbackUrl`, or a `NetworkTileProvider` with headers other than the user
agent. MapLibre sends its own user agent, which
`MapLibreNetwork.requestTransform` can change. Call `registerTileProviders()`
once before the first map starts for those:

```dart
void main() {
  registerTileProviders();
  runApp(const MyApp());
}
```

Such tiles cost more, since each is decoded and encoded again unless the
provider returns a `MemoryImage`.

Layers that MapLibre can't draw, such as those of other packages, are drawn by
`flutter_map` on the ground of a pitched or rolled map, and hide on a globe or
on terrain.

## Limitations

- `flutter_map` can't tilt the camera. `MapLibreLayer` disables the pitch.
- `FlutterMapAdapter` leaves out what MapLibre doesn't draw: the hit values
  (`hitNotifier`) of polylines, polygons and circles, gradient colors, polygon
  labels, `strokeCap` and `strokeJoin` (dotted lines get square dots), and
  `tileBuilder` and `tileDisplay` of a `TileLayer`, and the HTTP client of a
  `NetworkTileProvider` that MapLibre loads itself (to keep the client, pass
  a subclass of `NetworkTileProvider` and call `registerTileProviders()`).
  Dashes of a line sized in meters scale with its width. Layers that change on
  every frame cost more, because MapLibre loads their data again.
- `MapLibreLayer` works with the default `Epsg3857` coordinate reference
  system of `FlutterMap` only, because MapLibre uses Web Mercator.
- Platform support is the same as the
  [maplibre](https://pub.dev/packages/maplibre) package.

## Additional information

Pull requests or bug reports are welcome.

If you need help you
can [open an issue](https://github.com/josxha/flutter_map_plugins/issues/new/choose)
or join
the [`flutter_map` discord server](https://discord.gg/BwpEsjqMAH).
