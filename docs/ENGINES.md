# Engines the app carries

## The rule

An engine is carried only while we decide it is supported, never because it was once
released (the owner, 2026-11-21: "Let's force all clients to the most recent engine. We
should only support engines that we decide are worth supporting not just ones that have
published so that we can push players to the new engines.").
App 1.6.0 carries the five minors below. The web carries up to four as recorded in its
`docs/ENGINES.md`. The app retains 1.4 for old local saves and direct iPhone pitches.
A current browser cannot join a match already playing on 1.4.

| Engine | Reference corpus | Why the app carries it |
| --- | --- | --- |
| 1.9.1 | 1.9.0, 34 matches / 1,353 actions | New solo, practice and shared matches between 1.9 clients. Sand on Beach retains impact depressions and raised rims that affect later throws. |
| 1.8.1 | 1.8.0, 33 matches / 1,334 actions | App 1.5.0, internal TestFlight build 371, and App 1.4.0, build 359. Nine scenes, seeded terrain, Court boards, Mars rocks and grass that retains settled wear. Beach keeps its original footprints. |
| 1.7.0 | 1.7.0, 29 matches / 1,162 actions | App 1.3.0, internal TestFlight build 319. Matches on this minor retain their original terrain and Minnesota scene. |
| 1.5.0 | 1.5.0, 29 / 1,173 | App 1.2.0, build 306. It was uploaded for outside testers. Their availability remains unconfirmed, so the web and iPhone retain the minor. |
| 1.4.2 | 1.3.0, 21 / 886 | App 1.1.0 build 294 used the compatible patch 1.4.1. Retained for local saves and iPhone pitches. |

Patch 1.9.1 transfers only changed terrain detail rectangles after a landing. It shares the 1.9.0 corpus and match hashes.

Patch 1.8.1 supplies the absolute height and orientation of watched placements. It shares the 1.8.0 corpus and match hashes.

The newest common minor plays a shared pitch. A kept match or replay that names engine
1.0 now gets the existing old-match message. App 1.0.0 (build 260) was replaced on the
App Store by build 294. Released 1.3.0 still carries engine 1.0. The scene row comes
from the negotiated engine, including Minnesota on older pitches and Snow on 1.8.

The decision lives in `TAG` and `OLDER` in `scripts/vendor-engine.sh`. Earlier decisions
are recorded here. 0.9, 0.8 and 0.7 went on 2026-11-21 (app 0.8); 0.13 went with app 0.10, which moved
straight to 0.15; no iPhone build shipped 0.10 to 0.12 or 0.14. 0.15 went with app 0.11 on
2026-11-22: 0.16 shares no match with it (a person's default throws and the drive move the
hashes), so a kept 0.15 match says `VersionWords.oldMatch`. 0.16 went with app 0.12 on
2026-11-22, which moved straight to 0.18 (no iPhone build carried 0.17): 0.18 shares no
match with 0.16 or 0.17 (the computer's drive and the baton's blow move the hashes), so a
kept 0.16 match says `VersionWords.oldMatch` too. 0.18 went with app 1.0.0 on 2026-11-22
(the owner: "lets move all four projects to version 1.0.0 and tag those releases. We will
use that version to submit to the App Store as well."): 1.0 shares no match with 0.18 (the
seat and pairRoll move every golden hash), so a kept 0.18 match says
`VersionWords.oldMatch` (`SoloTrailTests`). 1.4 came with app 1.1.0 on 2026-11-26 and 1.0
stayed beside it (above). 1.5 came with app 1.2.0 on 2026-11-28, and 1.4 (moved to its
patch 1.4.2) and 1.0 stayed beside it. 1.7 came with app 1.3.0 (there is no engine 1.6),
and 1.5, 1.4 and 1.0 stayed beside it, for the builds then in use. App 1.6.0 adds 1.9
for new games and keeps the four minors carried by App 1.5.0.

A match still belongs to the engine it was started on, its `match.engine` major.minor,
for its whole life (kubb-engine docs/VERSIONING.md), because a new minor can change how a
throw goes. So a match made on an engine this build does not carry is never played,
replayed or reopened on another one: the app says so in one sentence and nothing around
it breaks ("Looking back at a match" below).

## Vendoring

| Folder | What |
| --- | --- |
| `ThrowingWoodKit/Sources/KubbEngine/Engine/` | the newest (`TAG`) |
| `ThrowingWoodKit/Tests/KubbEngineTests/Fixtures/golden/` | its golden driver and corpus |
| `ThrowingWoodKit/Sources/KubbEngine/Engines/<major.minor>/` | each of `OLDER`, laid out the same way |
| `ThrowingWoodKit/Tests/KubbEngineTests/Fixtures/engines/<major.minor>/golden/` | each older one's corpus |

`scripts/vendor-engine.sh sync` writes every one from its own tag; `check` verifies each
against its own `engine.json` and corpus, fails on an engine folder `OLDER` does not
name, and fails unless `Package.swift` copies `Engines` as a resource exactly when
`OLDER` names an engine. None is ever edited. `GoldenTests` plays every carried engine's
corpus (`pinnedCorpora`).

`sync` also writes `OLDER` as compiled code, `Sources/KubbEngine/Supported.swift`
(`Engine.supportedOlder`), and `check` fails unless it matches. `Engine.carried` takes an
older engine from the bundle only when that list names it, because a built bundle can
outlive the change: SwiftPM never removes a resource folder that Package.swift stopped
copying, so a cached or earlier build kept 0.9, 0.8 and 0.7 in
`ThrowingWoodKit_KubbEngine.bundle` after they were dropped (CI, 2026-11-21). `check`
also fails on such a stale bundle in a local build (`ThrowingWoodKit/.build`, `build/`),
`GoldenTests.theBundleHoldsOnlyTheSupportedEngines` says so in a test run, and CI removes
the built resource bundles after restoring its cache.

## Carrying an older engine again

The machinery stays, so supporting an older minor again is a decision and three edits,
not new code: its tag in `OLDER`, `.copy("Engines")` on the KubbEngine target in
`Package.swift` and its corpus in `pinnedCorpora`, then sync. The app already loads one:

- `Engine.carried` lists the bundle's engines newest first (`Engine/`, then any
  `Engines/<major.minor>/`), `Engine(minor:)` makes one, and each is a Lua state of its
  own, made the first time something needs it (`PitchSession.useEngine`, `EngineShelf`
  in `PitchController`).
