# A pitch is a link

Home → Play online → Start a pitch makes a random code. The lobby displays the
canonical HTTPS link, Copy and the system share sheet. Join a pitch accepts
the same link or its code. Both paths pass a PitchLink to the same entry point.
A shared link currently opens the website in a browser.

## From lobby to match

The socket opens when the player starts or joins a pitch. The host initializes
the lobby document. Presence sends the device's name, a generated one, as it is, and
the engines this build carries (`pitch.announce`, below). The lobby shows names, sides,
watchers, host and connection state. A member can join either team or sit out.
The player's name is the device's (`PlayerName`), picked in the lobby's You row (the name row, "Names" below) or in Settings; a change goes to the room at once (`profile`). A member sends no level (the computer's alone), but from engine 1.3 its throw, `me.throw` (Easy, Standard or Hard, the device's, `ThrowChoice`), which the lineup gives its player entry; the You row has the Throw row where the room's engine has throw levels, a change goes to the room at once (`profile(throw:)`), and each player's line shows theirs beside the name (" · Hard throw", Standard too, the web's; AGENTS.md "Levels are the computer's; a person has a throw"). Team capacity, the computer's levels and match options come from the engine. The host sets
options, invite-only or open access, and starts. An empty side plays as the
computer. The options offered are the `MATCH_OPTIONS` of the engine the next match
would run on (`PitchController.lobbyEngine`, the room's engine counting this member),
and every option is read through that engine's `optionsOf` (since 0.9: the five in
`options` and the engine's own `computer` and `scene` from the document's `settings`,
kubb-engine docs/PITCH.md difference 9), or `lobbyOf`'s `options` on an older engine,
which has no such call. The Kubbs row is not offered (`OnlinePitch.hiddenRows`, the web's HIDDEN_ROWS: the 1.0
design's scene decides the set); the room's stored set is left as it is, Classic unless an
older client chose another, and the match plays it. So on 0.9 the host sets Computer (the computer's level,
Beginner, Club or Pro) for the match; once a tester on 0.8 takes a seat, the row goes,
since a 0.8 match would not take it, and a 0.8 client's own writes keep the host's
setting. Scene (the engine's seven, first, from the lobby engine's `pitch.optionRows({ scene })`) is the host's too, written to
the document's `settings.scene` through the same `option` call the web makes; every
seat sees the lobby and the match in it, and the match's start carries it. It is
offered only while the next match's engine takes a scene, like Computer: on 0.8 or
0.7 the row goes and the match is drawn as the day, and a scene a client set stays in
`settings` untouched. An id this build does not draw is the day.

As on the web (`prefs.pitchOptions`), every lobby option the host picks is kept on the
device (`pitch.hostOptions`, one value per key; 0.4's lone `pitch.hostScene` is read
into it), and a new pitch this member hosts opens with them
(`PitchController.prepareLobby(options:)`). Only what that pitch's engine takes goes in
(`takenOptions`): a `MATCH_OPTIONS` key with one of its values (Computer from 0.9) and a
Scene row value where the engine takes a scene. Who can join is not kept, as on the
web. A pitch someone else hosts, or one that already has a document, is never touched.
An open pitch's host sends `open {seats, state}` when either changes, and a new host
sends it afresh (`open: null` when the pitch is invite only); the pitch server lists it
on `GET /open` while the host is there.

### Engines in one room

A match belongs to the engine major.minor it started on, for its whole life
(kubb-engine docs/PITCH.md "Engines in one match"), and the app negotiates the newest engine the host and every seated player carry.
App 1.4.0 carries 1.8, 1.7, 1.5 and 1.4 (docs/ENGINES.md). A pitch with app 1.3.0
can play Minnesota on 1.7. A pitch with App Store build 294 plays on 1.4 and uses
that minor's sender checks. A player who carries only 1.0 is asked to update.

- Presence is `pitch.announce`: `engines`, every major.minor this build carries, and
  the legacy `engine` written as the room's engine with the `+engines` mark
  (`"1.8+engines"`). The room's engine is `pitch.engineFor` counting this member;
  before the room is known it is the newest. It is announced again whenever the
  answer changes.
- The lobby asks `engineFor` (the host and the lineup; watchers do not count) and
  shows nothing about versions while there is an engine everyone carries. When there
  is none (a player on an older build, which carries no common minor, or on a newer one) the
  lobby says, kindly, that a player needs to update (`VersionWords.lobby`, the web's
  src/net/update-words.js and its docs/VERSIONS.md "What a pitch says"), never naming a
  version or anyone as at fault, and START is disabled (since 1.2.0's update check):
  - this device is the one without the room's engine: "This pitch needs the newest
    version of Throwing Wood. Update Throwing Wood to keep playing with friends.", with
    UPDATE (the App Store page) in the card's button row;
  - players on an older version (or naming none), to the host, by the lobby's names: "Ola
    needs to update Throwing Wood before this pitch can start." ("Ola and Per need ...");
    to everyone else: "A player here needs to update Throwing Wood before this pitch can
    start." ("Some players here need ...");
  - players on a newer version: "Ola has a newer version of Throwing Wood than this app.
    Update Throwing Wood to keep playing with friends. Until then, Ola can watch.", with
    UPDATE.
- START works the room's engine out again inside the document reducer, from the
  document and presence of that write, and refuses, writing nothing, when there is
  none or this build does not carry it; a refusal by the engine's own `startCheck`
  is the host's line: "Ola needs to update Throwing Wood before this pitch can start." A
  match is never started on an engine the app does not have.
- Entering a match (a document, a rejoin, a gap) runs it on the engine of its
  `match.engine`, checked by that engine's `mayPlay`. A match on an engine this build
  does not carry is refused and never played: the version card ("A newer version":
  "This pitch is playing on a newer version of Throwing Wood. Update Throwing Wood to
  keep playing with friends.", with WATCH and UPDATE; "An older version": "This match is
  on an older version of Throwing Wood, which this app no longer plays. You can watch it,
  and play the next one once everyone has updated.", with WATCH), which shows it from its
  snapshots as the web does.
- A seated guest whose host carries no engine this build does sees the same card.

The review pictures of the two cards (docs/review/online `newer` and `older`) are the
old rooms harness's and keep the earlier words until a pitch server harness makes them
again.

### Names

Every name on a pitch is a generated one (AGENTS.md "Names are generated"; the web's
docs/MULTIPLAYER.md "Names", PROTOCOL.md section 6a). A client is not proof, and a
check that reads only some of a snapshot's fields can always be got round (a forged
start can keep generated names in `opts.teams` and put typed text in `save.game.teams`,
which `restore` builds the match from), so the engine judges whatever arrives whole
(engine 0.13.4, `names.check` and `restore`'s strict door; kubb-engine docs/SESSION.md
"A match from outside"). `names.valid` stays the check for a single name (the name row,
the share card's name). Nothing shows a refusal's `from` or `text` (a forged path can
carry submitted text).

- **A member's and a team's name** (`PitchController.shownNames`, `nameOf`,
  `teamNameOf`): `names.check({ document, members })` of the lobby, kept while the
  document and members are the same. A member's name it refuses (or none) is "Player n",
  n its place on its side (as the engine's lineup numbers a player with no name; a
  watcher, its place on the pitch); a team's is "Team A" / "Team B"; a player of the
  match who has left is the match's own name for them, checked. The lobby, the turn line
  ("Player 2 throws"), the shouts and the version lines use it. In the lobby two members
  with one name are told apart, by the pitch's order: "Mighty Maple", "Mighty Maple II",
  "III" (`Names.apart`); the name itself is never changed.
- **A side of several** plays under a team name the host rolls when the side first has
  two players (`rollTeamNames`) and may change in its name row ("Team A's name"),
  written to the document's own top-level `teamNames` (`{"A": "Birch Batons"}`, the
  web's `setTeamName`; the engine's reducers keep a key they do not know). The lobby
  shows it under the side as PLAYS AS: the host's name row, everyone else the name. A
  side of one plays under its player's name (the engine's matchOptions).
- **START** checks every name first (`checkedLineup`: a player's name that fails is
  "Player n"; `teamNamed`: a side of several takes the lobby's team name, or one rolled
  then), so an honest host never starts a match the pitch server would refuse.
- **This member** sends only a generated name (`setMe`, `profile`); the pitch server
  drops any other. A write it refuses `bad-name` reads as any refused write: "The pitch
  did not take that. Try again." (the web's words).
- **A match's snapshot**, wherever it is adopted (`PitchController.begin`: a `start`,
  entering, a rejoin, joining part way, every resync): `names.check({ snap })`, then
  `restore` with `{ snap, names: "check" }`, which refuses it before anything changes. A
  refusal is `State.namesRefused` and `Stage.namesRefused`: "Cannot show this match" and
  "This match has a name the game did not make, so it cannot be shown.", with HOME; the
  match is never shown or played. The board adopts a snapshot through the strict door too
  (`OnlinePitch.restore`): a watch-only match on an engine this build lacks, which the
  controller hands over unchecked, is refused there, and the refusal belongs to that
  match (its `n`) through every refresh until another match or the lobby.
