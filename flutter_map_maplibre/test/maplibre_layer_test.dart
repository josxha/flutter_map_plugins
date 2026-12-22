import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre/maplibre.dart' as ml;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLibrePlatform;

import 'fake_maplibre_platform.dart';

void main() {
  late FakeMapLibrePlatform platform;

  setUp(() {
    platform = FakeMapLibrePlatform();
    MapLibrePlatform.instance = platform;
  });

  Future<MapController> pumpLayer(
    WidgetTester tester, {
    MapLibreLayer layer = const MapLibreLayer(),
  }) async {
    final controller = MapController();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: FlutterMap(
          mapController: controller,
          options: const MapOptions(
            initialCenter: LatLng(10, 20),
            initialZoom: 5,
            initialRotation: 40,
          ),
          children: [layer],
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  testWidgets('uses the OpenFreeMap liberty style by default', (tester) async {
    await pumpLayer(tester);
    final options = platform.lastState!.widget.options;
    expect(options.style, const ml.MapStyle.url(MapLibreLayer.defaultStyleUrl));
    expect(
      MapLibreLayer.defaultStyleUrl,
      'https://tiles.openfreemap.org/styles/liberty',
    );
  });

  testWidgets('disables tilting and gestures', (tester) async {
    await pumpLayer(tester);
    final options = platform.lastState!.widget.options;
    expect(options.maxPitch, const ml.PitchLimit.fixed(0));
    expect(options.gestures, const ml.MapGestures.none());
    expect(platform.lastState!.widget.gestureRecognizers, isEmpty);
  });

  testWidgets('uses the defaults of MapOptions', (tester) async {
    await pumpLayer(tester);
    final options = platform.lastState!.widget.options;
    const defaults = ml.MapOptions();
    expect(options.styleTransitionCurve, defaults.styleTransitionCurve);
    expect(options.tiles, defaults.tiles);
    expect(options.maxFrameRate, defaults.maxFrameRate);
    expect(options.loadColor, defaults.loadColor);
    expect(options.localIdeographs, defaults.localIdeographs);
    expect(options.fallbackFonts, defaults.fallbackFonts);
    expect(options.systemFonts, defaults.systemFonts);
    expect(options.textLanguage, defaults.textLanguage);
    expect(options.globalState, defaults.globalState);
  });

  testWidgets('passes the map options', (tester) async {
    const curve = Cubic(0.1, 0.2, 0.3, 0.4);
    const tiles = ml.TileLoading(prefetchZoomDelta: 2);
    const font = ml.FontFace(url: 'https://example.com/font.ttf');
    await pumpLayer(
      tester,
      layer: const MapLibreLayer(
        styleTransitionCurve: curve,
        tiles: tiles,
        maxFrameRate: 30,
        loadColor: Color(0xFF000000),
        localIdeographs: false,
        fallbackFonts: [font],
        systemFonts: false,
        textLanguage: Locale('sr'),
        globalState: {'units': 'metric'},
      ),
    );
    final options = platform.lastState!.widget.options;
    expect(options.styleTransitionCurve, curve);
    expect(options.tiles, tiles);
    expect(options.maxFrameRate, 30);
    expect(options.loadColor, const Color(0xFF000000));
    expect(options.localIdeographs, isFalse);
    expect(options.fallbackFonts, [font]);
    expect(options.systemFonts, isFalse);
    expect(options.textLanguage, const Locale('sr'));
    expect(options.globalState, const {'units': 'metric'});
  });

  testWidgets('the map shows the flutter_map camera from the start', (
    tester,
  ) async {
    await pumpLayer(tester);
    final camera = platform.lastState!.widget.camera;
    expect(camera?.center.lat, closeTo(10, 1e-9));
    expect(camera?.center.lon, closeTo(20, 1e-9));
    // MapLibre zoom is one level lower and the bearing is inverted.
    expect(camera?.zoom, closeTo(4, 1e-9));
    expect(camera?.bearing, closeTo(-40, 1e-9));
    expect(camera?.pitch, 0);
  });

  testWidgets('passes all typed event callbacks', (tester) async {
    const bounds = ml.GeoBox(west: -10, south: -10, east: 10, north: 10);
    ml.MapController? createdController;
    const childKey = ValueKey('child');

    final events = <ml.MapEvent>[];
    void record(ml.MapEvent event) {
      events.add(event);
    }

    Future<void> recordAsync(ml.MapEvent event) async {
      events.add(event);
    }

    const point = ml.Geographic(lon: 1, lat: 2);
    const camera = ml.CameraPosition(
      center: point,
      zoom: 3,
      bearing: 4,
      pitch: 0,
    );
    const reason = ml.CameraChangeReason.programmatic;

    const click = ml.MapEventClick(point: point, screenPoint: Offset.zero);
    final doubleClick = ml.MapEventDoubleClick(
      point: point,
      screenPoint: Offset.zero,
    );
    const secondaryClick = ml.MapEventSecondaryClick(
      point: point,
      screenPoint: Offset.zero,
    );
    const longClick = ml.MapEventLongClick(
      point: point,
      screenPoint: Offset.zero,
    );
    final dragStart = ml.MapEventDragStart(
      point: point,
      screenPoint: Offset.zero,
    );
    const drag = ml.MapEventDrag(point: point, screenPoint: Offset.zero);
    const dragEnd = ml.MapEventDragEnd(point: point, screenPoint: Offset.zero);
    const pointerMove = ml.MapEventPointerMove(
      point: point,
      screenPoint: Offset.zero,
    );
    const pointerLeave = ml.MapEventPointerLeave();
    const cameraMoveStart = ml.MapEventCameraMoveStart(reason: reason);
    const cameraMove = ml.MapEventCameraMove(camera: camera, reason: reason);
    const cameraMoveEnd = ml.MapEventCameraMoveEnd(
      camera: camera,
      reason: reason,
    );
    const idle = ml.MapEventIdle();
    const error = ml.MapEventError(
      kind: ml.MapErrorKind.other,
      message: 'test error',
    );
    const styleImageMissing = ml.MapEventStyleImageMissing(id: 'missing');
    void resolveStyleImage(ml.StyleController style, String id) {}
    const loadingStarted = ml.MapEventLoadingStarted();
    const loadingFinished = ml.MapEventLoadingFinished();
    const sourceChanged = ml.MapEventSourceChanged(sourceId: 'source');
    const tile = ml.MapEventTile(
      operation: ml.MapTileOperation.startParse,
      sourceId: 'source',
      z: 1,
      x: 2,
      y: 3,
      overscaledZ: 1,
    );
    const renderFrame = ml.MapEventRenderFrame(fullyRendered: true);
    const renderMap = ml.MapEventRenderMap(fullyRendered: true);
    const glyphs = ml.MapEventGlyphs(
      state: ml.MapResourceState.requested,
      fontStack: ['test'],
      first: 0,
      last: 1,
    );
    const sprite = ml.MapEventSprite(
      state: ml.MapResourceState.loaded,
      id: 'sprite',
      url: 'sprite.json',
    );
    const renderingChanged = ml.MapEventRenderingChanged(paused: true);
    const resize = ml.MapEventResize(size: Size(800, 600));

    await pumpLayer(
      tester,
      layer: MapLibreLayer(
        style: const ml.MapStyle.json('{}'),
        minZoom: 2,
        maxZoom: 12,
        maxBounds: bounds,
        paused: true,
        onMapCreated: (controller) => createdController = controller,
        onStyleLoaded: (_) {},
        onClick: record,
        onDoubleClick: recordAsync,
        onSecondaryClick: record,
        onLongClick: record,
        onDragStart: recordAsync,
        onDrag: record,
        onDragEnd: record,
        onPointerMove: record,
        onPointerLeave: record,
        onCameraMoveStart: record,
        onCameraMove: record,
        onCameraMoveEnd: record,
        onIdle: record,
        onError: record,
        onStyleImageMissing: record,
        resolveStyleImage: resolveStyleImage,
        onLoadingStarted: record,
        onLoadingFinished: record,
        onSourceChanged: record,
        onTile: record,
        onRenderFrame: record,
        onRenderMap: record,
        onGlyphs: record,
        onSprite: record,
        onRenderingChanged: record,
        onResize: record,
        children: const [SizedBox(key: childKey)],
      ),
    );

    expect(events, hasLength(1));
    final initialRenderingEvent = events.single as ml.MapEventRenderingChanged;
    expect(initialRenderingEvent.paused, isTrue);
    events.clear();

    final widget = platform.lastState!.widget;
    expect(widget.options.style, const ml.MapStyle.json('{}'));
    expect(widget.options.minZoom, 2);
    expect(widget.options.maxZoom, 12);
    expect(widget.options.maxBounds, bounds);
    expect(widget.paused, isTrue);
    expect(find.byKey(childKey), findsOneWidget);
    expect(createdController, same(platform.lastState));
    expect(widget.resolveStyleImage, resolveStyleImage);
    final style = _RecordingStyle();
    ml.StyleController? loadedStyle;
    await pumpLayer(
      tester,
      layer: MapLibreLayer(onStyleLoaded: (style) => loadedStyle = style),
    );
    platform.lastState!.widget.onStyleLoaded!(style);
    expect(style.calls, ['setProjection(mercator)', 'setTerrain(null)']);
    expect(loadedStyle, same(style));

    widget.onClick!(click);
    await widget.onDoubleClick!(doubleClick);
    widget.onSecondaryClick!(secondaryClick);
    widget.onLongClick!(longClick);
    await widget.onDragStart!(dragStart);
    widget.onDrag!(drag);
    widget.onDragEnd!(dragEnd);
    widget.onPointerMove!(pointerMove);
    widget.onPointerLeave!(pointerLeave);
    widget.onCameraMoveStart!(cameraMoveStart);
    widget.onCameraMove!(cameraMove);
    widget.onCameraMoveEnd!(cameraMoveEnd);
    widget.onIdle!(idle);
    widget.onError!(error);
    widget.onStyleImageMissing!(styleImageMissing);
    widget.onLoadingStarted!(loadingStarted);
    widget.onLoadingFinished!(loadingFinished);
    widget.onSourceChanged!(sourceChanged);
    widget.onTile!(tile);
    widget.onRenderFrame!(renderFrame);
    widget.onRenderMap!(renderMap);
    widget.onGlyphs!(glyphs);
    widget.onSprite!(sprite);
    widget.onRenderingChanged!(renderingChanged);
    widget.onResize!(resize);

    final expectedEvents = [
      click,
      doubleClick,
      secondaryClick,
      longClick,
      dragStart,
      drag,
      dragEnd,
      pointerMove,
      pointerLeave,
      cameraMoveStart,
      cameraMove,
      cameraMoveEnd,
      idle,
      error,
      styleImageMissing,
      loadingStarted,
      loadingFinished,
      sourceChanged,
      tile,
      renderFrame,
      renderMap,
      glyphs,
      sprite,
      renderingChanged,
      resize,
    ];
    expect(events, hasLength(expectedEvents.length));
    for (var i = 0; i < expectedEvents.length; i++) {
      expect(events[i], same(expectedEvents[i]));
    }
  });

  testWidgets('leaves event callbacks unset when omitted', (tester) async {
    await pumpLayer(tester);
    final widget = platform.lastState!.widget;
    expect(<Object?>[
      widget.onClick,
      widget.onDoubleClick,
      widget.onSecondaryClick,
      widget.onLongClick,
      widget.onDragStart,
      widget.onDrag,
      widget.onDragEnd,
      widget.onPointerMove,
      widget.onPointerLeave,
      widget.onCameraMoveStart,
      widget.onCameraMove,
      widget.onCameraMoveEnd,
      widget.onIdle,
      widget.onError,
      widget.onStyleImageMissing,
      widget.resolveStyleImage,
      widget.onLoadingStarted,
      widget.onLoadingFinished,
      widget.onSourceChanged,
      widget.onTile,
      widget.onRenderFrame,
      widget.onRenderMap,
      widget.onGlyphs,
      widget.onSprite,
      widget.onRenderingChanged,
      widget.onResize,
    ], everyElement(isNull));
  });

  testWidgets('the map camera follows the flutter_map camera', (tester) async {
    final controller = await pumpLayer(tester);

    controller.moveAndRotate(const LatLng(30, 40), 7, 90);
    await tester.pump();

    final camera = platform.lastState!.widget.camera;
    expect(camera?.center.lat, closeTo(30, 1e-9));
    expect(camera?.center.lon, closeTo(40, 1e-9));
    expect(camera?.zoom, closeTo(6, 1e-9));
    expect(camera?.bearing, closeTo(-90, 1e-9));
    // The camera is applied by the map while it builds, not through the
    // controller.
    expect(platform.lastState!.moveCameraCalls, isEmpty);
  });
}

/// A [ml.StyleController] that records the calls that keep a map flat.
class _RecordingStyle implements ml.StyleController {
  final calls = <String>[];

  @override
  void setProjection(ml.Expression<ml.MapProjection> projection) =>
      calls.add('setProjection(${projection.toJson()})');

  @override
  void setTerrain(ml.StyleTerrain? terrain) =>
      calls.add('setTerrain($terrain)');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
