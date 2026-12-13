import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:wod_timer/core/domain/value_objects/value_objects.dart';
import 'package:wod_timer/features/timer/domain/entities/timer_session.dart';
import 'package:wod_timer/features/timer/domain/entities/timer_state.dart';
import 'package:wod_timer/features/timer/domain/entities/workout.dart';
import 'package:wod_timer/features/timer/domain/value_objects/timer_type.dart';

/// Rule: `TimerSession.tick` must not care how wall-clock time is sliced.
/// One catch-up tick after the app was suspended must land on the same state
/// as many small ticks: tick(a + b) == tick(a) then tick(b).
///
/// If this fails, a change to `tick` (or its helpers) loses or double-counts
/// time across a round, phase or completion boundary. Fix `tick`, do not
/// loosen this test, and add a named regression test for the case it found.
///
/// Known gap, not asserted (Dec 2026): a single tick that crosses the end of
/// GET READY moves the overshoot into the workout clock but does not apply
/// it to rounds, phases or completion. So from GET READY the invariant is
/// only asserted while the overshoot stays inside the first round or phase.

Workout _workout(TimerType type, {required int prep}) => Workout(
  id: UniqueId.fromString('split'),
  name: WorkoutName.fromString('split'),
  timerType: type,
  prepCountdown: TimerDuration.fromSeconds(prep),
  createdAt: DateTime(2026),
);

final _modes = <String, TimerType>{
  'AMRAP': AmrapTimer(duration: TimerDuration.fromSeconds(95)),
  'For Time': ForTimeTimer(timeCap: TimerDuration.fromSeconds(95)),
  'EMOM': EmomTimer(
    intervalDuration: TimerDuration.fromSeconds(20),
    rounds: RoundCount.fromInt(5),
  ),
  'Tabata': TabataTimer(
    workDuration: TimerDuration.fromSeconds(20),
    restDuration: TimerDuration.fromSeconds(10),
    rounds: RoundCount.fromInt(4),
  ),
};

TimerSession _tick(TimerSession s, int ms) =>
    s.tick(Duration(milliseconds: ms)).getOrElse((f) => fail('$f'));

/// tick(b) on a completed session is refused; the split path stops there.
TimerSession _tickThen(TimerSession s, int a, int b) {
  final first = _tick(s, a);
  return first.state == TimerState.completed ? first : _tick(first, b);
}

/// The fields the invariant covers. The interval position is compared only
/// for EMOM and Tabata (AMRAP and For Time do not advance it) and only while
/// the session is live: a completed session keeps whatever interval position
/// the tick before completion left, which depends on the slicing.
String _snapshot(TimerSession s) {
  final base =
      'state=${s.state} round=${s.currentRound} '
      'elapsed=${s.elapsed.seconds}s+${s.elapsedMillis}ms';
  if (s.state == TimerState.completed || !s.isIntervalBased) return base;
  final interval = s.currentIntervalElapsed.seconds;
  return '$base interval=${interval}s+${s.intervalElapsedMillis}ms';
}

TimerSession _started(TimerType type, {required int prep}) =>
    TimerSession.fromWorkout(
      _workout(type, prep: prep),
    ).start().getOrElse((f) => fail('$f'));

void main() {
  for (final entry in _modes.entries) {
    final total = entry.value.estimatedDuration.seconds * 1000;

    test('${entry.key}: tick(a+b) equals tick(a) then tick(b), '
        'from running, including deltas past the end', () {
      final rng = Random(7);
      final start = _started(entry.value, prep: 0);
      expect(start.state, TimerState.running);

      for (var i = 0; i < 400; i++) {
        // Walk to a random point first so splits start mid-round and
        // mid-phase, not only from zero.
        var from = start;
        final lead = rng.nextInt(total);
        if (lead > 0) from = _tick(from, lead);
        if (from.state == TimerState.completed) continue;

        final a = rng.nextInt(total * 2);
        final b = rng.nextInt(total * 2);
        expect(
          _snapshot(_tick(from, a + b)),
          _snapshot(_tickThen(from, a, b)),
          reason: 'lead=${lead}ms a=${a}ms b=${b}ms',
        );
      }
    });

    test('${entry.key}: tick(a+b) equals tick(a) then tick(b) across the '
        'end of GET READY, overshoot inside the first round', () {
      final rng = Random(11);
      final start = _started(entry.value, prep: 10);
      expect(start.state, TimerState.preparing);

      for (var i = 0; i < 400; i++) {
        // a + b stays under 15 s: at most 5 s past a 10 s GET READY, short
        // of every first round or phase above (20 s).
        final a = rng.nextInt(12000);
        final b = rng.nextInt(3000);
        expect(
          _snapshot(_tick(start, a + b)),
          _snapshot(_tickThen(start, a, b)),
          reason: 'a=${a}ms b=${b}ms',
        );
      }
    });
  }
}
