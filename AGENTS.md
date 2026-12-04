# Throwing Wood for iPhone: agent guide

Kubb: Throwing Wood for iPhone. The game itself is
[kubb-engine](https://github.com/jthingelstad/kubb-engine), the Lua rules,
physics and session that the Playdate and the web version
(kubb.thingelstad.xyz, https://throwingwood.com) run too.
`README.md` is the overview for people; this file is the working rules.
The same project builds two more apps on this package: the Apple TV app (`ThrowingWoodTV`,
watch-only: the TV shows a pitch and the players throw on their phones; docs/TVOS.md) and
the Apple Vision Pro app (`ThrowingWoodVision`, a solo game with practice and a set and
position inspector, no online play; docs/VISIONOS.md).

`CLAUDE.md` is a symlink to this file. Do not fork them.

## Rules

- **This repository is public.** Never commit a team id, an email,
  a local path, keys or signing files. `Config/Signing.local.xcconfig` and
  `Config/AppStoreConnect.local` are ignored by git.
- **Pull requests only** after the first commit. Codex reviews each one.
- **TestFlight uploads** follow the standing deployment approval for authorized
  releases. Jamie has given standing approval for `scripts/testflight.sh` to use
  this Mac’s Apple signing and App Store Connect upload credentials. Jamie handles
  Beta and App Review submissions. A physical iPhone
  install requires Jamie’s approval.
- No third-party Swift packages. No `withTaskGroup` (the optimizer has broken
  one in a sibling app).
- **Counts, not analytics of people** (the owner, 2026-12-02: "I want to adopt app
  analytics on throwing wood"): the iPhone, iPad, TV and Vision Pro apps send only
  anonymous counts of screens and actions from the fixed list in
  [docs/ANALYTICS.md](docs/ANALYTICS.md) (`AppCounter`, KubbPitch AppCounts.swift), never
  an identifier, a name, a code or anything typed, and never from a Debug build, a
  simulator or a test. No analytics SDK. A new count is a row there first; a new kind of
  data is a privacy change (docs/DISTRIBUTION.md "App Privacy worksheet"). The Playdate
  game still has none.
- Shut the simulators down when done: `xcrun simctl shutdown all`.
- **The version a player sees** is `<app version> (<engine version>)`, e.g.
  `0.2 (0.8.1)` or `1.0.0 (1.0.0)`, built in one place, `VersionLabel` (KubbRenderer): `VERSION`
  (the marketing version) and the newest carried engine's `engineVersion`, read
  from the engine, never typed. Nothing else goes in the parentheses: the build
  number is a detail line (`build 114`), and so would be any older engine carried
  (`Also plays 1.0.0`). It is at the foot of the match, pitch and practice menus
  and in a feedback report's `build.label`. It never goes on the pitch wire, a
  rider, a kept match or a shared replay, which name only the engine a match is
  played on. Bump `VERSION` and `MARKETING_VERSION` together; the build number
  is the TestFlight script's.

## The engine must match the web's, bit for bit

A match on a phone and one in a browser are the same match only if every hash
agrees. So:

- **Lua 5.4.5** (lua/lua at be908a7d, wasmoon 1.16's Lua) in `CLua`, with
  `config/twl_config.h` force-included: a fixed `luai_makeseed`, `system()`
  stubbed (iOS forbids it), and every libm name renamed to musl's.
- **musl 1.2.5's math** in `CMusl`, never Apple's libm: the web's WebAssembly
  uses musl, and Apple's differs in the last bit on some arguments. Each
  public and internal musl symbol is renamed `twm_*` (`include/twm_names.h`,
  force-included in both C targets), so nothing clashes with or falls back to
  Apple's. Both targets build with `-ffp-contract=off -fno-builtin` (no fused
  multiply-add, no compiler-folded maths) and `-fno-modules` (the Darwin
  module map would bring Apple's `math.h` and skip the renames). Don't drop
  any of these flags. CMusl also force-includes `config/twm_musl.h`, which
  turns musl's long double classifier (`__fpclassifyl`, emitted by a Debug
  build from a branch a double never takes) into an inline function of its
  own. `scripts/check-libm.sh` (in CI) builds Debug and release and fails if
  CLua or CMusl references anything Apple's libm exports.
- Update Lua or musl only with `scripts/vendor-c.sh <lua dir> <musl dir>`, and
  record the source and its sha256 in the target's `NOTICE.md`.
- **The game's Lua** comes from a tagged release of kubb-engine, named once,
  `TAG` in `scripts/vendor-engine.sh`. `sync` copies that tag's tree (never
  the working tree) from the kubb-engine checkout beside this one
  (`KUBB_ENGINE_SOURCE` overrides) byte for byte: `core/`, `pitch/` (0.13
  on) or `room/` (before), `session/`, `tune/`, `version.lua`, `engine.json`
  and `LICENSE` into
  `ThrowingWoodKit/Sources/KubbEngine/Engine/`, and the engine's golden
  driver and corpus (`tests/golden/drive.lua`, `hashes.json`) into
  `Tests/KubbEngineTests/Fixtures/golden/`. `check` (in CI, no checkout
  needed) verifies every file against the engine's own `engine.json`, and
  the version against the tag (v0.4.1 explicitly retains the 0.2.0
  golden corpus, v0.5.1 and v0.7.1 to v0.7.4 the 0.5.0 one, v0.8.1 and v0.8.2 the 0.8.0 one, v0.13.1 to v0.13.4 the 0.13.0 one;
  v0.15.0 carries its own, 19 matches, and v0.15.1 keeps it; v0.16.0 its own, 19
  matches and 724 actions; v0.18.0 its own, 21 matches and 854 actions; v1.0.0, the
  released engine, its own, 21 matches and 880 actions; v1.4.0 to v1.4.2 keep v1.3.0's, 21
  matches and 886 actions; v1.5.0 its own, 29 matches and 1173 actions; v1.7.0 its own, 29
  matches and 1162 actions (the faithful pieces); v1.8.0 its own, 33 matches and 1334 actions, retained by v1.8.1; v1.9.1 retains v1.9.0’s 34 matches and 1353 actions;
  v1.10.0 its own, 34 matches and 1196 actions; v1.11.0 its own, 34 matches and 1172 actions; v1.12.0 its own, 34 matches and 1287 actions; v1.13.0 its own, 34 matches and 1289 actions; arbitrary older corpora are not accepted). Never edit the
  vendored files; a fix belongs
  in kubb-engine, then here by moving to its next tag. Never write in the
  kubb-engine checkout from here.
- **The newest engine only** (the owner, 2026-12-01: "No person other than me has played
  any of these. Just drop backward compatibility and playing saved games as a requirement
  until we get further along."). App 1.9.0 carries engine 1.13.0 alone, named by `TAG`;
  `check` fails on any older engine folder, `Supported.swift`, `.copy("Engines")` or stale
  built bundle. A match belongs to the engine it was started on (its `match.engine`
  major.minor), so a saved game, replay or pitch from an older engine is never played,
  replayed or reopened: every place one can be opened says `VersionWords.oldMatch` and
  breaks nothing around it, and a pitch with a player on an older or newer build says who
  must update (`VersionWords`, the web's words; docs/ENGINES.md, docs/ONLINE.md "Engines in
  one room"). The per-engine loader stays, working with an empty older set
  (`Engine.carried`, `EngineShelf`, `PitchSession.useEngine`); docs/ENGINES.md lists what
  could go. `GoldenTests` pins the engine to its corpus (`pinnedCorpora`).
- **The pitch does not change during a match** (engine 1.10.0; kubb-engine docs/CLIENTS.md
  "1.10.0"): no wear, craters, footprints or ground updates. `Engine.pitchGround()` fetches
  `ground` once when a match, practice, restore or replay is installed and the renderer
  draws it until the next; there is no `groundDelta`, `groundRevision` or fine detail grid.
- **Every pitch is flat** (engine 1.11.0; kubb-engine docs/CLIENTS.md "1.11.0"): `ground`
  keeps 1.10's fields with `flat = true` and every height and slope 0; only the `hard` and
  `thick` patches and the obstacles vary. The renderer's relief paths (`GroundMesh`'s
  heights and slope tone, and the `!flat` branches in `PitchRenderer`, `PitchScene`,
  `GroundMaterial` and `Wood`) are no longer reached by a match; docs/ENGINES.md lists them.
- **Moving to a new engine release:** set `TAG`, run
  `scripts/vendor-engine.sh sync`, then run focused adoption tests. The TestFlight or App Store
  release runs the full gates described below. Every golden action must match.
  A golden test that fails is a determinism bug, never a fixture to
  regenerate around: the corpus is the engine's, made on its reference
  platform (kubb-engine docs/DETERMINISM.md). A minor or major engine
  version may change hashes or formats (kubb-engine docs/VERSIONING.md):
  read its changes before moving.
- **Starting the engine.** `Engine(appVersion:)` boots through
  `session/api`, then makes the host's calls before any match:
  `engineVersion` (it must equal `engine.json`'s), `useTune {name =
  "pointer"}` (the iPhone dial) and `setClient {label =
  "ios <app version>", location = "throwingwood.com"}` (the game file's
  Location line, as on the web; in no snapshot, document or hash).
- **The maths probe.** `Fixtures/math-probe.json` holds arguments where
  Apple's libm and musl's differ in the last bit, with the web's answers;
  `mathIsTheWebsMath` checks the engine gives those.

## Testing

- `swift test --package-path ThrowingWoodKit`, and optimized:
  `swift test -c release -Xswiftc -enable-testing --package-path ThrowingWoodKit`.
- On the simulator: `cd ThrowingWoodKit && xcodebuild test -scheme ThrowingWoodKit-Package
  -destination 'platform=iOS Simulator,name=iPhone 17'`.
- The app: `xcodebuild -project ThrowingWood.xcodeproj -scheme ThrowingWood
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build`.
- `scripts/check-libm.sh`: no Apple libm in the engine's C, Debug and release.
- Budget five minutes of wall clock for the hosted pull request check, less for
  small changes. Its required name is `test`. It checks the vendored engines and
  version arithmetic, and skips the Mac job for Markdown-only changes in the
  top level or `docs/`. Run focused local tests for the behavior being changed.
- Record the full Mac suite once for each build actually uploaded to TestFlight
  (internal or external). Promoting that binary to the App Store reuses the same
  result. `scripts/testflight.sh` runs `scripts/local-check.sh <sha>` before
  archiving, retains the log under `build/testflight/`, and posts `release-tests`
  on the tested SHA after a successful upload. A failed phase stops the release.
  Routine merges need only the fast check. The full suite can also be run locally
  for diagnosis without posting a status.
- The full suite uses a fresh worktree of a pushed commit. It checks the vendors
  and version, runs every Debug and optimized kit test, scans both configurations'
  C objects for Apple libm and builds the app for a generic simulator. The
  watchdog samples only its own command's descendants. An optional hosted
  comparison (`.github/workflows/full.yml`) accepts the full SHA of a build
  with an existing successful release record.

## Proving Apple's libm fails (manual, not CI)

The golden tests mean something only if Apple's libm would fail them. To see
it, build Lua on Apple's libm in a scratch build of its own and run them:

```sh
cd ThrowingWoodKit
KUBB_APPLE_LIBM_PROOF=1 swift test -c release -Xswiftc -enable-testing \
  -Xcc -DTWL_APPLE_LIBM --scratch-path .build/apple-libm
rm -rf .build/apple-libm
```

It must fail: `appleLibmDiffersOnTheProbe` shows Apple's answer differs on
the probes, `mathIsTheWebsMath` fails on them, and every golden match leaves
the corpus within a few actions (engine 0.2.0, 2026-11-17: all 22 probes
differ, 75 of 453 actions agree before each match's first difference, the
same as kubb-engine measures with desktop Lua). It is not in CI because a
new Apple libm could round these arguments musl's way.

## Pitch renderer, practice and solo

`KubbRenderer` owns the pure Core Graphics picture, the shared projection for hit
testing, and main-actor `PitchSession` (also exposed as `PracticePitch`). Keep physics, cameras, slow motion and
verdicts in the tagged session. Read [docs/RENDER.md](docs/RENDER.md) before
changing projection, recording interpolation, input or review fixtures. The app
uses the pointer dial through `ThrowInput`. Compare all five snapshots and the
independent practice throw locally with the usual Kit tests. The web checkout is
read-only when generating review pictures. Keep synthetic scenes free of names.

Read [docs/MATCH.md](docs/MATCH.md) before changing solo flow or persistence.
Where the thrower stands is STAND, a plate in the plan (`StandPad.swift`, the
web's stand-pad.js numbers and words); WALK, the Playdate's held A, is gone.
A raise is a touch on the kubb (`RaiseTouch.swift`, the web's raise-touch.js
numbers), and Raising (by hand or automatic) is the match's choice, never a
device setting. Raises the app sends or receives as actions are watched (the owner, 2026-11-22: "When you hit
auto to raise kubbs you should watch the computer raise them."): AUTO, AUTO ALL, REST OF
GAME, the menu's Raising: Automatic and another member's raises online tip each kubb up in
the raise scene one after another from the need's own poses (`RaiseShow` in AutoRaise.swift;
`Pacing.raiseBeat`), a tap skips to the end, and the engine's actions and their order never
change. The raises the engine makes itself (the computer's, a match started with Raising:
Automatic) and the punishment kubbs it places are watched too, from engine 0.16.0's list on
the next throw need, `need.setup.settled` (`StoodShow.engineRaised`): in its order, with the
watched raise's tip and pace, in the frame it gives (the raiser's view frame; the world frame
in the wide view), round each its entry's own `others` and `king` (engine 0.17 on; the king
alone in the thrower's view for an entry without them). Each such raise ends on its entry's `seat`
(engine 1.0.0: a standing kubb leans up to 3 degrees in the turf), settling into it as it
slides to its spot, so the kubb does not step at the next throw's first frame; a raise the app
sends itself ends plumb and takes its seat on the next throw. Never compare pieces before and
after or turn a pose between frames in Swift to find them. From engine 1.4.0 a raise
takes its kubbs in any order (`need.lying`): one held camera for the whole raise
(`need.camera`, kind "raise", fitted to the `SideView` box), every lying kubb outlined to
pick, a tap on one picks it and a drag on it tips it toward either end; the two numbers
are kept apart where the kubb is drawn small (`RaiseTouch.apart`), and VoiceOver picks
another with "Pick the kubb to the left". Online any player on the raising side may raise,
and a "not lying" refusal redraws from the need. A watched raise and a 1.0 match keep the
per-kubb raise camera, which stands twice as far back as it did (`RaiseCamera`, the web's
numbers). The player's side (engine 1.4.0, `setView {side, box}`, `PitchSession.sideView`):
solo and online the view is from the player's own side, the other team's throws from the
engine's end camera at the player's end (a stand-in throw for the other side from the
thrower's end), drawn from `showAt`'s pieces; a watcher keeps the wide view. From engine
1.4.1 the end camera is a person's eyes on the player's baseline and turns with the throw
(the owner, 2026-11-27: "our view should be from the baseline ... we should be 'watching'
the throw"), and the held raise camera stands over the lying group ("This POV doesn't work
for raising the Kubbs"); both are the engine's, never re-derived here. Reduce Motion holds
the first frame's end camera for the whole throw (`Playback.heldEnd`). The throw to go
(engine 1.4.0, `need.kind == "togo"`, the `togo` option, on by default; never in a Kid
match): each team throws one baton at the king, blind (nothing of this device's baton
shows before the verdict, "Your throw to go", then "Waiting for <team>" while the other's
is to come), and `TogoWords` says the verdict in the web's words ("<TEAM> GOES FIRST"); docs/MATCH.md "The throw to go". The computer's turn against
the computer (engine 1.4.0): a speed button (1X, 2X, 4X, the device's, `CpuSpeed`,
`frame {speed}` and the playback and stood show sped the same) and a skip (`cpuPlay`,
`skipComputer`, each action kept in the trail with its own hash) take the place of SKIP;
never on a pitch. The last
throw's verdict never stops a player aiming: it takes no touches, goes at the first press
of the aim or after `Pacing.verdictShown`, and stands clear of the target
(`WideLayout.verdictBand`, `verdictClear`); a tall screen puts the far baseline at 41% of
its height (`PitchProjection.anchorAt`). docs/MATCH.md, docs/RENDER.md.
SEND FEEDBACK sends a throw report (`kind: "throw"`) or anything else (`kind: "feedback"`), the web's wire. Either may carry `paint`, strokes the player paints over a picture of the pitch from above (`PaintPicture.swift`, `ReportPicture` and `ReportPaint`, the web's src/net/paint.js and src/ui/paint.js); no piece is picked by name (no `selectedPieces`). docs/MATCH.md "Send feedback".
The six option lists come from the pinned engine (Computer among them on 0.9). Store the raw snapshot after
each action, including a release before the throw has finished playing (from engine 1.7.0 once the throw is
computed, which is held until then: docs/RENDER.md "Sliced throws").
The solo host uses the pointer dial. The simulator-only card and HUD tests
use synthetic checkpoints and both iOS 26.2 review phones. The review set
(docs/review) is retaken from a Release simulator build one group a command,
`tools/review-set.sh <group>` (phones, phones-side, ipads, ipads-side, scenes,
scenes-side, scenes-ipad, ax3, meters, share, reel, raises, tournament; docs/RENDER.md
"Retaking the review set"), the App Store pictures (docs/store) with
`tools/store-snapshots.sh`, and the App Store preview, real play filmed in the app with
no review mode, with `tools/store-previews.py` (docs/DISTRIBUTION.md "App previews"). Look at every picture a retake changes, on both the 16e
and the Pro Max, before committing it.

## The meter

**The timed throw is the one throw** (the owner and Tyler, 2026-12-03: "it is time for us
to anchor on that and now figure out how to get to a single throwing mechanism (no more
clock, linear)"; one tempo for every throw level, 2026-12-04). Pull down for distance, let
go to start the swing (400 degrees a second), tap anywhere to release (`TimedThrow`, the
web's src/game/timed.js number for number; `BoardView` judges on `UITouch.timestamp`). It
is drawn as a light heads-up display (`ThrowHud`, the web's render/throw-hud.js; the
owner, 2026-12-04: "something that's kind of transparent and light that appears when you
start pulling down"): any press on the pitch off the target's ring and the thrower's mark
waits, and a drag mostly downward summons a rail on the linear meter's geometry, its home
level with the press and 64 pt beside it toward the screen's middle so the finger never
hides it (the owner, 2026-12-04; light stripes for the power, one marigold release mark, a
knob; rail 6, bands 28, knob 14, words 19 on the side away from the finger, else the other
side, else two lines no smaller than 13; the power band's end marks reach 7 pt past the
knob, a ring while pulling, so a narrow band still shows), held 1.2 s after the tap and gone at 1.6 s; a
tap or another drag aims. While aiming only light words sit at the foot. Another's throw
shows on the same marks at the bar's home, faded, WATCH in the thrower's colour. No coach
line. The idle hint (the nudge's trigger and timings) is a ghost of the one throw beside
the summon spot (`ThrowGhost.swift`, the web's ghostAt: pull, LET GO, the real swing, a
tap ring on the solid mark; at 0.6; a still picture under Reduce Motion). STAND has no
plate: two fingers walk the stance (across for the line, up and down for forward and
back), and VoiceOver keeps an adjustable Stand element. The Meter (Clock, Linear, Direct)
and Meter side settings are gone, and with them the iPhone's direct stroke and the clock
and linear drags; the Vision Pro still throws with `DirectStroke` and `SpatialPlay` until
its port. The heavy bar and clock drawings, the old nudge's and coach line's drawing
went in 1.11 (`LinearMeterHUD`, `NudgeHUD`, `CoachHUD`, the dial); their geometry stays
for layout.
Below is the bar's and the clock's geometry, which the layout still uses; where it speaks
of a choice of meter, of drawing it, or of strokes and drags, that is history.

The meter's geometry once was the player's choice (Jamie, 2026-11-19). The linear meter must keep its room: the straight trial of
2026-11-18 went because "it was too cramped and visually looked janky", so an
upright screen that cannot give its track 320 pt shows the clock. The choice
holds when the phone turns: on a wide screen the track has the whole safe
height at its edge and needs 260 pt (`wideMinTravel`), which every iPhone on
its side has. The finger and the
meter apart ("if you can have the control and the touch be slightly distant
from each other, that could make that better"): a drag in the throw zone
(the lower 40% upright, the meter's half on a wide screen) strokes the linear knob and a press beside the clock's ring turns its arm,
while a tap there still aims. A press on the target's ring is always the aim, a tap or a
drag, never a stroke (only the knob and the clock's ring come before it), and while the
ring is in the upright zone the zone is only the meter's half (the owner, 2026-11-27, from
an iPad: "when I tap it is activating the throw instead. I can't find a tap target to move
the drill location."; `TargetRing`, `MeterLayout.start`; the web is to follow). On a wide screen the linear body is throw zone
too (it stands over the far baseline's outer kubb): a tap on it aims, a drag
strokes, and only the knob's channel grabs at once. The nudge ("Have the UI show it not a separate
how to page.") draws on the meter itself and is never fed to the engine, and so
does the coach line (`Coach.swift`, the web's coach.js: a few words over the
prompt for a device under 3 throws, or after a SLOW flick, naming the marks by shape:
"the stripes", "the solid mark"). Keep the linear
meter (390 to 450 pt tall), the touch rules (but the target's ring, above, until the web
follows), the nudge's numbers and the coach's
lines and placement the same as the web's. Review tools launch with
`-pitch.throwsMade 9` so the coach stays out of other pictures.
docs/RENDER.md "The meter".

## A phone on its side

The app turns to landscape left and right as well as portrait, never upside
down (Jamie, 2026-11-19: "Given we have a widescreen view for web, can we
extend that to support iPhone rotated display?"). On its side the match is the
web's wide arrangement from its layout.js, in `KubbRenderer/WideLayout.swift`:
keep its numbers the web's, keep every frame inside the safe area (the
`WideLayoutTests` check both review phones, both meters, both sides), and keep
the thrower's camera. MENU is a word inside the header's plate there too (the 1.0
design: "MENU never leaves it"); online HOLLER takes the top right. Linear chosen is the
linear meter on its side too
(Jamie, 2026-11-19: "Bug: On iPhone if I turn on linear and then rotate it goes
back to the circular swing."): its box runs from 10 pt under the safe top to
7 pt over the safe bottom (at most 450), its track at least 260 pt (265.3 on
the 375 pt phones, 331.3 on the 17 Pro Max), and the header (meter at the left) or
HOLLER (at the right) moves in beside it, 10 pt off its body. The coach line hangs under its tab there. Two hands (Jamie, 2026-11-19: "in landscape the
tilt, arc, stand controls should be pushed to the left hand side of the screen
so the user can control those with the left hand and the throw with the right
hand"): the set-up tray sits at the edge away from the meter, 12 pt inside the
safe area, its foot 10 pt above the meter box's foot, and the minimap under the
header's right end (`WideLayout.plan`, the web's trayAt; the 1.0 tray, "The 1.0 design"
below). On an iPad on its side and in big windows the minimap stands at the tray's edge
instead (the owner, 2026-11-27: "The map of the pitch should be all the way to the left
and under the other control. It is in the way in landscape on iPad."): in line with the
column's outer side, `mapGap` under the header row, above the tray, only where the tray
keeps its full plates and ARC its whole open height under it (`WideLayout.edgeMap`); every
iPhone on its side, the iPad mini on its side and short windows keep the place under the
header's right end exactly. The web's layout.js is to follow. The header takes the web's width there (0.4 W, at least min(300, 0.4 W), at
most 400, short of the throwing line where it can), so the minimap stays off it. The caption strip
never goes under 112 pt (`WideLayout.captionMin`): where the strip beside HOLLER
cannot give that, the captions take a line of their own under the header row,
clear of the meter, the tray (and all an open plate may take), tab and coach line, never the clock instead. The raise and punishment panel is a bar along the bottom
(`WideLayout.bar`, the web's game.css panel): it must never cover the kubb
being raised, its numbers, a press or drag on it, or the ground a punishment
kubb may go on, so the app reports the bar's measured height
(`PitchSession.stillFloor`) and the scene moves up only by any shortfall
(`WideLayout.stillLift`, `StillBarTests`). A bounds change mid-gesture cancels the held
gesture (`BoardView.layoutSubviews`, `PitchSession.cancelHeld`). Cards taller
than about 390 pt use `FitOrScroll`. The review tools take `--landscape left|right`
(`<phone>-landscape-*.png`); review both phones on their side as well as
upright. docs/RENDER.md "A phone on its side".

## An iPad

The app is universal: an iPad plays the same game on a bigger screen (Jamie:
"The idea of an iPad version would just be to give us a little bit bigger
screen."). No new controls, no other camera, no split views. An iPad turns all
four ways; an iPhone keeps portrait and landscape left and right. iPadOS 26
resizes every app's window, so lay out from the window's size, never the
device's: a tall window is the upright phone, any other the wide arrangement
above, with the linear meter where its track has 320 pt upright or 260 pt
wide (450 pt on an iPad on its side, on the bottom margin as before) and the raise and punishment bar only when `WideLayout.isShort`.
Controls keep their phone sizes. Cards keep the web's widths and stay centred
(the sheet 640, the tall panel 520, Send feedback 560, on an iPad).
`WindowControls.swift` keeps the rail clear of a window's close, minimise and
full screen controls; full screen and every iPhone add nothing.
An iPad can also be the pitch display (the owner, 2026-12-04: "bring the kiosk option to
iPad so friends could use a spare iPad as the pitch display while they are playing"): Play
online's PITCH DISPLAY opens the Apple TV's screens, the very code in `PitchDisplay/`, which
both apps build; never fork them per app (docs/ONLINE.md "An iPad as the pitch display").
`WideLayoutTests` check both review iPads and sweep window sizes. The review
tools take `--ipad` (the iPad mini and iPad Pro 13-inch, `ipad-*.png`); an iPad
turns as a device through `tools/review_turn.py` (a UI-test bundle in
`tools/review-turn`, simulator only). A simulator left in Windowed Apps or
resized may stop turning until it is shut down; the tool says so. Review the
iPads upright and on their side as well as the phones. docs/RENDER.md "An iPad".

## The pitch and the online screen

`KubbPitch` is the main-actor pitch server client (`PitchClient`), the HTTPS API
client (`PitchAPI`) and the headless pitch controller (`PitchController`); its contract
is `docs/ROOMS-CLIENT.md`. The references are the web repository's
`backend/pitch-server/PROTOCOL.md` and `backend/api/API.md`, and its docs/MULTIPLAYER.md section
"What the iPhone app mirrors": keep those the same as the web (the message flow, the
start `meta` and document header, the reconnect timings, the aim rules, the pace). New
code says "pitch", and so does the bridge: the engine's `pitch.*` calls (`room.` was
their old spelling, which only engines before 0.13 needed). Lobby, seat and sync rules
are exclusively the engine's `pitch.*` API. Keep engine JSON as raw text. Use the
tagged record/report helpers. Close the controller/client when its owner ends.
On a pitch whose match plays on engine 1.5 nothing another member sends is trusted (the
owner's security release, 2026-11-28): every incoming action goes through the engine's
`applyFrom` with its sender, the host and the live check, a head is never adopted (the
start and every resync are made again with `rebuild`), the throw to go is blind by
commitment and reveal (`TogoSalt`, `SecRandomCopyBytes`), and a refusal is the match out
of step (`OutOfStep`, `TrustWords`), never a resync. On an older engine's pitch the sender
is still checked first (`senderRefusal`). Tests make honest throws (`honestThrow`, the
dial's swing or the computer's own frames), never a scripted launch, wherever another
member checks them. The pitch server's revision 2 (its PROTOCOL.md section 12), the only
one it takes since 2026-12-01: `rev: 2` on every join, every `joined` carries `rev: 2` and
the member's string key (one without is refused as malformed), kept per pitch in the
Keychain (`KeychainPitchIdentities`; never log it), a member id of its own on a 12
character code, `bad-key` once then final, kicked ends the client, `update` (an `error` on
the join, or a close 4003 `update`) is final with "Update to play online" and UPDATE and
no reconnect (`PitchClient.needsUpdate`, `OnlinePitch.Stage.update`), and the match's `log`
pages feed `rebuild` on every full join.
docs/ONLINE.md "A match you do not have to trust".
HOLLER (on the wire still `shout`) sends one of a fixed set of phrases and emoji: their one
copy is `Holler` in KubbPitch, the web's docs/MULTIPLAYER.md "What the iPhone app mirrors",
pinned by `HollerTests`; a receiver shows only exact list members. docs/ONLINE.md "HOLLER".

The addresses are `PitchConfiguration`, one value each (pitch server, API, site), with a
Debug override (`PITCH_SERVER_URL`, `PITCH_API_URL`, `REELS_URL`) and 127.0.0.1 on the
simulator. Never point tests at production: no connection to throwingwood.com's `/ws`
or the live API from a test or a review tool. The pace between actions is `Pacing`
(KubbRenderer), the web's src/game/pacing.js; change it in one place, on both.

Read [docs/ONLINE.md](docs/ONLINE.md) for the screen, recording and lifecycle contract.
OnlinePitch connects the authoritative controller to a separately paced PitchSession;
someone else's turn shows its hand-off as a banner over the live dial, never the modal
card. Keep admission and seat decisions in pitch.*. Keep all simulator, script and review
sockets on 127.0.0.1. The online review pictures (docs/review/online, docs/review/observer)
are the last ones the old rooms harness made; it went with the rooms server on 2026-11-21,
and a harness that seats its players on the pitch server's `wrangler dev` is open (the
app's simulator checkpoints, `OnlineReview.swift`, stay for it). Only invented names
belong in these pictures.
The highlight reel card (`ReelCard.swift`, `HighlightReel`, the API's `replay` and
`reel`) takes a pitch code, and the match when it has one, and keeps the web's
docs/REEL.md words; its pictures come from
`python3 tools/reel-snapshots.py <simulator-app> --videos <dir>` (docs/ONLINE.md
"The highlight reel"). Never point it at production while testing.
Sharing a finished match against the computer (`ShareCard.swift`, `SoloShare`,
`KubbPitch/Share.swift`) keeps the web's docs/REEL.md "The share card" words and
reducer, and the web's share `g` byte for byte but for `client: "ios"`
(`Fixtures/share-vectors.json`, from `node tools/share-vectors.mjs --web <web checkout>`),
sent as the API's `POST share`. Nothing is sent before SHARE AND MAKE THE REEL, and
nothing about the device beyond `client`. A sealed pitch shows its winner card from its
kept replay. Pictures: `python3 tools/share-snapshots.py <simulator-app>`, upright,
`--landscape left` and `--ipad`, kept in docs/review/share (`tools/review-set.sh share`;
docs/ONLINE.md "Sharing a match against the computer").
Never send a real share.

The Kit's tests run the real client and controller against `FakePitch`, an in-process
pitch server written from PROTOCOL.md, in the existing macOS CI job. A run against the
pitch server's own `wrangler dev` stays local and on 127.0.0.1: start it from the web
repository's backend/pitch-server (`npm run dev`, port 8797), then
`PITCH_LOCAL_URL=ws://127.0.0.1:8797 swift test --package-path ThrowingWoodKit --filter
LocalPitchServerTests` (off without the variable, and it refuses any other host).

## Telling a player to update

From 1.2.0 the app reads the site's `/versions.json` (the web repository's
docs/VERSIONS.md is the contract, its src/site/versions.mjs the one source, set by the
owner) at launch and on PLAY ONLINE, a few times a day at most, and fails silently
(`UpdateCheck`, `AppVersions`, `UpdateState` in KubbPitch AppUpdate.swift; the cards in
UpdateCards.swift; the words `UpdateWords` beside `VersionWords`). Three calm states: a
quiet line on home, a card in place of online play, and a launch card that is off unless
the owner sets `supported` (an app must not stop working arbitrarily). UPDATE opens the App
Store page (`PitchConfiguration.appStore`). Never point it at the live site from a test:
`AppUpdateTests` stub every fetch. Every version from 1.2.0 on must keep the check, since
it is the only way to move players on. docs/ONLINE.md "Telling a player to update".

## Home

A real match plays behind home (the owner, 2026-11-27: "Instead of a static image, I'd
like to have the Kubb Engine playing a game in the background. Pick the standard 'Park'
scene so it looks 'normal'. If we can have the game minimize idle time it would be
good."): `HomeMatch` (KubbRenderer), the computer against the computer in the Park scene
through the thrower's camera, drawn by `HomeBackdropView` (Home.swift). Keep it as the
Tournament's neighbours are kept: its own Lua state on its own queue, never the player's
engine, never waited on by a frame; the queue plays each throw headless and the main thread
only plays it back. On only while home shows, paused in the background on home, off (its
Lua state let go) on leaving, never under Reduce Motion (the still pitch). Scenery: no
sound, haptics, cards, HUD or names, nothing stored and nothing sent (`HomeMatchTests`).
Its pace is `HomeTune` (the think and swing never shown, short rests, raises risen as the
neighbours'): change it there. The controls never stand on the grass: the masthead plate
with a quiet settings gear in its top right corner (the owner, 2026-11-27: "The settings
button is way too prominent and notable in the top.": the gear alone in the skin's muted
colour, no word, border, plate or shadow, a 48 pt touch target, read "Settings"), and one card at the foot with the
three ways to play, PLAY THE COMPUTER the go button and last, the version its foot line.
The review picture is one moment of seed 7 (`HomeReview`). docs/RENDER.md "Home".

## Computer players

A team on a pitch may hold computer players beside its people, six a team together, each
at its own level (engine 0.17, kubb-engine docs/PITCH.md "Computer seats"; the owner,
2026-11-22: "in online play we should be able to add computer players to the match, with a
specified level."). The host's ADD COMPUTER per team, a seat's level bar, ↑ ↓, TO A / TO B
and REMOVE call the engine's `addComputer`, `setComputerLevel`, `moveComputer` and
`removeComputer` through `PitchController`, which decide every rule; the app decides
nothing. The words and numbers are the web's (its docs/SYSTEM.md "Computer seats"),
`SeatWords`. `engineFor` is asked with the document as it is (engine 1.0.0 leaves seats out
itself; the app's `withoutSeats` went with 0.18). A
match's computer players are the host's device's, as a computer side is. The Apple TV host
has the same seats with the remote (ADD COMPUTER per team, a seat's card; docs/TVOS.md
"Computer players"). docs/ONLINE.md "Computer players".

## Observers and the free camera

Anyone may watch an open game (Jamie: "I want to allow an observer to view open
games that people are playing... In observer mode you should be able to fly around
and position your view wherever you want to be."). The web (docs/OBSERVER.md) is the
reference: keep its numbers, words and rules. An observer (`?observe=1`, WATCH in
the Open games list, the pitch server's `GET /open`) joins with the `observer` role:
a member with no seat that never acts, never writes the document and never casts. The
pitch server never makes it host, so there is nothing to claim or step back from. It
joins with a member id of its own, never the player's (`ObserverMemberIDStore`), or a
host watching its own pitch would stall it. Every watcher
gets the engine's wide view and the free camera (`FreeCamera.swift`), whose
camera must stay core/camera.lua's lookAt (`FreeCameraTests`); players keep the
thrower's view. The app has no replay viewer, so no WATCH THE LAST MATCH.
Pictures: docs/review/observer (modes observe, observemoved, watchcard, noGame,
opengames), from the old rooms harness until a pitch server one is made (above).
docs/ONLINE.md "Observers and open games",
docs/RENDER.md "The watcher's wide view".

## Levels are the computer's; a person has a throw

A level (Beginner, Club, Pro) is the computer's standard only (the owner, 2026-11-21:
"player level really should only mean for the computer opponent."): the options card's
Computer and the lobby's Computer, the match's `computer` option (kubb-engine
docs/SESSION.md `newMatch`), kept per game in `solo.option.computer` (read from the older
`solo.option.level` once). No screen words a level as the player's difficulty.

A person's throw (engine 1.3, `ThrowChoice`, the engine's `THROW_LEVELS`): Easy, Standard
or Hard, the width of the meter's bars and never a hidden miss (the owner, 2026-11-26: what
you do shows; kubb-engine docs/notes/throw.md "The person's meter"). The row is "Throw", a
`Segmented` bar, on the solo card under the name row, in the practice menu and on the
lobby's You row; the lobby shows each player's beside the name (" · Hard throw"). It is the
device's (`pitch.throw`), Standard by default, and goes as the solo player's entry
`throw`, the practice's `throw` and the pitch member's `me.throw`, which the lineup gives
its player entry; Standard goes as nothing (the engine's absent). Not in Settings: the web
also has it there. A 1.0 engine has no throw levels, so a pitch on 1.0 shows no Throw row.
A stored `pitch.throwLevel` from a build before 0.8 is left unread. `ThrowLevelTests`.

## Names are generated

No name is typed anywhere (the owner, 2026-11-21; kubb-engine docs/NAMES.md): a typed
name others can see is user-generated content, which App Store review would want
report and block tools for. Every player and team name is made from the engine's word
lists through its `names.*` calls (`Names` in KubbPitch, the web's src/game/names.js),
and kept and sent as its text. The web (src/ui/name-row.js, src/net/pitch.js) is the
reference: keep its words, order and behaviour.

- **The device's name** (`PlayerName`, `pitch.name`): the first run rolls one from the
  system's random source and keeps it; a kept text that is not a generated player name
  (a typed name from before, or a default) is replaced on load and never shown.
- **The name row** (`NameRowModel`, drawn by `NameRowView`; the 1.0 design): the name
  and SHUFFLE on one line, and no KEEP anywhere (the owner, 2026-11-21: "KEEP goes from
  the name row"); SHUFFLE rolls a whole new name. Settings alone adds a stepper per word
  (`NameSteppers`: previous, the word, next, the engine's `names.step`). VoiceOver: the
  group "Your name" ("Name on the reel", "Team A's name"), "Shuffle your name", each
  stepper "First word" with "Previous first word", "Your name, first word" (adjustable,
  the word its value) and "Next first word", and a change announced as "Your name:
  Mighty Maple" (`NameRowTests`). It is in Settings, the solo card's and the lobby's You
  row, under a lobby side of several as PLAYS AS (the host's row; others read the name)
  and on the share card.
- **What comes from someone else is judged by the engine, whole** (engine 0.13.4,
  `names.check`; never read a snapshot's or a replay's fields to judge its names): a
  pitch's snapshot through `restore`'s strict door (`{ snap, names: "check" }`, in
  `PitchController.begin` and `OnlinePitch.restore`), a shared replay through
  `names.check({ replay })` and the strict door (`PitchSession.restoreFromOutside`), the
  lobby through `names.check({ document, members })`, a share's start through
  `renameStart` and `names.check({ replay })`. A refused member is "Player n", a team
  "Team A" / "Team B", two alike in a lobby "Mighty Maple II"; a refused match is not
  shown ("Cannot show this match", `NameWords`). The device's own kept match resumes
  with the plain `restore` (typed names from before stay, seen only by its player).
  `names.valid` stays for a single name. Never show a refusal's `from` or `text`. The
  host checks every name before START and writes team names to the document's top-level
  `teamNames`; the app never sends a typed name, and a `bad-name` refusal reads as any
  refused write.
- **Fit**: every name from `names.all` is measured in the app's fonts (`NameFitTests`).

docs/ONLINE.md "Names", docs/MATCH.md.

## Where a setting lives

Each setting lives where the owner's scopes put it (his sheet, 2026-11-20). The
device's (Your name, Sound, Haptics, Meter, Meter side, App icon) are together on
one Settings card (`SettingsCard`), reached from home and from inside every match (the
match and pitch menus' SETTINGS, the practice menu's Settings); no other screen makes
their controls, but for the name: the device's name row is in Settings and in a set-up
screen's You row (`PlayerLine`, the solo card and the lobby), as on the web ("Names are
generated"). The game's are the match options and nowhere else: the solo
options card, the practice menu (Scene; a scene is its surface and set) and the lobby, whose options a host's next pitch opens with
(`pitch.hostOptions`, docs/ONLINE.md). Raising part way stays in the match menu
(Raising) and the raise panel (REST OF GAME). A turn's and a throw's settings are on the
throw controls and the engine keeps them for their scope. `SettingsScopesTests`
checks this; keep it passing when a setting is added.

## Scenes

A scene is the engine's (core/scenes, engine 0.14; Jamie, 2026-11-21: "a Scene should
have an allowed set of surfaces and pitch types"): it decides a match's surface and kubb
set, and the app draws the world, the controls' skin and the throw's effects for it. Physics comes from the engine, including each surface's treatment of wood, fixtures and local gravity.
The nine scenes on 1.13 are Park (`day`), Beach, Camping (`night`), Tournament,
Court, Snow, Black & White (`bw`), Techno (`neon`) and Mars. "A scene, pitch surface, set
are a single unit" (the owner, 2026-12-01): each has one surface and one kubb set, and no
screen offers a surface or set choice. Court plays on `foam`, a soft EVA mat drawn matte in
the court's two colours (shown as Foam; `acrylic` is gone); Black & White is grass alone;
Beach is uniform loose sand; every pitch is flat (engine 1.11.0). Every surface the
engine's catalogue names has a haptic, a sound and a look (`SurfaceFeelTests`), and a
surface this build does not know decodes as grass (`Surface.init(from:)`), never a crash
(build 350 crashed on the first landing on a new surface). The web is the reference: keep its numbers and colours
(`SceneRenderer.swift`, `SceneWorlds.swift`, `SceneEffects.swift`, `Impacts.swift`,
`SceneSkin.swift`). docs/RENDER.md "Scenes" has each look.

- **The catalogue** is the engine's; `SceneID.catalogue` is the app's copy for the
  renderer, held to the engine's `scenes()` by a test. `SceneID.drawn` lists the scenes
  this build draws besides the day (Minnesota's drawing stays, unreachable on 1.13).
- Read selectable scenes and their defaults from the engine that owns the match or
  lobby. The app carries no other engine, so no other engine's scenes are played. When a
  menu reopens, validate the stored choice against its current engine's option row.
  At nine scenes, preserve the engine's three rows of three at every regular width.
- **The options cards are scene first** (the engine's `pitch.optionRows({ scene })`):
  the solo card (`SoloOptions.cardRows`), the practice menu and the lobby (the room's
  `settings.scene`) show Scene first, no Surface row (no scene leaves one since engine
  1.10.0) and no Kubbs row. `scene` goes with every `new` and every lobby `setOptions`;
  kept options (`solo.option.*`, `pitch.practiceScene`, `pitch.hostOptions`) go through
  the scene. Never a Scene row in the match menu.
- **An unknown id** draws as the day and is carried untouched (`SceneID.shown`).
- **Everything that shows a match follows its scene** (`GameModel.shownScene`):
  play, watching, a reopened match, the replay and the winner card. Home, the
  online entry and Settings from home are the day.
- **The skin.** Every control takes the scene's colours from `SceneSkin` through
  `SkinStore`; each pair of words and ground is 7:1 or better (`SceneSkinTests`).
  The day uses the 1.0 system's tokens ("The 1.0 design" below, `DesignTests`).
  After any ground painter change, run `swift test --package-path ThrowingWoodKit
  --filter RendererTests.snapshot`. Visually compare all five pictures before
  updating intended changes and retain the existing 16 × 16 tile tolerance.
- **The Tournament's neighbours are live** (engine 0.15.1; `TournamentNeighbours`,
  Neighbours.swift): a second engine of their own (`Engine.neighbours()`: its own Lua
  state, the host's clock `__kubbClock` as a C function of the Swift target, no `useTune`)
  on a queue of its own, never the player's engine's and never waited on by the main
  thread. Open (`neighbours.open`, the match's seed, the grid in every layout) only
  for a match, practice or watched match in the Tournament scene, closed on leaving it, held
  where they are in the background (no frames, no clock; the web's hidden tab), never under Reduce Motion (the four fixed pitches then, and no second
  engine). `advance` once a frame on the match clock with `budgetMs: 2`; a failure leaves
  them standing. Recordings play through `Playback`; the field turns with Team B's view. No
  people anywhere in the Tournament (the owner, 2026-11-22: "Tournament mode should not have
  people. Just pitches with live play."): a thrown piece shows once it is in the air and
  kubbs a beat stands up rise one after another (`Calm`). No names and no haptics; their
  sounds are quiet and far (`NeighbourSounds`, docs/FEEL.md "The other pitches"). The web
  is the reference for numbers and behaviour. docs/RENDER.md "The Tournament's neighbours"
  has the rules and the cost; `NeighbourTests`.
- **Ground impacts** are on (`setImpacts`): Techno rings at each `timeline.impacts`
  entry (and taps lightly), Beach puffs sand and Snow sprays snow (and its falling snow is
  only a look).
- **Black & White is one bit**: every pixel black or white (`Painter.mono`, no
  antialiasing), its skin black and white, the dimming a checker (`SkinDim`).
- **A spin the frames cannot show** is drawn as one (`Spin.swift`): never touch the
  physics for how a throw looks.
- **Reduce Motion** calms the effects: no trail or ribbon, fewer and shorter puffs,
  no hit flash, rings that do not grow, no falling snow.
- Review pictures take `--scene <id>` on the solo and online tools
  (`<phone>-<scene>-<shot>.png`; the `scenes`, `scenes-side`, `scenes-ipad` and
  `tournament` groups of `tools/review-set.sh`). docs/RENDER.md "Scenes".
- **The app icon** is each scene's own king, drawn by the renderer (`AppIconArt`, the
  owner's direction of 2026-11-22): Park the primary with dark and tinted looks, the other eight
  scenes alternates picked in Settings' App icon row (three a row), each on its scene's own ground and kubb set. Never edit the PNGs: change
  `AppIconArt` and run `scripts/make-app-icons.sh`. A new scene's icon is one line in
  `AppIconArt.icons` (`AppIconTests`). docs/RENDER.md "The app icon".

## Kid matches

The Kid computer makes a Kid match (engine 0.15, kubb-engine docs/notes/kid-mode.md); the
engine does the rules. The app offers Kid first on the Computer row (the engine's), draws
the Kid line (`aim.kidY`) in every renderer and the minimap, words STAND for it, says
"Kid match" from `need.kid` (`HandoffWords.kid`), and shows a Kid ruling's flag
(`ThrowResult.shownFlag`). Nothing may tell a child they were punished or lost when they
were not (`KidTests`). docs/MATCH.md.

## The drive

Engine 0.16 lets a baton be thrown flat or down and hard into a group (the owner, 2026-11-22:
"We need a way to throw low and hard into a group." and "When throwing at a close Kubb players
do not even have the baton flip."; kubb-engine docs/notes/throw.md "The drive"). The web
(src/game/plan-sliders.js, tray.js, coach.js; its docs/SYSTEM.md "The drive") is the reference
for numbers and words.

- **ARC's range is the engine's** (`aim.controls.arc`) whenever it is drawn: its `min` is the
  throw's floor (0 at a kubb a metre away, about 12 at 4 m, the knee from about 5 m) and moves
  with the circle and the stance (`PitchSession.replan` draws again when it does); `knee` (15)
  is where the drive begins. Never a fixed 15 to 165.
- **The track** (`PlanControl.fraction`, `value(at:)`, `driveFraction`): two straight scales
  joined at the knee, the drive part 30% of the track at a floor of 0, scaled by
  (15 − floor) / 15, none once the floor is the knee; hatched in wood under the knee's heavy
  ink line, named DRIVE up the lane of marks where it is 54 pt or taller (the web's 44 px at
  10 px; the app's words are never under 14 pt), no marks under the knee (`ArcSlider`).
- **The words**: a plan under the knee reads `DRIVE −5°` on the plate and the open slider
  (`PlanScale.arcLabel`, a true minus), VoiceOver "Arc, 5 degrees down, drive"
  (`arcValueText`), the closed plate's picture falls into a kubb (the web's 70 by 32 picture,
  scaled), the held caption "A DRIVE GOES IN LOW AND HARD, WITH NO FLIP." and a baton's "A
  HIGHER ARC DROPS IN STEEPER. A LOWER ARC DRIVES IN HARDER." (a kubb keeps its own words), and
  after a drive the engine called SHORT the coach leads with "A DRIVE NEEDS MORE POWER."
  (`Coach.driveShortLine`; SLOW wins).
- **The side view** draws `aim.arc` point by point, down as well as up; a close drive does not
  turn, so `Spin.swift` draws no spin; the meter's power band at a drive (125 to 147) stays clear
  of the overpowered zone, which never starts under the band (`overStart`). A thrown kubb has no
  drive. `DriveTests` stand on the web's advantage position (`Fixtures/solo/advantage.json`, its
  tests/fixtures/snap-advantage.json) at 1.5, 4 and 8 m; the review tool's `--drive` takes the
  pictures (docs/RENDER.md "The drive").

## The 1.0 design

The Throwing Wood 1.0 system (the owner's design review, 2026-11-21; its build list is
the work order) is in `ThrowingWood/Design.swift` and the day's `SceneSkin`, whose
values are the system's tokens: ink `#16130f`, paper (cards, plain buttons), baton
(insides), field (a segmented bar's parts not chosen), wood (plate title bands), muted
(helper text, no greys), marigold the one go colour (one per screen, last in its row;
grass is never a button) and Team A, violet Team B; a 3 pt ink line, radius 6 on
controls and 8 on cards, a hard shadow of 3 on controls and 5 on cards, chips 2 pt and
no shadow. Londrina Solid Black for titles (sentence case), buttons, prompts and flags
(capitals), never a body sentence; Inter (bundled, `Fonts/OFL-Inter.txt`) for the rest,
row labels bold 14 capitals with 0.06 em tracking; nothing under 14 pt. A scene swaps
the colours and nothing else (`SceneSkinTests` 7:1; the day 4.5:1, `DesignTests`).

- **Three buttons**: go (`WoodButton(accent: true)`), plain (`WoodButton()`) and quiet
  (`QuietButton`: underlined display capitals, a full touch target) for leaving: HOME,
  RESIGN, NOT NOW. Every pressable thing is 48 pt on a phone, never under 44.
- **One segmented bar** (`Segmented`) for every two to four way choice; VoiceOver reads
  a part "Clock, selected, 1 of 2" (`SegmentWords`). Five or more is a plain button
  that opens its list (`ChoiceList`, the lobby's Kubbs).
- **Rows** (`FormRow`): the label left, its control right, 48 tall; from the largest
  three text sizes, or where they do not fit, the control drops under its label.
- **Cards** (`CardScreen`): one top edge (64 pt under the safe top upright), one dim
  (ink at 50%), the rows scrolling where the card does not fit and the button row pinned
  under them. The rows are one copy in one scroll view, as tall as they are where they
  fit (`FitHeight`, `FitHeightRule`), never two copies in a `ViewThatFits`: the keyboard
  taking the room swapped the copies and dropped the field being typed in, with its
  keyboard (Send feedback, builds 181 to 1.0.0; `CardFieldTests`). Where pinning the
  button row would leave the rows under 120 pt (a phone on its side with the keyboard
  up) it scrolls under them, and a text field keeps to three lines (`cardShort`).
- **The header**: "Turn 4 · baton 2 of 6" over the thrower's name in sentence case, the
  base kubbs standing as two numbers on the team colours, MENU as a word inside the
  plate, upright and on its side (`HeaderWords`).
- **The aim (stage 3)**: ARC, TILT (SPIN) and STAND are the set-up tray, three plates
  of one size (86 x 60 upright, 104 x 70 on its side) in a column 8 pt apart
  (`TrayLayout.swift`, `TrayView`). Upright it is 10 pt in at the left edge beside the
  clock, mirrored when the meter is at the left, its foot 8 pt over the safe bottom, so
  the throwing thumb's side stays empty; on its side at the edge away from the meter. A
  tap opens one plate (`PitchSession.tapPlate`, one at a time): it grows up from its
  place, ARC into its slider with the side view (SIDE VIEW is no longer a button), TILT
  and STAND also in toward the middle, as the web's trayAt sizes them; a tap outside or
  on its band closes it. The minimap is a plate under the header's right end upright and
  on a phone on its side (on a wide screen with the linear meter at the left, where that
  end is over the throwing line, under the header 24 pt short of the line, so it never
  covers the target); on an iPad on its side and in big windows it stands at the tray's
  edge, under the header row and above the column, where the tray keeps its whole room
  (the owner, 2026-11-27: "The map of the pitch should be all the way to the left and
  under the other control. It is in the way in landscape on iPad."; "A phone on its
  side"). It never moves while a control is held, Team A circles and Team B squares. The
  meters' power band is striped and the release band solid, both with ink end-marks,
  and the throw's distance (the engine's plan `dist`, `MeterWords`) sits on an inverted
  tab beside WIND BACK and DRAW BACK. The verdict leads with each off word inverted
  with its arrow (`VerdictWords`); the hand-off is a short card at the foot with one
  line (`HandoffWords.line`, from the engine's rail; on a wide screen its words beside
  THROW); the computer's turn has no card,
  only the WATCH tab on its team's colour over the faded meter, and against the computer
  its speed (1X, 2X, 4X) and the skip glyph. The coach is one
  inverted chip naming the marks by shape. VoiceOver reads the header, the prompt and
  distance, the meter, the tray, then the minimap (`MatchReaders.swift`). `TrayTests`.
- **Play the computer**: the name row, Scene as nine picture tiles from the app's own
  renderer (three a row on a phone, four from 600 pt, the last row centred, a row each
  at the accessibility sizes; the lobby's host and the practice menu have them too), Computer (Kid first), Opening, Raising and Wind
  (`SoloOptions.cardRows`, the engine's card for the scene); no Kubbs row, the scene
  decides the set: `startSolo` plays it and `SoloOptions.keep` keeps it, whatever set
  was kept before. The lobby has no Kubbs row either (`OnlinePitch.hiddenRows`, the
  web's HIDDEN_ROWS); the pitch holds the set to the scene's.

## Sound and haptics

Read [docs/FEEL.md](docs/FEEL.md) for engine events, sample provenance,
pattern values and the simulator timing probe. Keep input cues on ThrowInput,
recording cues on the shown-time clock and match cues on the presented need.
Keep SOUND and HAPTICS independent. A scene's sounds are part of it, as its set is (the
owner, 2026-12-01: "Unique sounds, like sets, is part of the plan"; `SceneSounds`): the
wood everywhere, the hall's reflection on the Court with a dull thud on its foam, and
Techno's own hits, floor tones and king's fall made in code (no audio files), calm under
Reduce Motion (docs/FEEL.md "A scene's sounds"). Measure warm mixer onset on the simulator
after changing the audio graph. Actual haptic feel requires a physical phone. The
Tournament's other pitches are heard, never felt: the web's cues and levels (the pitch
beside about 10 dB under the player's knock), from each recording's `hits` and `landing`
(engine 0.16.0: each body knocks once at its first hit, a topple at 0.35 + 0.65 x strength,
the king 1.5 times, a kubb left standing a tap at 0.45 of that), voices of their own, three
at most, dropped faintest first, and quiet round the player's own knock (`NeighbourSounds`).
