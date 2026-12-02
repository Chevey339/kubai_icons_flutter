import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import 'icon_data.dart';
import 'scene.dart';

double _num(dynamic v, [double fallback = 0]) =>
    v is num ? v.toDouble() : fallback;

final class _Palette {
  _Palette(this.accent, this.badge);
  final ui.Color accent;
  final ui.Color? badge;
  final cache = <String, ui.Color>{};
  ui.Color color(String source) =>
      cache.putIfAbsent(source, () => _read(source));
  ui.Color _read(String s) {
    s = s.trim();
    if (s == 'currentColor') return accent;
    if (s.startsWith('#')) {
      var hex = s.substring(1);
      if (hex.length == 3) hex = hex.split('').map((c) => c + c).join();
      return ui.Color(0xff000000 | int.parse(hex, radix: 16));
    }
    if (s.startsWith('var(')) {
      final comma = s.indexOf(',');
      final fallback = s.substring(comma + 1, s.length - 1);
      if (s.substring(4, comma).trim() == '--ki-b' && badge != null) {
        return badge!;
      }
      return color(fallback);
    }
    if (s.startsWith('color-mix(')) {
      final inner = s
          .substring('color-mix(in srgb,'.length, s.length - 1)
          .replaceAll('var(--ki-l,0%)', '0%');
      var depth = 0;
      var comma = 0;
      for (; comma < inner.length; comma++) {
        final char = inner[comma];
        if (char == '(') depth++;
        if (char == ')') depth--;
        if (char == ',' && depth == 0) break;
      }
      (ui.Color, double?) stop(String token) {
        final match = RegExp(r' ([-.0-9]+)%$').firstMatch(token);
        return match == null
            ? (color(token.trim()), null)
            : (
                color(token.substring(0, match.start).trim()),
                double.parse(match[1]!) / 100,
              );
      }

      final first = stop(inner.substring(0, comma));
      final second = stop(inner.substring(comma + 1));
      // CSS color-mix(in srgb, ...) interpolates premultiplied channels.
      final left = first.$1.withValues(colorSpace: ui.ColorSpace.sRGB);
      final right = second.$1.withValues(colorSpace: ui.ColorSpace.sRGB);
      final t = second.$2 ?? 1 - (first.$2 ?? .5);
      final a = left.a * (1 - t), b = right.a * t;
      final alpha = a + b;
      if (alpha == 0) return const ui.Color(0x00000000);
      return ui.Color.from(
        alpha: alpha,
        red: (left.r * a + right.r * b) / alpha,
        green: (left.g * a + right.g * b) / alpha,
        blue: (left.b * a + right.b * b) / alpha,
      );
    }
    throw FormatException('Unsupported Kubai paint', s);
  }
}

const _inherited = {
  'fill',
  'stroke',
  'stroke-width',
  'stroke-linecap',
  'stroke-linejoin',
  'stroke-dasharray',
  'stroke-dashoffset',
  'stroke-opacity',
  'fill-opacity',
  'fill-rule',
  'clip-rule',
  'font-size',
  'font-weight',
  'text-anchor',
};

class VectorRenderer {
  VectorRenderer(this.icon, ui.Color color, ui.Color? badge)
    : scene = sceneFor(icon),
      _palette = _Palette(color, badge);
  final KubaiIconData icon;
  final IconScene scene;
  final _Palette _palette;
  Frame frame = const {};
  late ui.Canvas canvas;

