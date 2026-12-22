import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:flutter_map_maplibre/src/ground_transform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLibrePlatform;

import 'fake_maplibre_platform.dart';

/// Records the flutter_map camera and controller of each build.
class _Probe extends StatelessWidget {
  const new(this.builds);

  final List<(fm.MapCamera, fm.MapController)> builds;

  @override
  Widget build(BuildContext context) {
    builds.add((fm.MapCamera.of(context), fm.MapController.of(context)));
    return const SizedBox.expand();
  }
}

void main() {
  late FakeMapLibrePlatform platform;

  setUp(() {
    platform = FakeMapLibrePlatform();
    MapLibrePlatform.instance = platform;
  });

  testWidgets('renders nothing outside of a MapLibreMap', (tester) async {
    const childKey = ValueKey('child');
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: FlutterMapAdapter(child: SizedBox(key: childKey)),
      ),
    );
    expect(find.byKey(childKey), findsNothing);
  });

  Future<List<(fm.MapCamera, fm.MapController)>> pumpAdapter(
    WidgetTester tester,
  ) async {
    final builds = <(fm.MapCamera, fm.MapController)>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MapLibreMap(
          children: [FlutterMapAdapter(child: _Probe(builds))],
        ),
      ),
    );
    return builds;
  }

  testWidgets('MapLibre draws the markers and shapes of flutter_map', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MapLibreMap(
          children: [
            FlutterMapAdapter(
              child: fm.MarkerLayer(
                markers: [
                  fm.Marker(
                    point: const LatLng(1, 2),
                    child: Container(key: const ValueKey('marker')),
                  ),
                ],
              ),
            ),
            FlutterMapAdapter(
              child: fm.PolylineLayer(
                polylines: [
                  fm.Polyline(points: const [LatLng(0, 0), LatLng(1, 1)]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 2, lat: 1),
        zoom: 5,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();

    expect(find.byType(WidgetLayer), findsOneWidget);
    expect(find.byKey(const ValueKey('marker')), findsOneWidget);
    final child = tester.widget<MapChild>(find.byType(MapChild));
    expect(child.layers.single, isA<PolylineLayer>());
    // A moving camera doesn't convert the shapes again.
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 3, lat: 1),
        zoom: 6,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();
    expect(
      tester.widget<MapChild>(find.byType(MapChild)).layers,
      same(child.layers),
    );
  });

  testWidgets('draws the layer at the camera of the frame on screen', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 10, lat: 20),
        zoom: 3,
        bearing: 30,
        pitch: 0,
      ),
    );
    await tester.pump();

    final camera = builds.last.$1;
    expect(camera.center, const LatLng(20, 10));
    expect(camera.zoom, 4);
    expect(camera.rotation, -30);
    expect(camera.nonRotatedSize, const Size(800, 600));
  });

  testWidgets('keeps one flutter_map controller while the camera moves', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    for (var i = 1; i <= 3; i++) {
      platform.lastState!.showCamera(
        CameraPosition(
          center: Geographic(lon: i.toDouble(), lat: 0),
          zoom: 2,
          bearing: 0,
          pitch: 0,
        ),
      );
      await tester.pump();
    }
    expect(builds.length, greaterThanOrEqualTo(4));
    expect(builds.map((b) => b.$2).toSet(), hasLength(1));
  });

  testWidgets('the flutter_map controller moves the MapLibre camera', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final state = platform.lastState!..moveCameraCalls.clear();

    expect(controller.move(const LatLng(30, 40), 7), isTrue);
    expect(controller.rotate(90), isTrue);

    expect(state.moveCameraCalls, hasLength(2));
    final move = state.moveCameraCalls.first;
    expect(move.center?.lat, closeTo(30, 1e-9));
    expect(move.center?.lon, closeTo(40, 1e-9));
    expect(move.zoom, 6);
    expect(state.moveCameraCalls.last.bearing, -90);
  });

  testWidgets('the flutter_map controller emits the MapLibre camera changes', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    final events = <fm.MapEvent>[];
    final sub = builds.last.$2.mapEventStream.listen(events.add);
    addTearDown(sub.cancel);

    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 5, lat: 5),
        zoom: 2,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();

    expect(events.whereType<fm.MapEventMove>(), hasLength(1));
    expect(
      events.whereType<fm.MapEventMove>().single.camera.center,
      const LatLng(5, 5),
    );
  });

  testWidgets('a request can undo one the map does not show yet', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final state = platform.lastState!..moveCameraCalls.clear();

    expect(controller.rotate(90), isTrue);
    expect(controller.rotate(0), isTrue);

    expect(state.moveCameraCalls.map((c) => c.bearing), [-90, 0]);
  });

  testWidgets('a camera change does not end a pending request', (tester) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final state = platform.lastState!..moveCameraCalls.clear();

    expect(controller.rotate(90), isTrue);
    state.showCamera(
      const CameraPosition(
        center: Geographic(lon: 1, lat: 1),
        zoom: 2,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();
    expect(controller.rotate(0), isTrue);
    // Once the map shows it, the same request changes nothing.
    state.showCamera(
      const CameraPosition(
        center: Geographic(lon: 1, lat: 1),
        zoom: 2,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();
    expect(controller.rotate(0), isFalse);

    expect(state.moveCameraCalls.map((c) => c.bearing), [-90, 0]);
  });

  testWidgets('a resize does not end a pending request', (tester) async {
    final builds = <(fm.MapCamera, fm.MapController)>[];
    Widget map(double width) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: width,
          height: 300,
          child: MapLibreMap(
            children: [FlutterMapAdapter(child: _Probe(builds))],
          ),
        ),
      ),
    );
    await tester.pumpWidget(map(400));
    final controller = builds.last.$2;
    final state = platform.lastState!..moveCameraCalls.clear();

    expect(controller.rotate(90), isTrue);
    await tester.pumpWidget(map(500));
    expect(builds.last.$1.nonRotatedSize, const Size(500, 300));
    expect(controller.rotate(0), isTrue);

    expect(state.moveCameraCalls.map((c) => c.bearing), [-90, 0]);
  });

  testWidgets('events after a resize carry the id of the request', (
    tester,
  ) async {
    final builds = <(fm.MapCamera, fm.MapController)>[];
    Widget map(double width) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: width,
          height: 300,
          child: MapLibreMap(
            children: [FlutterMapAdapter(child: _Probe(builds))],
          ),
        ),
      ),
    );
    await tester.pumpWidget(map(400));
    final controller = builds.last.$2;
    final events = <fm.MapEvent>[];
    final sub = controller.mapEventStream.listen(events.add);
    addTearDown(sub.cancel);

    controller.rotate(90, id: 'turn');
    await tester.pumpWidget(map(500));
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 0, lat: 0),
        zoom: 0,
        bearing: -90,
        pitch: 0,
      ),
    );
    await tester.pump();

    expect(events.whereType<fm.MapEventNonRotatedSizeChange>(), hasLength(1));
    expect(events.whereType<fm.MapEventRotate>().single.id, 'turn');
  });

  testWidgets('events carry the id of the request', (tester) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final events = <fm.MapEvent>[];
    final sub = controller.mapEventStream.listen(events.add);
    addTearDown(sub.cancel);

    controller.move(const LatLng(5, 5), 3, id: 'selection');
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 5, lat: 5),
        zoom: 2,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();

    expect(events.whereType<fm.MapEventMove>().single.id, 'selection');
  });

  testWidgets('an unrequested camera change leaves the request pending', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final events = <fm.MapEvent>[];
    final sub = controller.mapEventStream.listen(events.add);
    addTearDown(sub.cancel);

    controller.rotate(30, id: 'turn');
    // The map pans before it shows the requested rotation.
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 3, lat: 3),
        zoom: 1,
        bearing: 0,
        pitch: 0,
      ),
    );
    await tester.pump();
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 3, lat: 3),
        zoom: 1,
        bearing: -30,
        pitch: 0,
      ),
    );
    await tester.pump();

    final move = events.whereType<fm.MapEventMove>().single;
    expect(move.source, fm.MapEventSource.custom);
    expect(move.id, isNull);
    final rotate = events.whereType<fm.MapEventRotate>().single;
    expect(rotate.source, fm.MapEventSource.mapController);
    expect(rotate.id, 'turn');
  });

  testWidgets('a pan in the frame of a requested rotation is not requested', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final events = <fm.MapEvent>[];
    final sub = controller.mapEventStream.listen(events.add);
    addTearDown(sub.cancel);

    controller.rotate(30, id: 'turn');
    // The frame that shows the rotation also shows a pan.
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 3, lat: 3),
        zoom: 2,
        bearing: -30,
        pitch: 0,
      ),
    );
    await tester.pump();

    final move = events.whereType<fm.MapEventMove>().single;
    expect(move.source, fm.MapEventSource.custom);
    expect(move.id, isNull);
    final rotate = events.whereType<fm.MapEventRotate>().single;
    expect(rotate.source, fm.MapEventSource.mapController);
    expect(rotate.id, 'turn');
  });

  testWidgets('events of a request come from the map controller', (
    tester,
  ) async {
    final builds = await pumpAdapter(tester);
    final controller = builds.last.$2;
    final events = <fm.MapEvent>[];
    final sub = controller.mapEventStream.listen(events.add);
    addTearDown(sub.cancel);

    controller.moveAndRotate(const LatLng(5, 5), 3, 20);
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 5, lat: 5),
        zoom: 2,
        bearing: -20,
        pitch: 0,
      ),
    );
    await tester.pump();
    // A later camera change that nobody requested.
    platform.lastState!.showCamera(
      const CameraPosition(
        center: Geographic(lon: 6, lat: 6),
        zoom: 2,
        bearing: -20,
        pitch: 0,
      ),
    );
    await tester.pump();

    expect(events.map((e) => e.source), [
      fm.MapEventSource.mapController,
      fm.MapEventSource.mapController,
      fm.MapEventSource.custom,
    ]);
  });

  testWidgets('uses the FlutterMap controller inside a MapLibreLayer', (
    tester,
  ) async {
    final builds = <(fm.MapCamera, fm.MapController)>[];
    final fmController = fm.MapController();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: fm.FlutterMap(
          mapController: fmController,
          options: const fm.MapOptions(
            initialCenter: LatLng(10, 20),
            initialZoom: 5,
            maxZoom: 18,
          ),
          children: [
            MapLibreLayer(children: [FlutterMapAdapter(child: _Probe(builds))]),
          ],
        ),
      ),
    );
    await tester.pump();

    expect(builds.last.$2, same(fmController));
    // The layer is drawn at the camera of the MapLibre frame on screen, with
    // the zoom limits of the FlutterMap.
    final camera = builds.last.$1;
    expect(camera.center, const LatLng(0, 0));
    expect(camera.maxZoom, 18);
  });

  group('on a map that is not drawn flat', () {
    const camera = CameraPosition(
      center: Geographic(lon: 10, lat: 50),
      zoom: 10,
      bearing: 30,
      pitch: 0,
    );

    Future<List<(fm.MapCamera, fm.MapController)>> pumpDrawn(
      WidgetTester tester,
      Offset Function(Offset flat) drawGround,
    ) async {
      final builds = await pumpAdapter(tester);
      platform.lastState!
        ..drawGround = drawGround
        ..showCamera(camera);
      await tester.pump();
      return builds;
    }

    testWidgets('draws the layers on ground in perspective', (tester) async {
      // The ground as a pitched and rolled camera draws it: its top half
      // narrower, and turned.
      final perspective = Homography.fromPoints(
        const [Offset.zero, Offset(800, 0), Offset(800, 600), Offset(0, 600)],
        const [
          Offset(250, 120),
          Offset(600, 160),
          Offset(780, 580),
          Offset(20, 540),
        ],
      )!;
      final builds = await pumpDrawn(tester, (o) => perspective.apply(o)!);
      final (layerCamera, _) = builds.last;
      final transform = tester
          .widget<Transform>(
            find.ancestor(
              of: find.byType(_Probe),
              matching: find.byType(Transform),
            ),
          )
          .transform;
      final flat = camera.toFlutterMapCamera(
        BoxConstraints.tight(
          tester.view.physicalSize / tester.view.devicePixelRatio,
        ),
      );
      // The layers are drawn without a bearing, on more ground than the
      // screen shows unpitched.
      expect(layerCamera.rotation, 0);
      expect(layerCamera.nonRotatedSize.width, greaterThan(800));
      for (final point in [
        const LatLng(50, 10),
        const LatLng(50.05, 10.1),
        const LatLng(49.97, 9.9),
      ]) {
        final drawn = MatrixUtils.transformPoint(
          transform,
          layerCamera.latLngToScreenOffset(point),
        );
        final expected = perspective.apply(flat.latLngToScreenOffset(point))!;
        expect(drawn.dx, closeTo(expected.dx, 0.01));
        expect(drawn.dy, closeTo(expected.dy, 0.01));
      }
    });

    testWidgets('hides the layers on a curved map', (tester) async {
      await pumpDrawn(
        tester,
        (o) => o + Offset(0, (o.dx - 400) * (o.dx - 400) / 1000),
      );
      final offstage = tester.widget<Offstage>(
        find
            .ancestor(
              of: find.byType(_Probe, skipOffstage: false),
              matching: find.byType(Offstage, skipOffstage: false),
            )
            .first,
      );
      expect(offstage.offstage, isTrue);
    });

    testWidgets('keeps the layers when the ground changes', (tester) async {
      await pumpAdapter(tester);
      final state = platform.lastState!..showCamera(camera);
      await tester.pump();
      final probe = find.byType(_Probe, skipOffstage: false);
      final element = tester.element(probe);
      final perspective = Homography.fromPoints(
        const [Offset.zero, Offset(800, 0), Offset(800, 600), Offset(0, 600)],
        const [
          Offset(250, 120),
          Offset(600, 160),
          Offset(780, 580),
          Offset(20, 540),
        ],
      )!;
      for (final (i, drawGround) in <Offset Function(Offset)>[
        (o) => perspective.apply(o)!,
        (o) => o + Offset(0, (o.dx - 400) * (o.dx - 400) / 1000),
        (o) => o,
      ].indexed) {
        // A camera change makes the adapter look at the ground again.
        state
          ..drawGround = drawGround
          ..showCamera(
            CameraPosition(
              center: camera.center,
              zoom: camera.zoom + i + 1,
              bearing: camera.bearing,
              pitch: camera.pitch,
            ),
          );
        await tester.pump();
        expect(tester.element(probe), same(element));
      }
    });
  });
}
