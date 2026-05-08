import 'package:app/access/gas_stations/gas_stations_repository.dart';
import 'package:app/business/gas_stations/fuel_type.dart';
import 'package:app/business/gas_stations/gas_station.dart';
import 'package:app/business/gas_stations/price_percentile_calculator.dart';

abstract interface class GasStationsService {
  factory GasStationsService(GasStationsRepository repository) =
      _GasStationsService;

  Future<List<GasStation>> getStations();

  PricePercentileCalculator calculatorFor(FuelType type);
}

final class _GasStationsService implements GasStationsService {
  final GasStationsRepository _repository;
  List<GasStation>? _cachedStations;

  _GasStationsService(this._repository);

  @override
  Future<List<GasStation>> getStations() async {
    _cachedStations ??= await _repository.fetchStations();
    return _cachedStations!;
  }

  @override
  PricePercentileCalculator calculatorFor(FuelType type) {
    final stations = _cachedStations ?? [];
    final prices = stations
        .map((s) => s.priceFor(type))
        .whereType<double>()
        .toList();
    return PricePercentileCalculator(prices);
  }
}
