import 'package:flutter/rendering.dart' show PipelineOwner, RenderTransform;
import 'package:material_ui/material_ui.dart';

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

  /// A sheet with a live page beneath it can use the same painted tint
  /// without taking an underlay snapshot.
  static Widget paintBarrier(
    Widget barrier, {
    Rect Function(Size)? Function(BuildContext)? tintBounds,
  }) {
    if (barrier is! AnimatedModalBarrier) return barrier;
    // Follow the route's own colour animation in paint. The dismissal
    // gestures and accessibility actions stay in place between ticks.
    final dismissal = ModalBarrier(
      dismissible: barrier.dismissible,
      onDismiss: barrier.onDismiss,
      semanticsLabel: barrier.semanticsLabel,
      barrierSemanticsDismissible: barrier.barrierSemanticsDismissible,
      clipDetailsNotifier: barrier.clipDetailsNotifier,
      semanticsOnTapHint: barrier.semanticsOnTapHint,
    );
    return Builder(
      builder: (context) => CustomPaint(
        painter: _BarrierTint(barrier.color, tintBounds?.call(context)),
        child: dismissal,
      ),
    );
  }
}

class _BarrierTint extends CustomPainter {
  _BarrierTint(this.color, this.bounds) : super(repaint: color);

  final Animation<Color?> color;
  final Rect Function(Size)? bounds;
  final _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final value = color.value;
    if (value == null || value.a == 0) return;
    canvas.drawRect(
      bounds?.call(size) ?? Offset.zero & size,
      _paint..color = value,
    );
  }

  @override
  bool shouldRepaint(_BarrierTint oldDelegate) =>
      color != oldDelegate.color || bounds != oldDelegate.bounds;
}

/// A page that recedes, as the shell does under the phone player, when a
/// refreshed phone sheet opens over the route it is in ([SheetRecede]).
/// [fill] paints what the shrinking page uncovers; without one the page
/// recedes over what is already below it.
class PageRecede extends StatelessWidget {
  const PageRecede({super.key, this.fill, required this.child});

  final Color? fill;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Recede(fill: fill, child: child);
}

/// Which page recedes under a refreshed phone sheet, and how far. A sheet
/// route picks the page with [find] and moves it with [drive] as it moves.
abstract final class SheetRecede {
  static final _pages = <Element, _RenderRecede>{};
  static final _drives = <Object, (_RenderRecede, double, bool)>{};

  /// The outermost receding page drawn by [route], or null.
  static Object? find(ModalRoute<dynamic> route) {
    final root = route.subtreeContext;
    if (root == null) return null;
    _RenderRecede? found;
    var depth = 0;
    for (final MapEntry(key: element, value: page) in _pages.entries) {
      if (!element.mounted || (found != null && element.depth >= depth)) {
        continue;
      }
      var inside = false;
      element.visitAncestorElements((ancestor) {
        inside = identical(ancestor, root);
        return !inside;
      });
      if (inside) {
        found = page;
        depth = element.depth;
      }
    }
    return found;
  }

  /// Recedes [page] by [depth] of its size for [sheet]; a page under two
  /// sheets takes the deeper. A depth of 0 lets the sheet go.
  static void drive(
    Object sheet,
    Object? page,
    double depth, {
    bool moving = false,
  }) {
    final before = _drives[sheet]?.$1;
    if (page is _RenderRecede && depth > 0) {
      _drives[sheet] = (page, depth, moving);
    } else {
      _drives.remove(sheet);
    }
    if (before != null && !identical(before, page)) _settle(before);
    if (page is _RenderRecede) _settle(page);
  }

  static void _settle(_RenderRecede page) {
    if (!_pages.containsValue(page)) return;
    var depth = 0.0;
    var moving = false;
    for (final (target, value, active) in _drives.values) {
      if (identical(target, page) && value > depth) {
        depth = value;
        moving = active;
      }
    }
    page.followSheet(depth, moving);
  }
}

/// The page shrinking about its centre as a phone player grows or a sheet
/// opens over it, on its own colour. Only painted: nothing builds again.
class _Recede extends SingleChildRenderObjectWidget {
  const _Recede({required this.fill, super.child});

  final Color? fill;

  @override
  RenderObject createRenderObject(BuildContext context) {
    final page = _RenderRecede(fill);
    SheetRecede._pages[context as Element] = page;
    return page;
  }

  @override
  void updateRenderObject(BuildContext context, _RenderRecede renderObject) {
    renderObject.fill = fill;
  }
}

class _RenderRecede extends RenderTransform {
  _RenderRecede(this._fill)
    : super(transform: Matrix4.identity(), alignment: Alignment.center);

  Color? _fill;
  set fill(Color? value) {
    if (_fill == value) return;
    _fill = value;
    if (_receded) markNeedsPaint();
  }

  /// How much smaller a sheet over this page makes it.
  double _sheetDepth = 0;
  bool _sheetMoving = false;
  void followSheet(double depth, bool moving) {
    if (_sheetDepth == depth && _sheetMoving == moving) return;
    _sheetDepth = depth;
    _sheetMoving = moving;
    _follow();
  }

  bool get _receded => _sheetDepth > 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow();
  }

  @override
  void dispose() {
    SheetRecede._pages.removeWhere((_, page) => identical(page, this));
    super.dispose();
  }

  void _follow() {
    final scale = 1 - _sheetDepth;
    // A settled sheet still holds the page back but needs no extra layer.
    filterQuality = _sheetMoving ? FilterQuality.low : null;
    transform = Matrix4.diagonal3Values(scale, scale, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final fill = _fill;
    if (fill != null && _receded) {
      context.canvas.drawRect(offset & size, Paint()..color = fill);
    }
    super.paint(context, offset);
  }
}
