import 'package:flutter/material.dart';

import '../asset_service.dart';
import '../widgets/asset_card.dart';
import '../widgets/asset_form_sheet.dart';
import '../widgets/connection_badge.dart';
import '../messages.dart';
import '../widgets/notice_box.dart';
import '../widgets/status_counter.dart';

/// The main screen: the live, colour-coded list of assets.
class AssetListScreen extends StatelessWidget {
  const AssetListScreen({super.key, required this.service});

  final AssetService service;

  @override
  Widget build(BuildContext context) {
    // Rebuild whenever the service calls notifyListeners()
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final assets = service.assets;

        return Scaffold(
          appBar: AppBar(
            title: const Text('HaafSync Lite'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: ConnectionBadge(connected: service.connected),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (service.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: NoticeBox(
                    kind: NoticeKind.error,
                    text: service.error!,
                    onClose: service.clearError,
                  ),
                ),
              // Result of sending the offline queue
              if (service.notice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: NoticeBox(
                    kind: service.noticeIsProblem
                        ? NoticeKind.conflict
                        : NoticeKind.success,
                    text: service.notice!,
                    onClose: service.clearNotice,
                  ),
                ),
              // Changes made offline that have not been sent yet
              if (service.pendingCount > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: NoticeBox(
                    kind: NoticeKind.info,
                    text: pendingMessage(service.pendingCount),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: StatusCounter(assets: assets),
              ),
              Expanded(
                // Pull down to reload the list from the server
                child: RefreshIndicator(
                  onRefresh: service.refresh,
                  child: assets.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 120),
                            // Empty while offline means "not loaded yet"
                            Center(
                              child: Text(
                                service.connected
                                    ? 'No assets yet'
                                    : "Can't reach the server. Assets will "
                                        'appear when the connection returns.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
                          itemCount: assets.length,
                          itemBuilder: (context, index) {
                            final asset = assets[index];
                            return AssetCard(
                              asset: asset,
                              pending: service.isPending(asset.id),
                              onTap: () => showAssetSheet(
                                context,
                                service,
                                asset: asset,
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showAssetSheet(context, service),
            icon: const Icon(Icons.add),
            label: const Text('Add asset'),
          ),
        );
      },
    );
  }
}
