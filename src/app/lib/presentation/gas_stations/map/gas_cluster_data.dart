import 'package:app/business/gas_stations/fuel_type.dart';
import 'package:app/business/gas_stations/gas_station.dart';
import 'package:flutter_map_supercluster/flutter_map_supercluster.dart';

final class GasClusterData extends ClusterDataBase {
  final double? minPrice;

  GasClusterData({this.minPrice});

  factory GasClusterData.fromStation(GasStation station, FuelType type) {
    return GasClusterData(minPrice: station.priceFor(type));
  }

  @override
  ClusterDataBase combine(ClusterDataBase other) {
    if (other is! GasClusterData) return this;

    final double? newMin;
    if (minPrice != null && other.minPrice != null) {
      newMin = minPrice! < other.minPrice! ? minPrice : other.minPrice;
    } else {
      newMin = minPrice ?? other.minPrice;
    }

    return GasClusterData(minPrice: newMin);
  }
}