  void paint(ui.Canvas target, ui.Size size, Frame pose) {
    canvas = target;
    frame = pose;
    final extent = switch (icon.style) {
      KubaiStyle.layered => 31.0,
      KubaiStyle.duotone => 16.0,
      KubaiStyle.line => 24.0,
    };
    canvas.save();
    final side = math.min(size.width, size.height);
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / extent);
    if (icon.style == KubaiStyle.layered) canvas.translate(0, 3);
    // A filtered group uses an offscreen layer. Bound that allocation to the
    // icon while retaining space around its view box for shadows and overshoot.
    canvas.clipRect(
      ui.Rect.fromLTWH(-extent / 2, -extent / 2, extent * 2, extent * 2),
      doAntiAlias: false,
    );
    _node(0, const {});
    canvas.restore();
  }

  Fields _attrs(int i) {
    final base = scene.nodes[i].attrs, changes = frame[i];
    if (changes == null) return base;
    final result = {...base, ...changes};
    result.removeWhere((k, v) => v == null);
    return result;
  }

  void _node(int i, Fields parent, {bool definition = false}) {
    final n = scene.nodes[i];
    if (!definition &&
        const {
          'defs',
          'mask',
          'clipPath',
          'filter',
          'linearGradient',
          'stop',
        }.contains(n.tag)) {
      return;
    }
    final a = _attrs(i);
    final style = {
      ...parent,
      for (final e in a.entries)
        if (_inherited.contains(e.key)) e.key: e.value,
    };
    final opacity = _num(a['opacity'], 1).clamp(0.0, 1.0);
    if (opacity == 0) return;
    canvas.save();
    final matrix = a['transform'];
    if (matrix is List) {
      canvas.transform(
        Float64List.fromList([
          _num(matrix[0]),
          _num(matrix[1]),
          0,
          0,
          _num(matrix[2]),
          _num(matrix[3]),
          0,
          0,
          0,
          0,
          1,
          0,
          _num(matrix[4]),
          _num(matrix[5]),
          0,
          1,
        ]),
      );
    }
    final clipId = _ref(a['clip-path']), maskId = _ref(a['mask']);
    var cutout = scene.cutouts[maskId];
    if (cutout != null &&
        (frame.containsKey(maskId) ||
            frame.containsKey(cutout.background) ||
            !(frame[cutout.hole]?.keys.every(
                  const {'d', 'cx', 'cy', 'r'}.contains,
                ) ??
                true))) {
      cutout = null;
    }
    if (cutout != null) canvas.clipRect(cutout.bounds);
    final saveGroup = opacity < 1 || maskId != null || clipId != null;
    if (saveGroup) {
      canvas.saveLayer(
        null,
        ui.Paint()
          ..color = const ui.Color(0xffffffff).withValues(alpha: opacity),
      );
    }
    void content() {
      switch (n.tag) {
        case 'svg':
        case 'g':
        case 'mask':
        case 'clipPath':
          for (final child in n.children) {
            _node(child, style);
          }
        case 'text':
          _text(n.text, a, style);
        case 'path':
        case 'rect':
        case 'circle':
        case 'ellipse':
          _shape(n.tag, a, style);
      }
    }

    final filter = _ref(a['filter']);
    if (filter == null) {
      content();
    } else {
      final f = scene.nodes[filter].attrs;
      if ((f['id'] as String).startsWith('sh-')) {
        final tint = _palette.color(f['color'] as String);
        canvas.save();
        canvas.translate(0, 2);
        final shadow = tint.withValues(alpha: tint.a * _num(f['opacity'], .21));
        final silhouette = _opaqueShadowPath(n, style);
        if (silhouette != null) {
          canvas.drawPath(
            silhouette,
            ui.Paint()
              ..color = shadow
              ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2),
          );
        } else {
          canvas.saveLayer(
            null,
            ui.Paint()
              ..imageFilter = ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2)
              ..colorFilter = ui.ColorFilter.mode(shadow, ui.BlendMode.srcIn),
          );
          content();
          canvas.restore();
        }
        canvas.restore();
        content();
      } else {
        content();
        canvas.saveLayer(
          null,
          ui.Paint()
            ..blendMode = ui.BlendMode.overlay
            ..colorFilter = const ui.ColorFilter.mode(
              ui.Color(0x80ffffff),
              ui.BlendMode.srcIn,
            ),
        );
        content();
        canvas.saveLayer(
          null,
          ui.Paint()
            ..blendMode = ui.BlendMode.dstOut
            ..imageFilter = ui.ImageFilter.blur(sigmaX: .35, sigmaY: .35),
        );
        canvas.save();
        canvas.translate(0, .7);
        content();
        canvas.restore();
        canvas.restore();
        canvas.restore();
      }
    }
    if (clipId != null) _applyStencil(clipId);
    if (cutout != null) {
      final attrs = _attrs(cutout.hole);
      final hole = _shapePath(scene.nodes[cutout.hole].tag, attrs);
      if (hole != null) {
        hole.fillType = attrs['fill-rule'] == 'evenodd'
            ? ui.PathFillType.evenOdd
            : ui.PathFillType.nonZero;
        canvas.drawPath(hole, ui.Paint()..blendMode = ui.BlendMode.dstOut);
      }
    } else if (maskId != null) {
      _applyStencil(maskId);
    }
    if (saveGroup) canvas.restore();
    canvas.restore();
  }

  // An inner highlight preserves an opaque silhouette. A single filled path
  // can therefore cast the same shadow directly.
  ui.Path? _opaqueShadowPath(VectorNode group, Fields inherited) {
    if (group.children.length != 1 ||
        _palette.accent.a < 1 ||
        (_palette.badge?.a ?? 1) < 1 ||
        _num(inherited['fill-opacity'], 1) != 1 ||
        (inherited['stroke'] != null && inherited['stroke'] != 'none')) {
      return null;
    }
    var index = group.children.single;
    var child = scene.nodes[index];
    if (child.tag == 'g') {
      final attrs = _attrs(index);
      final filter = attrs['filter'];
      if (child.children.length != 1 ||
          attrs.length != 1 ||
          filter is! String ||
          !filter.startsWith('url(#hi-')) {
        return null;
      }
      index = child.children.single;
      child = scene.nodes[index];
    }
    final attrs = _attrs(index);
    if (child.tag != 'path' ||
        attrs['fill'] == null ||
        attrs['fill'] == 'none' ||
        !attrs.keys.every(const {'d', 'fill', 'fill-rule'}.contains)) {
      return null;
    }
    final path = _shapePath(child.tag, attrs);
    if (path != null) {
      path.fillType =
          (attrs['fill-rule'] ?? inherited['fill-rule']) == 'evenodd'
          ? ui.PathFillType.evenOdd
          : ui.PathFillType.nonZero;
    }
    return path;
  }

  void _applyStencil(int id) {
    final paint = ui.Paint()..blendMode = ui.BlendMode.dstIn;
    if (scene.nodes[id].tag == 'mask') {
      paint.colorFilter = const ui.ColorFilter.matrix([
        0,
        0,
        0,
        0,
        255,
        0,
        0,
        0,
        0,
        255,
        0,
        0,
        0,
        0,
        255,
        .2126,
        .7152,
        .0722,
        0,
        0,
      ]);
    }
    canvas.saveLayer(null, paint);
    _node(id, const {'fill': '#000'}, definition: true);
    canvas.restore();
  }

  int? _ref(dynamic value) {
    if (value is! String || !value.startsWith('url(#')) return null;
    return scene.ids[value.substring(5, value.length - 1)];
  }

  ui.Path _path(List d) {
    final cached = scene.paths[d];
    if (cached != null) return cached;
    final path = ui.Path();
    var i = 1;
    double next() => _num(d[i++]);
    for (final c in (d[0] as String).codeUnits) {
      switch (c) {
        case 77:
          path.moveTo(next(), next());
        case 76:
          path.lineTo(next(), next());
        case 67:
          path.cubicTo(next(), next(), next(), next(), next(), next());
        case 81:
          path.quadraticBezierTo(next(), next(), next(), next());
        case 65: // SVG elliptical arc, preserving its original radii and flags.
          final radius = ui.Radius.elliptical(next().abs(), next().abs());
          final rotation = next(),
              largeArc = next() >= .5,
              clockwise = next() >= .5;
          path.arcToPoint(
            ui.Offset(next(), next()),
            radius: radius,
            rotation: rotation,
            largeArc: largeArc,
            clockwise: clockwise,
          );
        case 90:
          path.close();
      }
    }
    scene.paths[d] = path;
    return path;
  }

  ui.Path? _shapePath(String tag, Fields a) {
    ui.Path path;
    switch (tag) {
      case 'path':
        final d = a['d'];
        if (d is! List || d.isEmpty) return null;
        path = _path(d);
      case 'circle':
      case 'ellipse':
        final cx = _num(a['cx']), cy = _num(a['cy']);
        final rx = _num(a['r'] ?? a['rx']), ry = _num(a['r'] ?? a['ry']);
        if (rx <= 0 || ry <= 0) return null;
        path = ui.Path()
          ..addOval(ui.Rect.fromLTRB(cx - rx, cy - ry, cx + rx, cy + ry));
      default:
        final r = ui.Rect.fromLTWH(
          _num(a['x']),
          _num(a['y']),
          _num(a['width']),
          _num(a['height']),
        );
        if (r.isEmpty) return null;
        path = ui.Path()
          ..addRRect(
            ui.RRect.fromRectAndRadius(
              r,
              ui.Radius.elliptical(
                _num(a['rx'] ?? a['ry']),
                _num(a['ry'] ?? a['rx']),
              ),
            ),
          );
    }
    return path;
  }

  void _shape(String tag, Fields a, Fields style) {
    final path = _shapePath(tag, a);
    if (path == null) return;
    path.fillType = (style['fill-rule'] ?? style['clip-rule']) == 'evenodd'
        ? ui.PathFillType.evenOdd
        : ui.PathFillType.nonZero;
    final fill = style['fill'] ?? '#000', stroke = style['stroke'];
    if (fill != 'none') {
      canvas.drawPath(path, _paint(fill, path, _num(style['fill-opacity'], 1)));
    }
    if (stroke == null ||
        stroke == 'none' ||
        _num(style['stroke-opacity'], 1) == 0) {
      return;
    }
    final brush = _paint(stroke, path, _num(style['stroke-opacity'], 1))
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = _num(style['stroke-width'], 1)
      ..strokeCap = switch (style['stroke-linecap']) {
        'round' => ui.StrokeCap.round,
        'square' => ui.StrokeCap.square,
        _ => ui.StrokeCap.butt,
      }
      ..strokeJoin = switch (style['stroke-linejoin']) {
        'round' => ui.StrokeJoin.round,
        'bevel' => ui.StrokeJoin.bevel,
        _ => ui.StrokeJoin.miter,
      };
    if (brush.strokeWidth <= 0) return;
    final dash = style['stroke-dasharray'];
    if (dash is List && dash.isNotEmpty) {
      final contours = scene.contours[path] ??= path.computeMetrics().toList(
        growable: false,
      );
      final pathLength = _num(a['pathLength']);
      final unit = pathLength > 0
          ? contours.fold<double>(0, (sum, m) => sum + m.length) / pathLength
          : 1.0;
      final lengths = dash.map((v) => math.max(0.0, _num(v) * unit)).toList();
      if (lengths.length.isOdd) lengths.addAll(List.of(lengths));
      final period = lengths.fold<double>(0, (sum, v) => sum + v);
      if (period == 0) {
        canvas.drawPath(path, brush);
        return;
      }
      // SVG scales by the length of the entire path and restarts the pattern
      // at each moveto, even when one dash spans more than a whole contour.
      final start = -((_num(style['stroke-dashoffset']) * unit) % period);
      final dashed = ui.Path();
      for (final metric in contours) {
        var offset = start, k = 0;
        while (offset < metric.length) {
          final end = offset + lengths[k];
          if (k.isEven && end > 0 && end > offset) {
            dashed.addPath(
              metric.extractPath(
                math.max(0, offset),
                math.min(end, metric.length),
              ),
              ui.Offset.zero,
            );
          }
          offset = end;
          k = (k + 1) % lengths.length;
        }
      }
      canvas.drawPath(dashed, brush);
    } else {
      canvas.drawPath(path, brush);
    }
  }

  ui.Paint _paint(String value, ui.Path path, double opacity) {
    final brush = ui.Paint();
    final id = _ref(value);
    if (id == null) {
      final color = _palette.color(value);
      return brush
        ..color = color.withValues(alpha: (color.a * opacity).clamp(0, 1));
    }
    final g = scene.nodes[id], a = g.attrs;
    final bounds = a['gradientUnits'] == 'userSpaceOnUse'
        ? const ui.Rect.fromLTWH(0, 0, 1, 1)
        : path.getBounds();
    final stops = <double>[], colors = <ui.Color>[];
    for (final child in g.children) {
      final stop = scene.nodes[child].attrs;
      stops.add(_num(stop['offset']));
      colors.add(_palette.color(stop['stop-color'] ?? '#000'));
    }
    if (colors.isEmpty) return brush;
    final start = ui.Offset(
      bounds.left + _num(a['x1']) * bounds.width,
      bounds.top + _num(a['y1']) * bounds.height,
    );
    final end = ui.Offset(
      bounds.left + _num(a['x2'], 1) * bounds.width,
      bounds.top + _num(a['y2']) * bounds.height,
    );
    if (start == end || colors.length == 1) {
      return brush
        ..color = colors.last.withValues(alpha: colors.last.a * opacity);
    }
    return brush
      ..color = const ui.Color(0xffffffff).withValues(alpha: opacity)
      ..shader = ui.Gradient.linear(start, end, colors, stops);
  }

  void _text(String value, Fields a, Fields style) {
    final text = TextPainter(
      textDirection: ui.TextDirection.ltr,
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: _palette.color(style['fill'] ?? '#000'),
          fontSize: _num(style['font-size'], 10),
          fontWeight: _num(style['font-weight']) >= 600
              ? ui.FontWeight.bold
              : ui.FontWeight.normal,
        ),
      ),
    )..layout();
    final shift = switch (style['text-anchor']) {
      'middle' => text.width / 2,
      'end' => text.width,
      _ => 0.0,
    };
    text.paint(
      canvas,
      ui.Offset(
        _num(a['x']) - shift,
        _num(a['y']) -
            text.computeDistanceToActualBaseline(ui.TextBaseline.alphabetic),
      ),
    );
    text.dispose();
  }
}
