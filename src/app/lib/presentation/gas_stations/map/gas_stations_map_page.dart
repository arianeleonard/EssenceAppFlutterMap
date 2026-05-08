import 'package:app/presentation/gas_stations/map/gas_cluster_data.dart';
import 'package:app/presentation/gas_stations/map/gas_stations_map_viewmodel.dart';
import 'package:app/presentation/gas_stations/map/widgets/city_search_bar.dart';
import 'package:app/presentation/gas_stations/map/widgets/fuel_type_toggle.dart';
import 'package:app/presentation/gas_stations/map/widgets/gas_cluster_marker.dart';
import 'package:app/presentation/gas_stations/map/widgets/gas_station_marker.dart';
import 'package:app/presentation/mvvm/mvvm_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_supercluster/flutter_map_supercluster.dart';
import 'package:latlong2/latlong.dart';

// Hoisted to file scope so they are allocated exactly once instead of on
// every page rebuild.
final LatLng _kInitialCenter = LatLng(46.8139, -71.2082);
final MapOptions _kMapOptions = MapOptions(center: _kInitialCenter, zoom: 7.0);
const Size _kClusterWidgetSize = Size(40, 40);

// Built once per process (the API key is read from the .env file at start-up
// and doesn't change at runtime).
final Map<String, String> _kTileLayerOptions = {
  'key': dotenv.env['MAPTILER_API_KEY'] ?? '',
};

final class GasStationsMapPage extends MvvmWidget<GasStationsMapViewModel> {
  const GasStationsMapPage({super.key});

  @override
  GasStationsMapViewModel getViewModel() => GasStationsMapViewModel();

  @override
  void onInit(BuildContext context) {
    // Decode the gas-pump asset to a ui.Image once. Markers reuse this single
    // image via RawImage instead of going through the AssetImage resolution
    // path on every build.
    GasStationMarker.precacheIcon();
  }

  @override
  Widget build(BuildContext context, GasStationsMapViewModel viewModel) {
    return Scaffold(
      body: Stack(
        children: [
          _GasStationsMap(viewModel: viewModel),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: CitySearchBar(onSearch: viewModel.searchCity),
                ),
                Center(
                  child: FuelTypeToggle(
                    selectedFuelType: viewModel.selectedFuelType,
                    onFuelTypeChanged: viewModel.setFuelType,
                  ),
                ),
              ],
            ),
          ),
          if (viewModel.isLoading) const _LoadingOverlay(),
          Positioned(
            bottom: 96,
            right: 16,
            child: FloatingActionButton.small(
              heroTag: 'myLocation',
              tooltip: 'Ma position',
              onPressed: viewModel.moveToUserLocation,
              child: const Icon(Icons.my_location),
            ),
          ),
          if (viewModel.errorMessage != null)
            _ErrorBanner(message: viewModel.errorMessage!),
        ],
      ),
    );
  }
}

/// Isolates the (expensive) FlutterMap subtree from the rest of the page.
///
/// `MvvmWidget` calls `setState` on every view-model notification, which would
/// otherwise rediff the entire map widget tree on unrelated property changes
/// (loading flag, error message, etc.). We sidestep that by caching the built
/// `FlutterMap` widget instance in state and returning the same reference from
/// `build()`. Flutter's element update short-circuits when the new widget is
/// `identical()` to the old one, so the map subtree is left alone.
class _GasStationsMap extends StatefulWidget {
  const _GasStationsMap({required this.viewModel});

  final GasStationsMapViewModel viewModel;

  @override
  State<_GasStationsMap> createState() => _GasStationsMapState();
}

class _GasStationsMapState extends State<_GasStationsMap> {
  late final Widget _map = _buildMap();

  Widget _buildMap() {
    final viewModel = widget.viewModel;
    return FlutterMap(
      mapController: viewModel.mapController,
      options: _kMapOptions,
      children: [
        TileLayer(
          urlTemplate:
              'https://api.maptiler.com/maps/streets-v2/{z}/{x}/{y}.webp?key={key}',
          additionalOptions: _kTileLayerOptions,
          userAgentPackageName: 'ca.regieenergie.essence',
          maxZoom: 20,
          tileProvider: viewModel.tileProvider,
        ),
        SuperclusterLayer.mutable(
          controller: viewModel.superclusterController,
          indexBuilder: IndexBuilders.rootIsolate,
          clusterWidgetSize: _kClusterWidgetSize,
          clusterDataExtractor: viewModel.clusterDataExtractor,
          builder: (context, position, markerCount, extraClusterData) {
            final data = extraClusterData as GasClusterData?;
            return GasClusterMarker(
              markerCount: markerCount,
              minPrice: data?.minPrice,
              color: viewModel.clusterColorFor(data),
            );
          },
          maxClusterRadius: 160,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _map;
}

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay();

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 24,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.red.shade700,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(message, style: const TextStyle(color: Colors.white)),
        ),
      ),
    );
  }
}
