import 'package:flutter/material.dart';

import '../models/asset.dart';

/// The colour for each status. Same colours as the web client.
extension StatusStyle on Status {
  Color get color => switch (this) {
        Status.ok => const Color(0xFF16A34A),
        Status.warning => const Color(0xFFD97706),
        Status.fault => const Color(0xFFDC2626),
      };
}

/// A rounded coloured label with white text, like the badges on the web.
/// Shows the status name, or [label] when given (the counter uses it).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.label});

  final Status status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: status.color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label ?? status.apiValue,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
