import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_map/src/map/inherited_model.dart' as fm;
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:flutter_map_maplibre/src/flutter_map_controller.dart';
import 'package:flutter_map_maplibre/src/ground_transform.dart';
import 'package:flutter_map_maplibre/src/map_layers.dart';
import 'package:flutter_map_maplibre/src/style_layers.dart';
import 'package:maplibre/maplibre.dart';

/// Wrap a flutter_map layer with a [FlutterMapAdapter] to use it as a layer
/// in the [MapLibreMap.children] list as a layer.
///
/// The layer is drawn at the camera of the map frame that is on screen, so it
/// stays on the map while the camera moves. That also holds inside the
/// [MapLibreLayer.children] of a [MapLibreLayer]: use it there for
/// `flutter_map` layers that must not float above the map while the
/// `FlutterMap` camera moves.
///
/// MapLibre draws a [fm.PolylineLayer], [fm.PolygonLayer] or
/// [fm.CircleLayer] child as its own layers, on the ground of a pitched map,
/// of terrain and of a globe. A [fm.MarkerLayer] child shows its markers
/// with a [WidgetLayer], so they stand upright on a pitched map and follow
/// terrain and a globe, unless a marker is sized in meters. Other layers lie
/// on the ground of a pitched or rolled map and hide on a globe or terrain,
/// which `flutter_map` can't draw.
///
/// Inside a [MapLibreMap], [fm.MapController.of] returns a controller that
/// moves the MapLibre camera. Inside a [MapLibreLayer], it returns the
/// controller of the surrounding [fm.FlutterMap].
class FlutterMapAdapter extends StatefulWidget {
  /// Create a new [FlutterMapAdapter] to use flutter_map layers inside of
  /// [MapLibreMap.children].
  const new({required this.child, super.key});

  /// The flutter_map layer widget.
  final Widget child;

  @override
  State<FlutterMapAdapter> createState() => _FlutterMapAdapterState();
}

class _FlutterMapAdapterState extends State<FlutterMapAdapter> {
  static const _options = fm.MapOptions(
    interactionOptions: fm.InteractionOptions(flags: fm.InteractiveFlag.none),
  );

  MapLibreFlutterMapController? _controller;

  /// The child that [_mapLayers] and [_styleLayer] were converted from.
  Widget? _converted;

  /// The MapLibre layers that draw the child, see [mapLibreLayers].
  List<Layer>? _mapLayers;

  /// Whether style layers draw the child, see [isStyleLayer].
  bool _styleLayer = false;

