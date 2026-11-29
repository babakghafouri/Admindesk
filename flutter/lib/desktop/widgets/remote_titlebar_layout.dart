import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Layout helpers for the remote-session actions that live inside the Windows
/// title bar. Pure Flutter (no app dependencies) so they can be tested alone.
///
/// Design rules:
///  * every action sits in its own slot whose size is the action's natural
///    size multiplied by one fixed scale, so nothing ever shrinks "to fit";
///  * actions are always laid out with finite constraints (never unbounded);
///  * when the row does not fit, it is replaced - as a whole - by a single
///    "more" button, so actions can never overlap the other title-bar parts.

/// Natural (unscaled) height used to size title-bar actions. With the
/// 26px title-bar slot this produces an approximately 22px rendered icon
/// from the toolbar's 32px source icon, while keeping the row vertically
/// centered and within the title bar.
const double kTitleBarNaturalHeight = 38.0;

/// Upper bound of a single action's natural width (the monitor picker is the
/// widest one).
const double _kSlotMaxWidth = 320.0;
const double _kSlotMaxHeight = 64.0;

/// Finite upper bound used while the row is measured.
const double _kMeasureMaxWidth = 1600.0;

/// Width reserved for the "more" button.
const double kTitleBarMoreWidth = 28.0;

/// Lays [child] out at its natural size (with bounded constraints) and paints
/// and hit-tests it scaled by [scale]. The slot reports the scaled size, so a
/// hidden action (`Offstage`) takes no space.
class TitleBarScaledSlot extends SingleChildRenderObjectWidget {
  final double scale;

  const TitleBarScaledSlot({Key? key, required this.scale, Widget? child})
      : super(key: key, child: child);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderScaledSlot(scale);

  @override
  void updateRenderObject(
      BuildContext context, covariant _RenderScaledSlot renderObject) {
    renderObject.scale = scale;
  }
}

class _RenderScaledSlot extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderScaledSlot(this._scale);

  double _scale;
  double get scale => _scale;
  set scale(double v) {
    if (v == _scale) return;
    _scale = v;
    markNeedsLayout();
  }

  static const BoxConstraints _childConstraints =
      BoxConstraints(maxWidth: _kSlotMaxWidth, maxHeight: _kSlotMaxHeight);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    final s = c.getDryLayout(_childConstraints);
    return constraints.constrain(Size(s.width * _scale, s.height * _scale));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(_childConstraints, parentUsesSize: true);
    size = constraints
        .constrain(Size(c.size.width * _scale, c.size.height * _scale));
  }

  Matrix4 _childTransform() {
    final c = child!;
    final dx = (size.width - c.size.width * _scale) / 2;
    final dy = (size.height - c.size.height * _scale) / 2;
    return Matrix4.translationValues(dx, dy, 0)
      ..multiply(Matrix4.diagonal3Values(_scale, _scale, 1));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    context.pushTransform(needsCompositing, offset, _childTransform(),
        (ctx, off) => ctx.paintChild(c, off));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null) return false;
    return result.addWithPaintTransform(
      transform: _childTransform(),
      position: position,
      hitTest: (BoxHitTestResult r, Offset p) => c.hitTest(r, position: p),
    );
  }

  @override
  void applyPaintTransform(RenderBox c, Matrix4 transform) {
    transform.multiply(_childTransform());
  }
}

/// The row of title-bar actions.
///
/// [items] are the original, unmodified action widgets. [popupBuilder] wraps
/// them when they are shown in the "more" popup (the popup is mounted in the
/// navigator overlay, outside of this subtree, so any scope the actions need
/// - Theme, Providers - must be re-created there).
class TitleBarActionsLayout extends StatefulWidget {
  final List<Widget> items;
  final double height;
  final String moreTooltip;
  final Widget Function(BuildContext context, Widget content) popupBuilder;

  const TitleBarActionsLayout({
    Key? key,
    required this.items,
    required this.height,
    required this.moreTooltip,
    required this.popupBuilder,
  }) : super(key: key);

  @override
  State<TitleBarActionsLayout> createState() => _TitleBarActionsLayoutState();
}

class _TitleBarActionsLayoutState extends State<TitleBarActionsLayout> {
  final GlobalKey _rowKey = GlobalKey();
  double? _naturalWidth;
  bool _measureScheduled = false;

  double get _scale =>
      (widget.height / kTitleBarNaturalHeight).clamp(0.1, 1.0).toDouble();

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      final ro = _rowKey.currentContext?.findRenderObject();
      if (ro is RenderBox && ro.hasSize && ro.size.width != _naturalWidth) {
        setState(() => _naturalWidth = ro.size.width);
      }
    });
  }

  Widget _buildRow() {
    final scale = _scale;
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleMeasure();
        return true;
      },
      child: SizeChangedLayoutNotifier(
        child: Row(
          key: _rowKey,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final item in widget.items)
              TitleBarScaledSlot(scale: scale, child: item),
          ],
        ),
      ),
    );
  }

  Widget _buildMore() {
    return PopupMenuButton<int>(
      tooltip: widget.moreTooltip,
      padding: EdgeInsets.zero,
      iconSize: 18,
      constraints: const BoxConstraints(),
      icon: const Icon(Icons.more_horiz),
      itemBuilder: (popupContext) => [
        PopupMenuItem<int>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: widget.popupBuilder(
            popupContext,
            Wrap(children: widget.items),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final maxW = constraints.maxWidth;
      final natural = _naturalWidth;
      final bounded = maxW.isFinite;
      if (bounded && maxW < kTitleBarMoreWidth) {
        // Not even room for the "more" button: show nothing, overlap nothing.
        return const SizedBox.shrink();
      }
      final collapsed = bounded && natural != null && natural > maxW;
      if (collapsed) {
        // The measured row no longer exists; it is re-measured as soon as
        // there is room for it again.
        return SizedBox(
          width: kTitleBarMoreWidth,
          height: widget.height,
          child: Center(child: _buildMore()),
        );
      }
      _scheduleMeasure();
      return SizedBox(
        height: widget.height,
        child: OverflowBox(
          alignment: Alignment.center,
          minWidth: 0,
          maxWidth: _kMeasureMaxWidth,
          child: _buildRow(),
        ),
      );
    });
  }
}
