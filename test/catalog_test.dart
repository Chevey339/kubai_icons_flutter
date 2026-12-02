import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kubai_icons_flutter/kubai_catalog.dart';
import 'package:kubai_icons_flutter/kubai_icons_flutter.dart';
import 'package:kubai_icons_flutter/src/renderer.dart';
import 'package:kubai_icons_flutter/src/scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every entry in the pinned catalog records still and moving vector pictures',
    () {
      expect(kubaiCatalog.map((s, icons) => MapEntry(s, icons.length)), {
        KubaiStyle.layered: 3105,
        KubaiStyle.duotone: 802,
        KubaiStyle.line: 1438,
      });
      for (final entries in kubaiCatalog.values) {
        expect(entries.map((i) => i.name).toSet(), hasLength(entries.length));
        for (final icon in entries) {
          try {
            final drawing = VectorRenderer(
              icon,
              const ui.Color(0xff3d87c1),
              null,
            );
            final motion = motionFor(icon);
            final mid = motion.pose('enter', .43);
            expect(mid, isNotEmpty, reason: icon.name);
            final frames = [
              <int, Fields>{},
              mid,
              if (icon.exitMs > 0) motion.pose('exit', .58),
              if (icon.toggles)
                for (final track in [
                  'on',
                  'off',
                  'selectedEnter',
                  'selectedExit',
                  'hoverOn',
                  'hoverOff',
                ])
                  motion.pose(track, .68),
            ];
            for (final frame in frames) {
              final recorder = ui.PictureRecorder();
              drawing.paint(
                ui.Canvas(recorder),
                const ui.Size.square(32),
                frame,
              );
              recorder.endRecording().dispose();
            }
          } catch (error, stack) {
            Error.throwWithStackTrace(
              StateError('${icon.style.name}/${icon.name}: $error'),
              stack,
            );
          }
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
