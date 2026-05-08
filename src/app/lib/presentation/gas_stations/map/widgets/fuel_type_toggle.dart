import 'package:app/business/gas_stations/fuel_type.dart';
import 'package:flutter/material.dart';

class FuelTypeToggle extends StatelessWidget {
  const FuelTypeToggle({
    super.key,
    required this.selectedFuelType,
    required this.onFuelTypeChanged,
  });

  final FuelType selectedFuelType;
  final ValueChanged<FuelType> onFuelTypeChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SegmentedButton<FuelType>(
          segments: const [
            ButtonSegment(value: FuelType.regular, label: Text('Régulier')),
            ButtonSegment(value: FuelType.super_, label: Text('Super')),
            ButtonSegment(value: FuelType.diesel, label: Text('Diesel')),
          ],
          selected: {selectedFuelType},
          onSelectionChanged: (selected) => onFuelTypeChanged(selected.first),
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
        ),
      ),
    );
  }
}
