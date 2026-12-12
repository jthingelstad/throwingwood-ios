# A pitch is a link

Pick a pitch → NEW PITCH makes a random code (from 3.0, the api makes it:
"Making a pitch" below). Pick a pitch (3.0 polish) is the home: the Backyard and one
ranked list of pitches; docs/RENDER.md "Home: Pick a pitch" and "Pick a pitch" below. The lobby displays the
canonical HTTPS link, Copy and the system share sheet. JOIN WITH A CODE accepts
the same link or its code. Both paths pass a PitchLink to the same entry point.
A pitch link (`https://play.throwingwood.com/p/<code>`, the game's host since the owner's
choice of 2026-12-04; `https://play.throwingwood.com/p/<code>`, which earlier builds gave, is
still read and redirects in a browser) opens the app where it is installed
(`applinks:play.throwingwood.com` and `applinks:throwingwood.com`, `onOpenURL`;
docs/UNIVERSAL-LINKS.md), and the web game in a browser where it is not.

### Arriving (2.1.2, the Arriving board; the web's #342)

- **Join with a code** (`JoinCodeRows`, `JoinCode`, `JoinWords`): from 3.0 polish a code
  or link typed in Pick a pitch's field joins at once (`FieldIntent`); JOIN WITH A CODE
  stays where a pitch is not found, one screen that takes the whole code as the host read it
  out ("k7q2 xbm4 9hft": spaces, dashes and capitals left out) or a pasted link (the code
  after `/p/`, whatever text comes with it). It shows "Pitch K7Q2XBM49HFT" as soon as it
  reads as one, and JOIN opens that pitch. A pitch link with more (`?observe=1`, one game's
  `#n`) is taken as it is. Anything else says "No pitch with that code. Check the letters,
  or paste the whole link." under the field, once the field is left or JOIN pressed, and
  keeps the letters. CANCEL goes back to where it was opened. A pitch's not-found card
  offers it as JOIN ANOTHER.
- **The welcome** (`WelcomeCard`, `WelcomeWords`): a device that has never thrown (no
  `pitch.throwsMade`, the web's `firstVisit`), arriving to play on someone else's pitch,
  sees the pitch first in the lobby's place: its scene's picture, "YOU'RE INVITED · PARK",
  the pitch's name as its title (on a pitch with no name, "<host> invited you to a game of
  kubb"), "<host> asked you to throw wood on their pitch.", who is already on a side
  ("Brave Birch · Team A", bots by name), the landing page's two sentences on kubb, "You'll
  play as" over the name row with CHANGE, JOIN THE GAME (the lobby), and the quiet JUST
  WATCH (the same pitch as an observer) and HOW TO THROW (the how-to, then the welcome
  again). The host who made the pitch, an observer and a device that has thrown go
  straight to the lobby; arriving mid-match, the match takes the screen. A simulator review
  shows it with `FIRST_VISIT=1`.

## From lobby to match

**Fewer boxes** (2.1.2, the web's #332, its docs/SYSTEM.md "Fewer boxes"): outlines are
for things you press. A group is rows with a hairline between them (`Rule`,
`hairlineRow`: ink at 20%, 2 pt), or a band, never a card inside a card. The lobby's
teams are two columns with a hairline between them, each team's label a band of its
colour with the count, its people and bots under it and JOIN and ADD BOT at its foot;
with a bot on the pitch they stand one over the other, the hairline across, so a seat's
row has the card's width. A member's row puts YOU and HOST (`Tag`: a tint, no line)
beside the name, or under it in a narrow column, and the throw and card's words under
that. The lobby's option rows, a seat's row, Playing now's rows and the watch card's
rows have hairlines; the watch card names a team's bots as well as its people.
`REVIEW_SEATS` (`A`, or `bot` for a Club bot on Team B too) with `ONLINE_REVIEW=share`
seats them for a picture.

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
setting. Scene (the engine's nine, first, from the lobby engine's `pitch.optionRows({ scene })`) is the host's too, written to
the document's `settings.scene` through the same `option` call the web makes; every
seat sees the lobby and the match in it, and the match's start carries it. It is
offered only while the next match's engine takes a scene, like Computer: on 0.8 or
0.7 the row goes and the match is drawn as the day, and a scene a client set stays in
`settings` untouched. An id this build does not draw is the day. Every member sees the
Scene as its plate (2.1.2, scene first; `SceneChoice`, the web's lobby): its picture, name,
group and feeling; the host's CHANGE opens the scene picker (DONE), never on a house pitch.

As on the web (`prefs.pitchOptions`), every lobby option the host picks is kept on the
device (`pitch.hostOptions`, one value per key; 0.4's lone `pitch.hostScene` is read
into it), and a new pitch this member hosts opens with them
(`PitchController.prepareLobby(options:)`). Only what that pitch's engine takes goes in
(`takenOptions`): a `MATCH_OPTIONS` key with one of its values (Computer from 0.9) and a
Scene row value where the engine takes a scene, and a Games length of 3, 5 or 7 (engine
1.13.1, below). Who can join is not kept, as on the web. A pitch someone else hosts, or one that already has a document, is never touched.
An open pitch's host sends `open {seats, state}` when either changes, and a new host
sends it afresh (`open: null` when the pitch is invite only); the pitch server lists it
on `GET /open` while the host is there.

### Play again, and a pitch's games

Engine 1.13.1 plays the next game on the same pitch (kubb-engine docs/PITCH.md "Best of and
play again"). Since 2.1.2 there is no Games setting (the web's #336, docs/MULTIPLAYER.md
"A pitch's games"): every START is one game, and the pitch itself keeps the record.

- **No Games row.** The lobby hides the engine's `set` and `games` rows
  (`OnlinePitch.hiddenRows`) and never puts a kept length on a pitch it makes. A 2.0 host's
  best of on a 1.13 pitch still plays on: its standing comes from `series(win:)` and is
  kept on the record of a match (`OnlineGamesKeep`), but no card says it.
- **The end card** (3.0 polish, the web's `src/ui/end-card.js`; `EndCard`, `EndWords`,
  `OnlinePitch.endSides`): one card at the foot of the pitch, which stays undimmed, with
  MENU (HOME, the score sheet) above it. The head is the pitch's name ("Quick Pitch · today
  only", "Backyard" for a game against bots) with FOLLOW for a signed-in player on a
  lasting pitch they do not follow (not a house, Quick or faded pitch). Then "You win!" or
  "<name> wins", one sentence of how (`EndWords.sentence`, the web's `endSentence`), the two
  sides' faces and names with "vs", yours first (each opens that player's sheet), the
  badge levels this game earned in one row (a tap opens the badge), or for a guest one
  wood strip with SIGN IN that keeps the game (`keepMomentMatch`). The foot: SHARE and
  LOBBY quiet, PLAY AGAIN the go. Every player, not only the host, has the go; LOBBY goes
  back without starting. Both write `backToLobby` with the side this device's engine saw
  win; the go adds `again: true` (`OnlinePitch.playAgain`). A watcher reads "The players
  start the next game." There is no REPLAY: the app has no replay player. A phone on its
  side puts the card at the top right beside a narrower header (`EndPlace`).
- **The host starts on `again`.** A host that sees `lobbyOf(doc).again` between matches
  starts the next match as START does, once a match number, and only when START could
  (`canStart`); otherwise the lobby waits for START. The TV answers through its own
  `startMatch` (`OnlinePitch.startAgain`) and keeps its NEXT GAME (PLAY AGAIN HERE before 2.1.2).
- **Tonight's score.** "Tonight: Team A 2 · Team B 1" on the lobby, the watch card and the
  TV's lobby (`PitchGames.tonight`): the games of the evening under way, an evening being
  games with less than an hour between them (`eveningGap`).
- **THIS PITCH'S GAMES** (`PitchGamesButton`, `PitchGamesSheet`, the PitchLife board's
  first phone): from the lobby and the watch card once a game is over. The head is the
  scene's picture with "Park · made by … · open until 8 Jan"; the games are grouped by
  evening, newest first, each titled with its score ("TONIGHT · TEAM A 2 · TEAM B 1",
  "MONDAY 7 DEC · …"); a row is the number, "**Team A** won" with a marigold STREAK n on
  the game that ends a run of three or more, who played and the turns, REPLAY and SHARE.
- **Where the games come from.** The api's replay endpoint's `games` (`PitchAPI.games`),
  asked as the lobby shows and again every 5 s, at most 12 times, while the newest game's
  result is being verified (`winner` nil: "Over", counting for nobody). Names pass
  `teamPasses` first; a side that is not a name is shown as its bot (`shownSide`).
- **Unlike the web:** the app has no replay player of its own, so REPLAY opens the game's
  replay (`/e/<code>#<n>`, as Your games does) in Safari (`WebReplaySheet`), and SHARE shares
  the game's own link (`/p/<code>#<n>`), which opens the app where it is installed. The
  TV has no browser: it shows tonight's score and no games list.
- `BestOfTests` plays two games a game at a time across two phones on the fake pitch, and
  a 2.0 host's best of 3; `PitchGamesTests` checks evenings, streaks and the checks.
  `GAMES_REVIEW` (any value) seeds the review pictures' games on the simulator, and
  `GAMES_REVIEW=sheet` opens the sheet.

### Engines in one room

A match belongs to the engine major.minor it started on, for its whole life
(kubb-engine docs/PITCH.md "Engines in one match"), and the app negotiates the newest engine the host and every seated player carry.
The app carries its own release's engine and the previous release's (Jamie, 2026-12-08;
docs/ENGINES.md): app 2.1 will carry 2.1 and 1.13, so a pitch with an App Store 2.0.0
iPhone (1.13 alone) on it plays 1.13, and a pitch of 2.1 builds and web tabs plays 2.1.
Until then it carries 1.13 alone. A player on any minor this build does not carry is asked
to update (below).

- Presence is `pitch.announce`: `engines`, every major.minor this build carries, and
  the legacy `engine` written as the room's engine with the `+engines` mark
  (`"1.13+engines"`). The room's engine is `pitch.engineFor` counting this member;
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

**Typed names (3.0, `social.typedNames`, off until Jamie turns it on).** A signed-in
player may type their own name on the player card and a lasting pitch's name on the making
card: TYPE A NAME beside the picker (or SHUFFLE), PICK WITH WORDS back. The field says the
engine's verdict on the shape as they type (`Names.typed`, the web's `TYPED_WORDS`), and
SAVE or MAKE THE PITCH sends it to the api, which judges it (backend/api/API.md "Typed
names"). A `400 bad-name` is a `NameRefusal`: its words under the field, up to three
suggestions to take, and `picker` closes the field and says why beside the button. The
device's own name stays generated (`followCard` takes a card name only when the engine
made it). On a pitch a typed card name (read from the signed card token, `CardToken.name`)
is this member's `me.name` (`PitchController.cardName`), sent as it is only while
`typedSafe` (the next match's engine and every other member's newest are 3.0 or later),
else the engine's generated stand-in (`names.fallback`): PROTOCOL.md section 6b. Others'
typed names are judged by the engine's `names.check` with the members' cards, as every
name is. `TypedNamesTests`, `aTypedCardNameGoesOnlyWhereEveryMemberTakesIt`;
`MATCH_REVIEW=avatars` with `SOCIAL=accounts,typedNames` shows the card editor's TYPE A
NAME.

Every other name on a pitch is a generated one (AGENTS.md "Names are generated"; the web's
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
  ("Player 2 throws"), the hollers and the version lines use it. In the lobby two members
  with one name are told apart, by the pitch's order: "Mighty Maple", "Mighty Maple II",
  "III" (`Names.apart`); the name itself is never changed.
- **A side of several** plays under a team name the host rolls when the side first has
  two players (`rollTeamNames`) and may change in its name row ("Team A's name"),
  written to the document's own top-level `teamNames` (`{"A": "Birch Batons"}`, the
  web's `setTeamName`; the engine's reducers keep a key they do not know). The lobby
  shows it under the side as PLAYS AS: the host's name row, everyone else the name. A
  side of one plays under its player's name (the engine's matchOptions).
