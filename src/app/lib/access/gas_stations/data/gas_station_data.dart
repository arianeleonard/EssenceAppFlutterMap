import 'package:app/business/gas_stations/gas_station.dart';

final class GasStationData {
  final String id;
  final String name;
  final String brand;
  final String address;
  final String postalCode;
  final String region;
  final double longitude;
  final double latitude;
  final double? priceRegular;
  final double? priceSuper;
  final double? priceDiesel;

  const GasStationData({
    required this.id,
    required this.name,
    required this.brand,
    required this.address,
    required this.postalCode,
    required this.region,
    required this.longitude,
    required this.latitude,
    this.priceRegular,
    this.priceSuper,
    this.priceDiesel,
  });

  static GasStationData? tryFromFeature(Map<String, dynamic> feature) {
    final props = feature['properties'] as Map<String, dynamic>;

    if ((props['Status'] as String?) != 'En opération') return null;

    final coords = (feature['geometry']['coordinates'] as List)
        .map((c) => (c as num).toDouble())
        .toList();

    double? priceRegular, priceSuper, priceDiesel;

    for (final entry in (props['Prices'] as List? ?? [])) {
      final p = entry as Map<String, dynamic>;
      if (p['IsAvailable'] != true) continue;

      final raw = (p['Price'] as String?)?.replaceAll('\u00A2', '');
      final value = raw != null ? double.tryParse(raw) : null;

      switch (p['GasType'] as String) {
        case 'Régulier':
          priceRegular = value;
        case 'Super':
          priceSuper = value;
        case 'Diesel':
          priceDiesel = value;
      }
    }

    return GasStationData(
      id: '${coords[0]}_${coords[1]}',
      name: (props['Name'] as String?) ?? '',
      brand: (props['brand'] as String?) ?? '',
      address: (props['Address'] as String?) ?? '',
      postalCode: (props['PostalCode'] as String?) ?? '',
      region: (props['Region'] as String?) ?? '',
      longitude: coords[0],
      latitude: coords[1],
      priceRegular: priceRegular,
      priceSuper: priceSuper,
      priceDiesel: priceDiesel,
    );
  }

  GasStation toDomain() => GasStation(
    id: id,
    name: name,
    brand: brand,
    address: address,
    postalCode: postalCode,
    region: region,
    latitude: latitude,
    longitude: longitude,
    priceRegular: priceRegular,
    priceSuper: priceSuper,
    priceDiesel: priceDiesel,
  );
}
