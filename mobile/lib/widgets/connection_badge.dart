import 'package:flutter/material.dart';

const _online = Color(0xFF16A34A);
const _offline = Color(0xFFDC2626);

/// A dot and a word showing whether the live connection is up.
/// While live, the dot pulses, like on the web.
class ConnectionBadge extends StatefulWidget {
  const ConnectionBadge({super.key, required this.connected});

  final bool connected;

  @override
  State<ConnectionBadge> createState() => _ConnectionBadgeState();
}

class _ConnectionBadgeState extends State<ConnectionBadge>
    with SingleTickerProviderStateMixin {
  // One pass of the controller is half a pulse, so a full cycle takes 2 seconds
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  // The dot fades between fully visible and 35% visible
  late final Animation<double> _opacity = Tween<double>(begin: 0.35, end: 1.0)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(ConnectionBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  /// Pulse while connected. Hold the dot solid while offline.
  void _syncPulse() {
    if (widget.connected) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.connected ? _online : _offline;

    // Respect the system setting for reduced motion
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: reduceMotion ? const AlwaysStoppedAnimation(1.0) : _opacity,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          widget.connected ? 'Live' : 'Offline, reconnecting…',
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
