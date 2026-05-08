import 'package:flutter/material.dart';

class GasClusterMarker extends StatelessWidget {
  const GasClusterMarker({
    super.key,
    required this.markerCount,
    required this.color,
    this.minPrice,
  });

  final int markerCount;
  final Color color;
  final double? minPrice;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.black26, width: 0.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$markerCount',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          if (minPrice != null)
            Text(
              '${minPrice!.toStringAsFixed(1)}¢',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                height: 1.1,
              ),
            ),
        ],
      ),
    );
  }
}
