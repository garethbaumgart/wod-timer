# Wharf WOD 2.8.0 plan: the timer survives the lock screen, and the voice says the round (P0 to P15)

**Status: draft for Gareth's yes. Nothing is built.** Written 13 Dec 2026 on top of origin/main
fc0c679 (2.7.2). Both picks for Wharf WOD from the 13 Dec 2026 high-impact review. Where this plan
is wrong about the code, do the closest thing that keeps its intent and report the deviation.

## Why

- Lock the phone or switch to the music app mid-workout and the phone timer goes dead: no beeps,
  no voice, nothing on the lock screen. The phone app has no background mode, no Live Activity and
  no Android service (`ios/Runner/Info.plist`, `android/app/src/main/AndroidManifest.xml`). The
  watch apps had three releases on this problem (2.2.0, 2.4.0, 2.7.0); the phone never did.
- On iPhone the clock itself is right when she comes back: a Dart Stopwatch counts through sleep
  there, and the catch-up tick lands the session correctly. On Android the Stopwatch stops while
  the phone sleeps, so the clock can come back behind by the length of the sleep. That is a
  correctness bug as well as the silence. (Checked in the Dart SDK source for 3.14.0: iPhone reads
  `CLOCK_MONOTONIC_RAW`, which counts sleep; Android reads `CLOCK_MONOTONIC`, which does not.)
- The voice says "Next round" where every gym timer says "Round 3".
- Usage is tiny (63 workouts started in 30 days, 23 with no end event, and reviewers are in those
  numbers), so this rests on the code and on how a gym timer is used, not on statistics.
- Standing steer, not reopened: Wharf WOD complements Apple's Workout app. No history, no tracker,
  no library.

## Corrections to the 13 Dec review (found while planning)

- "A locked phone comes back behind real time" is true on Android only. On iPhone the fault is
  silence and an empty lock screen.
- The 93 missing clips were never going to be microphone recordings. All three voices (Major,
  Liam, Holly) were generated with ElevenLabs on 31 Jan 2026 (commits 2b58341 and ca0c103 say so).
  The missing clips are a generation job in that account. The voice ids and settings are not in
  the repo.
- On the phone a missing clip is not a quiet fallback today: it reports a failure. P10 adds real
  fallbacks, so the code can ship before any clip exists.

## Decisions for Gareth (recommended answer first)

1. **Run the iPhone spike first (P1).** It needs your iPhone, music playing, about twenty minutes.
   It decides whether cues can sound while locked and how the music dip behaves.
2. **The music dip, if a per-cue dip cannot live with staying awake in the background.**
   Recommended: during a workout the cues play over the music with no dip (the beeps already sit
   5.5 dB above the voice). Alternatives: a small native cue player (about two more sessions); or
   keep the dip and give up background cues.
3. **Release shape.** Recommended: one release if the spike passes both halves; if the Xcode
   target gives trouble, sound first and the iPhone lock screen clock next. Not the engine fix
   alone: on iPhone it changes nothing she can see.
4. **The clips: generate them.** Recommended: generate all 93 with the same three ElevenLabs
   voices. You know the account; either you generate them, or you tell me the three voice names
   and where the key is kept and I do. The code ships either way and picks clips up in any later
   build.
5. **Rounds 21 to 30.** Recommended: all 29 round clips per voice (about 1.5 MB per bundle against
   1.0 MB). EMOM goes to 30, and a voice that changes its words at round 21 sounds broken.
6. **Voice set to Silent.** Recommended: nothing is held in the background and the lock screen
   clock counts by itself. Playing silence only to stay alive is what App Review rejects.
7. **Android service type.** Recommended: media playback (no runtime permission, and it is what
   the service does). Fallback if Play refuses: special use with a written case.
8. **Lock screen buttons** (pause from the lock screen). Recommended: none in this release; a tap
   opens the app.
9. **iPhone minimum version.** Recommended: the app stays at iOS 15; the lock screen clock needs
   16.2 and simply does not appear below it.
