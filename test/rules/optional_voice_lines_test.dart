import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Phase-change lines speak the moment the phase changes. Every other spoken
/// line is optional: it waits for a clear moment, so it never talks over
/// another line or the countdown beeps.
const _phaseChangeLines = {
  'playGetReady',
  'playGo',
  'playRest',
  'playLastRound',
  'playNextRound',
};

/// Sounds the notifier plays without `_say`: the beeps, and the two lines
/// that end a workout (nothing can follow them).
const _directSounds = {
  'playBeep',
  'playLowBeep',
  'playHighBeep',
  'playMidBeep',
  'playComplete',
  'playGoodJob',
};

const _notifier = 'lib/features/timer/application/blocs/timer_notifier.dart';

void main() {
  final source = File(_notifier).readAsStringSync();
  final gate = RegExp(
    r'!_clearToSpeak\(\w+\)\)\s*return;',
  ).firstMatch(source);
  // The cue handler ends at the first closing brace of a class member after
  // the gate.
  final handlerEnd = gate == null
      ? null
      : RegExp(
          r'^  \}$',
          multiLine: true,
        ).allMatches(source).where((m) => m.start > gate.end).firstOrNull;

  test('the cue handler has its clear-moment gate', () {
    expect(
      gate,
      isNotNull,
      reason:
          'timer_notifier.dart must keep the line that returns unless '
          '_clearToSpeak(...) says it is a clear moment. The optional voice '
          'lines sit below it.',
    );
    expect(handlerEnd, isNotNull);
  });

  test('an optional voice line waits for a clear moment', () {
    final misplaced = <String>[];
    final says = RegExp(r'_say\(\s*_audioService\.(play\w+)\s*\)');
    for (final call in says.allMatches(source)) {
      final line = call.group(1)!;
      if (_phaseChangeLines.contains(line)) continue;
      final belowGate =
          gate != null &&
          handlerEnd != null &&
          call.start > gate.end &&
          call.start < handlerEnd.start;
      if (!belowGate) misplaced.add(line);
    }
    expect(
      misplaced,
      isEmpty,
      reason:
          'An optional voice line must wait for a clear moment: say it '
          'inside the cue handler, below the _clearToSpeak gate, so it never '
          'lands on another line or on the countdown beeps. Only the '
          'phase-change lines (Get ready, Go, Rest, Last round, Next round) '
          'speak at once; adding a line to that list is a product decision.',
    );
  });

  test('a spoken line goes through _say', () {
    final direct = RegExp(r'_audioService\.(play\w+)\(')
        .allMatches(source)
        .map((m) => m.group(1)!)
        .where((name) => !_directSounds.contains(name))
        .toSet();
    expect(
      direct,
      isEmpty,
      reason:
          'Play a voice line with _say(_audioService.playX), not by calling '
          'it directly: _say records when the line started, which is how the '
          'next optional line knows to wait.',
    );
  });
}
