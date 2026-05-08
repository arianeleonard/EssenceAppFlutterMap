import 'dart:convert';
import 'dart:typed_data';

import 'package:app/access/gas_stations/data/gas_station_data.dart';
import 'package:app/access/gas_stations/gas_stations_repository.dart';
import 'package:app/access/persistence_exception.dart';
import 'package:app/business/gas_stations/gas_station.dart';
import 'package:archive/archive.dart';
import 'package:dio/dio.dart';

final class GasStationsHttpRepository implements GasStationsRepository {
  static const _url = 'https://regieessencequebec.ca/stations.geojson.gz';

  final Dio _dio;

  GasStationsHttpRepository(this._dio);

  @override
  Future<List<GasStation>> fetchStations() async {
    try {
      final response = await _dio.get<List<int>>(
        _url,
        options: Options(responseType: ResponseType.bytes),
      );

      final bytes = Uint8List.fromList(response.data!);
      late final String jsonString;
      try {
        jsonString = utf8.decode(GZipDecoder().decodeBytes(bytes));
      } on FormatException {
        // Server returned already-decompressed data (e.g. transparent gzip)
        jsonString = utf8.decode(bytes);
      }
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>;

      return features
          .map((f) => GasStationData.tryFromFeature(f as Map<String, dynamic>))
          .whereType<GasStationData>()
          .map((d) => d.toDomain())
          .toList();
    } on DioException catch (e) {
      throw PersistenceException(
        message: 'Failed to fetch gas stations: ${e.message}',
      );
    } catch (e) {
      throw PersistenceException(message: 'Failed to parse gas stations: $e');
    }
  }
}