10. **The end cue after a long gap.** Recommended: keep today's behaviour (a finish the app slept
    through still sounds its one beep and end line on return).
11. **The waiting SDK catch-up** (`aptabase_flutter` 0.5.0, then CocoaPods to Swift Package
    Manager, then Sentry 10). Recommended: its own release straight after this one. This release
    already adds a target to the Xcode project that holds the watch targets, and the package
    manager switch rewrites that same file.

## Decisions (proposed design; each stands once Gareth says yes)

1. iPhone uses two mechanisms together. The Audio background mode, with the app's audio session
   held for the length of a workout, keeps the Dart timer running and the cues sounding. A Live
   Activity shows the clock on the lock screen and in the Dynamic Island.
2. Local notifications are not used for cues: the system holds 64 pending, a 30 round EMOM needs
   about 120 sounds, MP3 is not accepted, and the ring switch and Focus silence them.
3. Each mechanism has limits. The audio hold cannot survive a phone call; cues stay silent until
   she opens the app. The Live Activity counts the current phase by itself; round and phase
   changes need the app alive.
4. The Live Activity bridge is a small method channel in the Runner, not the `live_activities`
   plugin (it wants an App Group, the push capability and a fixed struct name).
5. Android uses a small native foreground service in `android/app` with an ongoing chronometer
   notification and a time-limited partial wake lock. No plugin (`flutter_foreground_task` cannot
   show a chronometer and brings its own isolate).
6. A late tick (more than 1.5 s since the last one) updates everything and sounds nothing, except
   the end of the workout. Never a burst of stale beeps.
7. Voice clips fall back one by one: "Round N" to "Next round", "Well done" to "Good job", "One
   minute" to silence.
8. Phone and watch stay unlinked. Nothing in this release makes them talk.
9. English only. Strings stay inline in Dart and Swift; the phone's Android module gets its first
   `strings.xml`.

## Hard rules

- Never remove or alter stored data. No Flutter preference key changes; if one is added, add it to
  `test/core/persistence_golden_test.dart`.
- Work only in your worktree and branch. One commit per item, `2.8.0: P<n> <what>`.
- `fvm flutter analyze` with no new issues and `fvm flutter test` green before every commit. Never
  disable a test.
- Timer correctness is sacred: any change to `TimerSession.tick`, `TimerNotifier` or `TimerEngine`
  carries regression tests, large-delta cases included.
- Never run `build_runner`. `TimerSession` (freezed) gets no new fields. `TimerEngine` keeps a
  no-argument constructor call working (`injection.config.dart` calls `TimerEngine()`).
- The Apple Watch app and the Wear OS app keep their behaviour, except P11. Nothing under
  `android/wear` changes in Part A.
- No em dashes or en dashes used as dashes anywhere. No exclamation marks in copy.
- Do not edit `docs/SHIP_REMINDERS.md`, the version, tags, main or the store lanes. Your own
  simulators and emulators only.
- `pod install` needs `LANG=en_US.UTF-8`. The new iOS target takes no pods and is not added to the
  Podfile. Do not type project file ids by hand (see P6).

## P0. Flutter to the latest stable

Through the `mentalmetal-flutter-upgrade` flow before feature work (the app pins 3.50.1; the latest
stable on 13 Dec 2026 is 3.50.3). Fix the stale "currently Flutter 3.44.6" line in `README.md`.

## P1. Spike: prove the risky half on a real iPhone (gate for P5 and P6)

Throwaway branch. A hidden screen behind `--dart-define=SPIKE_LOCK=true`. Write
`docs/SPIKE_lock_screen.md` in the house spike format.

Half A, sound. `UIBackgroundModes` audio. A looping silent clip on an audioplayers player in a
mixable session, plus a 5 x 1:00 EMOM cue script, with three dip variants chosen on screen:

- V1: the session stays active; `duckOthers` is added before a cue and removed after it.
- V2: after a cue: stop the loop, deactivate, reactivate mixable, restart the loop.
- V3: no dip; cues mix over the music.

