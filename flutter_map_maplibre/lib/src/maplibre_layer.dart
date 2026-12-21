import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_map_maplibre/src/extensions.dart';
import 'package:flutter_map_maplibre/src/flutter_map_adapter.dart';
import 'package:maplibre/maplibre.dart';

/// Use the [MapLibreLayer] to embed [MapLibreMap] as a layer in
/// [fm.FlutterMap.children].
///
/// The camera of the [MapLibreMap] follows the camera of the surrounding
/// [fm.FlutterMap], and all gestures are handled by `flutter_map`. Therefore
/// the camera pitch (tilt), the gesture options and the initial camera of
/// [MapOptions] are not configurable. The map is drawn flat in the Web
/// Mercator projection of `flutter_map`, without the globe or the terrain
/// that its style may ask for.
///
/// The MapLibre map renders on its own thread, so on all platforms except web
/// the map image trails the `flutter_map` camera by a frame or two while it
/// moves. `flutter_map` layers that are placed after the [MapLibreLayer] in
/// [fm.FlutterMap.children] are drawn at the latest camera and float above
/// the map while it moves. Wrap them with a [FlutterMapAdapter] and add them
/// to [children] instead: they are then drawn at the camera of the map frame
/// on screen and stay on the map.
class MapLibreLayer extends StatefulWidget {
  /// Create a new [MapLibreLayer] to use it as a layer in
  /// [fm.FlutterMap.children].
  const new({
    this.style = const MapStyle.url(defaultStyleUrl),
    this.minZoom = 0,
    this.maxZoom = 22,
    this.maxBounds,
    this.styleTransitionCurve = const Cubic(0.65, 0, 0.35, 1),
    this.tiles = const TileLoading(),
    this.maxFrameRate,
    this.loadColor,
    this.localIdeographs = true,
    this.fallbackFonts = const [],
    this.systemFonts = true,
    this.textLanguage,
    this.globalState = const {},
    this.layers = const [],
    this.children = const [],
    this.paused = false,
    this.onMapCreated,
    this.onStyleLoaded,
    this.onClick,
    this.onDoubleClick,
    this.onSecondaryClick,
    this.onLongClick,
    this.onDragStart,
    this.onDrag,
    this.onDragEnd,
    this.onPointerMove,
    this.onPointerLeave,
    this.onCameraMoveStart,
    this.onCameraMove,
    this.onCameraMoveEnd,
    this.onIdle,
    this.onError,
    this.onStyleImageMissing,
    this.resolveStyleImage,
    this.onLoadingStarted,
    this.onLoadingFinished,
    this.onSourceChanged,
    this.onTile,
    this.onRenderFrame,
    this.onRenderMap,
    this.onGlyphs,
    this.onSprite,
    this.onRenderingChanged,
    this.onResize,
    super.key,
  });

  /// The URL of the OpenFreeMap liberty style that is used by default.
  static const defaultStyleUrl = 'https://tiles.openfreemap.org/styles/liberty';

  /// The style of the map, see [MapOptions.style].
  ///
  /// Defaults to the OpenFreeMap liberty style.
  final MapStyle style;

  /// The minimum zoom level of the MapLibre map, see [MapOptions.minZoom].
  ///
  /// Note that MapLibre zoom levels are one level lower than the zoom levels
  /// of `flutter_map`. Use [fm.MapOptions.minZoom] to restrict the camera.
  final double minZoom;

  /// The maximum zoom level of the MapLibre map, see [MapOptions.maxZoom].
  ///
  /// Note that MapLibre zoom levels are one level lower than the zoom levels
  /// of `flutter_map`. Use [fm.MapOptions.maxZoom] to restrict the camera.
  final double maxZoom;

  /// The bounds the camera is restricted to, see [MapOptions.maxBounds].
  final GeoBox? maxBounds;

  /// The progress over time of the style's transitions, see
  /// [MapOptions.styleTransitionCurve].
  final Cubic styleTransitionCurve;

