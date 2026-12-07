# FTPunk roadmap

The single source of truth for what FTPunk is, where it stands and what comes next.
Updated 2026-11-16. If this file and an archived plan disagree, this file wins.

## What FTPunk is

A native iPhone and Mac app for **FTP ramp tests** on a smart trainer (Elite Suito-T, ERG),
with an optional external power meter (Favero Assioma) and heart-rate strap. Around the test:
structured workouts, free ERG / resistance rides, history and progress, optional Intervals.icu
upload and calendar download. Chaindance is parked outside the native build in `Parked/Chaindance/`.

Fixed principles:

- **The FTP test is the core feature.** Everything else connects to it and must not weaken it.
  The estimate stays **72 % of the best minute**. Never change it to 75 %.
- Offline first. Data is local per device. Transfer is a manual portable backup
  (`contracts/`). Nothing goes to a server unless the rider confirms it.
- The trainer is only ever controlled by the ride engine. Visuals, imports and integrations
  never send trainer commands.

## Where it stands (2026-12-07)

Built and covered by tests (399 active Swift tests, 314 web tests, iOS + Mac builds pass):

- **Plan 14 on the web (2026-12-07):** a workout or free ride in `ftpunk_web/` no longer ends by itself. A dropped device, 2 s of stale power, a tick gap over 3 s (the clock stops where the gap began) and trainer command errors pause it with a reason (`rules/ride-interruption.mjs`, ported from native). After a tick gap over 1 s, one tick skips the stale-power check so queued readings can catch up. An interruption pause resumes after 2 s of pedalling once every essential device is connected again. The paused banner names the reason, and Stop reads "Save and end" while paused. Every Bluetooth role is retried after an unexpected drop (`gatt.connect()` every 3 s); the home pill, the device sheet and Settings say "Reconnecting NAME…", and the sheet has "Stop reconnecting". Drops and reconnects are ride events with the device name. The FTP test interrupts exactly as before. Web deviations: the schedulingGap text is "The tab was suspended or the computer slept"; a trainer whose control was lost but is still connected asks for control again on resume (`regainControl`). A failed pause release (trainer still connected) leaves the ride paused with the trainer unreleased; only "Save and end" helps then. Not ported: recording from the first crank turn, the power-matching question asked once, and the step outline. Verified: 314 web tests, `swift test` (403 tests passed, no native change). Unverified: real Web Bluetooth reconnects in Chrome (out of range, Bluetooth off and on), a sleeping computer or suspended tab, the control-takeover recovery on a real trainer, and the paused banner and "Reconnecting…" sheet on screen (no visual review). Not committed.

- **Plan 14 (2026-12-04, native):** implemented and archived. A lost trainer or power meter is reconnected at once (CoreBluetooth never times the request out) and again when Bluetooth returns; the Devices pill and sheet say "Reconnecting NAME…" and the rider can stop it there. Every drop and reconnect is a ride event with the device name. A workout or free ride never ends by itself: a dropped device, 2 s of stale power, a scheduling gap over 3 s, a late trainer target confirmation and trainer command errors become a pause with a reason (manual, automatic, deviceLost, staleData, schedulingGap, trainerError) shown on the dashboard with Resume and "Save and end"; the FTP test interrupts exactly as before. Recording starts at the first crank turn: waiting readings are shown but dropped, time 0 and `startedAt` move to the turn, one time-0 event says how long the rider waited, and a ride ended while waiting saves nothing ("Nothing recorded"). A replay of the ramp with 0 s and 30 s of waiting gives the same FTP, ramp duration, best minute, outcome and samples. The power-matching question is asked once (`PowerMode` stored, migrated from `powerMatchingEnabled`), the current-interval outline follows its bar's rounded rectangle, and auto-pause comes after 2 s of power below 1 W or cadence 0. Verified: 399 Swift tests, both CI builds, no change to `contracts/fixtures/`. Unverified: real Bluetooth reconnects (checks added to `DEVICE_CHECKS.md`) and the visual review (`dash-workout` outline, a paused dashboard with a reconnecting reason at 1470×923); the owner is asked before it. No app launch.