  /// Converts the child once, not for each frame of a moving camera, so
  /// that the map gets the same features again.
  void _convert() {
    if (identical(_converted, widget.child)) return;
    _converted = widget.child;
    _mapLayers = mapLibreLayers(widget.child);
    _styleLayer = _mapLayers == null && isStyleLayer(widget.child);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = MapController.maybeOf(context);
    final camera = CameraPosition.maybeOf(context);
    if (controller == null || camera == null) return const SizedBox.shrink();

    // MapLibre draws these layers itself, on every kind of ground.
    _convert();
    if (_mapLayers case final layers?) return MapChild(layers: layers);
    if (_styleLayer) return MapLibreStyleLayers(widget.child);

    // Inside a MapLibreLayer, the layers keep the controller, options and
    // camera limits of the surrounding FlutterMap.
    final outerController = fm.MapController.maybeOf(context);
    final outerOptions = fm.MapOptions.maybeOf(context);
    final outerCamera = fm.MapCamera.maybeOf(context);

    final fm.MapController fmController;
    if (outerController != null) {
      fmController = outerController;
    } else {
      final forwarding = _controller ??= MapLibreFlutterMapController(
        controller,
      );
      forwarding.mapController = controller;
      fmController = forwarding;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final fmCamera = camera.toFlutterMapCamera(
          constraints,
          minZoom: outerCamera?.minZoom,
          maxZoom: outerCamera?.maxZoom,
        );
        if (outerController == null) _controller!.updateCamera(fmCamera);
        Widget layers(fm.MapCamera camera, [Widget? child]) =>
            fm.MapInheritedModel(
              options: outerOptions ?? _options,
              controller: fmController,
              camera: camera,
              child: child ?? widget.child,
            );

        // Markers sized in meters depend on the zoom.
        if (mapLibreWidgetLayer(widget.child, camera.zoom)
            case final markers?) {
          return layers(fmCamera, markers);
        }

        // One widget structure for every kind of ground, so the layers keep
        // their state when the ground changes.
        final ground = _ground(controller, fmCamera);
        final (layerCamera, transform) = switch (ground) {
          // flutter_map draws the map as MapLibre does.
          _Flat() || _Curved() => (fmCamera, Matrix4.identity()),
          // flutter_map draws the plane and the transform moves it.
          _Tilted(:final camera, :final toScreen) => (
            camera,
            toScreen.toMatrix4(),
          ),
        };
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: 0,
            minHeight: 0,
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: Transform(
              transform: transform,
              child: SizedBox.fromSize(
                size: layerCamera.nonRotatedSize,
                // Not flat Web Mercator, such as a globe or terrain, which
                // flutter_map can't draw.
                child: Offstage(
                  offstage: ground is _Curved,
                  child: layers(layerCamera),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// How MapLibre draws the ground compared to [camera], the flutter_map camera
/// of the same center, zoom and bearing.
_Ground _ground(MapController controller, fm.MapCamera camera) {
  final size = camera.nonRotatedSize;
  if (size.isEmpty) return const _Flat();
  // Four corners of a square around the center of the screen and a point
  // off its diagonals, in the screen coordinates of flutter_map.
  final d = size.shortestSide / 4;
  final center = size.center(Offset.zero);
  final points = [
    center + Offset(-d, -d),
    center + Offset(d, -d),
    center + Offset(d, d),
    center + Offset(-d, d),
    center + Offset(d / 2, d / 3),
  ];
  List<Offset> onScreen(fm.MapCamera camera) => controller.toScreenLocations([
    for (final point in points) camera.screenOffsetToLatLng(point).toPosition(),
  ]);

  final screen = onScreen(camera);
  final flat = [
    for (final (i, point) in points.indexed) (screen[i] - point).distance,
  ].every((distance) => distance < 0.5);
  if (flat) return const _Flat();

  // A pitch or roll draws flat ground in perspective: flutter_map draws it
  // without a bearing, which the perspective turns.
  final north = camera.withRotation(0);
  final tilted = onScreen(north);
  final toScreen = Homography.fromPoints(
    points.sublist(0, 4),
    tilted.sublist(0, 4),
  );
  final check = toScreen?.apply(points[4]);
  if (toScreen == null || check == null || (check - tilted[4]).distance > 1) {
    return const _Curved();
  }
  final ground = visibleGround(toScreen, size);
  return _Tilted(
    fm.MapCamera(
      crs: camera.crs,
      center: north.screenOffsetToLatLng(ground.center),
      zoom: camera.zoom,
      rotation: 0,
      nonRotatedSize: ground.size,
      minZoom: camera.minZoom,
      maxZoom: camera.maxZoom,
    ),
    toScreen.translated(ground.topLeft),
  );
}

sealed class _Ground {
  const new();
}

/// As flutter_map draws it.
final class _Flat extends _Ground {
  const new();
}

/// Not a plane, so that flutter_map can't draw it.
final class _Curved extends _Ground {
  const new();
}

/// A tilted or rolled plane: flutter_map draws it with [camera], and
/// [toScreen] moves that drawing to where MapLibre draws the ground.
final class _Tilted extends _Ground {
  const new(this.camera, this.toScreen);

  final fm.MapCamera camera;
  final Homography toScreen;
}