  /// Which tiles the map loads and keeps in memory, see [MapOptions.tiles].
  final TileLoading tiles;

  /// The most frames per second that the map renders, see
  /// [MapOptions.maxFrameRate].
  final int? maxFrameRate;

  /// The color that the map shows until it has drawn its first frame, see
  /// [MapOptions.loadColor].
  final Color? loadColor;

  /// Whether local fonts draw CJK ideographs, kana and Hangul, see
  /// [MapOptions.localIdeographs].
  final bool localIdeographs;

  /// Font files for the text that the style's glyphs can't draw, see
  /// [MapOptions.fallbackFonts].
  final List<FontFace> fallbackFonts;

  /// Whether the map draws with the device's fonts what the style's glyphs
  /// and the [fallbackFonts] don't, see [MapOptions.systemFonts].
  final bool systemFonts;

  /// The language of the map's labels, see [MapOptions.textLanguage].
  final Locale? textLanguage;

  /// Values of the style's global state by name, see
  /// [MapOptions.globalState].
  final Map<String, Object?> globalState;

  /// The [MapLibreMap.layers] list.
  final List<Layer> layers;

  /// The [MapLibreMap.children] list.
  ///
  /// Wrap `flutter_map` layers with a [FlutterMapAdapter] to draw them at the
  /// camera of the map frame on screen.
  final List<Widget> children;

  /// Pauses the rendering of the map, see [MapLibreMap.paused].
  final bool paused;

  /// The [MapLibreMap.onMapCreated] callback.
  final MapCreatedCallback? onMapCreated;

  /// The [MapLibreMap.onStyleLoaded] callback.
  final StyleLoadedCallback? onStyleLoaded;

  /// The [MapLibreMap.onClick] callback.
  final MapEventCallback<MapEventClick>? onClick;

  /// The [MapLibreMap.onDoubleClick] callback.
  final FutureOr<void> Function(MapEventDoubleClick event)? onDoubleClick;

  /// The [MapLibreMap.onSecondaryClick] callback.
  final MapEventCallback<MapEventSecondaryClick>? onSecondaryClick;

  /// The [MapLibreMap.onLongClick] callback.
  final MapEventCallback<MapEventLongClick>? onLongClick;

  /// The [MapLibreMap.onDragStart] callback.
  final FutureOr<void> Function(MapEventDragStart event)? onDragStart;

  /// The [MapLibreMap.onDrag] callback.
  final MapEventCallback<MapEventDrag>? onDrag;

  /// The [MapLibreMap.onDragEnd] callback.
  final MapEventCallback<MapEventDragEnd>? onDragEnd;

  /// The [MapLibreMap.onPointerMove] callback.
  final MapEventCallback<MapEventPointerMove>? onPointerMove;

  /// The [MapLibreMap.onPointerLeave] callback.
  final MapEventCallback<MapEventPointerLeave>? onPointerLeave;

  /// The [MapLibreMap.onCameraMoveStart] callback.
  final MapEventCallback<MapEventCameraMoveStart>? onCameraMoveStart;

  /// The [MapLibreMap.onCameraMove] callback.
  final MapEventCallback<MapEventCameraMove>? onCameraMove;

  /// The [MapLibreMap.onCameraMoveEnd] callback.
  final MapEventCallback<MapEventCameraMoveEnd>? onCameraMoveEnd;

  /// The [MapLibreMap.onIdle] callback.
  final MapEventCallback<MapEventIdle>? onIdle;

  /// The [MapLibreMap.onError] callback.
  final MapEventCallback<MapEventError>? onError;

  /// The [MapLibreMap.onStyleImageMissing] callback.
  final MapEventCallback<MapEventStyleImageMissing>? onStyleImageMissing;

  /// The [MapLibreMap.resolveStyleImage] callback.
  final StyleImageResolver? resolveStyleImage;

  /// The [MapLibreMap.onLoadingStarted] callback.
  final MapEventCallback<MapEventLoadingStarted>? onLoadingStarted;

