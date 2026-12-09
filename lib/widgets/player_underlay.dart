import 'package:flutter/widgets.dart';

/// FetchF has no player to lay under a page: the page shows as it is.
class PlayerUnderlay extends StatelessWidget {
  const PlayerUnderlay({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  static bool get overlayMoving => false;

  static bool holds(BuildContext context) => false;

  static VoidCallback beginOverlayMotion() => () {};

  @override
  Widget build(BuildContext context) => child;
}

/// Kept for the sheet and dialog routes that mix it in; there is no
/// underlay to hold, so it does nothing.
mixin OverlayUnderlayRoute<T> on TransitionRoute<T> {
  void setOverlayMotion(bool active) {}
}