- **A shared match opened by its code** (a sealed pitch): its kept replay whole,
  `names.check({ replay })`, and its last snapshot through the strict door
  (`PitchSession.restoreFromOutside`), the same card on refusal. The app has no replay
  viewer, so it never calls `replayLoad` itself.
- **A share** (`ShareMessage.make`): the engine renames only a start its own options make
  (`renameStart`), and judges the renamed start and log (`names.check({ replay })`); a
  refusal is "This match did not pass the check, so it cannot be shared."

### Computer players

Engine 0.17 (kubb-engine docs/PITCH.md "Computer seats"; the owner, 2026-11-22: "in online
play we should be able to add computer players to the match, with a specified level. I may
have three friends and we want to play a team of three computers (two at club and one at
pro). Or we want to play 2 v 2 where Tyler and I each have a pro computer player as a
partner."). A team holds people and computer players together, six at most, each computer
at its own level. The web is the reference for every number and word (its docs/SYSTEM.md
"Computer seats", src/ui/lobby.js); the words are `SeatWords`.

- **The rules are the engine's.** The host's ADD COMPUTER (under each team, plain) calls
  `pitch.addComputer` with a generated player name nobody on the pitch has, from this
  device's own draw (`PitchController.addComputer`, the web's freshSeatName), at Club and
  last in the team's order; a seat's level bar (Beginner | Club | Pro) calls
  `setComputerLevel`, ↑ and ↓ and TO A / TO B call `moveComputer` (up and down to the
  document's place of the row beside it, across last in the other team's order) and REMOVE
  (quiet) `removeComputer`. Every refusal (a full side, a match running, not the host, a
  level a seat may not have) is the reducer's, which changes nothing. ADD COMPUTER and JOIN
  are off for a side of six, people and seats together, and the head counts both ("3 of 6").