- Online, the member announces every engine it carries (`pitch.announce`), the room's
  engine is `pitch.engineFor` of the host and the players, START stamps the match with it,
  and each match plays on its own engine (docs/ONLINE.md "Engines in one room").
- The negotiated engine supplies the scene choices. If its option card marks the lobby's
  saved scene unavailable, the lobby shows its explanation and keeps the scene picker
  open. START becomes available again when the host chooses a supported scene.
- A kept solo match resumes on the engine its own files name. A shared match uses the
  engine named by its kept replay, with the snapshot's engine as a fallback.

The session's older-engine fallbacks (no `aim.controls` before 0.9, no `optionsOf` or
`computer` option before 0.9, no scene before 0.9) stay with it, as do 1.0's: no
`THROW_LEVELS`, no `togo` option, no `need.lying` or `need.camera`, no `setView`, `cpuPlay`
or `frame {speed}`. The bridge says `pitch.`, which only 0.13 on answer, so an
older engine carried again would need its old spelling, `room.` (kubb-engine
docs/VERSIONING.md 0.13.0, "The pitch rename").

## The neighbours' engine

The Tournament scene's live neighbouring pitches (engine 0.15.1; their sounds' `hits` and
`landing` from 0.16.0) run on a second Lua state
of the newest engine, `Engine.neighbours()` (`Engine.Role.neighbours`): the same bundle,
the host's clock `__kubbClock` set before the boot chunk, and none of the session's host
calls (no `useTune`, no `setClient`), so no match can start on it. Only `neighbours.*`
calls go to it, on a queue of its own (`TournamentNeighbours`, docs/RENDER.md "The
Tournament's neighbours"). It is made the first time a Tournament match opens the field
and never under Reduce Motion, and it follows the newest engine: it is scenery and belongs
to no match.

## Looking back at a match

A match made on an engine this build does not carry cannot be replayed here. Every place
one can be opened says it in the same sentence, `VersionWords.oldMatch` (the web's
`OLD_REPLAY`): "This match was made on an older version of the game and can no longer be
replayed."

- **A kept unfinished solo match** (a cold launch, or PLAY THE COMPUTER): the save's own
  files name its engine (`MatchSave.engineNamed`: the trail, then the finished-match
  file, each only when it holds the save's hash, FNV-1a of the snapshot, so no engine is
  needed to read it). On an engine not carried, `PitchSession.restore` throws `OldMatch`
  and changes nothing; the app drops the save and its trail (`MatchSave.dropOld`), says
  the sentence over the screen, and PLAY THE COMPUTER opens the options card for a fresh
  match. A save nothing names (a build before the trail, or a trail lost) plays on the
  engine its snapshot names (engine 1.5.0: a snapshot names its own engine,
  `engine.match`); one that names none was made by 1.4 or older, which 1.5 refuses to
  restore, and plays on the newest carried engine before 1.5, 1.4, as it played on the
  build that made it (`PitchSession.engineOf`). A kept 1.4 match from app 1.1.0 (its trail
  names 1.4.x) keeps playing on the carried 1.4, without 1.5's square arrival; the next
  match is on 1.5.
- **A finished solo match reopened on its winner card**: the same, through its
  finished-match file, which goes with it. Its share is refused too
  (`shareableMatch` needs the finished match's engine to be the session's).
- **A shared match opened by its code or link** (a sealed pitch): the kept replay's
  `engine`; one not carried shows the sealed card with the sentence and HOME, and no TRY
  AGAIN (`SealedPitch.Phase.old`). A carried engine can also refuse a scene. The shared
  match shows that engine's explanation. The Minnesota scene still opens on a carried
  engine that offers it.
- **A pitch's match on an engine not carried** (a rejoin, or a peer's START from an older
  build): the controller refuses it (`mayPlay`, the version card); see
  docs/ONLINE.md "Engines in one room".
- **A highlight reel** is made by the server, which answers `engine` ("another version")
  as before.

The tests: `SoloTrailTests` (`aKeptMatchOnAnOlderEngineIsRefused`,
`aFinishedMatchOnAnOlderEngineIsRefused`, `aSharedReplayOnAnOlderEngineIsRefused`,
`theSavesHashIsTheEnginesWithoutAnEngine`), `EnginesTests`
(`aPlayerOnAnOlderEngineIsNamedAndNothingStarts`, `aMatchOnAnOlderEngineIsNeverPlayedHere`)
and `VersionWordsTests`.