Half B, lock screen. The `WharfWODLive` target (P6 steps) with one hard-coded countdown.

Gareth checks, with music playing and the ring switch on silent:

1. Lock for 10 minutes: every minute's beeps and voice arrive on time, in each variant.
2. Which variants dip the music and give it back.
3. The lock screen clock counts and matches a wall clock within a second.
4. Call the phone and decline: what the cues and the clock do afterwards.
5. The Apple Watch app still installs from the same build.
6. Battery percent before and after 20 locked minutes.

Verdict order: V1, then V2, then V3. If no variant keeps the timer alive when locked, stop and
report.

# Part A: the timer survives the lock screen

## P2. Engine: time counts through sleep on Android

An Android correctness fix, and one engine for both platforms. On iPhone the result is the same as
today.

File: `lib/features/timer/infrastructure/services/timer_engine.dart`. The constructor gains
optional named parameters, each marked `@ignoreParam`: `DateTime Function()? wallClock`,
`Duration Function()? monotonic`, `bool? monotonicCountsSleep` (default: true unless Android).

- Running: `elapsed = banked + (wallClock() - anchor)`.
- Every read while running compares the two clocks since the last read (`dWall`, `dMono`):
  - `dWall < dMono - 50 ms`: the clock was set back. Move the anchor back by the difference.
  - `dWall > dMono + 50 ms` where the monotonic clock counts sleep (iPhone): the clock was set
    forward. Move the anchor forward by the difference.
  - `dWall > dMono + 50 ms` on Android: the phone slept. Accept the wall clock. This is the fix.
- `pause`: `banked = elapsed`, stop the referee, drop the anchor. `resume`: new anchor. `stop` and
  `reset`: everything to zero. `elapsed` never goes backwards.
- Known limit, in a comment: a forward clock change mid-workout on Android reads as sleep.

Both engines get this (`timer_providers.dart:37`, `todays_wod_controller.dart:137`). No change to
`TimerSession.tick`.

Tests: keep every test in `test/features/timer/infrastructure/services/timer_engine_test.dart`. Add
a fake-clock group: Android sleep (wall +300 s, referee +0) counts 300 s, and the same gap with
the iPhone flag counts 0; clock back and forward one hour on iPhone both follow the referee; pause
across a clock change; never backwards. Keep green: `timer_tick_precision_test.dart`,
`test/features/session/application/suspension_test.dart`.

## P3. A late tick stays quiet

Files: `lib/features/timer/application/blocs/timer_notifier.dart` (`_onTick`, `_handleAudioCues`),
`lib/features/session/application/todays_wod_controller.dart` (`_onTick`, `_pass`).

- A tick whose delta is over 1500 ms is late. State, round, screen and telemetry update as today.
- On a late tick nothing that fell due inside the gap sounds or buzzes: no change beep, no "Go",
  "Rest", round line or "Last round", no pips, no "Halfway", no "One minute". Latches still move,
  so nothing replays later.
- The end is the exception: a workout that ended inside the gap still gets the high beep and the
  end line.

Tests in `test/features/timer/application/blocs/timer_cues_test.dart`: the two catch-up tests
change on purpose (a catch-up across several rounds now sounds only what is due now); keep the
slept-through finish and the no-pips-on-catch-up tests; add "Halfway" not said on a late tick,
"Last round" not said late and not said twice, and a 1.4 s tick still cues. Extend
`suspension_test.dart`, `todays_wod_controller_test.dart`, `timer_session_block_test.dart`.

## P4. Live state: one snapshot, one channel (Dart only)

New files:

- `lib/features/timer/application/live_clock.dart`: the display rule lifted out of
  `timer_active_page.dart` as pure functions. The page calls them; its widget tests pin the output.
- `lib/core/infrastructure/live/live_workout.dart`: `LiveSnapshot`, `ILiveWorkout` (`begin`,
  `update`, `end({finished})`) and a channel implementation on
  `app.mentalmetal.wharfwod/live_workout`. Calls are fire and forget and swallow a missing channel
  (the pattern of `test_device_detector.dart`).
