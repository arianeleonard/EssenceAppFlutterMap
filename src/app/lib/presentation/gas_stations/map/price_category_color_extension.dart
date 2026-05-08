import 'package:app/business/gas_stations/price_percentile_calculator.dart';
import 'package:flutter/material.dart';

extension PriceCategoryColor on PriceCategory {
  Color get color => switch (this) {
    PriceCategory.cheap => const Color(0xFF4CAF50),
    PriceCategory.belowAverage => const Color(0xFFFFEB3B),
    PriceCategory.aboveAverage => const Color(0xFFFF9800),
    PriceCategory.expensive => const Color(0xFFF44336),
  };
}
