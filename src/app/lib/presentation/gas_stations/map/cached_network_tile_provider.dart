import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:path_provider/path_provider.dart';

final class CachedNetworkTileProvider extends TileProvider {
  /// Maximum number of tiles to keep on disk. ~500 tiles is typically
  /// 10–20 MB depending on imagery.
  static const int _maxCachedTiles = 500;

  /// Throttles pruning so we do at most one sweep per [_pruneInterval]
  /// regardless of how many tiles get written.
  static const Duration _pruneInterval = Duration(minutes: 1);

  static final HttpClient _httpClient = HttpClient()
    ..maxConnectionsPerHost = 8
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 10);

  static Directory? _cacheDir;
  static DateTime _lastPruneAt = DateTime.fromMillisecondsSinceEpoch(0);
  static bool _pruneInFlight = false;

  static Future<void> init() async {
    _cacheDir ??= await getTemporaryDirectory();
  }

  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => _CachedTileImageProvider(
    url: getTileUrl(coordinates, options),
    cacheKey: '${coordinates.z}_${coordinates.x}_${coordinates.y}',
  );

  /// Schedules an LRU prune of the on-disk tile cache. Idempotent and
  /// throttled — safe to call after every cache write.
  static void _maybePrune() {
    if (_pruneInFlight) return;
    final now = DateTime.now();
    if (now.difference(_lastPruneAt) < _pruneInterval) return;
    final dir = _cacheDir;
    if (dir == null) return;

    _pruneInFlight = true;
    _lastPruneAt = now;
    Future(() async {
      try {
        final tilesDir = Directory('${dir.path}/map_tiles');
        if (!await tilesDir.exists()) return;
        final files = await tilesDir
            .list(followLinks: false)
            .where((e) => e is File)
            .cast<File>()
            .toList();
        if (files.length <= _maxCachedTiles) return;

        // Cap concurrency: a fast pan can flood the cache and we don't want
        // to fire thousands of stat() calls in parallel.
        const concurrency = 32;
        final stamped = <(File, DateTime)>[];
        for (var i = 0; i < files.length; i += concurrency) {
          final batch = files.skip(i).take(concurrency);
          final results = await Future.wait(
            batch.map((f) async => (f, await f.lastModified())),
          );
          stamped.addAll(results);
        }

        stamped.sort((a, b) => a.$2.compareTo(b.$2));
        final toDelete = stamped.length - _maxCachedTiles;
        for (var i = 0; i < toDelete; i++) {
          try {
            await stamped[i].$1.delete();
          } on FileSystemException {
            // Ignore — file may have been evicted already.
          }
        }
      } finally {
        _pruneInFlight = false;
      }
    });
  }
}

final class _CachedTileImageProvider
    extends ImageProvider<_CachedTileImageProvider> {
  const _CachedTileImageProvider({required this.url, required this.cacheKey});

  final String url;
  final String cacheKey;

  @override
  Future<_CachedTileImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _CachedTileImageProvider key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_loadFrame(decode));

  Future<ImageInfo> _loadFrame(ImageDecoderCallback decode) async {
    final codec = await _loadBytes(decode);
    final frame = await codec.getNextFrame();
    return ImageInfo(image: frame.image, scale: 1.0, debugLabel: url);
  }

  Future<Codec> _loadBytes(ImageDecoderCallback decode) async {
    final cacheDir = CachedNetworkTileProvider._cacheDir;
    if (cacheDir == null) {
      final task = TimelineTask(filterKey: 'Tile')
        ..start(
          'Tile.load',
          arguments: {'key': cacheKey, 'cached': false, 'reason': 'not_init'},
        );
      try {
        final bytes = await _fetchFromNetwork();
        return decode(await ImmutableBuffer.fromUint8List(bytes));
      } finally {
        task.finish();
      }
    }

    final file = File('${cacheDir.path}/map_tiles/$cacheKey.png');
    final task = TimelineTask(filterKey: 'Tile')
      ..start('Tile.load', arguments: {'key': cacheKey});

    Uint8List? bytes;
    // Skip the file.exists() probe — that's an extra platform-channel hop per
    // tile. Just try to read; if it fails, fetch from network.
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException {
      bytes = null;
    }

    try {
      if (bytes == null) {
        bytes = await _fetchFromNetwork();
        // Write to disk in the background — don't block tile display.
        final cachedBytes = bytes;
        file.parent
            .create(recursive: true)
            .then((_) => file.writeAsBytes(cachedBytes))
            .then((_) => CachedNetworkTileProvider._maybePrune())
            .ignore();
      }
      return decode(await ImmutableBuffer.fromUint8List(bytes));
    } finally {
      task.finish();
    }
  }

  Future<Uint8List> _fetchFromNetwork() async {
    final request = await CachedNetworkTileProvider._httpClient.getUrl(
      Uri.parse(url),
    );
    final response = await request.close();
    return consolidateHttpClientResponseBytes(response);
  }

  @override
  bool operator ==(Object other) =>
      other is _CachedTileImageProvider && cacheKey == other.cacheKey;

  @override
  int get hashCode => cacheKey.hashCode;
}
