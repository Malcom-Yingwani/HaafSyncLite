import 'package:flutter/material.dart';

import 'asset_service.dart';
import 'screens/asset_list_screen.dart';

void main() => runApp(const HaafSyncApp());

/// The root of the app. It owns the [AssetService] so the WebSocket lives as
/// long as the app does.
class HaafSyncApp extends StatefulWidget {
  const HaafSyncApp({super.key});

  @override
  State<HaafSyncApp> createState() => _HaafSyncAppState();
}

class _HaafSyncAppState extends State<HaafSyncApp> {
  final AssetService _service = AssetService();

  @override
  void initState() {
    super.initState();
    // Open the WebSocket and load the list
    _service.start();
  }

  @override
  void dispose() {
    // Close the socket and stop the retry timer
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HaafSync Lite',
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: AssetListScreen(service: _service),
    );
  }
}
