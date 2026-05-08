import 'dart:ui' as ui;

import 'package:app/business/gas_stations/fuel_type.dart';
import 'package:app/business/gas_stations/gas_station.dart';
import 'package:app/business/gas_stations/price_percentile_calculator.dart';
import 'package:app/presentation/gas_stations/map/price_category_color_extension.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Pre-decoded gas-pump icon shared by every marker. Decoded once at app
/// startup via [GasStationMarker.precacheIcon] and held in memory so the
/// marker widget can render it as a raw `ui.Image` (no AssetImage resolution,
/// no per-marker stream completer).
ui.Image? _stationIconImage;

class GasStationMarker extends StatelessWidget {
  const GasStationMarker({
    super.key,
    required this.station,
    required this.fuelType,
    required this.calculator,
  });

  final GasStation station;
  final FuelType fuelType;
  final PricePercentileCalculator calculator;

  /// Decode the asset to a `ui.Image` once. Safe to call multiple times —
  /// subsequent calls are no-ops.
  static Future<void> precacheIcon() async {
    if (_stationIconImage != null) return;
    final data = await rootBundle.load('assets/default_gas_station.png');
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: 32, // marker draws it at 16 logical px; 32 px covers 2x DPR
    );
    final frame = await codec.getNextFrame();
    _stationIconImage = frame.image;
  }

  @override
  Widget build(BuildContext context) {
    final price = station.priceFor(fuelType);
    final backgroundColor = price != null
        ? calculator.categorize(price).color
        : Colors.grey;
    final priceLabel = price != null ? '${price.toStringAsFixed(1)}¢' : 'N/D';
    final iconImage = _stationIconImage;

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.black26, width: 0.5),
        ),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                width: 16,
                height: 16,
                child: iconImage != null
                    ? RawImage(
                        image: iconImage,
                        width: 16,
                        height: 16,
                        filterQuality: FilterQuality.low,
                      )
                    : const Icon(
                        Icons.local_gas_station,
                        size: 16,
                        color: Colors.white,
                      ),
              ),
            ),
            Expanded(
              child: Text(
                priceLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

@visibleForTesting
void debugResetGasStationMarkerIcon() => _stationIconImage = null;
