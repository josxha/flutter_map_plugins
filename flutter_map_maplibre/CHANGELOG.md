## 0.2.0

- Update `maplibre` to `^0.5.0` and `flutter_map` to `^8.4.0`.
- `MapLibreLayer` draws the map flat, also when its style asks for a globe or
  terrain.
- `FlutterMapAdapter` lets MapLibre draw the tile, overlay image, polyline,
  polygon, circle and marker layers of `flutter_map`, so they follow a pitched
  map, 3D terrain and a globe. Call `registerTileProviders()` in `main` for a
  `TileLayer` that MapLibre can't load from its URL template, such as one with
  another tile provider, WMS, a zoom offset, `zoomReverse`, a `fallbackUrl`
  or headers. Other layers lie on the ground of a pitched or rolled map, and
  hide on a globe or terrain.
- Breaking: in a `FlutterMapAdapter`, polylines, polygons and circles no
  longer report taps to their `hitNotifier` and lose gradient colors and
  polygon labels, since MapLibre draws them. Use `MapLibreMap.onClick` or
  `MapController.queryRenderedFeatures` for taps.
- Breaking: `MapLibreLayer` drops `onContextLost`, `onContextRestored` and
  `onProjectionChanged`, which `maplibre` 0.5 removed, and gains
  `resolveStyleImage`.
- `MapLibreLayer` passes on the `MapOptions` that make sense under
  `flutter_map`: `styleTransitionCurve`, `tiles`, `maxFrameRate`, `loadColor`,
  `localIdeographs`, `fallbackFonts`, `systemFonts`, `textLanguage` and
  `globalState`.

## 0.1.0

- Update `maplibre` to `^0.4.0`.
- Use the OpenFreeMap liberty style as default style of `MapLibreLayer`.
- `MapLibreLayer` exposes all `MapLibreMap` parameters that make sense with
  `flutter_map` (`style`, `minZoom`, `maxZoom`, `maxBounds`, `layers`, `paused`,
  `onMapCreated`, `onStyleLoaded`) and each typed MapLibre event callback as an
  individual parameter. Breaking: `initStyle` was renamed to `style` and takes
  a `MapStyle`.
- Adapt camera synchronization to `CameraUpdate` and `CameraPosition`.
- Breaking: remove `MapControllerExt.toFlutterMapController()`.
- `MapLibreLayer`: the map and the `flutter_map` layers stay in sync while
  the map moves on web.
- `FlutterMapAdapter`: faster gestures, and `MapController.of(context)` moves
  the MapLibre camera and emits its changes on `mapEventStream`.
- `FlutterMapAdapter` can be used in `MapLibreLayer.children` to keep
  `flutter_map` layers on the map while it moves.
- Docs: on web, serve wasm builds without COOP/COEP headers to keep the
  `flutter_map` layers in sync with the map.

## 0.0.5

- Update `maplibre` to `^0.3.0`

## 0.0.4

- Update docs
- Bump minimum Flutter version to 3.29.0
- Bump minimum Dart version to 3.7.0

## 0.0.3

- Support for flutter_map v8

## 0.0.2

- Enhance documentation and example
- Add package tags

## 0.0.1

- Add `FlutterMapAdapter`
- Add `MapLibreLayer`
- Initial release