- **Plan 13 (2026-11-16, native):** implemented and archived. Mac hover/pressed styling, visible Home/Esc navigation from pre-flight, padded Progress activity cards and badge fixtures, calendar history for the last seven days with ridden marks, shared interval chart/table in wide pre-flight, current-step profile outline and step count. Chaindance drawing code, motion and visual-only tests are parked in `Parked/Chaindance/`; native visual controls/scenarios are removed, stored preferences remain untouched, and coaching/standing rules and dashboard styles stay built. Every ride uses its existing no-visual layout. Training power matching uses separate constants; the FTP test keeps the default ramp matcher. Final training values: 2 s smoothing, max(3 %, 8 W) fade shortfall for 3 s, settling 4 s up / 12 s down, 30 s gain-learning window and 2 W command threshold. The 58-minute synthetic ride passes all targets: work 220.324/220.854/220.621 W, recovery 121.202/119.623/120.493 W, first 15 s 217.220/223.160/220.691 W, 6 s fade hold and 16 warm-up changes; a genuine fade is held after 7 s without rising load. Pure training log rules add step summaries and throttled hold start/end events. Verified: 369 Swift tests and both CI builds pass; project regenerated; protected ramp matcher tests unchanged; no fixture or web diff. Rebuilt the stopped `dist/FTPunk.app` and verified its signature/fonts, without launching it. No app/simulator/browser launch or screenshot. Hover states, all on-screen appearance, native interaction/VoiceOver and real trainer behaviour remain unverified. No owner CSV supplied for replay. Work remains uncommitted on `main` as requested.

- **Plan 12 (2026-11-15, native):** implemented shared typography, light/dark surfaces, pill actions, fields and setting rows; Mac sidebar with devices/rider controls; wide Home with Next up, featured library and Mine; inline device scanning; larger workout detail; shared result/history summary, current-FTP delta, combined chart and per-step averages; merged manual/synced/ramp FTP trend, hidden debug activities, and Settings section/detail panes. The owner confirmed the fixed hover line and reported normal-window/light-theme issues and a long-ride freeze. Corrections 21–27 respect the title-bar safe area, pair segment/switch colours, style Refresh, fill/style the Progress empty card, keep the six featured cards in three columns, cache summary chart geometry, remove the hover readout's ScrollView/intrinsic sizing, and accumulate live workout HR/read recent power without full-history scans on redraw. Live summary totals are memoized by recording revision. `app-summary-long` adds a 3,240-second ride with 9,647 samples and 3,214 HR points; Debug geometry construction measured about 9 ms, with cache reuse across 1,000 unchanged updates. Verified: 392 Swift tests, both CI builds and `git diff --check`. Rebuilt `dist/FTPunk.app` while stopped; signature and font resources verified, with no agent launch or visual review. Preview scenarios: `app-home`, `app-summary`, `app-summary-long`, `app-progress`, `app-settings` at 1470×923. Owner visual recheck of these corrections and real pointer/layout performance, native dialogs/VoiceOver execution and hardware scan behaviour remain unverified. Plan stays in `next/` for review; the owner authorized committing and pushing the implementation on 2026-11-15. Plan 11 was committed and pushed as `b618ac8` before starting this work.