  /// The [MapLibreMap.onLoadingFinished] callback.
  final MapEventCallback<MapEventLoadingFinished>? onLoadingFinished;

  /// The [MapLibreMap.onSourceChanged] callback.
  final MapEventCallback<MapEventSourceChanged>? onSourceChanged;

  /// The [MapLibreMap.onTile] callback.
  final MapEventCallback<MapEventTile>? onTile;

  /// The [MapLibreMap.onRenderFrame] callback.
  final MapEventCallback<MapEventRenderFrame>? onRenderFrame;

  /// The [MapLibreMap.onRenderMap] callback.
  final MapEventCallback<MapEventRenderMap>? onRenderMap;

  /// The [MapLibreMap.onGlyphs] callback.
  final MapEventCallback<MapEventGlyphs>? onGlyphs;

  /// The [MapLibreMap.onSprite] callback.
  final MapEventCallback<MapEventSprite>? onSprite;

  /// The [MapLibreMap.onRenderingChanged] callback.
  final MapEventCallback<MapEventRenderingChanged>? onRenderingChanged;

  /// The [MapLibreMap.onResize] callback.
  final MapEventCallback<MapEventResize>? onResize;

  @override
  State<MapLibreLayer> createState() => _MapLibreLayerState();
}

class _MapLibreLayerState extends State<MapLibreLayer> {
  /// Keeps the map flat, as `flutter_map` draws its layers.
  void _onStyleLoaded(StyleController style) {
    style
      ..setProjection(const .literal(.mercator))
      ..setTerrain(null);
    widget.onStyleLoaded?.call(style);
  }

  @override
  Widget build(BuildContext context) {
    // The map shows the flutter_map camera of this build: on web in the
    // same browser frame as the flutter_map layers.
    return MapLibreMap.withCamera(
      camera: fm.MapCamera.of(context).toCameraPosition(),
      options: MapOptions(
        style: widget.style,
        minZoom: widget.minZoom,
        maxZoom: widget.maxZoom,
        maxPitch: const .fixed(0),
        maxBounds: widget.maxBounds,
        gestures: const MapGestures.none(),
        styleTransitionCurve: widget.styleTransitionCurve,
        tiles: widget.tiles,
        maxFrameRate: widget.maxFrameRate,
        loadColor: widget.loadColor,
        localIdeographs: widget.localIdeographs,
        fallbackFonts: widget.fallbackFonts,
        systemFonts: widget.systemFonts,
        textLanguage: widget.textLanguage,
        globalState: widget.globalState,
      ),
      gestureRecognizers: const {},
      layers: widget.layers,
      paused: widget.paused,
      onMapCreated: widget.onMapCreated,
      onStyleLoaded: _onStyleLoaded,
      onClick: widget.onClick,
      onDoubleClick: widget.onDoubleClick,
      onSecondaryClick: widget.onSecondaryClick,
      onLongClick: widget.onLongClick,
      onDragStart: widget.onDragStart,
      onDrag: widget.onDrag,
      onDragEnd: widget.onDragEnd,
      onPointerMove: widget.onPointerMove,
      onPointerLeave: widget.onPointerLeave,
      onCameraMoveStart: widget.onCameraMoveStart,
      onCameraMove: widget.onCameraMove,
      onCameraMoveEnd: widget.onCameraMoveEnd,
      onIdle: widget.onIdle,
      onError: widget.onError,
      onStyleImageMissing: widget.onStyleImageMissing,
      resolveStyleImage: widget.resolveStyleImage,
      onLoadingStarted: widget.onLoadingStarted,
      onLoadingFinished: widget.onLoadingFinished,
      onSourceChanged: widget.onSourceChanged,
      onTile: widget.onTile,
      onRenderFrame: widget.onRenderFrame,
      onRenderMap: widget.onRenderMap,
      onGlyphs: widget.onGlyphs,
      onSprite: widget.onSprite,
      onRenderingChanged: widget.onRenderingChanged,
      onResize: widget.onResize,
      children: widget.children,
    );
  }
}
