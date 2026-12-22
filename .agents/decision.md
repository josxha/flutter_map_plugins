# Technical decisions

Append new decisions at the top. Format: date, decision, reason.

## 2026-12-22: FlutterMapAdapter lets MapLibre draw the flutter_map layers

The user asked that `flutter_map` layers follow a pitched map, 3D terrain and
a globe, and didn't want a hybrid that switches projections. So
`FlutterMapAdapter` converts every built-in `flutter_map` layer to MapLibre:
`TileLayer` becomes a raster source (MapLibre loads a URL template of the
default `NetworkTileProvider` itself; other providers, WMS and zoom offsets go
through a Dart source type that `registerTileProviders()` adds once, because
MapLibre registers source types per process), `OverlayImageLayer` becomes
image sources, polylines, polygons and circles become `maplibre` annotation
layers, and `MarkerLayer` becomes a `WidgetLayer`. Only layers it can't
convert, such as those of other packages, keep the perspective transform of
2026-12-02. What MapLibre doesn't draw (hit notifiers, gradients, polygon
labels, stroke caps and joins) is a documented, breaking limitation.

## 2026-12-02: flutter_map_maplibre 0.2.0 follows maplibre 0.5 (mln-rs)

`maplibre` 0.5 draws globes, terrain and camera roll on every platform.
`flutter_map` draws flat Web Mercator only, so `MapLibreLayer` sets the
projection to Mercator and removes the terrain on each style load.
`FlutterMapAdapter` compares where MapLibre and the `flutter_map` camera put
five points: equal means flat (drawn as before); a perspective transform
through four of them that also fits the fifth means a pitched or rolled
plane, which the adapter draws with a larger, unrotated `flutter_map` camera
and that transform; otherwise (globe, terrain) the layers hide in an
`Offstage`. The release waits for `maplibre` 0.5.0 on pub.dev.

## 2026-11-19: flutter_map_maplibre 0.1.0 is stable and depends on maplibre ^0.4.0

`maplibre` 0.4.0 is published as a stable version, so `flutter_map_maplibre`
0.1.0 (and the example) depend on `^0.4.0` instead of a pre-release. This
supersedes the pre-release channel decision of 2026-10-31 for this package,
and `pub publish` no longer warns about pre-release dependencies.

## 2026-11-17: Flutter 3.50: material_ui and Gradle 9

Flutter 3.50 deprecates `package:flutter/material.dart` in favour of
`package:material_ui`, and its Gradle plugin requires Gradle 9.3.1. All code
imports `package:material_ui/material_ui.dart` (`^1.11.1`, needs Flutter
3.47), so `flutter_map_compass` requires Flutter 3.47 from 1.2.0; the
mbtiles/pmtiles packages use it only in tests. The example uses Gradle 9.3.1,
AGP 9.1.1 and Kotlin Gradle plugin 2.4.10 with `android.builtInKotlin=false`
and `android.newDsl=false`, the setup that Flutter 3.50's migrator writes.

## 2026-10-31: Pre-release dependencies and release channels

`flutter_map_maplibre` is released as a pre-release (`0.1.0-pre.1`) while it
depends on `maplibre ^0.4.0-pre.1`. `vector_map_tiles_mbtiles` and
`vector_map_tiles_pmtiles` are released as stable versions although they
depend on `vector_map_tiles ^9.0.0-beta.9`, because the v9 betas are the
maintained line (stable v8 is outdated, v10 is the flutter_gpu rewrite). pub
warns about stable versions with pre-release dependencies, so the dry run in
`publish.yml` only reports; `dart pub publish --force` ignores warnings but
still fails on validation errors.

## 2026-10-31: The example app is hosted on Cloudflare (Workers static assets), not Firebase