- **Plan 11 (2026-11-14, native):** shared dashboard implemented. The owner reviewed the first 14 Nov `dist` build at 1470×923: structure, content and states were right; 26 fidelity differences were reported. Corrections now cover intrinsic font sizing (the 0.8-em box had compressed Tektur's 1.3-em line height), title-bar space, tile sizing, menu/header styling, profile/chart rendering, elapsed lime ramp segments, warning colours/units, fixture readings and Settings controls/descriptions. The last-10-second Next tile keeps cyan tint and cyan digits (owner confirmed). Settings' section list/detail shell stays in plan 12. Verified: 382 Swift tests, both CI builds, `git diff --check`; `dist/FTPunk.app` rebuilt while stopped with a verified bundle signature, including the darker gauge band and mockup 1b scenario. No app launch or agent visual review. The owner’s Mac recheck at 1470×923 confirmed sizes, layout, ramp segments and Settings rows. The last two corrections darken the gauge amber band on warning tiles and add `dash-workout-recovery-next` for mockup 1b; those two items await the owner’s final check. The optional Chaindance layout pill/description is deferred to plan 12. Sound delivery, physical shortcuts and from-bike readability remain unverified. Free-ride mode switching uses acknowledged release/restart and timestamped engine events; ramp rules/scoring remain unchanged. Owner authorized committing/pushing and starting plan 12; plan 11 is archived, with those two visual checks still explicitly unverified.

- **Plan 10, step 4 (2026-11-13, native):** plan 10 reviewed: implemented with no functional deviations. Verified on a fresh FTPunkMac Debug build in `--debug-preview`: 370 Swift tests and both CI builds pass; library and Today cards open on an accessibility press; Settings… / Go / Ride menu actions work for workouts and FTP ramps, including while minimised; no File menu or tab bar. `testLibraryCardAccessibilityElementOpensDetails` passed on the iPhone 18 Pro simulator. At the plan 10 review, More readings was FTP-only (owner approved); plan 11 now adds the workout/free-ride metrics toggle. Pause/Resume displays Space; ⌘⇧P remains available through the cockpit and hidden button (owner approved keeping Space displayed). Still unverified: physical shortcut key presses, Chaindance off by default on a truly fresh settings state (visual), and the live Intervals.icu sync message. Plan 10 is archived; plan 11 review corrections passed automated checks and await the owner’s recheck (2026-11-14).
- **Plan 10, step 3 (2026-11-13, native):** calendar downloads admit Ride/VirtualRide events with original % FTP power targets, including nested ramps and mixed targets (owner confirmed that % qualifies). Other events are silent; only qualifying decode failures are named. Both Home sync-message locations use the qualified-count summary. At the next successful download the current rider/account calendar cache is replaced, including older entries whose original units were lost (owner approved); files, other accounts and riders are preserved. Checked: 370 Swift tests, including isolated download/cache tests, and both CI builds. The live Intervals.icu sync message remains unverified.
- **Plan 10, step 2 (2026-11-13, native):** Chaindance defaults to off when no preference exists; explicit on/off, Strip and Large choices are preserved. Settings and README explain the default. Checked: 365 Swift tests and both CI builds. Visual previews deliberately retain their explicit on setting; the default on a truly fresh settings state remains visually unverified.
- **Plan 10, step 1 (2026-11-13, native):** workout cards, Devices, actionable pre-flight rows and About preserve the native accessibility button action. Today cards already do. Added a library-card accessibility XCUITest. Checked: 365 Swift tests and both CI builds. Library and Today cards passed accessibility press checks in the Mac review; `testLibraryCardAccessibilityElementOpensDetails` passed on the iPhone 18 Pro simulator (2026-11-13).

- **Trainer line and upload again (2026-11-12, native + web):** the ride overview's power chart draws the trainer's reported power as an amber line (with legend) while a meter is the source, and a saved ride's Intervals.icu section has "Upload again…", which drops the old upload record and reopens the consent sheet with a freshly built file. Unverified: not looked at on screen; Intervals.icu may treat a re-upload as a duplicate (same `external_id`), so the old activity may need deleting there first; the re-upload path has no automated test.
- **Web ride port (2026-11-11):** the web app now matches the three native commits: FIT holds cadence/power for 3 s (same numbers as native tests), Skip step (engine, controller, exact event text, summary target honours skips; Cmd/Ctrl+Right), the Chaindance-style dashboard for workout, free and resistance rides (the FTP cockpit is unchanged), and on the ride overview trainer power, hover readings on every chart, HRV (RMSSD, beat-artifact share) and a DFA α1 chart. Unverified: no visual check of the dashboard CSS or hover, no real strap/trainer/pointer on a device. The web ↑/↓ keys are new (the old cockpit had none).- **Workout dashboard rework (2026-11-11, native only):** the workout / free-ride cockpit follows the Chaindance (RG/SP) mockups without the rider scene: square boxes, much bigger numbers with the step's time left as the biggest, TARGET with its −/+ inside the box (↑/↓ keys too), ACTUAL with the trainer's watts bottom-left, a red heart-rate line over the workout profile, Skip step (not the last step; recorded as an event, so the summary's target follows), and all ride figures always shown. Bluetooth connect failures now time out and show a re-pair hint. The iOS and Mac CI builds pass (2026-11-11); the new screen has not been looked at.
- **Ride overview additions (2026-11-11, native only):** trainer average power and NP while a meter is the source; hover/tap readings on the result charts; HRV from the strap's RR intervals (RMSSD figure, DFA α1 chart in two-minute windows, artifacts filtered). The FIT export holds a missing cadence/power for up to 3 s (Intervals.icu drew the Assioma's repeated crank events as cadence spikes). Unverified: the new charts have not been looked at, and α1 on the first ride (1.2–1.6 at 84 % FTP) is higher than typical; it has not been cross-checked against another DFA tool.
- **FIT uploads and training-load fields (2026-11-09, native + web):** Intervals.icu now receives the FIT file, so simulated distance, speed, calories, work and balance reach it. Jobs queued earlier as TCX still upload as TCX (the file name and type are read from the bytes). The FIT session gains normalized power, TSS and IF, laps gain normalized power (no FTP or under 30 s leaves them invalid), paused samples no longer count towards NP (also on the ride card), and heart-strap RR intervals are recorded and written as `hrv` messages. Both encoders stay byte-identical. Not exercised: a real upload to Intervals.icu, RR from a real strap.

- Simulated gravel-bike speed and distance from power (FIT records, laps, session), work in kJ, estimated kcal, left/right balance from a meter or trainer with an end-of-ride graph, and a main/additional readings switch in the cockpit. Not yet seen in a running app or on a real meter.
- FTP test (three ramp presets, warm-up/cool-down, scoring, adopt result), workouts (classic
  library with flat warm-ups, Intervals.icu calendar, JSON and ZWO import, ZWO export, % FTP / W preview), free ERG,
  resistance, pause/resume.
- Home / pre-flight / cockpit / result / Progress / Settings layout (UX rework, 2026-11-02).
- Devices: trainer required, power meter and HRM optional; power matching estimates the trainer's error live
  (gain + offset against its reported power, warmth in kJ, fade guard); replay test for real CSVs.
- Intervals.icu: API key and OAuth (asks for `SETTINGS:READ`; confirm on the next real sign-in), one
  connection per rider, a consent sheet after every finished ride (per-rider toggle, never silent),
  confirmed FIT upload queue, calendar download, FTP and weight sync (field names verified against a
  live account), explicit User-Agent on every request.
- **Chaindance is parked** outside the native build in `Parked/Chaindance/`, with its drawing code and visual-only tests preserved. The coaching and standing rules remain built; stored visual preferences are untouched. The web app retains its visual and shared fingerprint fixture.
- Activity export: FIT (own encoder, field numbers checked against FIT profile 21.221; decoded with fitdecode/fitparse),
  TCX, CSV, JSON from the activity detail and the result screen; save panel / Files plus Share on iOS.
- **Workout builder:** the riders' own workouts as blocks or text (a documented subset of the Intervals.icu syntax), % FTP and
  watts, ramps, one level of repeats; local per rider, in backups as an optional `customWorkouts` key (the web app keeps it too).
- Portable archives v1–v3, shared with the web app.

- **Web app foundation (plan 8, 2026-11-05):** `ftpunk_web/` now has the native structure: Home, pre-flight, cockpit, result, Progress and
  Settings (sidebar or tab bar), onboarding, the 14 classic workouts with flat warm-ups, the workout detail sheet and preview texts (both equal to
  Swift-written fixtures in `contracts/fixtures/`), retest advice and start blockers ported from `Sources/FTPunkDomain`, IndexedDB version 4
  (`customWorkouts`, `credentials`, `riderSettings` for the next plans), preview scenarios (`?scenario=`) and a capture tool (built, never run). The story is
  gone from the UI; its fields are preserved in archives. New FTP tests always use 72 %. Tests run in real headless Chrome with
  `python3 ftpunk_web/tools/test.py` (no Node; CI runs it before the Pages deploy).
- **Web app parity (plans 9a–9c, 2026-11-06):** the native power matcher (3,300 per-second commands equal to native) and Chaindance (60+ frames
  pixel-identical) with the cockpit's placement menu, matching status and two-column Large view; Intervals.icu per rider with an opt-in encrypted key
  (AES-GCM, non-extractable WebCrypto key), the upload prompt, FTP/weight sync, a strict CSP; FIT export byte-identical to native plus TCX/CSV/JSON
  and Share; ZWO import/export, the workout text syntax, custom workouts and the builder, `customWorkouts` in archives. 255 web tests.
  Not exercised: a real trainer, a real key from Chrome, a FIT file in COROS, clipboard/file pickers/downloads/Share in a real browser.
- **Ride summary, auto-pause, space bar (2026-11-08, native + web):** the result and activity detail show average and normalized power, average/max heart rate and
  average cadence, and a power chart with the target line plus a heart-rate chart (target rebuilt from the session, nothing new stored). Workouts and free rides pause
  after 3 s without power and resume after 2 s of pedalling (a manual pause is never auto-resumed; a Settings switch turns it off; never in the FTP test); Space
  pauses and resumes. 8 new Swift tests, 6 new web tests. Not exercised: a real trainer, a screen (the charts and the Space key were not looked at).
- **Sprite rider + live power chart (2026-11-08, native + web):** the Chaindance scene now draws the RG SP rider (rider A's build in rider D's violet/yellow colours; `RideVisualSprite.swift`, `chaindance/rider-sprite.mjs`), opt-in per scene so the pixel fixtures keep the original rider; the sprite has one fixed pose (no posture or road tilt). Mac/iOS cockpits show the live "Power over time" chart (last 10 min, target dashed) like the web. Checked: swift test, both CI builds, web tests, rendered frames; not checked on a real ride or the sprite on a downhill.
- **Web visual review (2026-11-06, headless Chrome, all 34 scenarios at 390 and 1280 px):** layouts hold at both sizes. Fixed: the app could hang on
  "Loading…" when Chrome never answered the Web Locks request (now a 5 s timeout, and previews use their own lease; this was also the flaky test);
  the CSP blocked Chaindance's inline readout height; a global `details` rule hid the "How this is calculated" arrow; the theme switch stretched
  full width; the ride header's minimise glyph; the remember-key note's wording for other users.
  Polish done the same day: tab-style switches use the lime accent, one "Share…" button (FIT) instead of four, custom-workout cards show only Edit (the detail
  sheet has Duplicate, Export ZWO and Delete), dialogs no longer open with a focus ring on ✕, the sidebar logo is a rounded tile, chart axis text is larger on phones.

**Not verified yet:** none of the seven roadmap plans has been looked at on a screen (Chaindance Large, the builder, the
Settings changes, the export controls), and the save panel / Files behaviour of `fileExporter` is untested. A FIT file has been decoded
with fitdecode and fitparse but not uploaded to COROS; the Intervals.icu `SETTINGS:READ` scope is unconfirmed on a real
consent screen. The library-card accessibility XCUITest passed on 2026-11-13; the remaining XCUITests are unverified. Plan 10 Mac accessibility presses and menu actions passed; a full VoiceOver, Increase Contrast or physical keyboard
pass remains unverified. Nothing has run on a real trainer, iPhone or meter (see
[DEVICE_CHECKS.md](DEVICE_CHECKS.md)). The iOS Simulator screenshot matrix hasn't been run for
the latest screens. The web app (`ftpunk_web/`) has the same caveat: its new screens have been checked only by DOM and layout-bound tests in headless Chrome, never looked at.

**Repository:** the whole working tree was committed as one baseline on 2026-11-04 and is published as
`kainkordian/ftpunk` (the earlier web-only app is kept at tag `web-v1`). GitHub Pages serves `ftpunk_web/` through `.github/workflows/pages.yml`.

## Next steps

The seven plans of milestones A–C were implemented on 2026-11-04 and archived in [`archive/2026-11-04-roadmap/`](archive/2026-11-04-roadmap/). Milestone D (web parity) was done on 2026-11-05/06 and archived in [`archive/2026-11-05-web/`](archive/2026-11-05-web/). Milestone E is below; native plan 10 is reviewed; plan 11 is archived following the owner’s commit/push and plan 12 instruction; its last two visual checks remain unverified. Plan 12 is implemented; the 15 Nov review corrections await the owner’s recheck.

### Step 0: baseline commit (done 2026-11-04)

Commit the current working tree as one baseline after the owner has looked at `git status`.
Every later step then gets its own reviewable commit, and only when the owner asks.

### Milestone A: a test you can trust and take with you

| # | Plan | Size | Why now |
|---|------|------|---------|
| 1 | Intervals.icu per rider + upload prompt after every ride (done, [archived](archive/2026-11-04-roadmap/1-intervals-per-rider.md)) | M | Today one account serves all riders, and upload is a button you have to find |
| 2 | Power matching: estimate the trainer's error live, never chase a fading rider (done, [archived](archive/2026-11-04-roadmap/2-power-matching.md)) | M | The trainer's error changes with calibration, temperature and load. Today's matcher also adds load when a rider fades. |
| 3 | FIT export (COROS, Garmin, Strava) (done, [archived](archive/2026-11-04-roadmap/3-fit-export.md)) | M | Owner needs rides in COROS. There's no automatic route. |

Checkpoint A: tests + both builds, owner commit. Then the owner's calibration ride (sets the matching
constants), a ramp with matching on/off and the COROS upload, all in DEVICE_CHECKS.