- `lib/core/application/providers/live_workout_sync.dart`: a hand-written provider that listens to
  the timer state and to `todaysWodProvider`, derives the snapshot and calls the channel.
  `TimerNotifier` is not touched.

`LiveSnapshot`: title (mode word), label, detail, tint, countsDown, phaseStart and phaseEnd (epoch
ms), workoutEnd, pausedClock, hold (false when the voice is Silent), holdSeconds.

Rules: the lock screen mirrors the big clock on the live page (same number, direction, colour);
`update` only when label, detail, tint, paused, direction or hold change, or the phase end moves by
more than a second; `end` when the workout completes or is stopped; Today's WOD is one run from
first block to last.

Tests: new `test/core/application/live_workout_sync_test.dart` on the existing harnesses with a
recording fake: an EMOM sends one update per round, not per tick; pause and resume; a hand-over
from a Rest block into a timer block; Silent sets `hold` false; Stop sends `end(finished: false)`.

## P5. iPhone: cues keep sounding when locked or in another app

Files: `ios/Runner/Info.plist` (`UIBackgroundModes`: `audio`), `pubspec.yaml`, new
`assets/audio/system/quiet_loop.m4a` (30 s of silence, under 100 KB),
`lib/core/infrastructure/audio/audio_service.dart`, `i_audio_service.dart`, `session_lease.dart`,
`live_workout_sync.dart`.

- `IAudioService.holdOpen()` and `letGo()`. The sync provider calls `holdOpen` at `begin` and on
  resume when `hold` is true, `letGo` on pause and at the end. No-ops on Android.
- iPhone `holdOpen`: session active with `mixWithOthers`; a third audioplayers player loops the
  quiet clip. Her music keeps playing and the app does not become Now Playing.
- Why a looping player: `audioplayers_darwin` turns the shared session off whenever none of its
  players is playing (`AudioplayersDarwinPlugin.controlAudioSession`). For the same reason
  `SessionLease` must not deactivate the session on iPhone during a hold.
- The music dip follows the spike verdict (V1, V2 or V3).
- After an interruption ends, if a workout is running: reactivate and restart the loop. Phone
  locked through a call: the app sleeps until she opens it; P3 keeps the return quiet.
- Paused: nothing is held. Silent: nothing is held.

Tests: `audio_focus_test.dart`, `session_lease_test.dart` and `audio_service_test.dart` pin
today's focus rules, and the Android expectations must not change. Add: during a hold on iPhone
the lease never turns the session off; `letGo` does; two `holdOpen` calls start one loop.

## P6. iPhone: the clock on the lock screen and in the Dynamic Island

The project today: targets Runner, RunnerTests, WODTimerWatch, WODTimerWatchTests,
WODTimerWatchUITests; iOS 15.0, watchOS 10.0, CocoaPods, Release signed by hand.

New target `WharfWODLive`, a Widget Extension, bundle id `app.mentalmetal.wharfwod.liveactivity`,
iOS 16.2, no pods, no App Group, no push.

How to add it: a one-off script, `tool/ios/add_live_activity_target.rb`, using the `xcodeproj` gem
that ships with CocoaPods, committed with its result. Fallback: Xcode's own New Target, Widget
Extension, with "Include Live Activity" on. Either way:

- Three configurations based on a new `ios/Flutter/LiveActivity.xcconfig`; version and build from
  `$(FLUTTER_BUILD_NAME)` and `$(FLUTTER_BUILD_NUMBER)`.
- Release and Profile signed by hand with a profile for the new bundle id.
- "Embed Foundation Extensions" sits above "Run Script" in Runner's build phases, beside "Embed
  Watch Content", or Xcode reports a build cycle.
