import 'package:flutter/material.dart';

import '../models/asset.dart';

/// The kinds of message, with the same colours as the web toasts.
enum NoticeKind { error, conflict, info, success }

/// How long each kind of message stays on screen, same as the web client.
const noticeDurations = {
  NoticeKind.error: Duration(seconds: 5),
  NoticeKind.info: Duration(seconds: 5),
  NoticeKind.success: Duration(seconds: 4),
  NoticeKind.conflict: Duration(seconds: 8),
};

/// Background, stripe and text colour for each kind.
(Color, Color, Color) _colors(NoticeKind kind) => switch (kind) {
      NoticeKind.error => (
          const Color(0xFFFEE2E2),
          const Color(0xFFDC2626),
          const Color(0xFF7F1D1D),
        ),
      NoticeKind.conflict => (
          const Color(0xFFFEF3C7),
          const Color(0xFFD97706),
          const Color(0xFF78350F),
        ),
      NoticeKind.success => (
          const Color(0xFFDCFCE7),
          const Color(0xFF16A34A),
          const Color(0xFF14532D),
        ),
      NoticeKind.info => (
          const Color(0xFFE0F2FE),
          const Color(0xFF0284C7),
          const Color(0xFF0C4A6E),
        ),
    };

/// A coloured message with a close button, like the web toasts.
class NoticeBox extends StatelessWidget {
  const NoticeBox({
    super.key,
    required this.kind,
    required this.text,
    this.onClose,
  });

  final NoticeKind kind;
  final String text;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final (background, stripe, textColor) = _colors(kind);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        color: background,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The coloured stripe on the left
              Container(width: 6, color: stripe),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                  child: Text(
                    text,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              if (onClose != null)
                IconButton(
                  onPressed: onClose,
                  tooltip: 'Dismiss message',
                  icon: Icon(Icons.close, size: 18, color: textColor),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Show a message at the bottom of the screen, styled like a [NoticeBox].
/// Only use this once the form sheet is closed: a sheet covers snack bars.
void showNoticeSnackBar(
  ScaffoldMessengerState messenger,
  NoticeKind kind,
  String text,
) {
  final (background, _, textColor) = _colors(kind);

  messenger.showSnackBar(
    SnackBar(
      content: Text(
        text,
        style: TextStyle(color: textColor, fontWeight: FontWeight.w500),
      ),
      backgroundColor: background,
      behavior: SnackBarBehavior.floating,
      duration: noticeDurations[kind]!,
      showCloseIcon: true,
      closeIconColor: textColor,
    ),
  );
}

/// The "Latest on the server" box shown after a conflict.
class LatestBox extends StatelessWidget {
  const LatestBox({super.key, required this.latest});

  final Asset latest;

  @override
  Widget build(BuildContext context) {
    final note = latest.note;
    final line = [
      latest.name,
      latest.location,
      latest.status.apiValue,
      if (note != null && note.isNotEmpty) note,
    ].join(' · ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Latest on the server (v${latest.version})',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(line, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
