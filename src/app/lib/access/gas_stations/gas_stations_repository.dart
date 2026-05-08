import 'package:app/business/gas_stations/gas_station.dart';

abstract interface class GasStationsRepository {
  Future<List<GasStation>> fetchStations();
}