- `fastlane/.env.default`: add the bundle id to `MM_EXTRA_SIGNED_BUNDLE_IDS` (it holds the watch
  app's id today).

Coordinator step before ship: register the bundle id in Apple's developer portal.

Files: `ios/Shared/WorkoutActivityAttributes.swift`, `ios/WharfWODLive/` (bundle, activity view,
`Info.plist`), `ios/Runner/LiveWorkoutChannel.swift` registered in `AppDelegate.swift`,
`NSSupportsLiveActivities` in `ios/Runner/Info.plist`.

Behaviour:

- `begin` requests the activity (START is a tap in the foreground). Everything sits behind
  `#available(iOS 16.2, *)`. If Live Activities are switched off, do nothing.
- The clock is `Text(timerInterval:countsDown:)`, so it counts with the app asleep. Paused shows
  the frozen text.
- `staleDate` is the phase end plus 2 s. When stale: the whole-workout clock if the workout has a
  fixed end, else "TAP TO OPEN".
- End: finished shows "DONE" and clears after a minute; stopped clears at once. On launch, end any
  activity left from a killed run.
- Look: label over detail on the left, clock on the right, mode colour, the app's ink behind. A
  real-device capture goes to Gareth before release.

Verify: `xcodebuild -list` shows six targets; a simulator build; the release archive holds both
`PlugIns/WharfWODLive.appex` and `Watch/WODTimerWatch.app`; the full `scripts/test_gate.sh`
including the watch tests. The Dynamic Island is checked on a simulator (Gareth's iPhone 16e has a
notch).

## P7. Android: foreground service, ongoing clock, processor hold

Files, all in `android/app`: `AndroidManifest.xml` (permissions `FOREGROUND_SERVICE`,
`FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, `WAKE_LOCK`; service `.WorkoutService`,
type media playback, not exported), `WorkoutService.kt`, `LiveWorkoutChannel.kt`, `MainActivity.kt`
(registers the channel), `res/values/strings.xml` (new), a one-colour status icon. The Wear
module's `WorkoutService.kt` and `services/AwakeHold.kt` are the model.

- `begin` with hold: start the foreground service (the app is in front at START).
- Notification: channel "Workout clock", low importance, ongoing, public on the lock screen. Title
  is the mode word; text is label and detail ("Work, round 3 of 10"); counting uses the system
  chronometer; paused shows "Paused at 3:12"; a tap opens the app.
- Processor hold: a partial wake lock with a timeout of `holdSeconds`, renewed on every `update`,
  released on pause and end.
- Notification permission (Android 13 and up): asked once at the first START, system sheet only.
  If refused, the service and cues still run; only the visible clock is lost. Never asked again.
- Swiping the app away ends the workout.
- Silent: no service and no wake lock, only a plain ongoing notification with the chronometer.

## P8. Android 16: promote the clock to a Live Update (droppable)

`POST_PROMOTED_NOTIFICATIONS`, `setRequestPromotedOngoing(true)` and `setShortCriticalText` on API
36. Check on an API 36 emulator. Drop it if it costs more than half a session.

# Part B: say the round number

How it works today: each platform builds the path `audio/<pack>/<name>.mp3` and plays it; there is
no manifest. On the phone a missing clip reports `cue_failed`; the Apple Watch and Wear OS skip it
silently. Each voice holds 14 clips today.

## P9. Clip tools and file tests (no clips needed)

- `tool/audio/level_voices.py`: add an incoming mode. It reads
  `tool/audio/incoming/<pack>/<name>.(mp3|wav|m4a)`, trims leading silence to 40 ms and the tail
  to 200 ms, levels as today, writes 44.1 kHz mono 128k MP3 into all three trees
  (`assets/audio/<pack>/`, `ios/WODTimerWatch/Resources/audio/<pack>/`,
  `android/wear/src/main/assets/audio/<pack>/`), and never rewrites the clips already there.
- New `tool/audio/check_clips.py`: per pack and clip, present or missing, length, leading silence,
  format, and whether the three trees match. Fails on a missing clip in a pack that has started, a
  `round_N` over 1.20 s, `one_minute` or `well_done` over 1.50 s, leading silence over 80 ms.
- New `test/tool/voice_files_test.dart`, in the gate: the three trees hold byte-identical voice
  files; a pack holds none of the round clips or an unbroken run from `round_2` to at least
  `round_20`.
- `tool/audio/README.md`: the drop folder, the names (`round_2.mp3` to `round_30.mp3`,
  `well_done.mp3`, `one_minute.mp3`) and the spec (dry, same voice, no silence before the first
  word, "Round N" under 1.2 s).

## P10. Phone: "Round N", "One minute", "Well done"

Files: `i_audio_service.dart`, `audio_service.dart`, `timer_notifier.dart`,
`todays_wod_controller.dart`.

- New cue methods `playRound(int n)`, `playOneMinute()`, `playWellDone()`. `AudioService` learns
  which voice files are bundled (`AssetManifest`, loaded in `preloadSounds`).
- Fallbacks per chosen pack: `round_N` to `next_round`; `well_done` to `good_job`; `one_minute` to
  nothing. Random voice picks among the packs that hold the clip.
- Round change (`timer_notifier.dart`, the block that says "Last round" or "Next round"): the last
  round still says "Last round"; any other change says "Round N" for N from 2 to 30. AMRAP's
  tapped tally stays silent, as today.
- "Well done" replaces "Good job" at the end of a workout and a session. "Complete" on a time cap
  stays.
- "One minute": AMRAP and For Time longer than 120 s, when the time left crosses 60 s. It waits
  its turn like "Halfway" and is never said on a late tick.

Tests: the harness records the three new cues; `timer_cues_test.dart`,
`timer_session_block_test.dart`, `todays_wod_controller_test.dart` and `session_voice_test.dart`
update the lines that expect 'next round' or 'good job'; `audio_service_test.dart` adds each
fallback, round 31 says "Next round", Random prefers a pack that has the clip, and nothing bundled
means today's files exactly.

## P11. Apple Watch and Wear OS: the same three cues (watch behaviour changes here, by decision)

- Apple Watch: `ios/WODTimerWatch/Services/WatchAudioService.swift` (three methods, an explicit
  bundle check for the fallback), `Application/TimerViewModel.swift` (round line, end line, "One
  minute"). The audio folder is a folder reference, so new clips need no project edit. Tests:
  `WatchCueTests.swift`, `TimerSessionTests.swift`.
- Wear OS: `services/Cues.kt`, `WearAudioService.kt`, `CueFiles.kt`,
  `application/TimerViewModel.kt`. Do not load the round clips at launch (93 decoded clips is
  about 8 MB on a watch): load what this workout needs at START and unload at the end. Tests:
  `TimerViewModelTest.kt`, `ServicesTest.kt`.

## P12. Clips drop (only when files exist; no code change)

Put raw files in `tool/audio/incoming/<pack>/`, run the incoming mode, run `check_clips.py`,
commit raw and levelled files together. A release needs zero clips (nothing audible changes). The
first audible step is one voice, `round_2` to `round_20` plus `well_done` (20 clips). The full set
is 93 clips, about 1.5 MB per bundle (iPhone download about 3.0 MB more, counting the embedded
watch app). When clips ship, the coordinator removes them from `docs/SHIP_REMINDERS.md`.

## P13. Proof on the real app

Simulator and emulator (own devices): on an iPhone 17 Pro simulator start an EMOM and lock: the
Live Activity shows, counts, changes label each round, shows PAUSED, ends. On Android, on the store
bundle: start a 2 minute EMOM, press power, and check with `adb shell dumpsys` that the foreground
service, the wake lock and the ongoing chronometer are there, that a cue is logged each round with
the screen off, and that all three are gone after the end; refuse the notification permission on a
fresh install and the cues still play.

Cannot be shown on a simulator or emulator: real background survival and the music dip on iPhone;
calls, the ring switch, headphones, battery; Android deep sleep (an emulator never sleeps, so P2's
sleep path rests on unit tests) and phone makers' battery killers.

Gareth's "lock screen WOD test" on the release candidate, music playing, ring switch on silent:

1. EMOM 5 x 1:00, voice Major, START, lock after "Go". Each minute: three low beeps, the high
   beep, the round line; "Last round" at 5.
2. The lock screen shows the label, the round and a clock within a second of a wall clock.
3. Unlock, open Messages for two rounds: cues continue. Back in the app the clock agrees.
4. Pause, lock: PAUSED and a frozen clock, no sound. Resume.
5. The end: high beep, end line, DONE on the lock screen, gone within a minute.
6. AMRAP 20:00 locked in a pocket: halfway, one minute, ten seconds, the end. Battery before and
   after.
7. Take a call mid-workout: note what returns and when.
8. Today's WOD with a Rest block then a timer block, locked throughout: the hand-overs happen.
9. Swipe the app away mid-workout: the lock screen clock clears.
10. The Apple Watch app still opens and runs a timer.

## P14. Regression

Full `scripts/test_gate.sh` (the Xcode project changed, so the watch tests must run). Add rows to
`docs/TEST_COVERAGE.md` for every new rule.

## P15. Finish

`README.md`: correct the "Suspension-proof timing" line to say what is now true. Write the store
notes below into `docs/STORE_NOTES_2.8.0.md`. Push the branch. Do not merge, tag or ship.

## New strings (English only)

- Android channel: "Workout clock". Description: "The running clock while a workout is on."
- Notification text: "Work, round 3 of 10", "Rest", "Get ready", "Paused at 3:12", "Tap to open".
- Lock screen labels, the words the live screen already uses: GET READY, WORK, REST, SET, PAUSED,
  LAST ROUND, ROUND 3 OF 10, SET 2 OF 5. New: DONE, TAP TO OPEN.
- Voice: "Round 2" to "Round 30", "One minute", "Well done".

## Store review notes

App Review (iPhone): "Wharf WOD is a workout interval timer. New in this version, the timer keeps
giving its audible cues (countdown beeps and short spoken lines such as Round 3 and Rest) while the
phone is locked or another app is in front, for as long as a workout is running. That is why the
app now declares the Audio background mode. Audio stops when the workout ends or is stopped, and
nothing runs in the background when no workout is running or when the voice is set to Silent. The
lock screen shows the running clock as a Live Activity, started when the athlete presses START. To
see it: choose EMOM, 3 rounds of 1 minute, press START, lock the phone. No account is needed."

Play Console, foreground service declaration (media playback): "Plays the workout timer's audible
cues (countdown beeps and short spoken lines) while the screen is off or another app is in front,
and shows the running clock as an ongoing notification. It starts only when the athlete presses
START and stops when the workout ends or is stopped." It also needs a short video of exactly that,
which is a coordinator step.

## Release notes draft

"Lock your phone or switch apps in the middle of a workout and Wharf WOD keeps going. The beeps and
the voice carry on, and the clock shows on your lock screen. On Android it sits in your
notifications. The voice now tells you which round you are on, calls one minute to go in an AMRAP
or For Time, and signs off with Well done." (Last sentence only if clips ship.)

## Size, order, what can drop

About 10 to 11 builder sessions: P0 1; P1 1, then Gareth's test; P2 and P3 1; P4 1; P5 1; P6 2;
P7 1 to 1.5; P8 0.5; P9 0.5; P10 1; P11 1; P12 0.5; P13 to P15 1. Part B (P9 to P11) does not
depend on Part A and can run while the spike waits.

Droppable: P8; "One minute"; P12 (clips can follow in any build); P6 can move to the next release
(sound first). P2 and P3 alone would be an Android-only fix.

## Not verified

Nothing was built or run. Open until the spike: whether a mixable silent loop keeps the app running
while locked on iOS 27, and whether the dip can be switched per cue. Also open: an extension at iOS
16.2 under an app at 15.0 with Flutter 3.50; whether the `xcodeproj` gem creates all three
configurations; what iOS does to the timer after a call with the phone locked; Android deep sleep
(no phone exists to test it); whether Play accepts media playback for a timer; the ElevenLabs
voice ids and settings.
