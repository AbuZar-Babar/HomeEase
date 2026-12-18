import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/widgets/home_mascot.dart';

void main() {
  group('MascotPainter', () {
    void paintAt(double position, double phase) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      MascotPainter(position: position, phase: phase).paint(canvas, const Size(220, 220));
      recorder.endRecording().dispose();
    }

    test('paints every mascot and every in-between pose', () {
      for (var p = -0.5; p <= MascotKind.values.length - 0.5; p += 0.125) {
        for (final phase in [0.0, 0.25, 0.5, 0.75]) {
          expect(() => paintAt(p, phase), returnsNormally, reason: 'position $p, phase $phase');
        }
      }
    });

    test('repaints only when the pose or phase changes', () {
      final a = MascotPainter(position: 1, phase: 0.2);
      expect(a.shouldRepaint(MascotPainter(position: 1, phase: 0.2)), isFalse);
      expect(a.shouldRepaint(MascotPainter(position: 1.5, phase: 0.2)), isTrue);
      expect(a.shouldRepaint(MascotPainter(position: 1, phase: 0.3)), isTrue);
    });
  });

  testWidgets('HomeMascot idles without errors and stops when animations are disabled', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Center(child: HomeMascot.kind(MascotKind.cleaning, size: 160))));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(home: Center(child: HomeMascot(position: 2, size: 160))),
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
