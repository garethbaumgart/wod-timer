// Drives the real app on a device/emulator: a finger resting on HOLD TO
// STOP while GET READY runs out (WHARFWOD-5). Prep ends, the slab swaps to
// PAUSE, and the lift lands on a cell that has gone. The workout must
// carry on and nothing may throw. Prints are the progress log.
// ignore_for_file: avoid_print

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wod_timer/core/infrastructure/audio/i_audio_service.dart';
import 'package:wod_timer/features/timer/presentation/widgets/hold_to_stop_cell.dart';
import 'package:wod_timer/injection.dart';
import 'package:wod_timer/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a finger on HOLD TO STOP as prep runs out does no harm', (
    tester,
  ) async {
    unawaited(app.main());
    await tester.pumpAndSettle();

    await tester.tap(find.text('AMRAP'));
    await tester.pumpAndSettle();
    // START ignores taps for 500ms after setup appears, and the active
    // page animates every frame: pump fixed durations from here on.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('START'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('GET READY'), findsOneWidget);
    print('✓ GET READY prep phase shown');

    String? prepDigits() {
      for (final element in find.byType(Text).evaluate()) {
        final data = (element.widget as Text).data;
        if (data != null && RegExp(r'^\d{1,2}$').hasMatch(data)) return data;
      }
      return null;
    }

    // Wait for the last second of prep, then a little into it, so the
    // 0.8s hold cannot complete before the workout starts.
    var sawOne = false;
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (prepDigits() == '1') {
        sawOne = true;
        break;
      }
    }
    expect(sawOne, isTrue, reason: 'prep should count down to 1');
    await tester.pump(const Duration(milliseconds: 450));

    final cell = find.byType(HoldToStopCell);
    expect(cell, findsOneWidget, reason: 'HOLD TO STOP is the prep slab');
    final gesture = await tester.startGesture(tester.getCenter(cell));
    print('✓ Finger down on HOLD TO STOP in the last second of prep');

    var working = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('TAP TO COUNT').evaluate().isNotEmpty) {
        working = true;
        break;
      }
    }
    expect(working, isTrue, reason: 'the workout should start under the hold');
    expect(
      find.byType(HoldToStopCell),
      findsNothing,
      reason: 'the running slab has no stop cell',
    );
    print('✓ Workout started with the finger still down; the cell has gone');

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('TAP TO COUNT'), findsOneWidget);
    expect(find.text('PAUSE'), findsOneWidget);
    print('✓ Lift after the cell went: nothing thrown, workout still running');

    // Stop the workout so the audio players are released before teardown.
    await tester.tap(find.text('PAUSE'));
    await tester.pump(const Duration(milliseconds: 400));
    final stop = await tester.startGesture(
      tester.getCenter(find.byType(HoldToStopCell)),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await stop.up();
    await tester.pump(const Duration(milliseconds: 500));
    await getIt<IAudioService>().dispose();
    await tester.pump(const Duration(milliseconds: 300));
    print('✓ Paused and stopped cleanly afterwards');
  });
}
