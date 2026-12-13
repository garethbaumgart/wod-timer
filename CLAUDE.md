# Wharf WOD

Free Flutter gym timer (AMRAP, For Time, EMOM, Tabata, Today's WOD) with voice cues, plus the Apple Watch app (`ios/WODTimerWatch`) and Wear OS app (`android/wear`). Part of the Mentalmetal portfolio.

## Rules
- Use `fvm flutter` and `fvm dart`. Flutter bumps go through the mentalmetal-flutter-upgrade skill.
- Never run build_runner: the generated files are copied in and gitignored.
- Branch per change; merge to main with `--no-ff`, push, delete the branch.
- A change to `TimerSession.tick` or `TimerNotifier` adds a regression test, including a large catch-up delta.
- Today's WOD changes must leave a single timer started on its own behaving exactly as before.
- No presets or workout history without Gareth's decision.
- Phone releases leave the Apple Watch and Wear OS apps untouched.
- No new voice clips or cue lines without Gareth. Telemetry carries no personal data.
- Not automated on purpose: watch SwiftUI layouts (check the `--capture` scenes on all four sizes), thin SDK wrappers, pixel goldens.

## Gate and state
- Gate: `scripts/test_gate.sh --quick`; the ship skill runs `--full <platform>` before every upload.
- Open work, printed at every ship: `docs/SHIP_REMINDERS.md`.
- Store state of record: `mentalmetal-app-bootstrap/state/apps/wharfwod.yaml` in the portfolio repo.
