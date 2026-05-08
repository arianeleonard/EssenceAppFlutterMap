import 'package:app/business/gas_stations/gas_station.dart';
import 'package:flutter/material.dart';

class GasStationBottomSheet extends StatelessWidget {
  const GasStationBottomSheet({super.key, required this.station});

  final GasStation station;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(station.name, style: theme.textTheme.titleLarge),
            if (station.brand.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                station.brand,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.secondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.location_on_outlined,
              text: [
                station.address,
                station.postalCode,
              ].where((s) => s.isNotEmpty).join(', '),
            ),
            if (station.region.isNotEmpty)
              _InfoRow(icon: Icons.map_outlined, text: station.region),
            const Divider(height: 24),
            Text('Prix', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                _PriceChip(label: 'Régulier', price: station.priceRegular),
                const SizedBox(width: 8),
                _PriceChip(label: 'Super', price: station.priceSuper),
                const SizedBox(width: 8),
                _PriceChip(label: 'Diesel', price: station.priceDiesel),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _PriceChip extends StatelessWidget {
  const _PriceChip({required this.label, required this.price});

  final String label;
  final double? price;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(label, style: theme.textTheme.labelSmall),
            const SizedBox(height: 4),
            Text(
              price != null ? '${price!.toStringAsFixed(1)}¢' : 'N/D',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: price != null
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
