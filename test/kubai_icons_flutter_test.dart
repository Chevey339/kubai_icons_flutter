import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kubai_icons_flutter/kubai_icons_flutter.dart';
import 'package:kubai_icons_flutter/src/scene.dart';

void main() {
  test('all three folder drawings contain real animation tracks', () {
    for (final icon in [
      KubaiIcons.folder,
      KubaiDuotoneIcons.folder,
      KubaiLineIcons.folder,
    ]) {
      expect(sceneFor(icon).nodes.where((n) => n.tag == 'path'), isNotEmpty);
      final motion = motionFor(icon);
      expect(motion.pose('enter', .34), isNot(equals(motion.pose('enter', 0))));
    }
  });
  testWidgets('static, scrubbed and state-driven icons work in an IconButton', (
    tester,
  ) async {
    var active = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, update) => Column(
            children: [
              const KubaiIcon(KubaiIcons.folder),
              const KubaiIcon(KubaiLineIcons.folder, progress: .3),
              IconButton(
                onPressed: () => update(() => active = !active),
                icon: KubaiIcon(KubaiDuotoneIcons.folder, active: active),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(active, isTrue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching to static or reduced motion stops a playing icon', (
    tester,
  ) async {
    Widget view({bool? active, bool reduced = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: KubaiIcon(KubaiIcons.folder, active: active),
      ),
    );
    await tester.pumpWidget(view(active: false));
    await tester.pumpWidget(view(active: true));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(view());
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(view(active: true, reduced: true));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('touch can replay before the closing animation finishes', (
    tester,
  ) async {
    const icon = KubaiIcon.animated(KubaiIcons.folder);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: icon),
      ),
    );
    await tester.tap(find.byType(KubaiIcon));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 470));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(milliseconds: 240));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(KubaiIcon));
    await tester.pump(const Duration(milliseconds: 710));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'a selected bookmark still responds to hover without snapping on click',
    (tester) async {
      const icon = KubaiIcon.animated(KubaiIcons.bookmark, size: 31);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: icon),
        ),
      );
      final target = find.byType(KubaiIcon);
      double ribbonBottom() {
        final paint = tester
            .widget<CustomPaint>(
              find.descendant(of: target, matching: find.byType(CustomPaint)),
            )
            .painter!;
        final canvas = TestRecordingCanvas();
        paint.paint(canvas, const Size.square(31));
        return canvas.invocations
            .map((r) => r.invocation)
            .where((call) => call.memberName == #drawPath)
            .map(
              (call) => (call.positionalArguments.first as ui.Path).getBounds(),
            )
            .firstWhere(
              (b) =>
                  (b.top - 1.5).abs() < .01 &&
                  (b.left - 10.2).abs() < .6 &&
                  b.height > 8,
            )
            .bottom;
      }

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(target));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 95));
      final beforeClick = ribbonBottom();
      await mouse.down(tester.getCenter(target));
      await mouse.up();
      await tester.pump();
      expect(ribbonBottom(), closeTo(beforeClick, .02));
      await tester.pumpAndSettle();
      final hovered = ribbonBottom();
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      final selected = ribbonBottom();
      expect(hovered - selected, closeTo(1, .1));
      await mouse.moveTo(tester.getCenter(target));
      await tester.pumpAndSettle();
      expect(ribbonBottom(), closeTo(hovered, .03));
      await mouse.removePointer();
    },
  );
}