### Milestone B: the ride screen

| # | Plan | Size |
|---|------|------|
| 4 | Chaindance: rename, a real large view, coaching/labels polish (done, [archived](archive/2026-11-04-roadmap/4-chaindance.md)) | M |
| 5 | Preview scenarios in the iOS Simulator (done, [archived](archive/2026-11-04-roadmap/5-simulator-scenarios.md)) | S |

Checkpoint B: **visual review on the iOS Simulator matrix and the Mac walkthrough, after
asking the owner** (AGENTS.md). This review also covers the never-run XCUITests.

### Milestone C: your own workouts

| # | Plan | Size |
|---|------|------|
| 6 | ZWO import and export (done, [archived](archive/2026-11-04-roadmap/6-zwo-workouts.md)) | M |
| 7 | Workout builder: blocks + text, % FTP and watts, ramps (done, [archived](archive/2026-11-04-roadmap/7-workout-builder.md)) | L |

Checkpoint C: tests, builds, visual review (with permission). Plan 7 changes the archive
contract, so update `contracts/README.md` and note the web-port impact.

### Milestone D: the web app catches up (local only)

Bring `ftpunk_web/` to the native app. All four plans are done (2026-11-06); 9a, 9b and 9c ran in parallel (separate
worktrees, each owns its files, merged in the order 9a, 9b, 9c). Parity is checked with golden fixtures written by
Swift tests in `contracts/fixtures/`.

