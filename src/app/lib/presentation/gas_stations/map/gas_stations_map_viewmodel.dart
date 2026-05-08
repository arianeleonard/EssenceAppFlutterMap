import 'dart:developer';

import 'package:app/access/persistence_exception.dart';
import 'package:app/business/gas_stations/fuel_type.dart';
import 'package:app/business/gas_stations/gas_station.dart';
import 'package:app/business/gas_stations/gas_stations_service.dart';
import 'package:app/business/gas_stations/price_percentile_calculator.dart';
import 'package:app/presentation/gas_stations/map/cached_network_tile_provider.dart';
import 'package:app/presentation/gas_stations/map/gas_cluster_data.dart';
import 'package:app/presentation/gas_stations/map/price_category_color_extension.dart';
import 'package:app/presentation/gas_stations/map/widgets/gas_station_bottom_sheet.dart';
import 'package:app/presentation/gas_stations/map/widgets/gas_station_marker.dart';
import 'package:app/presentation/mvvm/view_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_supercluster/flutter_map_supercluster.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get_it/get_it.dart';
import 'package:latlong2/latlong.dart';

String _keyFor(LatLng p) => '${p.longitude}_${p.latitude}';

final class GasStationsMapViewModel extends ViewModel {
  final _service = GetIt.I<GasStationsService>();

  final MapController mapController = MapController();
  final SuperclusterMutableController superclusterController =
      SuperclusterMutableController();
  final CachedNetworkTileProvider tileProvider = CachedNetworkTileProvider();

  List<GasStation> _stations = const [];
  // Mutated in place — must NOT be reassigned, because the SuperclusterLayer's
  // clusterDataExtractor closure captures this map by reference at init time.
  final Map<String, GasClusterData> clusterDataByLatLng = {};
  PricePercentileCalculator? calculator;

  /// Stable cluster-data extractor reference. Created once per view-model so
  /// `SuperclusterLayer` doesn't see a brand-new closure on every page rebuild.
  /// The fallback instance is allocated once and reused for any marker whose
  /// point isn't in `clusterDataByLatLng` (shouldn't normally happen).
  late final GasClusterData _emptyClusterData = GasClusterData();
  late final ClusterDataBase Function(Marker) clusterDataExtractor = (marker) =>
      clusterDataByLatLng[_keyFor(marker.point)] ?? _emptyClusterData;

  // Monotonically increasing id used to drop results from stale searchCity
  // calls (the user typed something else before the previous geocode finished).
  int _searchRequestId = 0;

  // Cached so we don't re-issue the same permission probe on every tap of the
  // "my location" button.
  LocationPermission? _cachedPermission;

  bool get isLoading => get('isLoading', true);
  FuelType get selectedFuelType => get('selectedFuelType', FuelType.regular);
  String? get errorMessage => get<String?>('errorMessage', null);

