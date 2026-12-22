import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_map_maplibre/src/extensions.dart';
import 'package:maplibre/maplibre.dart';

/// The source type that serves the tiles of a [fm.TileLayer] whose tiles
/// MapLibre can't load from a URL template, see [registerTileProviders].
const _tileSourceType = 'flutter-map-tiles';

/// The option of a source of [_tileSourceType] that names its tile layer in
/// [_tileLayers].
const _tileLayerOption = 'flutterMapTileLayer';

/// The tile layers of the sources of [_tileSourceType], by their option
/// [_tileLayerOption].
final _tileLayers = <String, fm.TileLayer>{};

bool _registered = false;

/// Lets MapLibre draw the tiles of a [fm.TileLayer] that loads them other
/// than from a URL template, such as with a tile provider of a file, an
/// asset, an MBTiles or PMTiles archive or a cache, or with WMS.
///
/// Call it once, before the first map starts, for example in `main`.
void registerTileProviders() {
  if (_registered) return;
  MapLibreRegistry.addSourceType(
    const SourceType.raster(
      name: _tileSourceType,
      tileSize: 256,
      fetchTile: _fetchTile,
    ),
  );
  _registered = true;
}

Future<TileResponse> _fetchTile(TileRequest request) async {
  final layer = _tileLayers[request.options[_tileLayerOption]];
  if (layer == null) return const TileResponse.empty();
  final tile = request.tile;
  final image = layer.tileProvider.getImage(
    fm.TileCoordinates(tile.x, tile.y, tile.z),
    layer,
  );
  final bytes = await _encoded(image);
  return bytes == null ? const TileResponse.missing() : .image(bytes);
}

/// The encoded bytes of [image], or null if it has none.
Future<Uint8List?> _encoded(ImageProvider image) async {
  if (image is MemoryImage) return image.bytes;
  final completer = Completer<ui.Image?>();
  final stream = image.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      stream.removeListener(listener);
      completer.complete(info.image.clone());
      info.dispose();
    },
    onError: (_, _) {
      stream.removeListener(listener);
      completer.complete(null);
    },
  );
  stream.addListener(listener);
  final decoded = await completer.future;
  if (decoded == null) return null;
  try {
    final data = await decoded.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } finally {
    decoded.dispose();
  }
}

/// A source and the style layer that draws it.
@immutable
class _StyleLayer {
  const new(
    this.source,
    this.opacity,
    this.minZoom,
    this.maxZoom, [
    this.tiles,
  ]);

  final Source source;

  /// The tile layer whose provider serves the tiles of [source], if MapLibre
  /// can't load them itself.
  final fm.TileLayer? tiles;
  final double opacity;
  final double minZoom;
  final double maxZoom;

  StyleLayer layer(String id) => RasterStyleLayer(
    id: id,
    sourceId: source.id,
    minZoom: minZoom,
    maxZoom: maxZoom,
    opacity: .literal(opacity),
    // flutter_map shows new tiles at once.
    fadeDuration: const .literal(0),
  );
}

/// The style layers that draw [layer] as `flutter_map` does, with ids that
/// start with [id], or null if [layer] is no tile or overlay image layer of
/// `flutter_map`.
List<_StyleLayer>? _styleLayers(Widget layer, String id) => switch (layer) {
  final fm.TileLayer layer => [_tiles(layer, id)],
  fm.OverlayImageLayer(:final overlayImages) => [
    for (final (i, image) in overlayImages.indexed)
      _StyleLayer(
        ImageSource.provider(
          id: '$id-$i',
          image: image.imageProvider,
          coordinates: _corners(image),
        ),
        image.opacity,
        0,
        24,
      ),
  ],
  _ => null,
};

/// Whether MapLibre loads the tiles of [provider] as [provider] does: a
/// [fm.NetworkTileProvider] with no headers but the user agent, which
/// MapLibre sends itself, and no fallback URL.
bool _loadsLikeMapLibre(fm.TileProvider provider, fm.TileLayer layer) =>
    provider.runtimeType == fm.NetworkTileProvider &&
    provider.headers.keys.every((name) => name.toLowerCase() == 'user-agent') &&
    layer.fallbackUrl == null;

