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
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byType(KubaiIcon));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });
}
