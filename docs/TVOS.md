# Throwing Wood on Apple TV

The Apple TV app is a watch-only client of a shared pitch: the TV shows the match, and the
players throw on their own phones with the iPhone app or the web (the owner, 2026-12-01:
"The show on tv and throw with your phone is exactly right!" and "don't even try the phone
as a controller step. Just make it an observer for the pitch and the players play on their
phone."). The TV has no throw controls of any kind: no remote throwing, no game controller,
no phone-motion controller. It changes nothing about how the iPhone app throws.

It is the `ThrowingWoodTV` target and scheme in the iPhone project, tvOS 26 and later,
bundle id `com.throwingwood.app` like the iPhone and visionOS apps (one App Store record).
Everything about the pitch is the kit's: `OnlinePitch` (KubbRenderer) with its controller,
client, engine and board, the same Lua engine as every other client, the renderer's
picture and its scenes, and `PitchAudio` for the knocks. The app adds only its screens.

## The screens

- **Start.** Two things, big: START A PITCH FOR THIS TV and WATCH AN OPEN GAME. The remote
  moves the focus; SELECT presses.
- **Hosting.** The TV makes a fresh pitch (a 12 character code, `PitchLink.fresh`) by
  joining it as a player with `create`, as the other clients make one. It shows the join
  link as a QR code, the code in fours, and `throwingwood.com/p/<code>`, and the lobby
  filling in: each team with its players' generated names and its count ("3 of 6"), and
  who else is on the pitch. Each team has ADD COMPUTER ("Computer players", below). START
  MATCH takes the focus as soon as a match can start, and the line beside it says what
  START will do. LEAVE PITCH is under the join card. The Scene row is the lobby's, the
  engine's choices, and under it the Computer row when there is one.
- **The match.** The pitch full screen through the engine's own cameras: the thrower's
  view, which follows each throw from the thrower's end to where it lands, and the end and
  raise cameras between throws (Play/Pause on the remote switches to the engine's wide view
  of the whole pitch and back). Over it, a broadcast's few things: the score bug (each
  team's name and its base kubbs standing, the throwing side underlined), the thrower's
  lower third (generated name and "Turn 4 · baton 2 of 6"), the hand-off as a lower third
  ("Lucky Larch’s turn · They throw 6 batons."), the flag a throw ends on, and the pitch's
  address so anyone in the room can join or watch.
- **Instant replay.** A notable throw (two kubbs or more down at once, or the king knocked
  over; `ShotReplay.notable`) is played again once it has come to rest, at 0.4 of its
  pace, under REPLAY and its flag. Nothing is computed again: `ShotRecorder` keeps the
  shown time and the engine's camera of every frame of the throw as it was first shown,
  and the replay poses the pieces from the throw's own recording at each frame's time, so
  it is the same throw, frame for frame, with the engine's own slow motion still in it and
  its knocks heard again at the slower pace. A new throw always cuts a replay short. A
  throw seen in the wide view, a throw to go and any throw under Reduce Motion are never
  replayed.
- **The winner card.** "<Team> wins" with the engine's line, LEAVE PITCH, and, when this TV
  is the pitch's host, PLAY AGAIN HERE, which takes the pitch back to its lobby with the
  same people on the same teams (the lobby's `backToLobby`).
- **Watch an open game.** The pitch server's open games list (`GET /open`, every 30 s while
  it shows), a WATCH row each, and a field for a code that is not listed. The TV joins as
  an observer (`role: "observer"`, a member id of its own), sees the lobby read-only
  between matches and the match as above.

Scenes look and sound as the other Apple clients draw them (the renderer's scene, skin and
effects; Black & White one bit). The TV draws no wear, craters or footprints of its own.
Reduce Motion calms the effects as on the iPhone, holds the end camera through a throw and
turns replays off.

## Hosting against the protocol as written

Nothing in the protocol or the server changes. The pitch server makes the first **player**
on a pitch its host, and an **observer** can neither make a pitch (an observer's join to a
code nobody has used is refused `no-pitch`) nor ever be host (PROTOCOL.md sections 3, 3a
and 4). So the TV that starts a pitch joins as a player and never takes a side: a member
with no team. That makes it the host, which is what the room needs:

- The host starts matches. START MATCH on the TV is the lobby's START, with the lineup and
  checks the engine makes (`lineup`, `startCheck`). The host runs no engine check on itself,
  so the match plays on the TV's engine; every phone must carry the same major.minor, as on
  any pitch.
- A lineup with one team empty plays the computer on that side (the engine's lineup `cpu`),
  so one phone is enough for a match: one person on Team A and nobody on Team B starts a
  match against the computer, and the TV throws for it. The computer's throws are the
  host's, as for any computer side: the TV makes them, through the kit's controller,
  exactly as an iPhone host does. That and the computer players below are the only acting
  the TV ever does, and they need no input.
- PLAY AGAIN HERE is the host's `backToLobby`. Computer players stay in their seats.

## Computer players

The owner, 2026-12-02, after hosting on a real Apple TV: "we need the apple tv app to have
the ability to add computer players to a side so it works even for a person to do 1 player
versus computer ... Allow it multiple times so you could add multiple computer players to
either side." The TV host has the iPhone host's computer seats (AGENTS.md "Computer
players", docs/ONLINE.md), through the same kit calls (`OnlinePitch.addComputer`,
`seatLevel`, `moveSeat`, `removeSeat`) and so the same lobby writes and engine reducers.
Nothing in the protocol or the server changes, and the TV decides no rule of its own.

- **ADD COMPUTER** at the foot of each team: a computer player last in that team's order, at
  Club, with a generated name, shown on the card as everyone sees it ("Patient Pine ·
  computer · Club"). Press it again for another. A team holds six, people and computers
  together (the engine's `TEAM_MAX`); a full team has no ADD COMPUTER, and its count reads
  "6 of 6".
- **A seat's card.** Move the focus onto a computer player and press SELECT: Play at
  Beginner, Club or Pro (the engine's seat levels; the one it plays at says "(now)"), Move to
  Team A or B while that team has room, Remove, Cancel. On a Kid match the levels are not
  offered, as on the iPhone (every computer plays as Kid).
- **The Computer row**, under Scene, is the iPhone's: "An empty side plays as" (Kid,
  Beginner, Club, Pro) while one side has nobody, or "Kid match" Off / On when no side is
  empty and a computer player is on the pitch.
- **What START does**, in the line beside it (`TVLobbyWords.startLine`, held by the kit's
  tests): "The computer plays Team B at Club." for an empty side; "The TV throws for the
  computer players. Everyone else throws from their phone." with computer players on the
  teams; "Everyone throws from their phone." with people only. A match needs at least one
  person (the engine's `startCheck`, "A match needs at least one person."): computers on
  both sides with only watchers is not a match the engine starts, so START MATCH stays off
  and the line says so, with "Join a team on your phone." (`OnlinePitch.lineupRefusal`).
- Phones that join later take a side as on any pitch, beside the computers, while it has
  room.

The remote: the teams are focus sections, so the focus moves within a team before it leaves
it, and DOWN from either team's ADD COMPUTER lands on START MATCH (its row is a focus
section the screen's width). A computer player's row draws its own focus (paper and an ink
line) instead of the system's halo, which covered the rows round it.

The pitch server's host rule (the hardened server of 2026-12-02: a host who plays no side may
act only while some side is the computer's or has none of its people connected, a computer
seat beside people counting) lets the TV throw for a computer player on a side whose people
are all connected: a match with any computer seat in it is always open to the host.

Notes for the web repository (nothing here needs a change; these are what a sideless host
makes awkward):

- If the TV sleeps or loses its connection for more than the host grace (15 s), the host
  passes to the earliest-joined connected phone, as PROTOCOL.md section 4 says; the TV comes
  back as the same member, a player with no side, and is no longer host. START and PLAY
  AGAIN HERE are then on the new host's phone.
- The host acts for players who have gone. A sideless TV cannot throw for an absent phone
  (it has no controls), so a match with a player away waits for them to come back, or for
  the host to pass to a phone.
- Phones list the TV as a lobby member with no team (its own generated name, "host"). The
  web's lobby could one day word a sideless host as "the screen", but nothing breaks.

## Staying connected

The TV may sit for hours. The screen never dims or sleeps while a pitch is shown
(`isIdleTimerDisabled`). When the Apple TV sleeps or the app goes to the background the
pitch connection closes (`OnlinePitch.background`), and on return the app reconnects as the
same member: the same player id and key (Keychain) for a pitch it made, the same observer id
for a pitch it watches. The kit's client reconnects through a dropped connection with the
web's timings. A pitch that ends or expires shows what happened ("No game here", "Taken off
this pitch") with BACK. The remote's Menu leaves the pitch.

## Run it

Open `ThrowingWood.xcodeproj`, pick the **ThrowingWoodTV** scheme and the **Apple TV 4K
(4th generation)** simulator, and run. A simulator build plays on this Mac's local pitch
server (127.0.0.1, `PitchEndpoints`), never production; a device build plays on the live
pitch server. Shut the simulator down afterwards (`xcrun simctl shutdown all`).

From the command line:

```sh
xcodebuild -project ThrowingWood.xcodeproj -scheme ThrowingWoodTV \
  -destination 'generic/platform=tvOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## Verify

The kit's tests (`swift test --package-path ThrowingWoodKit --filter ShotReplayTests`) pin
which throws are replayed and that a replay is the throw that was shown, frame for frame,
slower, ending on the recording's last pose, with the match untouched.

The cross-play test plays a real match on this machine. The TV hosts a pitch on the web
checkout's in-memory pitch server and api, a Playwright browser joins Team A and throws
every throw of its side with an honest swing, and the TV plays the computer's side as the
host. After each action the browser commits, the TV's board must show the very same hash.
Midway the test sends the app to the background for five seconds (the remote's Home, as
the Apple TV sleeping) and brings it back: it must rejoin as the same member and show the
next action at the browser's hash. At the winner card it presses PLAY AGAIN HERE and
expects the lobby. Everything is on 127.0.0.1.

```sh
# the web checkout's dependencies and a built site (node tools/build.mjs there)
node tools/tv-crossplay.mjs /path/to/kubb.thingelstad.xyz 4422 8897 18553 [--resign-after 16]
# in another terminal, with the Apple TV 4K (4th generation) simulator
TEST_RUNNER_TV_BROWSER_PEER=18553 TEST_RUNNER_TV_SITE_PORT=4422 TEST_RUNNER_TV_ACTIONS=12 \
  xcodebuild test -project ThrowingWood.xcodeproj -scheme ThrowingWoodTV \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation)' -parallel-testing-enabled NO \
  -only-testing:ThrowingWoodTVUITests/CrossplayTests
```

`TEST_RUNNER_TV_COMPUTERS=B,B` (or `A,B,B`) has the TV add those computer players with the
remote once the browser is on Team A, so the browser plays against (or beside) computers the
TV runs, every action still at the browser's hash. `LobbyComputersTests` needs only the
helper's pitch server: it adds a computer to Team A and six to Team B with the remote,
checks that the sixth takes ADD COMPUTER away and that START stays off with computers alone,
opens a seat's card, sets Pro and removes it. The kit's `ComputerSeatLobbyTests` hold the
same rules without a simulator (a sideless host to six a team, the seventh refused, a
sideless host running computers on both sides beside one phone, hash for hash, and the
seats kept through `backToLobby`).

`TEST_RUNNER_TV_SHOTS=<dir>` saves screenshots as it goes (start, hosting, the match every
few seconds, a replay, the winner card); with `--resign-after N` and
`TEST_RUNNER_TV_UNTIL_OVER=1` the browser resigns after N actions so the winner card shows.
A Debug build's `TV_REPLAY_ANY=1` replays any throw that knocks something down, for review
pictures only. Stop the browser helper with Ctrl-C and start it again for every run.

Regenerate the layered icon and the Top Shelf picture with
`swift run --package-path ThrowingWoodKit make-app-icons --tvos`.

## Distribution

`scripts/testflight.sh --tvos` (DISTRIBUTION.md "The Apple TV build"). Uploads, tester
groups and review submissions are the owner's.

The team has no Apple TV registered, so there is no tvOS development profile: the TV
archive is built unsigned and signed for the App Store at export, which needs no device,
and the script checks the signed `.ipa` (its bundle id, no `get-task-allow`, and any
entitlement the target declares) before it uploads. The target declares no entitlements
(no associated domains: the TV opens no links). Its layered icon and Top Shelf pictures
are in its asset catalog (`App Icon & Top Shelf Image`), and its Info.plist is
`Config/Info-TV.plist`.

## Living-room playtest (TV and two phones)

About fifteen minutes. One Apple TV with the TestFlight build, two iPhones with the iPhone
app (or one phone and a laptop browser).

1. On the TV, choose **Start a pitch for this TV**. Check from the couch that the QR code,
   the code and the address are readable, and that the lobby shows the TV's own name with
   no team.
2. Scan the QR code with the first phone. It opens the pitch in the app; pick Team A. Watch
   the name appear on the TV. Press **Start match** with only one phone in: the computer
   plays Team B. (Or first press **Add computer** on Team B once or twice: the TV runs each
   computer player.) Throw a few batons and watch each throw follow on the TV, and the score bug
   change when a base kubb falls. Is the TV's picture clear across the room?
3. Leave the match (the phone's menu, Resign) and on the TV choose **Play again here**. Join
   with the second phone on Team B. Start. Hand the phones back and forth between turns:
   does the TV make it clear whose turn it is and who throws?
4. Try for a double. When two kubbs go down at once, the TV should play the throw again,
   slower, under REPLAY. Is the replay worth the wait, and too long or too short?
5. Put the Apple TV to sleep mid-match from the remote (hold the TV button, Sleep), throw
   once on a phone, and wake the TV. It should come back to the match on its own within a
   few seconds. Note whether the phones had to start the next match themselves.
6. Leave the TV on the winner card for ten minutes. The screen should not dim.

Tell the owner's notes which camera moments felt wrong, which words were hard to read from
the couch, and anything that made a player look at the TV for help and not find it.