_StyleLayer _tiles(fm.TileLayer layer, String id) {
  // MapLibre zoom levels are one lower, its tiles are 512 pixels wide,
  // and its layers end at zoom 24.
  final minZoom = (layer.minZoom - 1).clamp(0, 24).toDouble();
  final maxZoom = (layer.maxZoom - 1).clamp(0, 24).toDouble();
  final bounds = switch (layer.tileBounds) {
    final b? => [b.west, b.south, b.east, b.north],
    null => const [-180.0, -85.051129, 180.0, 85.051129],
  };
  final template = layer.urlTemplate;
  final provider = layer.tileProvider;
  final Source source;
  if (template != null &&
      _loadsLikeMapLibre(provider, layer) &&
      layer.wmsOptions == null &&
      layer.zoomOffset == 0 &&
      !layer.zoomReverse) {
    // MapLibre loads the tiles of the template itself.
    // The placeholders of TileProvider.generateReplacementMap.
    final placeholders = {
      'r': layer.resolvedRetinaMode == fm.RetinaMode.server ? '@2x' : '',
      'd': '${layer.tileDimension}',
      ...layer.additionalOptions,
      'x': '{x}',
      'y': '{y}',
      'z': '{z}',
    };
    String fill(String subdomain) => template.replaceAllMapped(
      fm.TileProvider.templatePlaceholderElement,
      (match) => match.group(1) == 's'
          ? subdomain
          : placeholders[match.group(1)] ?? match.group(0)!,
    );
    source = RasterSource.tiles(
      id: id,
      tiles: template.contains('{s}') && layer.subdomains.isNotEmpty
          ? [for (final subdomain in layer.subdomains) fill(subdomain)]
          : [fill('')],
      bounds: bounds,
      minZoom: layer.minNativeZoom.toDouble(),
      maxZoom: layer.maxNativeZoom.toDouble(),
      tileSize: layer.tileDimension,
      scheme: layer.tms ? .tms : .xyz,
    );
  } else {
    if (!_registered) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError(
            'Call registerTileProviders() before the first map starts to '
            'draw a TileLayer with ${provider.runtimeType} on MapLibre.',
          ),
          library: 'flutter_map_maplibre',
        ),
      );
    }
    source = PluginSource(
      id: id,
      type: _tileSourceType,
      options: {
        _tileLayerOption: id,
        'minzoom': layer.minNativeZoom,
        'maxzoom': layer.maxNativeZoom,
        'tileSize': layer.tileDimension,
        'bounds': bounds,
      },
    );
  }
  return _StyleLayer(
    source,
    1,
    minZoom,
    maxZoom,
    source is PluginSource ? layer : null,
  );
}

/// The corners of [image] on the map.
LngLatQuad _corners(fm.BaseOverlayImage image) {
  switch (image) {
    case fm.OverlayImage(:final bounds):
      return LngLatQuad(
        topLeft: bounds.northWest.toPosition(),
        topRight: bounds.northEast.toPosition(),
        bottomRight: bounds.southEast.toPosition(),
        bottomLeft: bounds.southWest.toPosition(),
      );
    case fm.RotatedOverlayImage(
      :final topLeftCorner,
      :final bottomLeftCorner,
      :final bottomRightCorner,
    ):
      // The fourth corner completes the parallelogram on the projected map,
      // as flutter_map draws it.
      const crs = fm.Epsg3857();
      final topRight = crs.offsetToLatLng(
        crs.latLngToOffset(topLeftCorner, 0) -
            crs.latLngToOffset(bottomLeftCorner, 0) +
            crs.latLngToOffset(bottomRightCorner, 0),
        0,
      );
      return LngLatQuad(
        topLeft: topLeftCorner.toPosition(),
        topRight: topRight.toPosition(),
        bottomRight: bottomRightCorner.toPosition(),
        bottomLeft: bottomLeftCorner.toPosition(),
      );
    default:
      throw UnsupportedError('${image.runtimeType}');
  }
}

/// Whether MapLibre can draw [layer] as style layers, see
/// [MapLibreStyleLayers].
bool isStyleLayer(Widget layer) => switch (layer) {
  fm.TileLayer() => true,
  fm.OverlayImageLayer(:final overlayImages) => overlayImages.every(
    (image) => image is fm.OverlayImage || image is fm.RotatedOverlayImage,
  ),
  _ => false,
};

/// Draws a [fm.TileLayer] or [fm.OverlayImageLayer] with style layers of
/// the map: it adds them to every style that the map loads and removes them
/// when it leaves the tree.
class MapLibreStyleLayers extends StatefulWidget {
  /// Draws [layer] with style layers of the map.
  const new(this.layer, {super.key});

  /// The tile or overlay image layer of `flutter_map`.
  final Widget layer;

  @override
  State<MapLibreStyleLayers> createState() => _MapLibreStyleLayersState();
}

class _MapLibreStyleLayersState extends State<MapLibreStyleLayers> {
  static var _nextId = 0;

