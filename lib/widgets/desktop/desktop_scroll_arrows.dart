import 'package:material_ui/material_ui.dart';

typedef DesktopScrollArrowsBuilder =
    Widget Function(BuildContext context, ScrollController controller);

/// A horizontal list with its own scroll controller. FetchF is a phone app,
/// so the desktop's hover arrows are gone.
class DesktopScrollArrows extends StatefulWidget {
  const DesktopScrollArrows({
    super.key,
    required this.builder,
    this.pageOf,
    this.edge = 8,
    this.centerAt,
  });

  final DesktopScrollArrowsBuilder builder;

  /// How far a press scrolls a list this wide; null for most of its width.
  final double Function(double viewport)? pageOf;

  /// Space between a Material button and the edge of this widget.
  final double edge;

  /// Where the Material buttons center, from the top; null for the middle.
  final double? centerAt;

  @override
  State<DesktopScrollArrows> createState() => _DesktopScrollArrowsState();
}

class _DesktopScrollArrowsState extends State<DesktopScrollArrows> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