- **The rows** (`OnlinePitch.roster`, from `lobbyOf`'s teams, in throwing order): a member
  as before, a seat as `SeatRow`: the host's three lines under a 2 pt ink rule (the name and
  " · computer", the level bar, the moves and REMOVE), everyone else's one line, "Bold Birch
  · computer · Pro". A seat's name shows only where `names.check({ document, members })`
  passes its `computers.<id>.name`, else "Computer" (`PitchController.seatName`). VoiceOver
  reads a seat as one group, "Bold Birch, computer, Pro, 2 of 3 in Team A", its controls
  "Bold Birch's level", "Move Bold Birch up", "Move Bold Birch down", "Move Bold Birch to
  Team B" and "Remove Bold Birch", ADD COMPUTER "Add a computer player to Team A", and each
  change the host makes is said once ("Bold Birch joins Team A at Club.", "Bold Birch now
  plays at Pro.", "Bold Birch moves up.", "Bold Birch moves to Team B.", "Bold Birch is off
  the team."; `OnlinePitch.seatNews`).
- **Kid.** With the Computer setting Kid every seat reads Kid in place of its level (its
  own level kept for when Kid goes) and the team says "Kid match: every computer plays as
  Kid." The Computer row is "An empty side plays as" (the engine's levels) while a side has
  nobody and no seat; with no empty side and a seat on the pitch it is "Kid match", Off |
  On (On is Kid, Off sets it back to Club); with neither it is not shown.
- **START.** `startCheck`'s refusals of the lineup itself (`why`: `person`, `size`,
  `level`) show the engine's `text` in the lobby's note (`PitchController.startRefusal`);
  the lobby stays a lobby. The engine's `engineFor` is asked with the document as it is,
  seats and all: from engine 1.0.0 a seat carries the pitch's engine, so `engineFor` leaves
  seats out of the players it asks (kubb-engine docs/PITCH.md "Computer seats";
  `ComputerSeatTests`). Engines 0.17 and 0.18 counted a seat as a player carrying none, and
  the app took the seats out first; that workaround went with them. A side of several, seats counted, plays under a team name.
