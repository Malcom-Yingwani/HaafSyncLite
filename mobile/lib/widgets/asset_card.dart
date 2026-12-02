import 'package:flutter/material.dart';

import '../models/asset.dart';
import 'status_style.dart';

const _grey = Color(0xFF6B7280);

/// One row in the list: a colour stripe, the name, location, note, status
/// and version number.
class AssetCard extends StatelessWidget {
  const AssetCard({
    super.key,
    required this.asset,
    required this.onTap,
    this.pending = false,
  });

  final Asset asset;
  final VoidCallback onTap;

  /// True while a change to this asset waits in the offline queue.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final note = asset.note;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The coloured stripe on the left
              Container(width: 6, color: asset.status.color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              asset.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          StatusPill(status: asset.status),
                          const SizedBox(width: 8),
                          // The version number, e.g. "v3"
                          // A change still waiting to be sent shows "Queued"
                          Text(
                            pending ? 'Queued' : 'v${asset.version}',
                            style: TextStyle(
                              fontSize: 13,
                              color: pending
                                  ? const Color(0xFFD97706)
                                  : _grey,
                              fontWeight:
                                  pending ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        asset.location,
                        style: const TextStyle(fontSize: 13, color: _grey),
                      ),
                      if (note != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          note,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: _grey,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