A Cloudflare Worker with static assets builds and serves the example web app
(https://flutter-map-plugins.joscha-eckert.workers.dev), with preview
deployments for pull requests. Cloudflare recommends Workers for new projects and the
Pages option was not available in the maintainer's dashboard, so
`wrangler.jsonc` serves `example/build/web` as a single-page app
(`previews: {}` is required for `wrangler preview`). Dashboard settings, for
both the production and the preview (Vorschau-Basis) tab: build command
`chmod +x cloudflare_pages.sh && ./cloudflare_pages.sh`; deploy command
`npx wrangler deploy` (production) and `npx wrangler preview` (previews).
Cloudflare's build image has no Flutter, so the script clones the Flutter SDK
(`stable` branch, override with `FLUTTER_BRANCH`) and builds with `--wasm`. It
writes no COOP/COEP headers (see the 2026-11-17 decision). The GitHub Actions workflow still builds the web
app to verify it, but no longer deploys. Firebase config and the deploy job
were removed.

## 2026-10-31: Raising min Dart/Flutter or a dependency is not a breaking release

Bumping the minimum Dart or Flutter version, or a dependency constraint, is a
minor/patch release in these packages, not a major one. Pub resolves a version
that is allowed for the consumer's SDK, so older apps keep getting the older
package release.

## 2026-10-31: vector_map_tiles_* are outside the workspace

`vector_map_tiles` v9 beta needs `vector_tile_renderer ^6`, which needs
`protobuf ^3`. `pmtiles ^2` (used by `flutter_map_pmtiles`) needs `protobuf ^6`,
so they cannot share one workspace resolution. The packages resolve standalone
(no `resolution: workspace`). `vector_map_tiles_pmtiles` uses `pmtiles ^1.3` and
`vector_map_tiles ^9.0.0-beta.9` (later betas need `latlong2 ^0.10`, which
`pmtiles` 1.x forbids). `vector_map_tiles_mbtiles` uses the same version so both can be used in one app.
v10 (experimental flutter_gpu) is deliberately avoided.

## 2026-10-31: very_good_analysis 11 in all packages

All packages use `very_good_analysis ^11.0.0` (requires Dart 3.13). It is only a
dev dependency, so it does not constrain consumers of the packages. Its lints
require `await` on returned futures in async functions and the `new(...)`
constructor syntax (already needs Dart 3.13, as `flutter_map_maplibre` does).

## 2026-10-31: Example platform minimums follow maplibre 0.4

`maplibre` 0.4 needs iOS 15, macOS 14.3 and Swift Package Manager. The example
uses those deployment targets and the root and example `pubspec.yaml` require
Dart 3.13, because the workspace already requires it through
`flutter_map_maplibre`. Gradle: see the Flutter 3.50 entry.

## 2026-10-31: CocoaPods is no longer used in the example

No Podfile is tracked and the Xcode workspace does not reference Pods. Stale
`Pods-RunnerTests` references and the `update-ios-pods` workflow were removed.

## 2026-11-17: Serve the web example without cross-origin isolation

With COOP/COEP headers the `--wasm` build runs the multi-threaded skwasm
renderer, which rasterizes Flutter frames on a worker. On real GPUs that often
takes more than one browser frame, so `flutter_map` layers trail the MapLibre
map (GL JS draws in the next browser frame) for both integration methods.
Without the headers the build falls back to single-threaded skwasm, which
presents Flutter and GL JS in the same frame. A test deployment confirmed the
layers then move in sync with the map, so `cloudflare_pages.sh` no longer writes
a `_headers` file and the `flutter_map_maplibre` README tells apps to do the
same. Revisit if `maplibre_web` learns to wait for the worker's frame.

## 2026-12-17: Deprecate vector_map_tiles_* packages

`vector_map_tiles` is deprecated, so `vector_map_tiles_mbtiles` (1.2.3) and
`vector_map_tiles_pmtiles` (1.5.3) get a deprecation notice in their READMEs
pointing to `flutter_map_maplibre`. After publishing, mark both packages as
discontinued on pub.dev (with `flutter_map_maplibre` as replacement), which
cannot be done from the pubspec.

## 2026-12-17: Remove vector_map_tiles_* from the repository

After the deprecation release (`vector_map_tiles_mbtiles` 1.2.3,
`vector_map_tiles_pmtiles` 1.5.3) both packages, their example pages, CI steps,
dependabot entries and issue template options were removed. The workspace
exclusion and the protobuf conflict notes above no longer apply. The released
versions are published from their tags (`{package}-v{version}`), which keep
pointing at commits that still contain the packages.
