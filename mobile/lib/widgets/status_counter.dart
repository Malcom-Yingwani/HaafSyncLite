import 'package:flutter/material.dart';

import '../models/asset.dart';
import 'status_style.dart';

/// Shows how many assets are in each status. Looks like the web counter:
/// "OK 2", "WARNING 1", "FAULT 1" as coloured pills.
class StatusCounter extends StatelessWidget {
  const StatusCounter({super.key, required this.assets});

  final List<Asset> assets;

  @override
  Widget build(BuildContext context) {
    // Start every status at 0, then count each asset
    final counts = {for (final status in Status.values) status: 0};
    for (final asset in assets) {
      counts[asset.status] = counts[asset.status]! + 1;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final status in Status.values)
          StatusPill(
            status: status,
            label: '${status.apiValue} ${counts[status]}',
          ),
      ],
    );
  }
}