- **A signed-in member** (3.0, the web's #401) is shown by their card's name wherever
  they are named (`cardNameOf`: a name the engine makes, or a typed one in its shape),
  never by the classic stand-in their `me.name` may carry.
- **START** checks every name first (`checkedLineup`, the web's #396 and #401: a
  signed-in player plays under their card's name, a member's typed name the engine
  passed on that member stays, any other name that fails is "Player n"; `lineupFor`: on
  an engine before 3.0 a typed name goes as its stand-in; `teamNamed`: a side of several
  takes the lobby's team name, or one rolled then), so an honest host never starts a
  match the pitch server would refuse, and the match header, turn line, verdicts and
  score sheet name each player as the lobby did. The throw to go's verdict names each
  side's thrower, not their team ("Mighty Maple 0.42 m · Lucky Larch 1.00 m").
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

**Words from a newer release** (engine 1.13.11, `names.extend`; the web's docs/VERSIONS.md
"/names-words.json", "What the Apple apps mirror"; kubb-engine docs/NAMES.md "Words from
the host"). A name a newer patch's words made would fail every check above on an engine
without those words, so the app reads `https://throwingwood.com/names-words.json`
(`NamesWordsCheck`, `PitchEndpoints.namesWords`) as it reads `/versions.json`: a plain GET
in an ephemeral session, no cookies, 10 s, 200 only, at most 256 KB, at launch and on
coming back to the front once the words are 6 hours old (30 minutes after a failed ask).
The last good text is kept on the device and given at launch before the fetch answers.
`ServedNames` hands the raw text to `names.extend` on every engine state as it starts
(each new Lua state, the older carried engine's too) before its first check, and to the
engines alive on the main thread when a newer text arrives (an engine made on a queue of
its own, the home screen's match, keeps the text it started with: an engine is never
called from two threads); an engine without the feature `servedNames` is left as it is. The words come only from that fetch, never from a pitch, a peer or a
match. A failed fetch, a text that is not a JSON object, or words an engine refuses
change nothing and show nothing: the bundled words (or those taken before) stay.
Generation (`names.roll`, the pickers) keeps the bundled words.

**The name picker and themed words** (2.1.2, the canvas's Names board, option A; engine
2.1.0, kubb-engine docs/NAMES.md section 12; the web's src/ui/name-row.js and
src/net/pitch-names.js). Settings and the player card show the picker as it is
(`NamePickerModel`, `NamePickerView`): the name, a button per word with what it is over it
(Describing word, Tree, Team word; a team's "The" is text), "Tap a word to choose
another.", then "Or take one of these", four whole names from the engine's draw
(`names.spin`), never the one shown, and SHUFFLE THESE under them, which changes only those
four. A word's button opens a sheet ("Choose a tree", DONE, "Your name: Brave Birch") of
every word that slot can take with the other as it is (`names.choices` with `whole`),
Classic first, then each theme (`names.themes`), the current word ink; a pick changes that
word alone. The set-up cards (the solo card, the lobby's You row and team names, the share
card) show the name and CHANGE (`NameRowModel`, `NameRowView`), which opens the picker over
the card with the row's label as its title, CANCEL (keeps the name) and SAVE. SPIN,
SURPRISE ME, HOLD, Words from, the steppers and the inline SHUFFLE are gone. The picker can give a themed word (Gusty, Ironwood) that the
App Store's 2.0 (engine 1.13.10) does not have: it refuses a match whose snapshot holds one.
So on a pitch the device's name goes in classic words (`names.fallback`,
`PitchController.wireName`) unless the next match's engine has the themes and every other
member's newest engine does (`themesSafe`), and is sent again when that changes
(`sayName`, on every presence or document change). A match START on an engine before 2.1
takes every player's and team's name in classic words, whatever a member sent
(`classicLineup`, `teamNamed(classic:)`). The web gates its themes on `social.names` as well;
the app offers them wherever its engine has them (2.1 always does).

### How the game looks

**A served look** (engine 1.13.12, every scene colour from 1.13.13, `look.apply`, feature `servedLook`; the web's
docs/VERSIONS.md "/look.json", "What the Apple apps mirror"; kubb-engine docs/SESSION.md
"Look"). The scenes' colours, the kubb sets' paint and the pieces' wood, crown, Night and
Techno colours are what the wood engine answers (`WoodEngine`: `wood.palette`,
`wood.sets`, `wood.piece`; ScenePalette, Paint and the pieces read them once a launch;
Camping's grass and Techno's grid floor through `ScenePalette.served`, their other
surfaces still the app's own colours, which the engine does not have).
The app reads `https://throwingwood.com/look.json` (`LookCheck`, `PitchEndpoints.look`)
as it reads the name words: a plain GET in an ephemeral session, no cookies, 10 s, 200
only, at most 64 KB, at launch and on coming back to the front once the look is 6 hours
old (30 minutes after a failed ask). A look the wood engine would take (`look.check`) is
kept on the device; `ServedLook` gives the kept look to the wood engine as it is made
(`look.apply`), before anything reads a colour, so a new look is drawn from the next
launch. A kept look the engine refuses (one from a newer engine, with a scene, set or key
this one lacks) is dropped, and the bundled look holds whole; nothing is shown either way.
Paint only: no physics, rule, golden hash or replay reads it, and the match engines are
never given it.

What a served look reaches in the app today: every scene's ground (ScenePalette; Camping
and Techno on the surface their entries describe), the kubb sets' paint (Paint), the 3D
pieces' colours (`wood.piece`: bare wood, Mars wood, the crown, Camping's and Techno's
pieces), and the flat renderer's piece tones (`PiecePaint.of`, app 2.1; Jamie, 2026-12-08):
each scene's `wood`, `stake`, `ink` (the outlines and a daylight scene's hard shadows),
`kingMark` and Black & White's `batonShade`, Minnesota reading snow's entry, on the iPhone,
the iPad and the TV. The app's own tones in SceneLook.swift are only the fallback when the
engine cannot answer. What it does not reach yet: Camping's gold king and its halos and
Techno's team lights (`Night`, `Neon`: the engine's entries have no king wood or team
lights; Techno's lights take a served `ink` and `kingMark` where they drew the bundled
ones), the flat renderer's light and shadow directions, and Camping's and Techno's other
surfaces, which the engine does not describe.

### Computer players

Engine 0.17 (kubb-engine docs/PITCH.md "Computer seats"; the owner, 2026-11-22: "in online
play we should be able to add computer players to the match, with a specified level. I may
have three friends and we want to play a team of three computers (two at club and one at
pro). Or we want to play 2 v 2 where Tyler and I each have a pro computer player as a
partner."). A team holds people and computer players together, six at most, each computer
at its own level. The web is the reference for every number and word (its docs/SYSTEM.md
"Computer seats", src/ui/lobby.js); the words are `SeatWords`.

- **The rules are the engine's.** The host's ADD COMPUTER (under each team, plain) calls
  `pitch.addComputer` with no name and no seed (engine 3.0.3, kubb-engine docs/CLIENTS.md
  "3.0.3"; `PitchController.addComputer`), at Club and last in the team's order; a seat's level bar (Beginner | Club | Pro) calls
  `setComputerLevel`, ↑ and ↓ and TO A / TO B call `moveComputer` (up and down to the
  document's place of the row beside it, across last in the other team's order) and REMOVE
  (quiet) `removeComputer`. Every refusal (a full side, a match running, not the host, a
  level a seat may not have) is the reducer's, which changes nothing. ADD COMPUTER and JOIN
  are off for a side of six, people and seats together, and the head counts both ("3 of 6").
- **The rows** (`OnlinePitch.roster`, from `lobbyOf`'s teams, in throwing order): a member
  as before, a seat as `SeatRow`: the host's three lines under a 2 pt ink rule (the name and
  " · computer", the level bar, the moves and REMOVE), everyone else's one line, "Bold Birch
  · computer · Pro". A seat's name (`PitchController.seatName`): in a match the match's; a
  name kept from before 3.0.3 where `names.check({ document, members })` passes it; else
  the lineup's (`pitch.lineup { doc, members, engine }` with every member, watchers too):
  "Club Bot", "Club Bot 2" by level and throwing order when every member announces
  `me.features: ["botNames"]` (this build does, through `pitch.announce`), a generated
  name rolled from the seat number while any member does not (a 3.0.0 to 3.0.2 build),
  "Computer" on an older pitch engine. A bot name carries its level, so no "· bot ·" mark
  shows beside it (`SeatWords.saysBot`), and a new level renames it ("Club Bot is now Pro
  Bot."). VoiceOver
  reads a seat as one group, "Bold Birch, computer, Pro, 2 of 3 in Team A", its controls
  "Bold Birch's level", "Move Bold Birch up", "Move Bold Birch down", "Move Bold Birch to
  Team B" and "Remove Bold Birch", ADD COMPUTER "Add a computer player to Team A", and each
  change the host makes is said once ("Bold Birch joins Team A at Club.", "Bold Birch now
  plays at Pro.", "Bold Birch moves up.", "Bold Birch moves to Team B.", "Bold Birch is off
  the team."; `OnlinePitch.seatNews`).
- **Kid.** Kid mode is gone from Throwing Wood (Jamie, 2026-12-09: "remove kid mode from
  throwing wood entirely"). Since app 2.1 a pitch this app hosts has no Kid match: the
  Computer row is "An empty side plays as" (Beginner, Club, Pro, never Kid, even on a
  1.13 pitch whose engine still lists it) while a side has nobody and no seat, and
  otherwise not shown; the "Kid match" Off | On switch is gone. A 2.0 host's 1.13 pitch
  set to Kid still joins and plays on 1.13 as its host set it (the pitch server never
  refuses it: that would break the App Store's 2.0), and is still shown as one: every seat reads Kid in place of its level, read only (its own level kept), the
  team says "Kid match: every computer plays as Kid.", and the Computer row, where it
  shows, reads Kid.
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
  plays whole says "Bot throws"); a turn that opens with one says "Bold Birch
  throws first · computer · Pro" under the hand-off's line and on the watched turn's banner
  (`card.handoff.throwerCpu`). A computer's throw has no hand-off card, only the WATCH tab.
  `ComputerSeatTests` (the reducers, six a team, a lineup of computers refused, a 2 v 2
  with a pro partner each side in step between two controllers, every action stamped) and
  `ComputerSeatLobbyTests` (the phone host's lobby, and a phone joining a pitch that
  already holds seats, through to a computer player's throw).

## Accounts and your profile (2.1; "profile", never "card", in the words since 2.1.2)

The web's accounts, mirrored (its backend/api/API.md "Accounts", docs/CLIENT.md "Accounts",
words from its src/ui/account.js). Optional, for players 13 and older: one unticked box,
no birth date. Shown only while `/versions.json`'s `social.accounts` is exactly `true`
(`SocialPart`, `GameModel.socialOn`; a Debug build may force parts with `SOCIAL=accounts,pitches`
in its scheme).

- **Home shows who you are** (Jamie, 2026-12-09: "I want sign in status to be visible on
  the main screen not hidden in options"): `PickAccount` alone at the right of Pick a pitch's
  head, with no box: a plain "Sign in" when signed out, your face and full name when signed
  in, which pushes Your profile (web
  3.0.8: a page of its own, `ProfilePage`; Settings is the device's alone).
- **Signing in** is the email and the six-digit code typed in the app (`SignInCardView`).
  The mail's link opens the web's /signin/ and signs in that browser, not the app: the
  association file keeps to `/p/*`, so a link never pulls a web player into the app. No
  Turnstile token is sent yet (Jamie, 2026-12-09: "No token now, Turnstile later"); the
  api's `TurnstileMode` is `observe`, which refuses nothing. A check must come to the app
  before the api is set to `enforce`.
- **The session** is the api's cookie (`__Host-tw_session`), read from Set-Cookie and kept
  in the Keychain (`KeychainAccountSession`, this device only), sent as a Cookie header on
  the account calls alone (`AccountAPI`, which never uses URLSession's cookie jar). A
  `signed-out` answer forgets it. Never logged or put in a report.
- **The card** is generated, picked and searched, never typed (`PlayerCardEditor`): the
  name picker (as Settings has it), the avatar (any of the 28, below), and if the player
  likes a city from `places` ("Optional."; REMOVE takes it off and SAVE sends `city: null`,
  the web's #353; without one the line reads "Mars king" alone),
  sent back exactly as the search gave it. Saving it makes the card's name the device's
  name (`followCard`), so a 2.0 member on the pitch sees the same name.
- **On a pitch** (revision 3, while `social.pitches` is on; PROTOCOL.md section 3b and
  section 12 item 16): every join says `rev: 3`, and a player's join shows the card token
  from `account/card-token` (`CardKeeper`: kept in memory, renewed a minute before it has
  five minutes left, forgotten on sign-out). A guest joins with `rev: 3` and no card. On
  `joined.card` `why: "expired"` the app asks for a new card and joins again
  (`PitchClient.rejoin`, at most once a minute). A member's card (`PitchMember.card`) is
  its name, king and country and a signed-in mark, and its city (while the pitch server's
  `CARD_CITY` is on) and badges, read as strictly as the web's `cardOf` (`MemberCard.of`:
  a city name of 1 to 80 characters; at most 40 badges, each `id: [count, level 0...3]`).
  With `social.pitches` off, every join is the 2.0 app's revision 2, byte for byte.
- **Tap a player** (2.1.2, the Player board; the web's #356, src/ui/player-sheet.js;
  `PlayerSheet.swift`). While `social.pitches` is on, every name on the lobby's teams is
  an underlined button. A member with a card opens a sheet from the bottom, as tall as it
  holds: their avatar at 52, name, "Beach king · Göteborg, Sweden" (the avatar's name, then
  the card's city and country, else the country alone; never where they are now), "Team B
  · 31 levels of badges" and their five highest badges (coin at 48 and pips, level first,
  then the list's order; `PlayerWords.top`), CLOSE and VIEW PROFILE. VIEW PROFILE is their
  page (below, "Another player's page"). A guest's sheet is a grey dashed avatar and
  "Guest · no profile yet"; a bot seat's is "Club Bot" and "Plays like a club player". TAKE
  OFF is never on the sheet: it stays on the row. Not shown yet, as on the web: "Playing
  since" and "You and <name>: 4 games, you won 3", which no answer carries today.
  `PLAYER_REVIEW=player`, `profile`, `guest` or `bot` on a lobby review opens each sheet
  with invented players on the simulator.
- **Leaving**: SIGN OUT, SIGN OUT EVERYWHERE, DOWNLOAD MY DATA (the share sheet) and
  DELETE ACCOUNT, as the web. `AccountStore.willSignOut` runs before any of them while the
  session still works (Watch a pitch takes its push token off there).
- Nothing here shows in a Kid match (a 2.0 host's Kid pitch). The Apple TV and Vision
  Pro make no account.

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
  app and on Pick a pitch, at most every six hours after an answer it could read and 30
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
  - older than `appStore`: Pick a pitch has one quiet line under its head, "A new version
    is out.", and a plain UPDATE; never in the way of play (a TestFlight
    build newer than the store's says nothing);
  - older than `onlinePlay`: joining from Pick a pitch, and a pitch link, open one card, "Update to play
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

From 2.1 the app reads the whole file (`RemoteSettings`, the web's docs/VERSIONS.md "What
the Apple apps mirror"), and nothing else:

- **Each platform its own block**: the iPhone and iPad `ios`, the Apple TV `tvos` (before
  2.1 it read `ios`), Vision Pro `visionos` (before 2.1 it read nothing). `appStore` may be
  null: the platform is in no store and the block says nothing. A block missing or not
  valid says nothing, and the rest of the file still counts. A file whose `schema` is not
  1, or that is not JSON, is no file: what was last read stands. Vision Pro shows only
  "A new version is out." with UPDATE on its Home, never a card that stops play (it has
  no online play, and its solo game and practice are all it has).
- **The pitch server** (`PitchEndpoints.server(from:)`): in a release device build the
  first of `pitch.servers` that is `wss://<name>.throwingwood.workers.dev` with no user,
  port, path, query or fragment; none such is the build's own `productionServer`. A debug
  or simulator build keeps its local server and never takes one from the file. A pitch
  joined keeps the address it was joined on until it ends. The checklist's "may try its
  own built-in address once" is not taken: the file's first address is the server's own,
  and a pitch that cannot connect retries as it always has.
- **The switches**: a feature is off only when `features.<name>` is exactly `false`; off
  hides its way in, never what is under way. `reels`: no SHARE on a winner card (every one
  there is a reel's); `share`: the computer match's SHARE is not offered; `openGames`: the
  open games list is not shown or asked for (on the TV the start screen's button reads
  "Watch a pitch", "Type a pitch's code and watch it here.", and a code still watches);
  `bestOf`: read and kept, with nothing left to hide since 2.1.2 has no Games row; `holler`: HOLLER is neither
  sent nor shown on a pitch joined while it is off (a pitch joined keeps the switch it was
  joined with, so nothing goes mid-match); `errorReports`: no error reports
  (docs/DISTRIBUTION.md, "Data that leaves the device"). Tests:
  `RemoteSettingsTests`, `BestOfTests.theLobbyOffersOneGame`.
- **The announcement**: 1 to 120 characters, not blank, no control character or line
  break; shown as plain text (`Text(verbatim:)`, no Markdown, no link detection) in the
  update line's quiet place, under it when both show: under Pick a pitch's head on the
  iPhone and iPad, the start screen on the Apple TV, Home on Vision Pro. Its close (VoiceOver "Close
  this note"; CLOSE on the TV) hides that exact text on the device for good
  (`ClosedAnnouncements`, the last 20 kept); a different text shows afresh.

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

What 1.5 on the app cannot fix: the engine believes the `m` it is given, so until the pitch
server authenticates members (its revision 2: member keys), a member able to send as
another's id can act as them; and a host may still stand in for a side whose player is
connected until the server refuses that. A cheat who throws well inside the dial passes.

### The pitch server's revision 2

The pitch server speaks revision 2 since 2026-11-28, and only revision 2 since 2026-12-01
(the web repository's backend/pitch-server/PROTOCOL.md section 12), and the app does too:

- **Update.** A join the pitch will not take from this build is refused
  `{ t: "error", code: "update", rev: 2 }`, and a socket the pitch ends for it is closed
  with code 4003, reason `update`. Either is final (`PitchClient.final`,
  `PitchClient.needsUpdate`): the client never reconnects and the screen says "Update to
  play online" with UPDATE, the App Store page (`OnlinePitch.Stage.update`), and nothing
  that joins again. `Revision2Tests.updateIsFinal`.
- **Keys.** Every `join` says `rev: 2`, and every `joined` carries `rev: 2` and the
  member's string key; one without a key is not from the pitch server and is refused as a
  malformed answer (`Revision2Tests.aJoinedWithoutAKeyIsRefused`). The key the pitch mints on a member's first join is
  kept with its member id for that pitch (`KeychainPitchIdentities`: one Keychain item per
  pitch, this device only; a watcher's in memory for the app's run) and sent as `key` on
  every later join and reconnect, the app opened again included. A member id of its own on
  every pitch of a 12 character code or more (codes the app makes are 12 since
  `PitchLink.freshLength`); a shorter code keeps the device's id. On `bad-key` the kept
  member is given up once for a new id, joined again on the same socket; a second is final.
- **The kick.** `error replaced` with `why: "kicked"` (or a close 4001 `kicked`) ends the
  client and it never reconnects: "Taken off this pitch", "The host took you off this
  pitch." (`OnlinePitch.Stage.kicked`, `TrustWords.kickedTitle`, `kicked`). The host may
  `kick` (`PitchController.kick`): the lobby's TAKE OFF on each other member's row
  (VoiceOver "Take <name> off this pitch"), asked first ("Take off this pitch?", "<Name>
  leaves this pitch and cannot join it again. Anyone else can still join with the link.",
  TAKE OFF, CANCEL), and TAKE OFF <NAME> on the out-of-step card, as on the web.
- **The host's lobby during a match.** A non-host's lobby write mid-match is refused
  `not-host` (re `set`): a write that did not land, never tried again, and the screen says
  "Only the host changes the pitch during a match." (`TrustWords.hostOnlyDuringMatch`). A
  stranger's `act` refused `why: "sender"` is taken as any refusal.
- **The log.** After a full `joined` or `state` the match's start and its log arrive in
  `log` pages (`PitchClient.lastLog`); on a 1.5 match the controller makes the match again
  from them with `rebuild` (the start, or `meta.setup` for a match started before revision
  2, the hosts, every action with its sender) and takes the head only when it is the
  rebuilt one. So a player who opens the app again mid-match, a member away past what the
  pitch resumes and a watcher arriving mid-match all check the match from its start and
  play or watch on; out of step only when the log does not make the head. A resume takes
  the match's `hosts`. A log the pitch cannot send now (`log: null`) is asked for again
  after 5 s, and nothing is taken meanwhile. Without a log (`FakePitch.withholdsLog`, which
  the pitch no longer does) the part-way rules above still hold.
- An observer refused `no-pitch` at a pitch nobody is playing sees "No game here", as at an
  unused code.

### On a pitch running an older engine

App 1.9.0 carries engine 1.13 alone, so it plays no pitch on an older engine: such a
match is refused ("Engines in one room"). The check below stays in the code for an engine
without `applyFrom` and is not reached while only the newest engine is carried. On such an
engine `PitchController.senderRefusal` refuses, before
anything is applied, an action whose sender may not send it, by 1.5's rule made from the
older engine's own calls (`pitch.teamIds` of the match's players, the host as last heard):
a throw, raise, punishment kubb or baton to go only from a person of that side or a host,
the computer's throw only from the host, a resignation only from a person of the side
resigning, nothing from an observer or a stranger. A refusal is the same out-of-step card.
Not protected there: a throw or baton to go off the dial (1.4.2 refuses only numbers out
of plain bounds; 1.0 not even those), a forged computer throw from the host, a host
standing in for a connected player's side, the head snapshot taken on a resync or a join
part way (adopted as before, through the names door), the open throw to go (the second
side sees the first baton's action before throwing), and a malformed action breaking a 1.0
session (1.4.2 refuses those cleanly).

## One match, two clocks

PitchController owns the authoritative native session, room version and
compare-and-set writes. OnlinePitch gives the solo screen's PitchSession a
separate presentation session. That separation lets the network advance while
the board is still showing the preceding throw. The display clock only advances
the dial or computer while the room grants that seat control. A player can
choose a legal end for a raise or place a punishment kubb using the same board
controls as solo, including AUTO ALL and the match's Raising (in the
online menu too); automatic raising acts only while this seat holds control. The host runs the computer. Spectators see the thrower's
camera. Someone else's turn shows its hand-off as a banner over the top
(`HandoffBanner`, `MatchCards.watchBanner`, 2.5 seconds) instead of one's own turn's cue, so
the thrower's live dial is seen under it; the thrower's own card stays modal.

The dial releases an engine action. The controller applies it and sends it at once as
an `act` (`id`, `n`, `seq`, `a`, `h`, `snap`, `over` on the last, `c: "ios"`), never
waiting for the last one's `ok` (docs/ROOMS-CLIENT.md). A remote action is verified in
the controller and queued for presentation. A peer's throw waits for its aim to play
out first (`AimBuffer.holdFor`: at most 250 ms, none when the last aim is more than
1.5 s older than the throw), so a watcher sees the swing let go and then the throw.
The board applies it, checks the hash, and plays its recording using showAt; a `raise`
of the kubb on the screen is watched tipping up at the sender's pace (docs/MATCH.md),
faster for each action waiting behind it. The queue waits while the board plays a throw
or watches a raise, and drains on the first frame the board is free, judged from the
state rather than from the moment it ended, so a playback or raise ended anywhere else (a
tap's skip, `OnlinePitch.skip` and `skipRaise`, or a resync) never leaves an action
unapplied (Codex on PR #46). What a watched raise allows is below ("A watched raise online").
A gap or disagreement restores the head snapshot. After a win the host can put everyone back in
the lobby with the same teams.

### A watched raise online

A raise is watched tipping up (docs/MATCH.md) while the board still shows the raise need
and the engine may already be past it, so what may happen then is decided in one place:
`RaiseWatch` (what is watched) and `Seat.decide` (what the seat makes of it), both in
KubbRenderer; `RaiseWatchTests` and `OnlineRaiseTests` hold every row with an outcome
(Codex on PR #46, three findings in this seam). Whose raise, and when:

- **This device's own, lead-in** (`ownLeadIn`): AUTO ALL, REST OF GAME or the menu's
  Raising: Automatic has scheduled the kubb's `raise`; the kubb lies, the action is not
  yet applied or sent. AUTO has no lead-in.
- **This device's own, tipping** (`ownTipping`): the action has been applied and sent
  (the write may still be landing); the kubb tips up, then stands. Between two kubbs
  nothing is watched until the next need is adopted and the seat gives the right to act
  again after the write lands.
- **Another member's, arriving** (`arriving`): already applied from the queue, tipping at
  the sender's pace, faster for each action waiting behind it.
- **The engine's own** (`engine`): the raises the engine made itself and the punishment
  kubbs it placed (a lobby's Raising: Automatic), from engine 0.16.0's
  `need.setup.settled`, played after the throw before them on every member's and
  observer's board, each in the frame the list gives (`OnlineRaiseTests` holds its queue
  and skip).

| | Own, lead-in | Own, tipping | Arriving | Engine |
| --- | --- | --- | --- | --- |
| New input (gestures, the tray, the meter) | Blocked; a tap skips | Blocked; a tap skips | Blocked; a tap skips | Blocked; a tap skips |
| Submitting | Its scheduled action keeps its authority and is sent when the kubb tips | Already sent; the write lands as any other | Nothing to send | Nothing to send |
| The seat (a shout, a member joining or leaving, a seat change) | Keeps the right to act while the pitch still gives it; if it does not (moved off the team, the seat changed, an action arrived, the pitch closed) the unsent action is dropped before it is applied: nothing sent, the engine untouched, the kubb lying | No right to act while the write is out; the tick seats again after | No right to act until it ends; the tick seats again on the first free frame | As arriving |
| Hand-off banner | None | None | None until it ends | None until it ends |
| Another member's aim | Not drawn | Not drawn | Not drawn; the newest is drawn on the first frame after | As arriving |
| Incoming actions | Wait in the queue (and drop the unsent raise, as the match moved on) | Wait in the queue | Wait; drained on the first free frame, judged from the state | As arriving |
| A resync, a rematch | The show is cleared, its action never applied | The show is cleared | The show is cleared, the queue with it | As arriving |
| The pitch closing, the app in the background | The unsent action is dropped (background) or the board let go (closing); the resync on return starts afresh | Frames stop; the resync on return clears it | As tipping | As tipping |

The header keeps the raise's words, and the meter, nudge, coach, minimap and their
readers stay away, in every column.

The pace between actions is one tune, `Pacing` (KubbRenderer), the web's
src/game/pacing.js: 0.8 s rest after a throw, 0.4 s before the first kubb of a turn's automatic raise and a beat of at most 0.5 s a kubb after it (4 s a whole raise at most). Every screen
and every client waits the same, so a watcher keeps up with the thrower.

### Sliced throws on a pitch

From engine 1.7.0 (`slices`; kubb-engine docs/CLIENTS.md "1.7.0: sliced throws", items 5
and 6) the pitch's engine and the board compute a throw a slice at a time, and one frame's
budget (`Engine.sliceBudgetMs`) is shared: `OnlinePitch.tick` pumps the controller first
(`PitchController.pump`, which says how long it took) and gives the board the rest.

- **The controller** (`PitchController.slicing`, on in the app, off for a headless
  controller) slices another member's checked throw (`applyFrom` with the check), this
  member's own as the pitch takes it (`take`, which waits for it), and the `rebuild` of a
  match from its start or the pitch's log. While one is in flight every pitch event waits,
  in order, and is handled once it is complete (the match cannot change under it: the
  engine refuses an action, a snapshot or `setControl` meanwhile); its seat is not read
  again until then. A resume's missed actions are applied one after another, each throw
  sliced, the next once the last is complete.
  Its own 200 ms clock pumps a slice when nothing else does. An engine error in a later
  slice is taken as the same error from the whole call: a rebuild refusing its start is the
  match out of step (`.start`), this member's own action is answered as not taken.
  A job in flight keeps `OnlinePitch.tick` asking for frames. When one ends, after what
  waited for it and the events it held, the controller calls `jobEnded` once, whoever ran
  the last slice (a frame, or the clock when frames are slow): the screen refreshes then
  and `changed` fires, so a watcher arriving mid-match sees the rebuilt match without
  waiting for another event (`WatcherMidMatchTests`, both ways).
- **This member's own action** goes to the controller at once (`PitchController.submit`,
  never behind a task): applied now, or queued behind the job in flight and the events it
  held, and sent the moment it is complete. `finishFlight` completes every job and what
  queued behind it, so when it returns the action is in the pitch client's outbox, which
  sends it on the reconnect if the socket closed first (`OnlineFlightTests`). A baton to go
  (a 1.7 pitch's blind commitment, or an open baton on an older engine's pitch) waits one
  turn of the main queue for the board to be put back on the pitch's state; one still
  waiting when the app leaves the screen is handed over at once, the same guarantee.
- **What stays whole**: a reveal of the blind throw to go applied here (`sendReveals`) and a
  baton to go taken again after a lost race (`retakeTogo`), each one or two batons at the
  king: at most 7.4 ms on an Apple-silicon Mac with engine 1.7's pieces (`WholeCostTests`,
  the golden match of the blind throw to go), twice a match at most.
- **The board** applies another member's throw with `apply {a, slice}` and plays it from the
  release while it is computed (docs/RENDER.md "Sliced throws"); its hash is compared and
  the action kept once it is complete, and the queue waits behind it as behind a playback.
  This device's own release is sent once its throw is complete.
- **The background**: both are finished (`OnlinePitch.finishFlights`: the board's
  landing hands this device's throw to the controller, which takes it) when the scene leaves
  `.active` and before the pitch closes; a restore to the pitch's state lets the board's go
  (`dropFlight`). A carried 1.4 or 1.0 engine has no slices: its pitch computes every throw
  whole, as before.

`SlicedPitchTests` plays one match with the controllers slicing and not, the same hashes
after every throw and after a rejoin rebuilt from the log, each kind of job seen in flight.

## The highlight reel

When the finished match has a kept replay (`PitchController.finishedReplay`:
the engine's `pitch.replayOf` is not null, the same test as the web's WATCH
REPLAY), the winner card adds a button, MAKE A HIGHLIGHT REEL. It opens the reel
card (`ReelCard.swift`), which holds a pitch code and, optionally, the match it
is for (`HighlightReel` in KubbRenderer), so a solo match uses it once a share has
given it a code ("Sharing a match against the computer" below). The web's docs/REEL.md "The iPhone" is
the contract, and the card's words (`ReelWords`) are the web's, word for word.
The card's title is "Highlight reel" in every state.

- First the card checks that the pitch still keeps this match, with the API's
  read-only `GET replay?pitch=` (docs/ROOMS-CLIENT.md), which starts nothing: the
  same `n`, and the same hash when both have one. A just-ended match's keep may
  still be on its way, so it looks 4 times, 2.5 seconds apart, before it says
  "This match has no replay, so it cannot have a reel." When the room keeps a
  newer match (a rematch since), it says "This pitch has moved on to a newer
  match." Opened with a code alone there is nothing to compare, and any kept
  replay is taken.
- Then it asks the API with `POST reel {pitch, v}`. Every `reel` request (the first, each poll, a reopened card, TRY
  AGAIN) carries the pitch code and `v`, the kept version the check found, so
  the server never starts a render of another match: when the room keeps a
  different version it answers `why: "moved"`, starts nothing and counts
  nothing, and the card says the moved line. `v` is left out (never null) only
  when the card has had no kept read. A server from before `v` ignores it, so
  the card also says moved when an answer names another kept version.
- While the server renders, the card says MAKING YOUR REEL with a slow bar and
  "About a minute. You can keep watching.", and asks again every 5 seconds while
  the card is on screen. BACK or the app going to the background stops the
  asking: a request already sent is read when it comes back, but nothing it
  leads to (the reel ask after the kept check, a look again, a poll, the
  download) is sent until the card shows again, which sends that request and
  goes on. A deferred ask still names the kept version, so a rematch kept
  meanwhile is answered "moved". There is no push notification.
- The card stays up while the pitch behind it reconnects (coming back from the
  background is one), and while the room sets up a rematch; BACK then goes to
  the pitch as it is now (the lobby). It closes, to the pitch's own screen,
  when a match starts on the pitch (this player may be the next to throw) or
  the pitch is gone (unreachable, not found, full, replaced). A poll that goes unanswered, or a device with no network path,
  puts "No connection." under the wait text and the asking goes on: the render
  goes on without us. The winner card's button reads MAKING YOUR REEL meanwhile
  and WATCH THE REEL once it is done.
- Done, the card says "Your reel is ready. Getting the video." while the tall MP4
  is downloaded to Caches (`reels/<code>/<v>-<tag>/`), and the wide one too when
  the window is wider than tall. iOS may empty Caches; the card downloads again
  when it is shown. The video plays muted and looping, wide in a window wider
  than tall and tall otherwise.
- SHARE gives the system share sheet the tall file, named
  `throwing-wood-<code>-tall.mp4`. Save Video there adds it to Photos, which is
  why Info.plist carries an add-only `NSPhotoLibraryAddUsageDescription`; the app
  never reads the library. COPY LINK copies `https://play.throwingwood.com/p/<code>`
  and "Copied the link." shows under it. A success haptic marks the reel
  arriving, when HAPTICS is on.
- Every other answer is said plainly, in the web's words: no highlights, another
  version of the game, busy today, too many at once, no replay, moved on, and
  "Reels cannot be made right now." for unavailable and any why this build does
  not know. TRY AGAIN is offered only where asking again can mend it:
  - No connection before anything renders: "No connection.", TRY AGAIN as often
    as it is pressed.
  - The server could not start the render (the error `failed`): "The reel could
    not be made." with TRY AGAIN once; a second failure is the final text.
  - A reel whose state is `failed` on the server is final for that version:
    "The reel could not be made. Not this time." with no TRY AGAIN (a `failed`
    with why `empty` is "There are no highlights to show in this match.").

Review pictures: `python3 tools/reel-snapshots.py <simulator-app> --videos <dir>`
shows the card over a finished match with a stand-in server (simulator only;
`--sim-prefix` picks simulators named with that prefix, so a session can use its
own;
`<dir>` holds a tall and a wide MP4 from the web's renderer, run in a copy of the
web checkout). Every state on both phones upright; making, done, failed and
offline also turned left (`--landscape left`) and on both iPads upright and turned
(`--ipad`, `--ipad --landscape left`); `tools/review-set.sh reel` takes them all. An iPad
lays the card out from its window's shape, so upside down and turned right give
the same pictures as upright and turned left.

| State | Small iPhone | Large iPhone |
| --- | --- | --- |
| Making | [16e](review/reel/iphone-16e-making.png) | [17 Pro Max](review/reel/iphone-17-pro-max-making.png) |
| No connection while it renders | [16e](review/reel/iphone-16e-makingoffline.png) | [17 Pro Max](review/reel/iphone-17-pro-max-makingoffline.png) |
| Done | [16e](review/reel/iphone-16e-done.png) | [17 Pro Max](review/reel/iphone-17-pro-max-done.png) |
| Done, on its side | [16e](review/reel/iphone-16e-landscape-done.png) | [17 Pro Max](review/reel/iphone-17-pro-max-landscape-done.png) |
| Could not be made | [16e](review/reel/iphone-16e-failed.png) | [17 Pro Max](review/reel/iphone-17-pro-max-failed.png) |
| Not this time | [16e](review/reel/iphone-16e-notthistime.png) | [17 Pro Max](review/reel/iphone-17-pro-max-notthistime.png) |
| No connection | [16e](review/reel/iphone-16e-offline.png) | [17 Pro Max](review/reel/iphone-17-pro-max-offline.png) |
| No highlights | [16e](review/reel/iphone-16e-empty.png) | [17 Pro Max](review/reel/iphone-17-pro-max-empty.png) |
| Another version | [16e](review/reel/iphone-16e-engine.png) | [17 Pro Max](review/reel/iphone-17-pro-max-engine.png) |
| Busy today | [16e](review/reel/iphone-16e-busy.png) | [17 Pro Max](review/reel/iphone-17-pro-max-busy.png) |
| Not available | [16e](review/reel/iphone-16e-unavailable.png) | [17 Pro Max](review/reel/iphone-17-pro-max-unavailable.png) |
| Too many | [16e](review/reel/iphone-16e-toomany.png) | [17 Pro Max](review/reel/iphone-17-pro-max-toomany.png) |
| No replay | [16e](review/reel/iphone-16e-noreplay.png) | [17 Pro Max](review/reel/iphone-17-pro-max-noreplay.png) |
| Moved on | [16e](review/reel/iphone-16e-moved.png) | [17 Pro Max](review/reel/iphone-17-pro-max-moved.png) |
| iPad | [mini](review/reel/ipad-mini-done.png) | [Pro 13-inch, on its side](review/reel/ipad-pro-13-landscape-done.png) |

The winner card with the button is the online `winner` review mode
([16e](review/online/iphone-16e-winner.png)).

## Sharing a match against the computer

The web's docs/REEL.md "The share card" is the contract: its words are `ShareWords`
(`KubbPitch/Share.swift`), and `ShareTests` checks each one against the web's own
`SHARE_WORDS` in `Fixtures/share-vectors.json` (made by `node tools/share-vectors.mjs
--web <web checkout>`, which only reads that checkout).

- **Where.** The winner card of a finished solo match against the computer (not
  practice, not online) shows MAKE A HIGHLIGHT REEL when the whole match is kept on the
  device and ends on the match shown (`PitchSession.shareableMatch(save:)`: the
  finished file's last hash is the engine's, side B alone is the computer). A finished
  save restored by a build from before the trail has none, and the button is not shown.
- **The card** (`ShareCard.swift`, `SoloShare`): the about line, "Name on the reel"
  with its name row (no text field: "Names" below), starting from the name the match
  was played under when it is a generated name, else the device's name
  (`ShareName.fromMatch`), the sides line, the score sheet line, SHARE AND MAKE THE
  REEL and NOT NOW. A name that does not pass (none can come from the row) fades SHARE
  and, once pressed, says "Pick a name for your side.", as does the server's refusal
  `why: "name"`. NOT NOW closes the card and sends nothing.
- **The message** (`ShareMessage.make`, the web's `backend/api/API.md` "share"): one
  `g: {client, engine, start, log, end}` sent to the API as `POST share {g}`
  (`PitchAPI.share`), with a 45 s wait for the answer. `start` and `log` come from the engine's `renameStart`
  with the name picked, as on the web; `engine` is the version the match was played on,
  and a match from another major.minor than the running engine is refused here as
  `engine`. `client` is `"ios"`, which the server checks and drops: it is never kept,
  and the kept record is the same as a web share's. Nothing else about the device is
  sent. The log's numbers are written as JavaScript writes them, so the message is
  byte for byte the web's apart from `client` (the vectors check the bytes). Before
  sending, the same "too long" checks as the web's: 256 KB, 1000 actions, a 16 KB
  start, and the log as the kept document would hold it against the engine's
  `LOG_BUDGET`.
- **Answers** (`ShareState`, the web's reducer, walked against the web's vectors): a
  code opens the reel card; `engine`, `does-not-replay` and `too-long` stay; `busy`,
  `unavailable` and `too-many` start over when the card opens again; a `failed` error
  gives TRY AGAIN once (the same message again), then "This match could not be shared.
  Not this time."; no connection (`timeout`, `closed`, `unavailable`, or no network
  path, when nothing is sent) gives TRY AGAIN as often as pressed. A share is
  idempotent on the server, so TRY AGAIN after a lost answer gives one link.
- **After the answer** the reel card opens for the returned code with "The link:
  https://play.throwingwood.com/p/<code>", COPY LINK and, once the reel is done, SHARE (the
  card's own share sheet). The code is kept in memory for that winner card: the button
  then opens the reel card directly. If the share card was closed while checking, the
  reel is not asked until the card is opened again (nothing is sent off screen), where
  the web starts it at once.
- **A sealed pitch.** A pitch code that is a shared match has nobody on it; a join
  that finds no pitch asks the API's `replay`, whose `sealed` says it is one
  (`OnlinePitch.Stage.sealed`). The app reads that kept replay and
  restores its last snapshot on a board of its own: the winner card, with SCORE SHEET,
  MAKE A HIGHLIGHT REEL for that code and HOME, and no REMATCH. No replay player.
  While it loads the card says "Joining the pitch…"; if it cannot be read, the web's
  words: "Could not show the match" and TRY AGAIN. A kept replay made on an engine this
  build does not carry is not shown: the card says "This match was made on an older
  version of the game and can no longer be replayed." with HOME and no TRY AGAIN (review
  state `sealedold`; docs/ENGINES.md).
- **Verification.** `ShareTests` and `SoloShareTests` in the Kit, and `ReelTests`
  for the API's answers against an injected fetch. The old cross-play script against the
  rooms server (`tools/rooms-test.mjs`) went with it; a share has not been sent to the
  pitch server's API stand-in from the app yet.
- **Pictures** in docs/review/share (`tools/review-set.sh share`, 2026-11-22): every
  state on both phones upright, and the winner, card, long card, checking, failed and
  shared states on their side and on both iPads, e.g. [the card](review/share/iphone-16e-card.png)
  and [the reel's card after a share](review/share/iphone-17-pro-max-shared.png). The
  sealed pitch's `sealed` and `sealedold` are not among them: the solo fixture they
  restore through the engine's check from outside is refused today.

## What travels

- Joining (`/ws?pitch=<code>`, no Origin) sends the member ID (on a pitch of a 12
  character code, one random id of its own for that pitch; on a shorter one the device's
  persistent random id), `rev: 2`, the key the pitch gave that member (kept per pitch in
  the Keychain, sent to that pitch only and never logged), the
  role, name and the engines carried (`engine` as the room's engine with
  `+engines`, and `engines`), and on a rejoin the document version and the `n` and `seq`
  of the last action held (own actions in flight not counted). A name change in
  Settings goes as `me`.
  Members, host and connection changes come from the pitch server, which picks the host.
- Aim goes as a cast `{t: "aim", s, k, c}` (`k` counts this device's samples, `c` its
  clock) at most 15 a second and only when it changed; the aim just before a release
  goes with `all: true`, which the pitch never thins. A holler is a cast too
  (`{t: "shout", w}` for a phrase, `{t: "shout", e}` for an emoji, with `all: true`),
  one per 700 ms, and spends an aim slot. Up to four hollers pop at the top for 2.6
  seconds. Neither cast identifies the application (section "HOLLER").
- Lobby writes are compare-and-set `set {base, doc}`; START is one `start {base, doc,
  n, h, snap, meta}`, the document getting only the match header `{n, players, cpu,
  host, engine}` and `meta` being `{v: 1, setup, engine, version, players, cpu}`.
- Each action is one `act` with `c: "ios"`. The pitch server keeps the match from
  `start`, the acts and `over`; nothing else is sent to record a shared match (no
  `keep`, no `game` message for it).
- SEND FEEDBACK freezes the displayed action trail when the card opens. A throw
  report (`kind: "throw"`) sends the two answers; Something else
  (`kind: "feedback"`) sends one trimmed text of up to 2000 characters. Either may
  carry `paint` (docs/MATCH.md "Send feedback"), and then its `pieces` are the
  pieces the picture showed and are never dropped to fit. Both include
  the pitch code (`pitch`), the document version and the match's head as the client
  holds it (`match: {n, seq}`), viewport, build, need, level, last action and throw
  result, pieces, options and replay snapshots. Member IDs are pseudonymised in the
  captured state, including snapshot strings. Answers are limited to 1,000 Unicode
  scalars each. History, pieces and the after snapshot are dropped in that order to
  fit 64 KiB (with `paint`, history and the after snapshot; `paint` is always kept). It goes to the API as `POST report {r}` with the same client and engine
  tags as a game record. The review modes `report` and `feedback` show the card in
  each kind.

## HOLLER

HOLLER (the web's docs/MULTIPLAYER.md, its src/net/hollers.json and src/ui/holler.js,
the Hollers redesign of web 1.67.0) is the one way players talk. The lists are that
file's section "What the iPhone app mirrors", word for word and in order, bundled once
in the app as `HollerList.bundled` (KubbPitch) and held as `Holler.list`, which the
sheet, the moment row, the lobby, `PitchController.shout` and `OnlinePitch` read and
`HollerTests` pins: four groups (Cheers, Groans, Calls, Banter; 21 phrases), twelve
emoji, the lobby's four (READY!, ONE MORE?, GOOD GAME!, HANG ON), the moment row's three
for each kind of throw, and the retired words (CHERRY PICKED!, KNOCKERHEAD!, SHORT
PORCH!), shown when an older app sends one and never offered.

- **The served list.** The site's `/hollers.json` (the web's docs/VERSIONS.md
  "/hollers.json", `PitchEndpoints.hollers`) is read as `/look.json` and
  `/names-words.json` are (`HollerCheck`): a plain GET of at most 64 KB at launch and on
  coming back to the front once the last answer is 6 hours old (30 minutes after a
  failure). A text that is exactly the list's shape (`HollerList(json:)`: every group,
  the emoji, the lobby, all five moments with three each from the list, short one-line
  words) is held at once and kept on the device for the next launch (`giveKept`);
  anything else, or a failed fetch, changes nothing and the list held stays (the bundled
  one until a good one comes). Tests stub every fetch.
- **The wire** is unchanged: `{t: "shout", w: "<phrase>"}` or `{t: "shout", e:
  "<emoji>"}`, cast with `all: true`, at most one per 700 ms, spending an aim slot. A
  receiver shows a holler only when its `w` is exactly one of the held list's phrases
  (the sheet's, the lobby's or a retired one), else its `e` exactly one of the emoji
  (`Holler.read`); anything else is dropped without a word, so no text a player writes
  ever reaches another screen. Nothing sends a retired word (`Holler.offered`).
- **In a match, at the top.** A holler pops at the top (upright under the header,
  between HOLLER and the minimap; on a wide screen in the strip between the turn rail
  and HOLLER), centred: the sender's name over the
  phrase, or the emoji drawn large while a copy floats up and fades. Each stays 2.6 s,
  four at most, the newest last (`OnlinePitch.pops`, `popMs`, `popsMost`). VoiceOver
  announces "Mighty Maple: NICE!" or "Mighty Maple: Fire".
- **Quiet while this device aims.** While it is this device's throw (`OnlinePitch.aiming`:
  a throw to aim, the board taking input, nothing in flight) there is no HOLLER, no
  sheet and no moment row; hollers others send wait and pop once the throw is let go.
  This device's own holler shows at once.
- **The sheet.** HOLLER (or MORE on the moment row) opens one bottom sheet: "Holler"
  and CLOSE, the twelve emoji on top (two rows of six, each 48 pt), then each group's
  name and its phrases as chips, wrapping, no tabs. One tap sends and closes it; a tap
  above it or CLOSE closes it. Upright HOLLER stands at the left under the header, as on
  the web; on a wide screen at the top right, past the minimap. The panel, its
  segmented bar, the feed under HOLLER and `HollerLayout` are gone.
- **The moment row.** When a throw lands, for everyone but the next thrower (put away as
  soon as this device aims), a watcher only where it may holler (the crowd, below), a row at the bottom offers the
  three hollers for what the throw did, and MORE, for 4 s under a bar that runs down
  (`OnlinePitch.moment`, `momentMs`). Its kicker is the thrower's name in capitals and
  the web's words: KNOCKED ONE DOWN, KNOCKED DOWN MORE THAN ONE, MISSED, HIT THE KING,
  THREW ONE IN (`Holler.kicker`). The kind is the web's `momentKind`
  (`Holler.momentKind`): the king fell (a king burst not taken back,
  `PitchSession.landedKing`), a kubb thrown in (the recording's `marker`, `landedIn`),
  "N DOWN" (two or more a double), MISS; a helicopter, a ruling, a throw to go and the match's end offer none.
  A landing is counted by `PitchSession.landings`, never by comparing poses. A tap sends
  and the row goes.
- **In the lobby** the four lobby hollers are buttons under the teams (not for an
  observer, not with Hollers off), and a holler heard there shows on its sender's row
  for 4 s (`OnlinePitch.lobbyHoller`).
- **Mute.** MUTE HOLLERS on a person's player sheet, between CLOSE and VIEW PROFILE (a
  guest's beside CLOSE alone; never on this device's own or a bot's, nor with hollers
  off; UNMUTE HOLLERS undoes it) stops that member's pops and lobby hollers on this screen for this visit only;
  the note says "Muted: their hollers stop on your screen only. They are not told."
  (`OnlinePitch.mute`, `isMuted`).
- **Hollers off.** Settings' Hollers row (a device setting, `pitch.hollers`, On by
  default; the web's) turns it all off on this device: no HOLLER, no moment row, no
  lobby buttons, nothing shown (`OnlinePitch.hollersOn`). The remote `holler` feature
  switch does the same for everyone.
- **The crowd** (web 1.68.0, PROTOCOL.md section 5 "cast", item 18; the Hollers board's
  frame 5). A watcher on a pitch that answered revision 3 (the 2.1 app while
  /versions.json's `social.pitches` is on) has HOLLER, the sheet and the moment row too,
  at most one holler each 2 s (`PitchController.crowdGapMs`, the pitch's `crowdShoutMs`);
  `PitchClient.cast` lets an observer send a shout and nothing else
  (`OnlinePitch.mayHoller`). Every screen, players' and watchers', shows a watcher's
  holler in the Crowd line at the head of the pops: "👀 CROWD Jolly Pine: HOLY COW! ·
  Witty Elm 🎉 · 2 watching", the newest two for 6 s and how many watch (connected
  observers), never a pop over the players' names and never held while this device aims
  (`OnlinePitch.crowd`, `CrowdLine`, `CrowdLineView`). Upright it starts at the strip's
  left, keeping left of the minimap; on a wide screen it is centred over the pops.
  VoiceOver reads "Crowd. Jolly Pine: HOLY COW!. Witty Elm: Party. 2 watching". Mute
  and Hollers Off apply as to any holler. A watcher sends its name like a player
  (`wireName`), so its holler is shown by name.
- **When the pitch takes none.** A pitch whose `CROWD_HOLLERS` is off refuses the cast
  `error observer` (`re: "cast"`), taken as "no hollers here": that watcher's HOLLER and
  moment row go for the visit (`OnlinePitch.crowdRefused`). The pitch gives no up-front
  signal, so HOLLER shows until the first refusal. A revision 2 watcher (the App Store
  2.0 app's join, or the 2.1 app with `social.pitches` off) has no HOLLER, no sheet and
  no moment row, as before; every watcher sees the pops and the Crowd line
  (`OnlinePitch.popsShown`).
- **Held while aiming**, as the web: the newest four, and none older than 10 s when the
  throw is let go (`hollerWaitMost`, `hollerWaitMs`).
- Review: the solo review modes `holler` (the sheet open), `hollered` (pops at the top),
  `hollermoment` (the moment row), `hollerquiet` (this device aiming: no HOLLER, only
  its own holler popped), `crowdaim` (the Crowd line over the aimer's screen) and
  `crowdwatch` (a watcher's screen: the Crowd line, HOLLER and the king's moment row); `REVIEW_LOBBY_HOLLER=<word>` with `ONLINE_REVIEW=share` puts a lobby holler
  on the host's row, and `PLAYER_REVIEW` with `REVIEW_MUTED` a person's sheet muted.

## Faces beside names (3.0)

The web's #403 and #404, while `/versions.json`'s `social.pitches` is on
(`OnlinePitch.facesOn`). A small picture stands before a player's name wherever they act on a
pitch: a signed-in member's card avatar, a bot's level avatar (`bot-beginner`, `bot-club`,
`bot-pro`, vendored with the avatars by `scripts/vendor-art.sh`; `Art.bot`), or a guest's
grey mark, the Park king greyed (`PitchFace`, `FacePicture`, the web's `faceImg`). It shows
on the lobby's rows, in place of the "<Scene> king" words, and its bot seats; the watch
card's teams and watchers; the welcome's people; the header (whoever the turn words name,
else the throw's owner; `turnFace`, `ownerFace`, the web's `actorFace`); the holler pops,
taken as the holler arrives; and the winner card (the winning side's, `winnerFaces`). A
match keeps each player's face from START, by `match.players` id (`takeFaces`), so a player
who drops keeps theirs. The Apple TV's lobby draws the same with `PlayerKing`, a bot by its
level and a guest grey. A watcher joins with its card too (#404): the pitch server names it
by the card and seats nobody for it, and an expired card is renewed as a player's is.
The Crowd line and the moment row carry no face yet.

## Observers and open games

The web's docs/OBSERVER.md, its numbers and words. `?observe=1` on a `/p/` link
(`PitchLink.observe`; `url` never carries it) joins as an observer: a member with
no seat (`PitchController(observing:)`). It never acts and never writes the
document: `prepareLobby` never runs, `reduce`, `start`, `take`, `frame`, `commit`,
`castAim` and `shout` refuse, its control has no sides and `mayAct` is false. It
never hosts: the pitch server never hands the host to an observer (PROTOCOL.md
section 3), so there is nothing to step back from.

An observer joins with a member id of its own, never the player's
(`ObserverMemberIDStore`, kept for the app's run, as the web keeps `observerId()` for
the tab; `MemberIDStore.joining(observing:)` picks it). The room gives a join with a
known id that member's place, so a host who left its pitch and tapped WATCH on it
would otherwise come back as a host that never acts, and the pitch would stall
(the web's review finding, 2026-11-20).

- **In a match** the board watches (`PitchSession.watching`) in the wide view and
  the free camera (docs/RENDER.md "The watcher's wide view"). HOLLER only on a revision
  3 pitch that takes the crowd's hollers (section "HOLLER", the crowd); it sees those
  sent, and the Crowd line. The hand-off
  card names both teams with their base kubbs (`HandoffWords`, "NORTH BASE 5") and
  says "They throw 6 batons."; WATCH, and it closes by itself after 2.5 s.
- **Between matches** the observer's own card (`WatchCard`): PITCH code, Watching,
  "Waiting for Maple to start the match." / "Nobody has picked a side yet.", each
  team, who is watching with "(you)", JOIN THIS PITCH (the link without observe) and
  HOME. The web's WATCH THE LAST MATCH is not here: the app has no replay viewer.
- **An empty pitch**: the observer's join made the room, so it leaves at once and
  shows No game here (`Stage.noGame`) with JOIN THIS PITCH and HOME. The words point
  to Pick a pitch, where the app lists pitches, not the web's page.
- **Pick a pitch** (3.0 polish, `PickAPitch`, `PickList`; the web's src/ui/pick-pitch.js,
  docs/MULTIPLAYER.md "Pick a pitch and the Backyard"): the Backyard row first under All
  with nothing searched, then the api's one ranked list (`GET /api/pitches/list`,
  `AccountAPI.pitchList`), asked again every 30 s on the first page while it shows and the
  app is in front, and 300 ms after typing. Its states are the web's (`PickEmpty`,
  `PickWords`): loading, failed (TRY AGAIN), offline (the Backyard still works), Near
  me's ask, a filter that needs sign-in, and a bad tag. 2.1's Playing now
  (`PlayingNowSection`, the pitch server's `GET /open`) is gone from the iPhone and iPad;
  the TV keeps `PlayingNow` for its own start screen. A join refused says the board's words too: "No such pitch" with
  START A PITCH, full with WATCH as the go, "Taken off this pitch" with HOME alone,
  "Update needed" ("This pitch plays on a newer Throwing Wood.") with UPDATE.
- **"<Level> Bot"** (2.1.2, the web's `botName`): the side the game plays is named by its
  level, "Club Bot wins", on the winner card, the header and a pitch's side
  (`SeatWords.botName`, `SeatWords.shown`, `GameModel.botLevel`). The match still names
  that side "Computer" (`Names.computer`), so nothing on the wire, in a record or in a
  replay changes. Against a bot the winner card's go is PLAY AGAIN; Your online games'
  finished game opens with REPLAY. Never a name, a member id or a place. A pitch server that sends
  none of 2.1's sections gets the older **Open games** list (`OpenGames`), each row
  "3 of 12 on the pitch · in play · made 4 min ago" with JOIN and WATCH.

## House pitches and pitch names

2.1 (PROTOCOL.md section 4b; the plan's "House pitches" and "Pitch names", Jamie,
2026-12-08 and 2026-12-09: shared, nobody waits, nobody can be taken off one).

- **A house pitch** is a pitch whose document carries `house: { level }`
  (`PitchNaming.houseLevel`, `OnlinePitch.houseLevel`). The pitch server makes its lobby
  and keeps it open at its level, so the lobby offers no door, no Bot level row, no
  level bar on a seat and no TAKE OFF there (nor on the out-of-step card); ADD BOT adds
  at the house's level. The lobby shows its fixed name and HOUSE · CLUB.
- **Nobody waits.** A busy copy answers a revision 3 join with `{ t: "house", go }`
  instead of `joined`: `PitchClient` closes (`houseGo`), `OnlinePitch.houseCopy` names
  the next copy, and the app opens it with the same name, counted once and with nothing
  said (the web's `toHouseCopy`). An observer is never sent on. The frame only comes to
  a revision 3 join; a revision 2 one joins and waits.
- **What a pitch goes by** (3.0, web #408; Jamie, 2026-12-10: "the pitches should either
  be known by their tag, or a name given to them. Never the name generator."): a name its
  maker typed, else its tag. Nothing spins a pitch's name and there is no SPIN AGAIN. The
  typed name is kept as the document's top-level `pitchName` (written from the record) and
  shown only when the newest engine's `pitch.checkName` says it is typed
  (`PitchNaming.isShown`, the web's `pitchNameShown`): a name spun by a 2.1 to 3.0 maker is
  never shown. The tag is the document's `pitchTag` (`OnlinePitch.pitchTag`), a Quick
  Pitch's too. The lobby's title is the name with the tag and COPY under it, or the tag
  alone (`OnlinePitch.pitchTitle`); the same goes for Your pitches, the pitch card, Pitches
  near me and the tag page (`PitchRecord.title`). The api answers a spun name as none. A
  house pitch keeps its fixed name. A place set for a pitch from before 3.0 still sends an
  unseen spun name, which the api takes as none.

## Making a pitch (3.0, the pitch record)

3.0 (the web's src/ui/make-pitch.js and pitch.js `showRecordCard`; backend/api/API.md "The
pitch record"; PROTOCOL.md 4d): a pitch is made before anyone joins it. While accounts and
`social.pitches` are on and the newest engine fixes a pitch's own fields
(`pitch.features().pitchFixed`, `PitchController.fixesPitch`), START A PITCH opens the
making card (`MakePitchCard`, `GameModel.startPitch`; its words are `MakeWords`, the web's):
NEW PITCH, "Make your pitch", the scene tiles in their groups, for a lasting pitch while
`social.typedNames` is on an optional typed name ("Leave it empty and the pitch goes by its
tag."; a refusal said under it with the api's suggestions; nothing is spun, and a Quick
Pitch has no name), **Who can find it** (Invite only, Open, Open, nearby; nearby asks where:
USE MY LOCATION or a town), an optional four-number PIN, then MAKE THE PITCH (MAKING…) and
CANCEL. A guest gets the Quick Pitch instead of Who can find it and the PIN: Invite only, no
place, no PIN, never listed, ending a day after everyone leaves, with SIGN IN for a lasting
one. MAKE THE PITCH sends `POST pitches` (`PitchMaking`, the web's `pitchBody`), takes the
api's code and joins it as its maker (`OnlinePitch(made:madePin:)`): the record's PIN goes
on every join (`PitchClient.carryPin`), and the first write is the game's options with
`setPitch` of the record's scene, who can join, typed name and tag, the same fields the pitch server
wrote, so nothing is refused `fixed`. A refusal is said on the card (`MakeWords.said`, the
web's `makeError`). The scene picked is kept for the next card.

On such a pitch the lobby changes none of its own fields, for anyone: the scene plate has no
CHANGE, Who can join and Who can find it are words, there is no SET ITS PLACE,
and the PIN row is None or •••• with SHOW / HIDE only on the device that made it
(`PinWords.fixedRowNote`). A pitch on the 1.13 engine keeps the 2.1 lobby. A join refused
`faded` (pulled up, or long unplayed) ends on its own card, `Stage.faded` with the pitch's
name and scene where the engine takes them, `FadedWords` and START A PITCH. The pitch
display (`PitchDisplay`) still starts its pitch the 2.1 way; it moves with the Apple TV app.

## Your pitches and a pitch's card (3.0)

The web's 1.77.0 (`src/ui/playing-now.js`, `src/ui/pitch-card.js`; docs/MULTIPLAYER.md
"Your pitches"), word for word (KubbPitch `PitchCard.swift`, the app's `YourPitches.swift`):

- **Your profile** (3.0 polish, the Profile board with Settings taken out; the web's
  3.0.9 `src/ui/profile-page.js` over `you.js`): `ProfilePage`, pushed from your face on
  Pick a pitch's head. "What players see" with EDIT (MAKE YOUR PROFILE before there is a
  card) on the wood band: your face, name, "<Scene> king · <city>", the tag with COPY and
  SHARE. Then your badges, newest first with ALL (`BadgeShelf`), the three pitches you
  play on most (`YouWords.playedMost`: your games there, then the newest game) with SEE
  ALL <n>, and Account (`AccountRows`: who is signed in, the newsletter, SIGN OUT, SIGN OUT
  EVERYWHERE, DOWNLOAD MY DATA, DELETE ACCOUNT). Signing out pops it.
- **Your pitches** (3.0 polish, the YourPitches board; the web's `you.js` `yourPitches`):
  `YourPitchesPage`, pushed from the profile's SEE ALL (`HomePage.yourPitches`), from `GET
  account/pitches` (`AccountPitches.load`). "<n> pitches. The ones you made come first.",
  then Made by you, Played on and Following, each label with its count and held at the top
  while its group scrolls. A pitch is in one group only (made beats played, played beats
  following; `YouWords.group`). Each group shows 10, then SHOW <n> MORE. A row's line is
  `YouWords.yourLine`: a made pitch "<Scene> · Last game <day> · <mode> · PIN", or within
  14 days of its 90 without a game (`fadesAt`) "Fades in <n> days without a game" with the
  days in ink; played on, "You played <n> · <day>"; followed, "Last game <day>". Rows carry
  no buttons: a row opens the pitch's card, which has OPEN, UNFOLLOW, the scene and PULL UP
  STAKES.
- **A pitch's card** (3.0 polish, the PitchCard board; the web's 3.0.9 `src/ui/pitch-card.js`,
  `PitchCardWords`): a page pushed on Pick a pitch (`HomePage.pitch`), from `GET
  pitch/<code>` (a 404 is no record, whatever its body). "Pitch" over the scene's picture,
  the name and "<Scene> · <Mode>" (the lock and PIN on one with a PIN), the tag with COPY
  and SHARE, then the facts on one line (`PitchCardWords.facts`): "<n> games", "last one
  <day>" or "you played <n>", "<n> on now" or "nobody on now". **Made by** (someone else's
  pitch): the maker's face and name, "made it in <month>", a tap opens their page.
  **Played here** (`GET pitch/<code>/players`, accounts only, the maker first): the top 4
  by games, then SEE ALL <n>, which pushes the whole list (`PlayedHerePage`: "<name> ·
  played here", "<n> players · <n> games", Most games or Last played, 20 at a time with
  SHOW <n> MORE). Every row but yours opens that player's page. **FOLLOW / UNFOLLOW**
  (signed in only, never on your own pitch): "Following · Find it under Following." The
  **owner's band** (`mine`), in wood at the foot: the scene with CHANGE SCENE (`PUT
  pitch/<code>/scene`, "A new scene starts with the next game."), "PIN 4071 · Only you see
  it.", how it fades, and PULL UP STAKES, which asks first ("Pull up stakes on <name>?",
  KEEP IT the go button), then `DELETE pitch/<code>`: the card says it has faded and the
  list lets it go at once. A faded pitch says "This pitch has faded" and offers its maker
  OPEN AGAIN. OPEN stays at the page's foot.
- **Another player's page** (the Player board; the web's 3.0.8 profile-page.js for another
  player, `PlayerPage.swift`, `YouWords`): PLAYER on the wood band, their avatar, name, the
  king and every city they set (`YouWords.kingLine`), "<n> games with you" when the answer
  carries `withYou`, the tag with COPY; then Badges, newest first (8 shown, the rest under
  the count), or "No badges yet"; then Plays on, up to three pitches from their card's
  `pitchList` with "<Scene> · made it · <n> games" and "you play here too" for one in your
  own `account/pitches`, each a push to its card. The page opens from a tag, a Played here
  row, a Made by row, and VIEW PROFILE on the lobby's player sheet (there its pitches do
  not open: the lobby stays).
- Review hooks (simulator only): `PITCH_CARD_REVIEW=list|mine|theirs|stakes|faded|few`
  and `PLAYER_PAGE_REVIEW=regular|new`, with `REVIEW_ACCOUNT` and
  `SOCIAL=accounts,pitches`, show the card, Played here and a player's page with invented
  pitches and players, no api asked (`PitchCardPageTests`).

## Tags (3.0)

The web's docs/CLIENT.md "Tags" and backend/api/API.md "Tags": every player, lasting pitch
and kept game has a tag, `#` and 8 of `23456789ABCDEFGHJKMNPQRSTVWXYZ` (`#K7QM3RXT`), that
never changes and is never used again. `Tags` (KubbPitch) is the web's `src/net/tags.js`:
`Tags.read` takes it with or without `#`, in any case, and anything else is no tag; an
address carries the 8 characters, `https://play.throwingwood.com/t/<TAG>` (`Tags.link`,
always production's). Each answer is read for it: `account`'s `tag`, a revision 3 member
card's `tag` (the signed card's `t`), a pitch's `tag` (`account/pitches`, `pitch/<code>`;
none on a Quick Pitch), each `games` line's and `share`'s.

- **The tag line** (`TagLine`, the web's `src/ui/tag-line.js`): small under a name, with
  COPY, which puts it on the pasteboard and says COPIED for 1.6 s. On your profile
  (Account), a player's sheet and profile, the lobby under the pitch's name (the
  document's `pitchTag`, `OnlinePitch.pitchTag`), a pitch's card and each line of THIS
  PITCH'S GAMES. Nothing for a guest, a bot or a Quick Pitch.
- **Sharing a game** shares its page, `/t/<TAG>`, when it has a tag: SHARE on THIS PITCH'S
  GAMES, and the reel card of a shared match (its link and COPY); else `/p/<code>#<n>` and
  the pitch's link as before. A `/t/` link opens the web's page (the site's
  apple-app-site-association lists `/p/*` only).
- **Find by tag** (`FindTagForm`, the web's `src/ui/find-tag.js`): a field and FIND on Play
  online, under JOIN WITH A CODE, while accounts are on. A wrong tag says what a tag is and
  asks nothing. FIND opens the tag's screen.
- **The tag's screen** (`TagSheet`, the web's `/t/<TAG>`, `src/ui/tag-page.js`):
  `AccountAPI.lookUpTag` asks `GET tag/<TAG>` (no session; a 404 is "Nothing has that tag."
  by its status alone, `slow-down` and `accounts-off` their sentences, anything else
  "Couldn't look up the tag." with TRY AGAIN) and `TagAnswer` reads the answer. A player
  opens as their page ("Another player's page"), a pitch as its card with each regular's
  tag and JOIN only for an Open pitch that has not faded (the answer carries its code then
  alone), and a game as who won (`TagGameWords`, bots by their level), "Game 3 · 14 turns ·
  8 Dec 2026", PLAYERS with their tags, PLAYED ON (the pitch opens its own tag here) or "A
  shared match, on no pitch", and WATCH while the replay is kept: the app has no replay
  viewer, so WATCH opens the web's `/t/<TAG>` in a Safari sheet. Nothing found offers Find
  by tag again.
- `TagsTests`, `TagLookupTests`; `MATCH_REVIEW=account` (with `SOCIAL=accounts` and
  `REVIEW_ACCOUNT`) shows the profile, `TAG_REVIEW=game|nothing` (with `ONLINE_REVIEW=entry`)
  the tag's screen, and the review players, pitches and games carry invented tags.

## The PIN

2.1.2 (the Pin board; PROTOCOL.md section 4c; the web's docs/MULTIPLAYER.md "The PIN" and
src/ui/pin.js, their words in `PinWords`): an optional lock on a pitch, like a meeting
passcode. The long link still finds the pitch; with a PIN on, someone new needs the link
and the PIN to play or watch. A member already on the pitch is never asked. Revision 3
only (`speaksCards`: accounts and `social.pitches` on); a revision 2 app sends and reads
nothing of it, and a revision 2 newcomer at a pitch with one is told to update.

- **The host sets it** in the lobby (`PinRow`, PinViews.swift), under Who can find it in
  About this pitch, or under Who can join where that panel is hidden: "PIN to get in
  (optional)", a four-number field ("None" when empty), SAVE and CLEAR, with the web's note
  under it (`PinWords.rowNote`). SAVE is `OnlinePitch.setPin` (`PitchClient.setPin`,
  `{ t: "pin", pin }`). The digits are kept in `OnlinePitch`'s memory only, shown once the
  pitch says it has a PIN (`shownPinDigits`), and forgotten when it has none, when another
  member sets one, or after a reconnect (a PIN set meanwhile would not be known here).
  Everyone else reads "This pitch has a PIN. Ask the host."; a host without the digits
  reads "This pitch has a PIN. Type four numbers to change it, or CLEAR." Never on a house
  pitch or for a watcher.
- **Arriving** (`PinGate`, `PinGateCard`): a join refused `pin` makes no member, and the
  pitch screen shows the PIN card instead of its lobby: the refusal's scene as a
  postcard, "YOU'RE INVITED · SNOW", the pitch's name (or "A pitch with a PIN"), the lock
  and "Salty Moss's pitch has a PIN. Ask them for it.", four boxes ("PIN, four numbers"
  and how many are typed, to VoiceOver, never the numbers), the wrong or wait line, JOIN
  as the go (on with four numbers, off while the pitch answers and through a wait), a
  number pad (1 to 9, a blank, 0, Delete; always shown, a phone being a touchscreen),
  then CANCEL (home) and JUST WATCH (the observer link, asked for the PIN too; not shown
  to a watcher). JOIN is `PitchClient.joinWithPin`. Wrong: "That's not the PIN. Check
  with Salty Moss.", the digits staying. Five wrong from one place: "Too many tries. Try
  again in 10 minutes.", JOIN off until then. The card closes when the join is taken, onto
  the lobby (the iPhone has no welcome card to close into); a later refusal (full, no
  pitch, update) closes it onto that refusal's card.
- **Playing now** shows a lock and " · PIN" after the line of a listed pitch whose entry
  has `pin: true` (`ListedGame.pin`; anything else reads as none); its JOIN opens the
  link, and the pitch asks.
- **Tests**: `PinTests` (the client on `FakePitch`, which keeps a PIN as PROTOCOL.md 4c
  says) and `PinGateTests` (the app's pitch object and the card's model).
- **Review pictures** (simulator only, invented names): `PIN_REVIEW=gate` (asked, two
  numbers typed), `PIN_REVIEW=wrong` (four typed and refused) and `PIN_REVIEW=wait` (five
  wrong), each with no pitch behind it; `PIN_REVIEW=host` beside `ONLINE_REVIEW=host`
  shows the host's row with 4071 saved, whatever the local pitch server's revision.

## Pitch places and Pitches near me

2.1 (the web's src/ui/pitch-place.js and playing-now.js, their words; backend/api/API.md
"Pitch places" and "Pitches near me"), while accounts and `social.pitches` are on. A
pitch's place is a point (Jamie, 2026-12-09), never a town.

- **Where.** `DeviceLocation`: CoreLocation when in use, reduced accuracy, one fix,
  asked only when the player taps USE MY LOCATION (or used at once where iOS already
  allows it), rounded to 0.01 degree (`PitchPoint`) before anything sees it. Without it,
  a town from the api's city search gives its point, and Near me uses the card's city.
- **About this pitch** (`PitchPlacePanel`, in the lobby for a signed-in player, never on
  a house pitch; 2.1.2, the web's #340): the place's name, then **Who can find it**, one
  choice for the host (`PitchVisibility`: Invite only, Open, Open, nearby), its words for
  everyone else, then FOLLOW. Open is the pitch's `access`; nearby is the place's
  `listed`, which needs a place and is never left on for a pitch that is not open. Writes
  run one after another; a failed one says the web's words and the choice shows what is
  true. With the panel shown the lobby has no Who can join row of its own. SET ITS PLACE:
  a name from the scene's words with SHUFFLE, USE MY LOCATION or a town. The api takes it
  only from the pitch's maker, proved by `PitchClient.makerProof()` (sha256 of the member
  key's sentence; the key never leaves the device).
- **Pitches near me** (in Playing now): listed pitches nearest the device's point, else
  the card's city ("Kelp Cove · 3 km · 1 regular · 1 game", OPEN); with neither, USE MY
  LOCATION alone.
- **Avatars and badge icons** (2.1.2; the web's #346, #349 and #355, docs/CLIENT.md
  "Avatars and badge icons"): renders of the engine's own pieces in its scenes, made by
  the web (`tools/render-art.mjs`) and copied byte for byte by `scripts/vendor-art.sh`
  from one web commit (`REF`) into KubbRenderer's `Art/`: 28 avatars (each scene's king,
  kubb and baton, and Techno's two kubbs) and 21 badges at Beginner, Club and Pro, each
  round with its ring built in, at 64, 128, 256 and 512 px. `check` (in CI) holds every
  file to the manifest's sha256. Never edit them: the web renders them again, then move
  `REF`. `Art` is the web's src/ui/art.js: a card's `king` is an avatar's id (`mars-kubb`),
  or a scene's from before (`night`, the Camping king); anything else is the Park king.
  `AvatarPicture` takes the smallest file that covers its size at the screen's scale:
  the home chip at 32 pt, the badge moment's who row at 32, Settings' account row at 64 and
  the picker's tiles at 72; `BadgeIcon` is 52 on the moment and the Badges board. The profile's picker offers all 28,
  three to a row, labelled "Avatar", and a card saved as a scene opens with its king
  picked. No adornment is drawn or said (Jamie, 2026-12-09: "Approved: drop the king
  adornment (crown, cape, gold crown) from avatars in 2.1.2"); the api's `adornment` is
  read and not shown. `ArtTests`; `MATCH_REVIEW=avatars` (with `SOCIAL=accounts`) and
  `MATCH_REVIEW=moment` are their review pictures on the simulator.
- **Player cards** in the lobby: a signed-in member's avatar, its country and a ✓ beside
  the name (the web's memberRow).

The social switches: Playing now's 2.1 sections need `social.pitches`; a pitch's own name
needs `accounts` and `names` (the web's `namesOn`). The bot words are not switched.

## Bots

2.1 says "bot" where the app said "computer" (Jamie, 2026-12-08; the web's
src/ui/bot-words.js): PLAY A BOT, ADD BOT, "Bold Birch · bot · Pro", "A bot plays this
side.", the Bot level row (`SeatWords.bot` on the engine's "Computer" label), on the
iPhone, iPad, Apple TV and Vision Pro alike. Only words change: the engine's names
(`cpu:1`, `addComputer`, the `computer` option), the counts' names and the name a match
gives the bot's side ("Computer", the engine's default, which `names.check` takes) stay.

Review modes: `observe`, `observemoved` (the view turned, lower and closer),
`watchcard`, `noGame` and `opengames` (two open pitches listed by invented hosts).
Pictures in docs/review/observer: the 16e upright and on its side, the iPad Pro 13
after a move, Night, the card, No game here and the list.

## Your online games

The owner, 2026-12-04: a player can find the games they played online and each one's
link, kept on each device and never sent (the web's 1.37.0, docs/CLIENT.md "A pitch's
games and Your online games"). Every game on a pitch has its own replay and link,
`https://play.throwingwood.com/p/<code>#<n>` (`PitchLink.gameURL`; the web plays game
n's replay on that link; the api's `GET replay?pitch=&n=`).

- **Kept** (`OnlineGames`, `OnlineGamesKeep.swift`): when a match this device plays a
  side in starts (`countMatchStarted`, once a match on a connection) its line goes in,
  and the winner card gives it its result (`endOnlineGame`). A line is the web's: the
  code, the game number, when it started and ended, the side played, both sides' names
  as the match showed them, a series' length and place, the winner. UserDefaults
  `pitch.onlineGames`, at most 200, newest first. Observers keep nothing. Nothing new is
  sent, so the App Privacy answers do not change.
- **Shown** (3.0 polish, the Games board; the web's 3.0.9 `src/ui/your-games.js`,
  `GamesWords` word for word): Pick a pitch's YOUR GAMES pushes Your games
  (`YourGamesPage`). Signed in, it is the account's log (`GET account/games`, 20 a page
  with SHOW 20 MORE): a row is the pitch (its scene's picture, faded with the pitch; its
  name, a Quick Pitch's tag, "Backyard" for a game on a device), the people ("Won with Kai
  · vs Jo, Noor", "Lost vs Sam", "Watched · Ana vs Lukas") and the day. A row pushes the
  one game (`OneGamePage`, `HomePage.game`): the game's tag answer and its pitch's record;
  the pitch at the top (a tap opens its card; FOLLOW for a lasting pitch you do not follow),
  "You won", "Today at 7:40 PM · 2 v 2 · king down on turn 11.", the players by team ("You",
  "<n> games with you"; a tap opens a player's page; a guest, a bot or a deleted account
  has no chevron), REPLAY while the replay is kept, SHARE (the game's tag link) and PLAY
  HERE AGAIN (the pitch's lobby). A pitch that faded has no FOLLOW and no PLAY HERE AGAIN.
  No games yet: one line and the Backyard row with PLAY. A guest sees this device's pitch
  games that ended today (`GuestGames`, from the kept list above) and the wood strip
  "Sign in to keep your games." with SIGN IN, which signs in and then keeps each of those
  games for the account by its seat's proof (`claimSeat`, `POST account/claim`, as the
  badge moment's SIGN IN does). A guest's Backyard games are not in that list: the app
  keeps no list of them (the web's `guest-games.js` does).
- **WATCH** (the owner, 2026-12-04: the web's replay in the app until the app has a
  replay viewer): the game's replay alone, the web's embed `/e/<code>#<n>` on
  `PitchEndpoints.game` (play.throwingwood.com; this machine's preview on a simulator)
  (`PitchLink.replayURL`), in an SFSafariViewController sheet (`WebReplaySheet`). The
  embed never joins the pitch.
- **A game's link opened on the phone** (`/p/<code>#<n>`, from Messages or a universal
  link): that game's replay in the same sheet, never a join (`GameModel.join`). A pitch
  link without `#<n>` joins as before.

## Watch a pitch and badges (2.1)

The web's 1.47.0 is the reference (its backend/api/API.md "Watch a pitch" and "Badges",
docs/CLIENT.md "Badges"); the plan is "Throwing Wood: Accounts, Pitches and Badges"
(Jamie, 2026-12-08). Both need a signed-in account (the account client, `AccountStore`)
and go through its one door, `AccountAPI.send`. Neither is offered in Kid mode, on a
sealed pitch or to a watcher.

**Follow a pitch** (KubbPitch `Watch.swift`, the app's `PushAlerts.swift`; "follow" in
the words since 2.1.2, Jamie, 2026-12-09: "watch" means watching live; the api's routes
and records keep `watch`). Every pitch a signed-in player plays on is followed for them, but the house pitches (Jamie, 2026-12-09;
the web's API.md "Watching on its own": the api adds the watch from the match's keep or a
claimed seat, `auto` on the list). FOLLOWING ✓ in the lobby (never on a house pitch) and
UNFOLLOW in Your pitches (3.0, below; 2.1's "Pitches you follow" before it) stop a pitch for good; FOLLOW follows
it again; signed out, the lobby says "Sign in to follow this pitch." The list is the account's (`account/watch`), at most 50. Alerts are asked
for after a signed-in player's first finished online match that is not on a house pitch
(the MatchEnd board's third panel, once a device, `pitch.alertsAsked`): when the player
leaves the winner card by NEXT GAME, LOBBY or HOME, "Want a ping when <pitch> plays?"
(NOT NOW, FOLLOW) takes the place of its buttons, and either answer carries on to where
they were going; iOS's own question comes only after FOLLOW, which follows the pitch as
the lobby's FOLLOW does. The web has no such card until it has web push. A tap of FOLLOW
in the lobby asks too; nothing asks at launch; a player who says no still watches and is told alerts are off. With alerts
allowed and signed in, the device's APNs token goes to the account (`PUT account/device {
token, platform: "ios", sandbox? }`), at most once per account and token, and again at a
launch that brings a new one; `sandbox` is true only for a build whose embedded profile
says `aps-environment` `development` (an Xcode build; TestFlight and the App Store carry
none). Before signing out or deleting the account, the token comes off it (`DELETE
account/device`). An alert ("2 players on Driftwood Cove (Club). Tap to join.") carries its
pitch's code as `pitch`: tapping it opens that pitch as its link does. While the app is
open an alert shows as a banner, unless it is about the pitch on the screen. The Apple TV
and the Vision Pro get no alerts.

**The badge moment** (KubbPitch `Badges.swift`, the app's `BadgeMoment.swift`). At a
match's end, before the winner card (2.1.2, the MatchEnd board; the web's
`momentThenWinner`), while versions.json's `social` names `accounts` and `badges`, for a
match on an engine with badges (2.1 and later): the match's facts are worked out on a fresh
engine of its own release off the main thread (`badges.facts`), counted on top of what each
person is known to have (yours from `account/badges`, the others' from their cards), and
`badges.diff` says what is new. Each card with something new turns over in turn, yours
first; bots sit out; a match with nothing new shows nothing. A card is the web's (#347,
src/ui/badge-moment.js): NEW LEVEL or NEW LEVELS (BADGES for a guest), who (avatar at 32
and name), the lead (the change to the highest level) as its coin at 120, "Double · Club",
on your own card "Your 20th double. The bar starts again toward Pro." (no count for a run,
"All three levels." at Pro; another's card says the badge's words) and the way to the next
level from the counts with this match in (`MomentCard.after`), then the other changes with
their icons ("Played, Beginner"), and on your own card ALSO CLOSER: the two badges this
match did not change that are nearest their next level. The foot is ALL BADGES (yours,
signed in: the Badges sheet open on the lead), SKIP and NEXT, the one go button. It waits
for a tap: NEXT goes to the next card and past the last to the winner card, SKIP straight
to it; nothing moves on by itself. The winner card is held while the facts are worked out
(`GameModel.winnerHold`): it shows at once when the match made nothing new or anything
failed, and after 8 seconds when the facts are slow (a moment ready later is not shown).
The header and controls are hidden under it, as under the winner card. A match that moves
on under it (a new match, the lobby) takes it away quietly, with no winner card after.
Another guest's card is faded; your own is drawn plain, with SIGN IN TO KEEP THESE (a
plain button, the card's width) across it, which opens
the sign-in sheet, then keeps the match: a pitch's by `POST account/claim { pitch, n, proof
}` (the proof is sha256 of "throwing-wood seat <code> <n> <member key>"; the key, from the
Keychain, never leaves the device; `not-yet` is asked again four times), a solo match by
sending it with the session. A signed-in player on a pitch whose join carried no card is
claimed quietly at the match's end.

**The Badges board** (KubbPitch `BadgeBoard.swift`, the app's `BadgesBoard.swift`; the
web's src/ui/badges-board.js and the design's Badges board). Signed in, while badges are on,
the profile shows BADGES with "N of 63 levels" (each badge's own levels summed), the four badges whose newest level came
last (coin at 62, name, level; each opens its badge) and ALL BADGES. The Badges sheet is
"Badges" with DONE, "8 of 63 levels · 7 of 21 badges started", then each family (the
engine's order and names, `badges.list`) as rows: the coin at 52, the name, three pips, the
bar from this level's threshold to the next, and "12 of 20 to Club" (at Pro "75 doubles ·
all three levels"). A badge opens on its own with BADGES back: the coin at 148, its name
and words, pips, its level, the big bar with "25 doubles" and "50 more to Pro", and each
level with what it takes and "Reached 21 Nov" (the api's `earned`) or "Not yet". A coin not
yet earned is the Beginner's picture in grey in a dashed ring. A level once shown never
goes: the higher of the api's level and the count's. The words for what a badge counts
("doubles") are the web's `BADGE_UNITS` until the engine carries them. `BadgeBoardTests`
are the web's tests/ui/badges-board.test.mjs; `BADGES_REVIEW=sheet` or `detail` with
`MATCH_REVIEW=moment` and `SOCIAL=accounts` are the review pictures on the simulator.

**Badges from the server** (3.0; the web's docs/VERSIONS.md "/badges.json" and its "What
the Apple apps mirror"; Jamie, 2026-12-10: new badges with no App Store release). Every
badge comes from the site's `/badges.json` (`BadgeCheck`, fetched and kept as the hollers'
list is; `BadgeList(json:)` checks it as the web's `readBadgeList`), held by `BadgeDefs`;
the newest engine's `badges.list` only while none is held. Any badge it names is drawn,
whatever its `kind`: its name, words, family and its own levels, three or one. A one-level
badge (`one`, "Got it") has one pip, no bar and no counts: "Got it" and the day it came,
or "Not yet"; "N of M levels" sums each badge's own levels. A badge the app bundles no art
for draws the list's `icon`, filled in at the smallest size that covers it
(`ServedBadgeArt`). The api's `level` `"one"` is rank 1 (`Badges.rank`). The badge moment
stays the engine's. A TestFlight build (`BuildChannel`, its receipt the sandbox's; never a
Debug build or the simulator) sends `x-throwing-wood-channel: testflight` on its signed-in
api calls, for the Tester badge. `ServedBadgesTests`; `BADGES_REVIEW=served` or
`served-detail` (Tester) shows the served list on the simulator.

**A signed-in player's solo matches are sent** (the plan's "How a badge is kept": games on
a device earn Throws and Matches, Jamie, 2026-12-08): at the winner card of a finished,
complete, non-Kid match on 2.1 or later, `POST game { g: { mode: "solo", client: "ios",
engine, start, actions, hashes } }` with the session. A guest's solo matches stay on the
device as before; practice is never sent.

## An iPad as the pitch display

The owner, 2026-12-04: "I do also want to bring the kiosk option to iPad so friends could
use a spare iPad as the pitch display while they are playing." An iPad shows a pitch the way
the Apple TV does (docs/TVOS.md): the iPad hosts it, the players join with their phones and
throw there, and the iPad shows the match broadcast-style. It is the TV's own code, not a
copy: the TV app's screens and model are in `PitchDisplay/` at the top of the repository,
a folder built into both the TV app and the iPhone and iPad app (`DisplayModel`, the views,
the attract match's board), and `DisplayPlatform.swift` holds what differs.

- **Where it is.** Pick a pitch's foot, on an iPad only, has PITCH DISPLAY beside YOUR GAMES, with
  one line on what it does (`DisplayWords.offer`). It leaves any pitch the iPad is on and
  covers the game with the display (`GameModel.openDisplay`, `DisplayHost` over
  `GameView`). HOME on the display's start screen closes it (`DisplayModel.close`: every
  pitch and the kiosk pitch left, the attract match let go) and Pick a pitch is back. A
  pitch link opened while it shows closes it first.
- **What it shows.** Everything the TV's does, in the TV's words with "iPad" for "TV": the
  start menu over the computer's attract match, START A PITCH FOR THIS IPAD and WATCH AN
  OPEN GAME, the screensaver after 20 s with the kiosk pitch's QR code, the kiosk's
  countdown that starts a match by itself once a phone takes a side, ADD COMPUTER and the
  seats, the broadcast, the instant replay and the winner card, and its two settings,
  Stay on as a kiosk (the iPad never sleeps on the start screen) and Screensaver sound.
- **A finger for the remote.** Every button is pressed where it is. A tap on the
  screensaver brings the menu back and presses nothing. A tap on the match shows two
  controls at the top for 5 s: WIDE VIEW (or THROWER’S VIEW), the TV's Play/Pause, and
  LEAVE PITCH, the TV's Menu, asking first where the TV asks. With VoiceOver on they stay.
  The remote's focus sections and commands are nothing on the iPad (`remoteSection`,
  `onRemoteExit` and the rest).
- **The size.** The TV's screens are drawn for 1920 by 1080 points; the iPad lays them out
  at that size and its window's shape and scales them whole (`DisplayScale`): about 0.71
  on a 13-inch iPad on its side and 0.59 on an iPad mini, so the TV's 30 pt words read at
  18 to 21 pt. Upright the scale is the width's and the screens have room under them; on
  its side is the way to stand it. The pitch itself is drawn at the screen's scale, at most
  2, as the game's board is.
- **Counts** (docs/ANALYTICS.md): `display_opened`, its own three screens and match start
  and finish, and the TV's other actions, told apart by the platform.

Lock a patio iPad to the display with Guided Access (Settings, Accessibility): the app
has no lock of its own. Keep it on power: Stay on as a kiosk keeps the screen lit.

## Leaving and reconnecting

A dropped socket retries with the same device member ID: the first time at a random
wait under 300 ms, then 1 s doubling to 10 s, each a quarter either way at random (the
web's numbers). The device coming online or the app becoming active retries at once
(or sends a `ping` on an open socket). The literal `ping` goes after 20 s with nothing
heard, and no answer in 10 s means a dead socket. A lobby write or START unanswered in
10 s reconnects to find out. The rejoin resumes by sequence (the missed actions, or the
whole match from its head when too far behind) and actions still on their way go again
with the same ids, answered once. Background closes the socket, keeping the pitch in
memory; foreground rejoins. Home leaves the pitch. The pitch server hands the host on
by itself when the host leaves or is away; nobody claims it. Still not connected after
8 s, the screen says it cannot reach the server and the client keeps trying; a drop
after joining stays RECONNECTING. `replaced`, and a join refused as full, no-pitch,
bad-member, bad-role, already-joined or bad-message, end the client for good. Every
such state offers Home.

## Scope and verification

The addresses live in `PitchConfiguration`, one value each: the pitch server
(`wss://pitch.throwingwood.workers.dev`), the API
(`https://throwingwood.com/api/`) and the site. A Debug build takes
`PITCH_SERVER_URL`, `PITCH_API_URL` and `REELS_URL` from the environment, and a
simulator build defaults to 127.0.0.1 (the pitch server's `wrangler dev` on 8797, the
API stand-in on 8798). The Kit's tests run against `FakePitch`, an in-process pitch
server written from PROTOCOL.md, and `LocalPitchServerTests` plays a short match over
real sockets against the pitch server's own `wrangler dev` on 127.0.0.1 when
`PITCH_LOCAL_URL` names it. The review harness that made the pictures below
(`tools/online-snapshots.py` and `online-review.mjs`) seated its invented players
through the web's old Room client and its local rooms server, and was removed with
them on 2026-11-21. A harness on the pitch server's `wrangler dev` is open; the app's
simulator checkpoints (`ONLINE_REVIEW`, `OnlineReview.swift`) stay for it, and the
modes below are its scenarios.
Review images and baselines are in docs/review/online.
The two phone sizes use the same scenarios and the existing tile comparator.
With --landscape left or right the same scenarios run on a phone on its side,
named `<phone>-landscape-<mode>.png` (the 16e turned right, the Pro Max left).
The match takes the web's wide arrangement, HOLLER at the top right (SHOUT in these
pictures, which are older than its new name), and the lobby
and menu cards scroll from their titles (docs/RENDER.md "A phone on its side").
The plan block at the far edge and the raise and punishment bar are the solo
screen's own views, shown online only to the player who acts; the online review
scenarios watch, so their pictures show neither, and the solo pictures stand
for both.
With --scene night or neon (capture only) the host picks the scene in the lobby
before the picture, named `<phone>-<scene>[-landscape]-<mode>.png`, e.g.
[the night lobby](review/online/iphone-16e-night-host.png) and
[neon](review/online/iphone-17-pro-max-neon-host.png).
With --ipad the same scenarios run on the iPad mini and the iPad Pro 13-inch
(`ipad-mini-<mode>.png`, `ipad-pro-13-<mode>.png`, and `-landscape-` turned left):
the same screens on a bigger screen (docs/RENDER.md "An iPad"), the cards at the
web's widths and centred, e.g. [the lobby](review/online/ipad-mini-host.png),
[on its side](review/online/ipad-pro-13-landscape-host.png),
[Send feedback](review/online/ipad-mini-feedback.png) and
[a match, watching](review/online/ipad-pro-13-landscape-flight.png).

| On its side | Small iPhone | Large iPhone |
| --- | --- | --- |
| Play online | [16e](review/online/iphone-16e-landscape-entry.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-entry.png) |
| Join a pitch | [16e](review/online/iphone-16e-landscape-join.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-join.png) |
| Lobby, sharing | [16e](review/online/iphone-16e-landscape-share.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-share.png) |
| Lobby, host | [16e](review/online/iphone-16e-landscape-host.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-host.png) |
| Lobby, guest | [16e](review/online/iphone-16e-landscape-guest.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-guest.png) |
| A match, watching | [16e](review/online/iphone-16e-landscape-flight.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-flight.png) |
| HOLLER (then SHOUT) | [16e](review/online/iphone-16e-landscape-shout.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-shout.png) |
| Handoff | [16e](review/online/iphone-16e-landscape-handoff.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-handoff.png) |
| Winner | [16e](review/online/iphone-16e-landscape-winner.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-winner.png) |
| Pitch menu | [16e](review/online/iphone-16e-landscape-menu.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-menu.png) |
| Send feedback, a throw | [16e](review/online/iphone-16e-landscape-report.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-report.png) |
| Send feedback, something else | [16e](review/online/iphone-16e-landscape-feedback.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-feedback.png) |
| Pitch not found | [16e](review/online/iphone-16e-landscape-notFound.png) | [17 Pro Max](review/online/iphone-17-pro-max-landscape-notFound.png) |

The phone uses the pointer dial, native sharing, pickers and a HUD for the phone upright or on its side.
Archived replay playback, embeds, browser shortcuts,
and the browser's full menu are outside this screen. The phone does
not resume a room after process termination. A player can rejoin by link or
code with the same member ID. An incoming pitch link uses the same join flow
as a pasted link. See [Universal Links](UNIVERSAL-LINKS.md) for activation.