| # | Plan | Size | Runs |
|---|------|------|------|
| 8 | [Web foundation](archive/2026-11-05-web/8-web-foundation.md) (done 2026-11-05): story out, native screens, library + preview, storage, scenarios | L | first, alone |
| 9a | [Ride](archive/2026-11-05-web/9a-web-ride.md) (done): live power matching, Chaindance, cockpit | M–L | parallel |
| 9b | [Intervals.icu per rider + upload prompt + sync, FIT export](archive/2026-11-05-web/9b-web-intervals-and-files.md) (done) | M | parallel |
| 9c | [My workouts](archive/2026-11-05-web/9c-web-your-workouts.md) (done): ZWO, builder, `customWorkouts` in archives | L | parallel |

Checkpoint D: `python3 ftpunk_web/tools/test.py`, native tests and builds, then a visual review of the web scenarios (headless Chrome
capture, with the owner's permission), then the owner's checks in Chrome with a real trainer and a real key.

### Milestone E: readable from the bike, one look (planned 2026-11-12)

From the owner's Mac walkthrough; the owner reviewed the mockups on 2026-11-13. Designs: `design/app-redesign/` (static HTML).
Plans 11 and 12 replace the [earlier Mac design](archive/macos-chaindance-design.md), archived when plan 11 started on 2026-11-14.

Owner clarifications (2026-11-13): cyan overrides the Next tile during the last 10 s; step heart-rate averages go below the profile; existing Chaindance Large/Strip integration is retained without art changes; rider/devices move to the Mac sidebar. The web mapping is approved, including a platform rounded-font/system fallback; web implementation follows native plans 10–12.

| # | Plan | Size |
|---|------|------|
| 10 | [Quick fixes](archive/10-quick-fixes.md) (implemented and reviewed 2026-11-13; no functional deviations): workout cards for VoiceOver, Chaindance off by default, sync summary, menu bar | S |
| 11 | [Ride dashboard readable from 2 m](archive/11-ride-dashboard.md) (implemented 2026-11-14; final two visual checks unverified): one layout for workout, FTP test and free ride, 3 s power, no scrolling | L |
| 12 | [The app around the ride](next/12-app-around-the-ride.md) (implemented 2026-11-14; owner review pending): tokens, shell, Home, summary, Progress, Settings | L |
| 13 | [Walkthrough fixes, Chaindance parked, steadier power matching](archive/13-walkthrough-fixes-and-matching.md) (implemented 2026-11-16; visual review unverified): back from pre-flight, Progress rows, last 7 days in the calendar card, hover states, intervals in pre-flight, current step and step count on the dashboard, Chaindance out of the build, workout power matching (the FTP test's matcher is unchanged) | M–L |
| 14 | [Rides that survive interruptions, recording from the first crank turn](archive/14-ride-interruptions-and-recording.md) (implemented 2026-12-04; real Bluetooth reconnects and visual review unverified; from the owner's 4 Dec workouts): reconnect lost devices, a dropped device or stale data pauses a workout instead of ending it, record from the first crank turn, ask about power matching once, current-interval outline fits its bar, auto-pause after 2 s (the FTP test is unchanged) | M |

## Parked (deliberately not now)

Each item needs a decision from the owner before a plan is written.

- Web port of the plan 11 ride dashboard (native first).
- Power matching: a cadence term (ride of 2026-12-05 read ~0.5 W/rpm high below 80 rpm at a fixed target; few low-cadence bins, recheck on more rides). Find the cause of the ~1.8 s app stalls in that ride (workouts now wait one tick instead of pausing).
- FTP test: let a device drop during the warm-up pause and wait like a workout (plan 14 leaves the test unchanged).
- Power matching: remember the last warm trainer model per trainer (contradicts the 2026-11-04 decision); give the FTP test plan 13's fade guard (plan 13 leaves the test untouched).
- Web: park Chaindance there too and port plan 13's workout matcher tuning (the web app keeps both as they are for now).
- Correct the singular calendar sync summary (“1 cycling workout”); owner deferred the wording fix and test on 2026-11-13.
- Web: Intervals.icu OAuth in the browser (needs a client secret, so a server; conflicts with local only). An own
  domain for the web app, so its storage isn't shared with the owner's other `github.io` sites.
- Web: Chaindance hashes scenery with 64-bit BigInt per pixel; measure on a slow device and switch to 32-bit arithmetic if needed (the fingerprint
  fixture guards the pixels). The backup import sheet lists cached workouts but not custom workouts that it will replace. Leaving a changed builder
  through the tab bar doesn't ask to discard (Cancel and closing the tab do).
- Send *planned* workouts or custom workouts to the Intervals.icu calendar or library.
- FIT *workout* files, cadence targets, free-ride segments in workouts.
- Release: Developer ID signing, notarization, App Store. Live OAuth approval.
- Trainer spin-down calibration from the app (FTMS Spin Down Control). Needs hardware testing.
- Builder: keep repeat-group labels ("Main set"), accept cadence targets and zones in the text editor, push custom workouts to Intervals.icu (needs a decision).
- Trainer warmth cools down when the trainer idles (today it only resets on a new Bluetooth connection).
- Account/server sync between devices (the original architecture keeps room for it).

## Decisions log

| Date | Decision |
|------|----------|
| 2026-11-02 | The story mode (Lowline/Cyclepunk) was removed from native. Its data fields are kept for archive compatibility. |
| 2026-11-02 | Locked-screen iOS riding isn't required. Physical checks are deferred. |
| 2026-11-03 | Built-in workouts use flat 50 % warm-ups, with no ramped warm-ups or cool-downs. |
| 2026-11-03 | The rider stands at 7 W/kg (1.6 × FTP without a weight), never in the FTP-test warm-up or ramp. |
| 2026-11-04 | The ride visual is named **Chaindance**. |
| 2026-11-04 | COROS: manual FIT upload. No unofficial COROS API. The Intervals upload stays TCX for now. |
| 2026-11-04 | Intervals.icu FTP/weight sync is editable locally. OAuth asks for `SETTINGS:READ`. |
| 2026-11-04 | **Scratched:** the Miyoo companion and the Mac background/browser host. No Apple Watch or Live Activity (never requested). |
| 2026-11-04 | Each rider has its own Intervals.icu connection. After every finished ride the app asks to upload (no silent uploads). |
| 2026-11-04 | Power matching: no learned profile across rides (calibration, temperature and load vary). Per ride it estimates meter vs. the trainer's *reported* power live (gain + offset), adapts faster while the trainer warms (by kJ done), and holds when the trainer can't hold its own target (fade). |
| 2026-11-04 | Builder: % FTP **and** watts, ramps allowed, local only, iPhone + Mac, block and text editors with a toggle. |
| 2026-11-05 | The web app follows the native app (milestone D). The story is scratched there too. Local only: no server or accounts. Intervals.icu answers CORS for localhost and github.io, so the browser talks to it directly. Pages serves the new web app (GitHub Actions), not `web-v1`. Web tests run in headless Chrome, no Node. The Intervals.icu key can be remembered per rider, opt-in, encrypted with a non-extractable WebCrypto key. |
| 2026-11-09 | Intervals.icu uploads are FIT instead of TCX (supersedes 2026-11-04); TCX stays an export. |
| 2026-11-15 | **Chaindance is parked** (owner): it leaves the native build with plan 13; the code is kept in the repository. Supersedes the 2026-11-13 clarification that kept the Large/Strip integration. |

## Where the docs are

| Path | What it is |
|------|------------|
| `docs/ROADMAP.md` | This file: state, order, parked items, decisions |
| `docs/next/` | Ready-to-run plans, numbered in run order. Move each to `archive/` when done. |
| `docs/DEVICE_CHECKS.md` | Everything that needs real hardware or a real account, for the owner |
| `docs/reference/` | Still-valid background: architecture/BLE/upload design, reference project audit |
| `docs/archive/` | Finished or superseded plans. Historical, not instructions. |
| `contracts/` | Archive formats and fixtures shared with the web app |