- **The match.** Who acts is the engine's (`controlFor`, `mayAct`): the host's device runs
  every computer, a side's or a seat's, through its board's frames, and everyone else
  holds at the release and draws the action when it arrives; a person never acts for a
  computer partner. A team with a person raises and places by its people, a team of
  computers by itself at its strongest level. While a computer player throws, the header's
  line ends "· computer · pro" (the web's hud.js, its line lower case after the first word)
  and the name under it is "Bold Birch throws" (`actorDescription`; a side the computer
  plays whole still says "Computer throws"); a turn that opens with one says "Bold Birch
  throws first · computer · Pro" under the hand-off's line and on the watched turn's banner
  (`card.handoff.throwerCpu`). A computer's throw has no hand-off card, only the WATCH tab.
  `ComputerSeatTests` (the reducers, six a team, a lineup of computers refused, a 2 v 2
  with a pro partner each side in step between two controllers, every action stamped) and
  `ComputerSeatLobbyTests` (the phone host's lobby, and a phone joining a pitch that
  already holds seats, through to a computer player's throw).

## Telling a player to update

The owner, 2026-11-28: "we should make sure that Throwing Wood is able to push users to
update so we can push old Kubb Engines out ASAP." From 1.2.0 the app reads the site's
`/versions.json` (the web repository's docs/VERSIONS.md is its contract; its one source
is `IOS` in that repository's src/site/versions.mjs, set by the owner): the newest
version in the App Store (`ios.appStore`), the oldest that plays online
(`ios.onlinePlay`) and the oldest supported at all (`ios.supported`, null unless the
owner sets it). Builds before 1.2.0 (1.0.0 and 1.1.0) have no such check, and no update
prompt of any kind: what they show today is what they will show.

- **The ask** (`UpdateCheck`, KubbPitch AppUpdate.swift): at launch, on returning to the
  app and on PLAY ONLINE, at most every six hours after an answer it could read and 30
  minutes after one it could not, a plain GET of `PitchConfiguration.versions`
  (`https://throwingwood.com/versions.json`; on the simulator the web's preview on
  127.0.0.1, as reels) in an ephemeral session: no cookies, no cache, nothing about the
  player or the device. The last good answer is kept on the device (`update.versions`),
  so a launch offline says what the last one said. A file it cannot read (another
  `schema`, a version that is not `1.2.3`, a floor newer than the App Store's, more than
  16 KB, not JSON) or no answer changes nothing. Tests stub the fetch; none reaches the
  network (`AppUpdateTests`).
- **Three states** (`UpdateState.of`, this build's `CFBundleShortVersionString`), each in
  the app's voice (`UpdateWords`), taught where it matters (UpdateCards.swift):
  - older than `appStore`: home's play card leads with one quiet line, "A new version is
    out.", and a plain UPDATE; never in the way of play (a TestFlight
    build newer than the store's says nothing);
  - older than `onlinePlay`: PLAY ONLINE, and a pitch link, open one card, "Update to play
    online": "This version of Throwing Wood can no longer play online. Update Throwing
    Wood to keep playing with friends. You can still play the computer and practice.",
    UPDATE as go and HOME quiet; the computer and practice play on; a pitch already open
    is left to finish;
  - older than `supported` (only if the owner sets it; App Review's guidelines do not let
    an app stop working arbitrarily, so it is off by default): one card on launch, "Update
    to keep playing": "This version of Throwing Wood is too old to play. Update to keep
    playing.", UPDATE and nothing else.
- **UPDATE** opens the app's App Store page (`PitchConfiguration.appStore`,
  `https://apps.apple.com/app/id6836326990`), VoiceOver's hint "Opens Throwing Wood in the
  App Store".
- Review pictures: `UPDATE_REVIEW=available|online|keep` on the simulator shows a state
  without asking.

## Engine 1.4 on a pitch

- **The throw to go** (kubb-engine docs/PITCH.md "The throw to go"): a new pitch's host
  writes `togo: "on"` with the kept options when it makes the lobby
  (`PitchController.prepareLobby`; a host who last turned it off keeps it off), and writes
  it once more into a document that lacks it before START (a write by an App Store 1.0.0
  host drops it; `keepTogo`, the web's), never on a 1.0 lobby; the lobby shows the
  engine's Throw to go row. In the match each team throws its baton at
  once, blind: `controlFor {ctx, me, need}` names the batons this member throws, the
  release is sent at once (on 1.5 by commitment and reveal, "A match you do not have to
  trust") and nothing of it shows; the header reads "Your throw to go" while
  this device's baton is to throw, and "Throw to go" over "Waiting for <team>" (every team
  that owes one, joined by "and"; the web's "WAITING FOR <TEAM>") while the other's is to come, and the verdict plays when the second
  baton lands (the recording comes with it). No aim is cast or shown during it. Never in a
  Kid match or with no person on a side. A change of control (a stand-in for a team-mate
  who left) reads the need again, so the baton handed on can be thrown at once
  (`PitchSession.controlChanged`). A baton the pitch refused is thrown again from the
  pitch's head in the same match, after a resume and after a full `state` alike.
- **Raising in any order**: any player on the raising side may raise any lying kubb; a
  refusal "not lying" (a team-mate's raise landed first) draws the need again. AUTO sends
  `{type: "raise", kubb}` for the kubb picked, on the engine's end (a raise naming no kubb
  would stand the engine's first instead; the web's game.raise).
- **The view from one side**: a player's board sees its own team's throws from alongside
  (the thrower's camera) and the other team's from the end camera at its own end
  (`setView {side}` with this member's side), but for a throw it aims for the other side
  (a host standing in for a player who left), which is seen from the thrower's end, since
  the aim calls take the thrower's frame; the view goes back after it. A raise by hand it
  makes for the other side is seen from the raiser's side too (engine 1.4.1's held raise
  camera stands over the group from there; the web does not do this yet). The other side's
  throw is drawn from the engine's `showAt` pieces, in this side's frame. Watchers keep the
  wide view and the free camera. A pitch on engine 1.0 (an App Store 1.0.0 player in it)
  has no side view: every throw there is seen from its thrower's camera, as before 1.4.
  `OnlineSideViewTests` hold the side view through another member's throw arriving as an
  action and through a resync.
- **The computer's speed** is solo only: on a pitch every member watches the same pace.

## A match you do not have to trust

Engine 1.5.0 (kubb-engine docs/SESSION.md and docs/PITCH.md "... you do not have to
trust", its docs/CLIENTS.md "1.5 on top"). A security review proved that on a shared pitch
one member could throw or resign for the other team, throw what no dial could make, forge
the computer's throw as host, replace the match with a made-up one through the head
snapshot, and see the other side's baton to go before choosing its own. On a pitch whose
match plays on 1.5 (`Engine.checksSharedMatches`; feature-detected from
`engineVersion().features`, never by comparing versions) `PitchController` does this:

- **Every action another member sends** goes through the session's `applyFrom` (in
  `PitchController.remote`): `from` the relayed `act` frame's `m`, `ctx.host` the host as
  of that frame (the last `host` this member heard; on a resume's replayed actions, every
  member who has been host during the match, `hosts`), and `check: true`, which holds a
  person's throw and baton to go to what the dial can make and makes the computer's throw
  again and compares it exactly. The hash comparison stays after it. This member's own
  actions go through `applyFrom` with its own id (`applyOwn`), so it never sends what every
  other engine refuses. A throw's `launch.tip` (the square arrival) is the engine's: the
  app passes every action as the engine's JSON text and never builds or copies one field by
  field (the board, the controller, the pitch's `act`, the kept trail, a feedback report
  and a share all carry it as it came; `TrustTests` checks it on the wire).
- **Out of step.** A refusal (`ok: false`, `refused`, `why`), a hash that differs after an
  action, or a state the pitch offers that cannot be made again from the match's start, is
  not a resync: the match is out of step (`PitchController.State.outOfStep`,
  `outOfStep: OutOfStep` with its kind, sender, the engine's `why`, `refused` and the
  action's `seq`, and `OutOfStep.diagnostic` in `lastError`). The engine stays on the last
  good state, nothing more is sent for the match, and the pitch screen shows a card
  (`OnlinePitch.Stage.outOfStep`) in the web's words (its src/ui/out-of-step.js): "Out of
  step"; a player's "This match is out of step. Wait for the host, or leave the pitch." with
  WAIT (the match on its last good state under "THIS MATCH IS OUT OF STEP.") and LEAVE THE
  PITCH; the host's "This match is out of step. You can take a player off this pitch, start
  a new match, or leave." with TAKE OFF <NAME> (the member whose action was refused), NEW
  MATCH (back to the lobby) and LEAVE THE PITCH. What was refused stays in the diagnostics
  (`OutOfStep.diagnostic`), not on the card, as on the web. The words are in one place,
  `TrustWords` (KubbRenderer/TrustWords.swift).
- **Never adopt a head.** A match's start is made again from its own options (`rebuild`
  with `start`, `h0` and an empty log: `checkStart` refuses a match part way or finished
  handed as a start), and the match keeps its whole log from there (`log`, each action with
  its sender and hash). A full `joined` or `state` for the same match is made again from
  that start and the log the member holds and taken only when the rebuilt hash and snapshot
  are the head's (`rebuild` with `head`, `use: true`); otherwise out of step, on its own
  state. A head past the actions this member holds (away for more than the pitch resumes)
  cannot be checked until the pitch sends the log with a full resync (the pitch server's
  revision 2), so today it is out of step too. A member that joins a running match part way
  holds no log: a watcher watches it from the head through `restore`'s strict door (`{ snap,
  names: "check", strict: true }`), seated as no side; a player of that match does not play
  it (out of step, "This phone joined it part way ..."), and plays from the next match. The
  app's own resync decision is `adoptJoin` (the pitch server's frames, not the engine's
  document sync), so `pitch.decide` is not called; its `verify` answer, "rebuild" for
  "adopt", is what `adoptJoin` does. Every snapshot from someone else is restored with
  `strict: true` on 1.5 (`Names.checkedRestore(_:strict:)`).
- **The blind throw to go.** The host starts a pitch match with the throw to go on with
  `togoBlind: true` when the match's engine lists `togoBlind` (`PitchController.build`), so
  every member's engine plays commit and reveal. The board's release of a baton to go
  returns `held`; the board seals it (`togoSeal` with `TogoSalt.fresh()`, 16 bytes from
  `SecRandomCopyBytes` as 32 lowercase hex characters, fresh each time;
  `PitchSession.onlineSealed`) and hands the commitment and the reveal to
  `OnlinePitch.submitTogo`, which sends the commitment (`PitchController.take(_:reveal:)`)
  and keeps the reveal in the controller and, before the commitment is sent, on the device
  (`PitchRevealStore`, `KeychainPitchReveals`: one Keychain item per pitch, this device
  only, never in iCloud or a log), so an app closed between the commitment and the reveal
  still reveals when it comes back; it goes once its baton is in or its round is gone. `PitchController.sendReveals` sends each reveal once every person's side has
  committed (or thrown, or is the computer's), applied here first; one the pitch refused
  for its place is sent again on the new head. While the other side's commitment is to
  come the header reads "Waiting for <team>" as before.
- An engine advertising `snapshotTransfer` can send an oversized action head
  within the server’s advertised snapshot budget. The controller keeps its
  canonical snapshot for display and rollback. The receiving engine restores
  and checks a compact head against the same canonical state and hash.