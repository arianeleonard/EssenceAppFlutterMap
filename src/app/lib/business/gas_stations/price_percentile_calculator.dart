enum PriceCategory { cheap, belowAverage, aboveAverage, expensive }

final class PricePercentileCalculator {
  final List<double> _sortedPrices;

  PricePercentileCalculator(List<double> prices)
    : _sortedPrices = (List<double>.from(prices)..sort());

  PriceCategory categorize(double price) {
    if (_sortedPrices.isEmpty) return PriceCategory.belowAverage;

    final rank = _sortedPrices.lastIndexWhere((p) => p <= price) + 1;
    final percentile = rank / _sortedPrices.length;

    if (percentile <= 0.25) return PriceCategory.cheap;
    if (percentile <= 0.50) return PriceCategory.belowAverage;
    if (percentile <= 0.75) return PriceCategory.aboveAverage;
    return PriceCategory.expensive;
  }
}