  final String _id = 'flutter-map-${_nextId++}';
  var _generation = 0;
  StyleController? _style;
  List<_StyleLayer> _layers = const [];
  Widget? _shown;

  /// The last change of the style layers, which the next one waits for.
  Future<void> _changes = Future.value();

  @override
  void dispose() {
    _apply(null, const []);
    // flutter_map disposes the tile provider of a tile layer that leaves
    // the tree.
    if (widget.layer case final fm.TileLayer layer) {
      unawaited(_changes.then((_) => layer.tileProvider.dispose()));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = StyleController.maybeOf(context);
    if (!identical(style, _style) || !sameStyleLayers(widget.layer, _shown)) {
      _shown = widget.layer;
      final layers = _styleLayers(widget.layer, '$_id-${_generation++}');
      _apply(style, layers ?? const []);
    }
    return const SizedBox.shrink();
  }

  void _apply(StyleController? style, List<_StyleLayer> layers) {
    final old = _style;
    final oldLayers = _layers;
    _style = style;
    _layers = layers;
    // Each change waits for the one before, so that layers are added and
    // removed in order and a new style layer never shares an id with an old
    // one.
    _changes = _changes.then((_) async {
      for (final layer in oldLayers) {
        _tileLayers.remove(layer.source.id);
        if (old == null) continue;
        try {
          await old.layers.remove('${layer.source.id}-layer');
          await old.sources.remove(layer.source.id);
        } on Object {
          // The style that the map no longer shows took its layers along.
        }
      }
      if (style == null) return;
      for (final layer in layers) {
        if (layer.tiles case final tiles?) _tileLayers[layer.source.id] = tiles;
      }
      try {
        for (final layer in layers) {
          await style.sources.add(layer.source);
          await style.layers.add(layer.layer('${layer.source.id}-layer'));
        }
      } on Object catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'flutter_map_maplibre',
            context: ErrorDescription('while adding the layers of $widget'),
          ),
        );
      }
    });
  }
}

/// The sources of the style layers that draw [layer], see [_styleLayers].
@visibleForTesting
List<Source>? styleSourcesOf(Widget layer, String id) => [
  for (final layer in _styleLayers(layer, id) ?? const <_StyleLayer>[])
    layer.source,
];

/// Whether [a] and [b] draw the same, so that the style keeps its layers.
@visibleForTesting
bool sameStyleLayers(Widget a, Widget? b) => switch ((a, b)) {
  _ when identical(a, b) => true,
  (final fm.TileLayer a, final fm.TileLayer b) =>
    a.urlTemplate == b.urlTemplate &&
        // TileLayer builds a new NetworkTileProvider when it gets none.
        (identical(a.tileProvider, b.tileProvider) ||
            a.tileProvider.runtimeType == fm.NetworkTileProvider &&
                b.tileProvider.runtimeType == fm.NetworkTileProvider) &&
        listEquals(a.subdomains, b.subdomains) &&
        mapEquals(a.additionalOptions, b.additionalOptions) &&
        a.minZoom == b.minZoom &&
        a.maxZoom == b.maxZoom &&
        a.minNativeZoom == b.minNativeZoom &&
        a.maxNativeZoom == b.maxNativeZoom &&
        a.tms == b.tms &&
        a.tileBounds == b.tileBounds &&
        a.fallbackUrl == b.fallbackUrl &&
        _wmsUrl(a) == _wmsUrl(b) &&
        a.zoomOffset == b.zoomOffset &&
        a.zoomReverse == b.zoomReverse &&
        a.tileDimension == b.tileDimension &&
        a.resolvedRetinaMode == b.resolvedRetinaMode &&
        mapEquals(a.tileProvider.headers, b.tileProvider.headers),
  (
    fm.OverlayImageLayer(overlayImages: final a),
    fm.OverlayImageLayer(overlayImages: final b),
  ) =>
    a.length == b.length &&
        [
          for (var i = 0; i < a.length; i++)
            a[i].imageProvider == b[i].imageProvider &&
                a[i].opacity == b[i].opacity &&
                _sameCorners(_corners(a[i]), _corners(b[i])),
        ].every((same) => same),
  _ => false,
};

/// A tile URL of the WMS options of [layer], which have no equality.
String? _wmsUrl(fm.TileLayer layer) =>
    layer.wmsOptions?.getUrl(const fm.TileCoordinates(0, 0, 0), 256, false);

bool _sameCorners(LngLatQuad a, LngLatQuad b) =>
    a.topLeft == b.topLeft &&
    a.topRight == b.topRight &&
    a.bottomRight == b.bottomRight &&
    a.bottomLeft == b.bottomLeft;
