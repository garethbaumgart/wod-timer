import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The encouragement lines were retired from the cue schedule: the timer
/// speaks only cues that carry information. The clips and the IAudioService
/// methods stay (the audio service and its tests still own them), but the
/// timer notifier and the Today's WOD controller must never call them.
const _retired = [
  'playKeepGoing',
  'playComeOn',
  'playAlmostThere',
  'playLetsGo',
  'playThatsIt',
];

const _cueOwners = [
  'lib/features/timer/application/blocs/timer_notifier.dart',
  'lib/features/session/application/todays_wod_controller.dart',
];

void main() {
  for (final path in _cueOwners) {
    test('$path never plays a retired encouragement line', () {
      final source = File(path).readAsStringSync();
      final used = _retired
          .where((name) => RegExp('\\b$name\\b').hasMatch(source))
          .toList();
      expect(
        used,
        isEmpty,
        reason:
            'Encouragement lines (keep going, come on, almost there, '
            "let's go, that's it) are retired from the live cues. Remove the "
            'call; ask Gareth before bringing one back.',
      );
    });
  }
}