  GasStationsMapViewModel() {
    _installJankLogger();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      CachedNetworkTileProvider.init();
      loadStations();
      moveToUserLocation();
    });
  }

  TimingsCallback? _timingsCallback;

  void _installJankLogger() {
    if (!kDebugMode) return;
    // Anything taking longer than ~16.6 ms (one 60 Hz frame) is jank. We log
    // anything past 32 ms so normal frames don't spam the console.
    const jankThreshold = Duration(milliseconds: 32);
    final cb = (List<FrameTiming> timings) {
      for (final t in timings) {
        final total = t.totalSpan;
        if (total < jankThreshold) continue;
        debugPrint(
          'JANK ${total.inMilliseconds}ms '
          '(build ${t.buildDuration.inMilliseconds}ms, '
          'raster ${t.rasterDuration.inMilliseconds}ms)',
        );
      }
    };
    _timingsCallback = cb;
    SchedulerBinding.instance.addTimingsCallback(cb);
  }

  Future<void> moveToUserLocation() async {
    try {
      var permission = _cachedPermission ?? await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      _cachedPermission = permission;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      mapController.move(LatLng(position.latitude, position.longitude), 14.0);
    } catch (_) {
      // Location unavailable — keep default map center
    }
  }

  Future<void> loadStations() async {
    final task = TimelineTask(filterKey: 'Map')..start('loadStations');
    set('isLoading', true);
    set<String?>('errorMessage', null);
    try {
      _stations = await _service.getStations();
      calculator = _service.calculatorFor(selectedFuelType);
      _rebuildClusterData(_stations);
      superclusterController.replaceAll(_buildMarkers(_stations));
      task.finish(arguments: {'stationCount': _stations.length});
    } catch (e) {
      final message = e is PersistenceException
          ? (e.message ?? 'Erreur de chargement')
          : e.toString();
      set<String?>('errorMessage', message);
      task.finish(arguments: {'error': e.toString()});
    } finally {
      set('isLoading', false);
    }
  }

  Future<void> setFuelType(FuelType type) async {
    final task = TimelineTask(filterKey: 'Map')
      ..start('Map.setFuelType', arguments: {'type': type.name});
    set('selectedFuelType', type);
    calculator = _service.calculatorFor(type);
    _rebuildClusterData(_stations);
    superclusterController.replaceAll(_buildMarkers(_stations));
    task.finish();
  }

  Future<void> searchCity(String query) async {
    final requestId = ++_searchRequestId;
    try {
      final results = await locationFromAddress('$query, Québec, Canada');
      // A newer searchCity invocation (or dispose) happened while we awaited —
      // drop this stale result so the map doesn't jump back unexpectedly.
      if (requestId != _searchRequestId) return;
      if (results.isNotEmpty) {
        mapController.move(
          LatLng(results.first.latitude, results.first.longitude),
          12.0,
        );
      }
    } on NoResultFoundException {
      if (requestId != _searchRequestId) return;
      set<String?>('errorMessage', 'Aucun résultat pour "$query"');
    } catch (e) {
      if (requestId != _searchRequestId) return;
      set<String?>('errorMessage', 'Erreur de recherche: $e');
    }
  }

  void _rebuildClusterData(List<GasStation> stations) {
    final task = TimelineTask(filterKey: 'Map')
      ..start('Map.rebuildClusterData', arguments: {'count': stations.length});
    final type = selectedFuelType;
    // Mutate in place to preserve the map reference held by the
    // SuperclusterLayer's clusterDataExtractor closure. For a few thousand
    // stations this is faster than spawning an isolate (compute() spawn
    // overhead dominates the actual work at this scale).
    clusterDataByLatLng.clear();
    for (final s in stations) {
      clusterDataByLatLng[_keyFor(s.latLng)] = GasClusterData.fromStation(
        s,
        type,
      );
    }
    task.finish();
  }

  Color clusterColorFor(GasClusterData? data) {
    final minPrice = data?.minPrice;
    final calc = calculator;
    if (minPrice == null || calc == null) return const Color(0xFF1E88E5);
    return calc.categorize(minPrice).color;
  }

  List<Marker> _buildMarkers(List<GasStation> stations) {
    Timeline.startSync(
      'Map.buildMarkers',
      arguments: {'count': stations.length},
    );
    final calc = calculator;
    final markers = stations.map((station) {
      return Marker(
        point: station.latLng,
        width: 76,
        height: 28,
        rotate: true,
        builder: (ctx) => GestureDetector(
          onTap: () => showModalBottomSheet<void>(
            context: ctx,
            isScrollControlled: true,
            builder: (_) => GasStationBottomSheet(station: station),
          ),
          child: GasStationMarker(
            station: station,
            fuelType: selectedFuelType,
            calculator: calc ?? PricePercentileCalculator(const []),
          ),
        ),
      );
    }).toList();
    Timeline.finishSync();
    return markers;
  }

  @override
  void dispose() {
    final cb = _timingsCallback;
    if (cb != null) {
      SchedulerBinding.instance.removeTimingsCallback(cb);
      _timingsCallback = null;
    }
    // Bumping the id makes any in-flight searchCity result a no-op.
    _searchRequestId++;
    superclusterController.dispose();
    mapController.dispose();
    super.dispose();
  }
}
