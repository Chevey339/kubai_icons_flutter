import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'icon_data.dart';
import 'renderer.dart';
import 'scene.dart';

/// Draws a static icon, or animates it when [active] changes.
///
/// Use [KubaiIcon.animated] to play on hover or tap. Set [progress] in the
/// range 0 to 1 to scrub through the original forward motion.
class KubaiIcon extends StatefulWidget {
  /// Shows a still icon or follows an externally supplied [active] or [progress].
  const KubaiIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.badgeColor,
    this.active,
    this.progress,
    this.semanticLabel,
  }) : interactive = false,
       assert(progress == null || (progress >= 0 && progress <= 1)),
       assert(size == null || size >= 0);

  /// Plays on pointer hover or tap when [active] and [progress] are omitted.
  const KubaiIcon.animated(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.badgeColor,
    this.active,
    this.progress,
    this.semanticLabel,
  }) : interactive = true,
       assert(progress == null || (progress >= 0 && progress <= 1)),
       assert(size == null || size >= 0);

  /// The named drawing and motion to display.
  final KubaiIconData icon;

  /// The icon side in logical pixels. Defaults to the surrounding icon theme.
  final double? size;

  /// The accent from which the layer colors are derived. Defaults to the icon theme.
  final Color? color;

  /// An optional independent tint for a corner badge.
  final Color? badgeColor;

  /// Drives the motion from a parent control. A supplied value takes over pointer handling.
  final bool? active;

  /// An explicit forward timeline position from 0 to 1, taking precedence over [active].
  final double? progress;

  /// An accessible name for a standalone icon. A parent button can provide its own label.
  final String? semanticLabel;

  /// Whether this widget handles hover and tap when its state is uncontrolled.
  final bool interactive;
  @override
  State<KubaiIcon> createState() => _KubaiIconState();
}

