import 'package:app/business/gas_stations/fuel_type.dart';
import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

final class GasStation extends Equatable {
  final String id;
  final String name;
  final String brand;
  final String address;
  final String postalCode;
  final String region;
  final double latitude;
  final double longitude;
  final double? priceRegular;
  final double? priceSuper;
  final double? priceDiesel;

  const GasStation({
    required this.id,
    required this.name,
    required this.brand,
    required this.address,
    required this.postalCode,
    required this.region,
    required this.latitude,
    required this.longitude,
    this.priceRegular,
    this.priceSuper,
    this.priceDiesel,
  });

  LatLng get latLng => LatLng(latitude, longitude);

  double? priceFor(FuelType type) => switch (type) {
    FuelType.regular => priceRegular,
    FuelType.super_ => priceSuper,
    FuelType.diesel => priceDiesel,
  };

  @override
  List<Object?> get props => [id];
}
