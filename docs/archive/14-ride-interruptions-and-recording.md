# 14 · Rides that survive interruptions, recording from the first crank turn

Owner-requested plan (2026-12-04), from the owner's six notes after the two workouts of
4 Dec (Suito + Assioma) and from the review of those recordings:

- 15:20 ride: the rider stopped at about 22:01 and auto-pause started at 1325 s. Almost exactly
  300 s later (1625 s) a device disconnected ("The specified device has disconnected from us.")
  and the app ended and saved the ride as interrupted. Most likely the Assioma pedals went to
  sleep; the log does not say which device it was.
- 15:48 ride: saved normally. Auto-pause came 3.2–3.4 s after the first zero reading, which is
  4–5 s after the last pedal stroke.

Mac at 1470×923 is the reference window; iPhone keeps working. No change to ramp scoring, the
ramp protocol or the 72 % estimate. **The FTP test's behaviour on a lost device or stale data
stays exactly as it is** (the test ends; see "Still open").

Steps 1 and 2 belong together (step 2 uses step 1's reconnect state). Steps 3, 4, 5 and 6 are
independent of each other and of steps 1–2. Each step can be its own commit when the owner asks.

## Steps

1. **Reconnect a lost device.** Today `didDisconnectPeripheral`
   (`Sources/FTPunkDevices/BluetoothDevices.swift:285`) clears the trainer or pedals and reports
   a failure; nothing tries again.
   - When a device the rider connected (trainer or power meter) disconnects without the rider
     asking (`disconnect(_:)` is the rider asking), keep its peripheral and call
     `central.connect` on it again at once. A CoreBluetooth connect request does not time out, so
     it completes when the device wakes or comes back in range. On reconnect, run the existing
     connect path (services, characteristics, notifications, FTMS control request) unchanged.
   - Give each role a visible state: connected, reconnecting (with the device name) or
     disconnected. Devices pill and Devices sheet show "Reconnecting Assioma…". The rider can
     stop the attempt by disconnecting the device in the Devices sheet.
   - Bluetooth switched off (`centralManagerDidUpdateState`): keep the roles as reconnecting
     and connect again when the state returns to powered on.
   - Report the drop through a new callback that carries the role and the device name (for
     example `onDeviceLost(role, name, reason)`) and a second one when it is back
     (`onDeviceRestored(role)`). `onDeviceFailure` stays for real failures (control taken by
     another app, command time-outs).
   - Log every drop and every reconnect as a ride event with the device's name and role
     ("Assioma DUO lost: The specified device has disconnected from us." / "Assioma DUO
     reconnected after 42 s"), so a recording always says which device it was.
   - Tests: the state rules (which disconnects reconnect, which do not) live in a small pure type
     in `Sources/FTPunkDevices` with Swift Testing tests; the event text is built by a pure
     function with tests. CoreBluetooth itself is not unit tested; record that as unverified.

2. **An interrupted workout waits for the rider.** For workouts and free rides (sessions with
   a `training` plan), nothing ends a ride by itself any more. Each of these becomes a pause
   with a reason, recorded as an event:
   - an essential device drops (`AppModel.swift:205`, today `interrupt(reason)`), whether the
     ride is riding or already paused — a drop while paused only adds the event and the
     reconnect banner;
   - power from the selected source goes stale for 2 s (`RampEngine.tick`, today
     "Power from the selected source is no longer fresh.");
   - a scheduling gap over 3 s, for example the Mac sleeping (`RampEngine.tick`, today
     "Workout scheduling was interrupted.");
   - a trainer target confirmation delayed over 2 s (`AppModel.swift:444`) and a trainer
     command or release error during a ride (`AppModel.swift:460`, `476`, `499`, `585`, `623`),
     and "Fresh movement was lost while resuming" (`AppModel.swift:616`), which simply stays
     paused.

   How the pause works:
   - Use the existing pause: the training clock stops, the trainer is released (if it is still
     connected), the matcher restarts its settle on resume. Add a pause reason to the engine
     (`manual`, `automatic`, `deviceLost`, `staleData`, `schedulingGap`, `trainerError`) so the
     panel and the log can say why.
   - The paused panel on the dashboard shows the reason in plain words ("Assioma DUO lost —
     reconnecting…", "Mac was asleep", "No power from Assioma DUO") and two actions:
     **Resume** (enabled when every essential device is connected and fresh power and cadence
     arrive, the existing `canResume`) and **Save and end** (today's Stop). A ride never ends
     unless the rider chooses Save and end; there is no time-out.
   - Resuming after a device came back works like auto-resume: if auto-pause is on, 2 s of
     pedalling with fresh data resumes the ride; otherwise the rider presses Resume. A pause
     the rider made by hand is still never resumed automatically.
   - When the pedals are the power source and they drop, the ride pauses and waits for them.
     It does not switch to trainer power, so the recorded power stays from one source.
   - The checkpoint is saved at every such pause, so quitting the app while paused keeps the
     ride as it is today (unchanged recovery behaviour).
   - **The FTP test is unchanged.** `RampEngine` keeps interrupting a session without a
     `training` plan exactly as today (stale power, gap, stale cadence in the ramp), and the
     device-drop path still calls `interrupt` for it. Step 1's reconnect still runs during and
     after a test, so the devices come back for the next ride.
   - Tests (engine, Swift Testing): for a workout, stale power, a 3 s+ gap and a device-lost call
     each pause with the right reason and leave `outcome` unset; the training clock does not
     advance while paused; resume continues the plan at the same step and second. For a ramp
     test, the same inputs still interrupt with today's reasons and `result == nil`
     (existing ramp tests pass unchanged). App-level: a pure decision function
     ("what does a device drop do for this session and phase") tested for workout riding,
     workout paused, free ride, ramp warm-up and ramp.

3. **Record from the first crank turn.** The workout clock already starts at the first turn
   (cadence ≥ 20 rpm, or power > 0 without a cadence source; `RampEngine.swift:84`), but
   recording, ride time and the FIT start time begin when Start is pressed, and
   `receive` (`RampEngine.swift:57`) stores samples during `.waiting`.
   - When the engine leaves `.waiting` (to `.riding`, `.warmup` or `.ramp`), drop the samples
     recorded while waiting and rebase the session so time 0 is that moment: `startedAt` moves
     forward by the waiting time, every later sample and event time is relative to it, and
     the FIT/TCX start time and the summary's duration follow from that. Keep one event at
     time 0 ("Started at first crank turn after 12 s waiting") so the delay is still known.
   - The waiting screen keeps showing live power and cadence; they are just not saved.
   - A ride that is ended while still waiting saves nothing (today it saves an empty ride; check
     and keep whatever the summary needs to say "Nothing recorded").
   - The ramp result must be identical: a test replays the existing ramp fixtures with 0 s and
     with 30 s of waiting before the first turn and asserts the same FTP, ramp duration,
     best minute and outcome. `contracts/fixtures/` gets no diff; if a fixture would change,
     stop and ask.

4. **Ask about power matching once.** Today the dialog ("Use power matching?",
   `App/Features/Shell/ContentView.swift:28`) appears every time the pedals' power
   characteristic starts notifying (`BluetoothDevices.swift:333`), which includes every
   reconnect, and `externalMeterReady` (`AppModel.swift:216`) also switches the power source to
   the meter. `powerSource` is not stored, so it is `.trainer` after every launch.
   - Store the rider's `PowerMode` (`App/PowerMode.swift`) in UserDefaults whenever it is chosen,
     in the dialog or in the Devices sheet (`App/Features/Home/DevicesSheet.swift:17`).
   - Ask only while no mode has ever been stored. Migration: if the `powerMatchingEnabled` key
     already exists, the rider has chosen before; store the matching mode and do not ask.
   - Once a mode is stored, a meter becoming ready applies it silently: `.trainer` keeps trainer
     power, the two meter modes select the meter. A reconnect never asks and never changes the
     source; during a ride the source never changes (as today).
   - Tests: a pure function "what to do when a meter becomes ready" (ask / apply mode / nothing
     while busy), with the migration case.

5. **The current-interval outline fits its bar.** In
   `App/DesignSystem/WorkoutProfileChart.swift` the dashboard fill is clipped to a rounded rect
   that is `gap` (4·h/52) narrower than its slot with corner radius 8·h/52, but the plan 13
   outline strokes the unclipped square path to `x1 − 0.5` with a 2 pt line. It sticks out about
   3.5 pt into the gap, has square corners on a rounded bar, and half of its bottom line is cut
   off at the canvas edge.
   - Build the outline from the same rounded rect as the fill, inset by half the line width on
     every side (so the bottom line is fully inside the canvas), with the corner radius reduced
     by the same amount.
   - The outline uses the bar index as the step index. A ramp step drawn as several bars must
     outline all of its bars as one shape (or each bar of the current step), never a bar that
     belongs to another step. Map bars to steps explicitly.
   - Put the geometry (fill rect and outline rect for a step, including ramps) in a pure function
     with tests: the outline lies inside the fill's slot, inside the canvas, and covers exactly
     the bars of the current step.

6. **Auto-pause sooner.** `AutoPause.stopSeconds` is 3 s after the first zero of power
   (`Sources/FTPunkDomain/RideSummary.swift:228`), and the pedals report zero about 1 s after
   the last stroke, so it pauses 4–5 s after the rider stops.
   - Pause after **2 s** of either power below 1 W or cadence 0 rpm from the selected source
     (whichever comes first; nil readings still never pause). Resume stays 2 s of pedalling.
   - Tests: the existing `AutoPause` tests updated to 2 s, plus cadence-only stop, and a short
     soft-pedalling dip of 1.5 s at 0 W that must not pause.

## Still open (ask the owner if it matters while building)

- Should a device drop during the FTP test's **warm-up** pause and wait (as in step 2) instead of
  ending the test? The ramp itself must still end, to keep the scoring valid. This plan leaves
  the whole test unchanged.
- Fade guard: the 15:48 ride still held for 54 s in total (6–7 s bursts), down from 444 s on
  15 Nov. Not in this plan; worth a look if it bothers the owner on the bike.

## Not in this plan

The web app (it keeps today's interruption, recording and prompt rules), any change to the FTP
test's protocol or scoring, a ride time-out while paused, switching power sources mid-ride.

## Done

`swift test` passes and both CI builds pass (commands in `AGENTS.md`); the Xcode project is
regenerated if files were added; `git diff` shows no change to `contracts/fixtures/`. Report
anything unverified — at least the real Bluetooth reconnect, which needs the owner's trainer
and pedals (add it to `docs/DEVICE_CHECKS.md`: switch the pedals off mid-workout, wait, switch
them on; turn Bluetooth off and on; let the Mac sleep for a minute while paused). Move this
file to `docs/archive/` and update the roadmap. Then ask the owner before any visual review;
for it, capture `dash-workout` with the current-step outline and a paused dashboard with a
"reconnecting" reason at 1470×923.

## Implementation and verification (2026-12-04)

All six steps are implemented; the FTP test's scoring, protocol and 72 % factor are untouched.

1. **Reconnect.** `Sources/FTPunkDevices/DeviceLinks.swift` (pure state rules and event text, `DeviceLinksTests`), `BluetoothDevices.swift` (`links`, `onDeviceLost(role, name, reason)`, `onDeviceRestored(role, name, secondsAway)`, retry after a failed attempt, reconnect on powered on). Devices pill (`DeviceSummary.reconnectingText`), Devices sheet and Settings rows say "Reconnecting NAME…"; the sheet offers "Stop reconnecting".
2. **Interrupted workouts wait.** `Sources/FTPunkDomain/RideInterruption.swift` (`PauseReason`, `InterruptionPolicy.action`, panel text), `RampEngine.pause(at:reason:detail:)`, `AppModel.handleInterruption`. The dashboard strip shows the reason; the header offers Resume and "Save and end". Rider-initiated pauses and the FTP test are unchanged. Tests: `RideInterruptionTests`, updated `TrainingTests` and `TrainingPauseTests`.
3. **Record from the first crank turn.** The engine keeps waiting readings out of the recording (`liveSession` still shows them), rebases time 0 and `startedAt` at the turn and adds the time-0 event. A ride ended while waiting is deleted and `ResultView` shows "Nothing recorded". `RecordFromFirstTurnTests` replays a ramp with 0 s and 30 s of waiting: same FTP, best minute, ramp duration, outcome and samples.
4. **Power matching asked once.** `Sources/FTPunkDomain/PowerMode.swift` (moved from `App/`; `PowerModeMemory`, `MeterReadyAction`), stored in UserDefaults and migrated from `powerMatchingEnabled`. Tests in `PowerSourceTests`.
5. **Outline fits its bar.** `WorkoutProfileGeometry.swift` and `WorkoutProfileGeometryTests`.
6. **Auto-pause after 2 s.** `AutoPause` in `RideSummary.swift`; tests updated and extended.

Deviations and notes:
- `onDeviceRestored` also carries the name and the seconds away (the plan listed only the role); the event text omits the role, as in the plan's examples.
- The connect button no longer pre-selects the meter as power source (step 4 decides it).
- A rider's own disconnect of an essential device mid-workout now pauses instead of ending the ride.
- Rebasing drops events before the first turn and keeps only samples from the turn on. The preview fixture's engine date moved 60 s earlier so seeded recordings keep their dates.
- Three non-ramp tests were adjusted: a boundary test and a pause-before-pedalling test (times relative to the rebase) and the loss/clock-jump test (now expects a pause).

Verified: `swift test` 399 tests pass; iOS and Mac CI builds pass; `git diff contracts/fixtures/` is empty.
Unverified: real Bluetooth reconnects, Bluetooth off/on and Mac sleep (checks added to `docs/DEVICE_CHECKS.md`), and the visual review (`dash-workout` with the outline, a paused dashboard with a reconnecting reason at 1470×923), which needs the owner's permission.