class _KubaiIconState extends State<KubaiIcon>
    with SingleTickerProviderStateMixin {
  AnimationController? _animation;
  VectorRenderer? _renderer;
  Color? _lastColor;
  String? _track;
  bool _wanted = false,
      _pulse = false,
      _reduced = false,
      _hover = false,
      _on = false;
  Offset? _down;

  AnimationController get _controller =>
      _animation ??= AnimationController(vsync: this)
        ..addStatusListener(_finished);
  bool get _line => widget.icon.style == KubaiStyle.line;
  bool get _uncontrolled => widget.active == null && widget.progress == null;
  bool get _canInteract => widget.interactive && _uncontrolled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced != _reduced || (_track == null && widget.active == true)) {
      _reduced = reduced;
      _command(widget.active ?? _wanted, instant: reduced || !_line);
    }
  }

  @override
  void didUpdateWidget(KubaiIcon old) {
    super.didUpdateWidget(old);
    final changed = widget.icon != old.icon;
    if (changed || widget.badgeColor != old.badgeColor) _renderer = null;
    if (changed ||
        (!widget.interactive && _uncontrolled) ||
        old.progress != widget.progress ||
        (old.interactive != widget.interactive && !_canInteract)) {
      _animation?.stop();
      _track = null;
      _pulse = false;
      _wanted = false;
      _on = false;
      _hover = false;
    }
    if (widget.progress == null &&
        (changed || old.active != widget.active || old.progress != null)) {
      _command(widget.active ?? false, instant: changed && !_line);
    }
  }

  void _finished(AnimationStatus status) {
    if (status != AnimationStatus.completed &&
        status != AnimationStatus.dismissed) {
      return;
    }
    if (_line &&
        status == AnimationStatus.completed &&
        _wanted &&
        widget.icon.loops &&
        !_pulse &&
        !_reduced) {
      _controller.repeat();
      return;
    }
    final reachesActivePose = (_track == 'enter' || _track == 'on')
        ? status == AnimationStatus.completed
        : status == AnimationStatus.dismissed;
    if (_pulse && reachesActivePose && !_line && _wanted) {
      _pulse = false;
      _command(false);
    }
  }

  void _command(
    bool target, {
    bool pulse = false,
    bool toggle = false,
    bool instant = false,
  }) {
    if (widget.progress != null) return;
    final wasWanted = _wanted;
    _wanted = target;
    _pulse = pulse;
    if (_track == null && !target) return;
    final a = _controller;
    if (_line) {
      if (target && widget.icon.enterMs > 0 && !_reduced) {
        if (!wasWanted || !a.isAnimating || pulse) {
          setState(() => _track = 'enter');
          a.duration = Duration(milliseconds: widget.icon.enterMs);
          a.forward(from: 0);
        }
      } else if (_reduced || instant) {
        a.stop();
        setState(() => _track = null);
      } else if (a.isAnimating && widget.icon.loops) {
        a.duration = Duration(milliseconds: widget.icon.enterMs);
        a.forward();
      }
      return;
    }
    final tap = widget.icon.toggles && (toggle || widget.active != null || _on);
    final enter = tap ? 'on' : 'enter', exit = tap ? 'off' : 'exit';
    if (instant || _reduced) {
      a.stop();
      setState(() => _track = target ? enter : null);
      a.value = target ? 1 : 0;
      return;
    }
    if (a.isAnimating && (_track == enter || _track == exit)) {
      if (target == (_track == enter)) {
        a.forward();
      } else {
        a.reverse();
      }
      return;
    }
    if (target == wasWanted && _track != null && !pulse && !toggle) return;
    setState(() => _track = target ? enter : exit);
    a.duration = Duration(
      milliseconds: target ? widget.icon.enterMs : widget.icon.exitMs,
    );
    a.forward(from: 0);
  }

  void _tap() {
    if (widget.icon.toggles) {
      _on = !_on;
      _command(_on, toggle: true);
    } else {
      _command(true, pulse: !_hover);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = widget.size ?? theme.size ?? 24;
    final color = widget.color ?? theme.color ?? const Color(0xff5393ff);
    if (_renderer == null || _lastColor != color) {
      _renderer = VectorRenderer(widget.icon, color, widget.badgeColor);
      _lastColor = color;
    }
    final explicit = widget.progress;
    final opacity = theme.opacity ?? 1.0;
    Widget child = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(side),
        painter: _IconPainter(
          _renderer!,
          explicit == null ? _track : 'enter',
          explicit,
          _animation,
        ),
      ),
    );
    child = Center(widthFactor: 1, heightFactor: 1, child: child);
    if (opacity < 1) child = Opacity(opacity: opacity, child: child);
    if (_canInteract) {
      child = MouseRegion(
        onEnter: (_) {
          _hover = true;
          if (!_on) _command(true);
        },
        onExit: (_) {
          _hover = false;
          if (!_on) _command(false);
        },
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) {
            if (e.buttons == kPrimaryButton) _down = e.position;
          },
          onPointerCancel: (_) => _down = null,
          onPointerUp: (e) {
            final start = _down;
            _down = null;
            if (start != null && (start - e.position).distance < kTouchSlop) {
              _tap();
            }
          },
          child: child,
        ),
      );
    }
    return Semantics(
      label: widget.semanticLabel,
      child: ExcludeSemantics(child: child),
    );
  }

  @override
  void dispose() {
    _animation?.dispose();
    super.dispose();
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.renderer, this.track, this.progress, this.animation)
    : super(repaint: animation);
  final VectorRenderer renderer;
  final String? track;
  final double? progress;
  final Animation<double>? animation;
  @override
  void paint(Canvas canvas, Size size) {
    final position = progress ?? animation?.value ?? 0;
    final pose = track == null
        ? const <int, Fields>{}
        : motionFor(renderer.icon).pose(track!, position);
    renderer.paint(canvas, size, pose);
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      renderer != old.renderer ||
      track != old.track ||
      progress != old.progress ||
      animation != old.animation;
}
