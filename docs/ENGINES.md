# Engines the app carries

## The rule

The app carries the newest engine only (the owner, 2026-12-01: "No person other than me
has played any of these. Just drop backward compatibility and playing saved games as a
requirement until we get further along."). App 1.9.0 carries engine 1.13.0 and nothing
else: every solo match, practice and pitch plays on it. Main carries 1.13.10 (the same matches: every hash
holds), which adds best of N on a pitch (1.13.1, not yet offered by the app), the TV camera (1.13.2, docs/MATCH.md) the Court's live neighbours playing inside their boards (1.13.4) the pieces as 3D models (1.13.5, which the Vision Pro draws) the king's carved crown (1.13.6) and the scenes' colours (1.13.7, `wood.palette`: every scene's ground on the iPhone, TV and Vision Pro, ScenePalette.swift) and the stake's model, the pitch's lines, the sets' names, brighter Beach and Tournament lines and a shallower crown (1.13.8, `wood.field`, PitchField.swift), and stricter checks of a replayed or rebuilt match (1.13.9 and 1.13.10, no integration change).

| Engine | Reference corpus | Why the app carries it |
| --- | --- | --- |
| 1.13.10 | 1.13.0, 34 matches / 1,289 actions (a hash-neutral patch keeps 1.13.0's corpus) | Every match. 1.13.10: shared match setup for replay and rebuild, and each golden match's winner and turn count checked. 1.13.9: shared namespace routing and byte-string hashing. 1.13.8: the stake's model (`wood.piece` kind stake), the pitch's lines (`wood.field`), the sets' order and names, Beach's lines rope brown and the Tournament's grass deeper, the king's crown a third shallower. 1.13.7: the scenes' colours (`wood.palette`). 1.13.6: the king's crown carved in its model. 1.13.5: the pieces as 3D models (`wood.piece`). 1.13.4: the Court's neighbours (`neighbours.open` with scene "court", layout "row", count 2) play inside their boards. 1.13.3: the watch cameras moved into the core (`core/watch.lua`) and HOW TO THROW walks the timed throw. 1.13.2: watch cameras for the other side's throws (`setView`'s `watch`). 1.13.1: best of N on a pitch. 1.13.0: Default aims that keep the king out of the line (a person's kubbs thrown in start to one side; a baton's circle and an unset stance avoid a line through the king) and `aim.kingInLine` for the warning, the inkast aimed by the re-measured tables, the computer's baton to go thrown with its current hand, every pitch flat, the pitch does not change during a match, the Court is a foam mat, Black & White is grass alone. |

The decision lives in `TAG` in `scripts/vendor-engine.sh`, which vendors that release
byte for byte into `ThrowingWoodKit/Sources/KubbEngine/Engine/` and its golden driver and
corpus into `ThrowingWoodKit/Tests/KubbEngineTests/Fixtures/golden/`. `check` (in CI)
verifies every source file against the engine manifest. Sync records the tag, corpus
version, match count and both golden file digests in `golden/pin.json`. The Swift tests
play each pinned match. After a build, `scripts/vendor-engine.sh check-artifact <app>`
checks the engine in that app against the vendored files and rejects a stale `Engines/`
resource. TestFlight runs this on the archived app before export. To take a new release,
set `TAG`, run `scripts/vendor-engine.sh sync`, then run the tests
(AGENTS.md); the old one goes with it.

Engines 1.9, 1.8, 1.7, 1.5 and 1.4 went with app 1.7.0 on 2026-12-01. Engine 1.10 shares
no match with them (kubb-engine CHANGELOG 1.10.0: its snapshot's engine tag refuses a 1.9
or older match, save, pitch document or recording). Engine 1.10 went on 2026-12-02, before
1.7.0 was uploaded: 1.11 shares no match with it either (kubb-engine CHANGELOG 1.11.0), so a
1.10 save, replay or pitch is an old match like the rest. Engine 1.11 went with app 1.8.0
on 2026-12-02, after 1.7.0 (build 452) was uploaded on it: 1.12 shares no match with it
(kubb-engine CHANGELOG 1.12.0), so a 1.11 save, replay or pitch is an old match too.
Engine 1.12 went with app 1.9.0 on 2026-12-02: 1.13 shares no match with it (kubb-engine
CHANGELOG 1.13.0), so a 1.12 save, replay or pitch is an old match as well.

## A match from an older engine

A match belongs to the engine it was started on (its `match.engine` major.minor). One made
on an engine this build does not carry is never played, replayed or reopened here: every
place one can be opened says `VersionWords.oldMatch` ("This match was made on an older
version of the game and can no longer be replayed.") and breaks nothing around it; the
device's own kept match still in progress says `VersionWords.oldSave` ("... can no longer be
continued.", the web's words) instead (`VersionWords.oldKept`).

- **A kept solo match** (a cold launch, PLAY THE COMPUTER) or **a finished one on its
  winner card**: the save's own files name its engine (`MatchSave.engineNamed`), else its
  snapshot (`engine.match`, engine 1.5 on); a snapshot that names none was made by 1.4 or
  older (`PitchSession.engineOf`). Not carried: `restore` throws `OldMatch` and changes
  nothing, the app drops the save and its trail and says the sentence, and PLAY THE
  COMPUTER opens the options card for a fresh match.
- **A shared match by its code or link** (a sealed pitch): the kept replay's `engine`;
  not carried shows the sealed card with the sentence and HOME.
- **A pitch's match on an engine not carried** (a rejoin, or a peer on an older build):
  the controller refuses it (`mayPlay`, the version card; docs/ONLINE.md "Engines in one
  room").

Tests: `SoloTrailTests` (`aKeptMatchOnAnOlderEngineIsRefused`,
`aFinishedMatchOnAnOlderEngineIsRefused`, `aSharedReplayOnAnOlderEngineIsRefused`),
`EnginesTests` and `VersionWordsTests`.

## The multi-engine plumbing left in place

The per-engine loader still works with an empty older set and could go in a follow-up:
`Engine.carried` (now the newest alone), `Engine(minor:)`, `Engine.bundledOlder`,
`EngineShelf` and the per-minor engines in `PitchController` and
`PitchSession.useEngine`, the online engine negotiation (`pitch.announce`,
`pitch.engineFor`, the version cards), `VersionLabel`'s "Also plays" line, the session's
fallbacks for engines before 1.5 (no `applyFrom`, `rebuild` or `slices`; the 1.0 raise
camera; no throw levels), the Minnesota scene's drawing, and the practice `setSurface`
call (`PitchSession.surface`), which no screen offers now. From engine 1.11.0 every pitch
is flat (`ground` answers `flat = true` with every height and slope 0), so the relief paths
could go too: `GroundMesh`'s heights and slope tone, and the `!flat` branches in
`PitchRenderer`, `PitchScene`, `GroundMaterial` and `Wood` (their tests draw the older
sloped fixtures in `Fixtures/ground/`).

## The neighbours' engine

The Tournament's and the Court's live neighbouring pitches run on a second Lua state of the newest
engine, `Engine.neighbours()` (`Engine.Role.neighbours`): the same bundle, the host's
clock `__kubbClock` set before the boot chunk, and none of the session's host calls, so no
match can start on it. Only `neighbours.*` calls go to it, on a queue of its own
(`TournamentNeighbours`, docs/RENDER.md "The Tournament's neighbours"). It is scenery and
belongs to no match.
