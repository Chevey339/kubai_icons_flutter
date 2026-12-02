import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kubai_icons_flutter/kubai_icons_flutter.dart';
import 'package:kubai_icons_flutter/src/renderer.dart';
import 'package:kubai_icons_flutter/src/scene.dart';

void main() {
  test('frame reveals each bar using the total SVG path length', () {
    final icon = KubaiLineIcons.frame;
    final renderer = VectorRenderer(icon, const ui.Color(0xff5393ff), null);
    final canvas = TestRecordingCanvas();
    renderer.paint(
      canvas,
      const ui.Size.square(24),
      motionFor(icon).pose('enter', .43),
    );
    final strokes = canvas.invocations
        .map((record) => record.invocation)
        .where((call) => call.memberName == #drawPath)
        .map((call) => call.positionalArguments.first as ui.Path);

    // Both vertical bars are 18 units. At this point the dash is longer
    // than one bar because pathLength="1" describes their combined 36 units.
    final bars = strokes.last
        .computeMetrics()
        .map((metric) => metric.length)
        .toList();
    expect(bars, orderedEquals([18.0, 18.0]));
  });
  test('a translucent accent mixes with white in premultiplied sRGB', () {
    final canvas = TestRecordingCanvas();
    VectorRenderer(
      KubaiDuotoneIcons.folder,
      const ui.Color(0x400000ff),
      null,
    ).paint(canvas, const ui.Size.square(16), const {});
    final body = canvas.invocations
        .map((r) => r.invocation)
        .where((call) => call.memberName == #drawPath)
        .map((call) => (call.positionalArguments[1] as ui.Paint).color)
        .firstWhere((color) => (color.a - .700392).abs() < .005);

    // Computed by the upstream SVG for 40% quarter-opacity blue and 60% white.
    expect(body.r, closeTo(.856663, .005));
    expect(body.g, closeTo(.856663, .005));
    expect(body.b, closeTo(1, .005));
  });
  test(
    'the swinging door stays aligned with its upstream position between frames',
    () {
      final icon = KubaiLineIcons.door;
      final canvas = TestRecordingCanvas();
      VectorRenderer(icon, const ui.Color(0xff5393ff), null).paint(
        canvas,
        const ui.Size.square(24),
        motionFor(icon).pose('enter', .43),
      );
      final bounds = canvas.invocations
          .map((r) => r.invocation)
          .where((call) => call.memberName == #drawPath)
          .map(
            (call) => (call.positionalArguments.first as ui.Path).getBounds(),
          );
      // The upstream swing leaf runs from x=6 to x=12.223 at this time.
      expect(bounds.last.left, closeTo(6, .03));
      expect(bounds.last.right, closeTo(12.223, .06));
    },
  );
  test(
    'the folder badge clears the current animated circle from the drawing below',
    () {
      final icon = KubaiIcons.folderPlus;
      final renderer = VectorRenderer(icon, const ui.Color(0xff5393ff), null);
      double cutoutDiameter(Frame pose) {
        final canvas = TestRecordingCanvas();
        renderer.paint(canvas, const ui.Size.square(31), pose);
        final cutouts = canvas.invocations
            .map((r) => r.invocation)
            .where(
              (c) =>
                  c.memberName == #drawPath &&
                  (c.positionalArguments[1] as ui.Paint).blendMode ==
                      ui.BlendMode.dstOut,
            )
            .map((c) => (c.positionalArguments.first as ui.Path).getBounds());
        return cutouts
            .singleWhere(
              (b) => (b.center - const ui.Offset(22.6, 18.4)).distance < .02,
            )
            .width;
      }

      expect(cutoutDiameter(const {}), closeTo(12.8, .01));
      expect(
        cutoutDiameter(motionFor(icon).pose('enter', 1)),
        closeTo(14.592, .01),
      );
    },
  );
}
