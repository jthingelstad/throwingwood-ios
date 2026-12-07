# The App Store listing for 2.0.0

The words for App Store Connect for version 2.0.0, one section a platform. The App Store
record (app id 6836326990, bundle `com.throwingwood.app`) carries three platforms since
2026-12-01: iOS (iPhone and iPad), tvOS and visionOS. Description, keywords, promotional
text, What's New and screenshots are set for each platform's version; name, subtitle,
category, age rating and App Privacy are the app's, shared by all three
([Apple: platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/),
[adding platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/)).

2.0.0 is the App Store candidate for all three platforms (Jamie, 2026-12-05 and
2026-12-06): Kubb Engine 1.13.10, the timed throw everywhere, best of and play again
online, the online games list and the nine fuller scenes. The iPhone and iPad's App Store
version is 1.9.0; the Apple TV and Vision Pro 1.9.0 submissions were withdrawn from App
Review on 2026-12-06, so 2.0.0 is their first version in the store, and Apple takes no
What's New on a platform's first version. Every sentence here was checked against `main`
with this pull request (engine 1.13.10); check it against the submitted build.

These are drafts for Jamie (STATE.md: he wants to think the listing through before the
submission). Nothing is in App Store Connect until he approves them.

Apple's limits: description and What's New 4,000 characters, promotional text 170,
keywords 100, words separated by commas. The counts below are characters (all ASCII, so
bytes too).

The app's own fields stay as they are: name "Kubb: Throwing Wood", subtitle "The lawn game,
in your hand", Games, rated 4+, privacy policy `https://throwingwood.com/privacy/`; each
version's support URL `https://throwingwood.com/support/` and marketing URL
`https://throwingwood.com/`. Only en-US exists; no language is added.

## iPhone and iPad (iOS 2.0.0)

### Description (1,574 characters)

> Six batons. Ten kubbs. One king. Kubb is the lawn game of knocking down your opponent's
> wooden blocks before you topple the king, and Throwing Wood puts the pitch in your hand.
> Set your arc, from a high lob to a low, hard drive, your tilt and your stance. Then
> throw: pull back for distance, let go to start the swing, and tap as it crosses the
> mark. Timing makes the throw, and real physics does the rest.
>
> Play the computer at four levels, from a gentle Kid match (three kubbs a side, thrown
> from the cones) to Pro. Send a pitch link to a friend and play opposite sides of the
> same match, on iPhone, iPad or a web browser at throwingwood.com, with every throw the
> same on both. Fill out either team with computer players at their own levels, play best
> of 3, 5 or 7, and tap PLAY AGAIN for the next game. Start a pitch on an Apple TV and the
> TV shows the match to the room while everyone throws from their phone.
>
> Nine scenes, each its own place, ground, kubb set and sounds: the Park, the Beach's
> loose sand, Camping under the full moon, a Tournament field with matches going on around
> you, the Court's foam mat inside low boards, Snow among the pines, the black and white
> of the original handheld game, Techno's grid of light and Mars, with its own gravity and
> rocks on the pitch. Every pitch is flat. Raise your field kubbs, place the punishment
> kubbs, and read the finished game back on its score sheet in Planet Kubb notation.
>
> Player and team names come from the game's own word lists. Send a preset phrase or emoji
> to the other side with HOLLER. No ads, no tracking.

### Promotional text (133 characters)

> Throwing Wood 2.0: one throw, all timing. Pull back, let go and tap on the mark. Then
> play a friend best of 3, 5 or 7 in nine scenes.

### Keywords (96 characters)

`kubb,lawn game,baton,king,viking chess,backyard,throw,timing,scenes,kids,multiplayer,score sheet`

### What's New in 2.0.0 (752 characters)

> Throwing Wood 2.0 has one throw, the timed throw. Pull down for distance, let go to
> start the swing, and tap as it crosses the solid mark. A light bar appears beside your
> finger while you throw, and two fingers move your stance. Easy, Standard and Hard set
> how wide the marks are. Clock, Linear and Direct are gone.
>
> Online, everyone can tap PLAY AGAIN when a game ends, and the host can make a pitch best
> of 3, 5 or 7. Your online games are kept in a list. When the other side throws, you
> watch from the side, like a match on TV.
>
> The nine scenes are fuller, with more around every pitch, and other matches going on
> beside yours at the Tournament and on the Court.
>
> To play together online, everyone needs 2.0 or the web game at play.throwingwood.com.

What changed since 1.9.0, the App Store's version, for whoever edits this: the timed throw
replaced Clock, Linear and Direct (app 1.10; `TimedThrow`, `ThrowHud`, `ThrowGhost`; a
pull mostly down from the target's ring throws too, PR 178); best of 3, 5 or 7 and PLAY
AGAIN on a pitch and the online games list (app 1.11); the TV camera for the other side's
throws (engine 1.13.2); the fuller scenes and live neighbours on the Tournament and the
Court (engine 1.13.4 to 1.13.8: `wood.palette`, `wood.piece`, `wood.field`, `wood.sets`);
engine 1.13.10's stricter replay checks. A kept match from 1.9.0 is on engine 1.13 and
carries over.

## Apple TV (tvOS 2.0.0)

### Description (1,231 characters)

> Put a kubb pitch on the big screen. Kubb: Throwing Wood on Apple TV is the room's screen
> for kubb, the lawn game of knocking down wooden kubbs before you topple the king.
>
> Start a pitch and everyone throws from their own phone while the TV shows every throw.
> Scan the QR code on the screen with an iPhone: Kubb: Throwing Wood opens the pitch, and
> without the app the same match plays in the phone's browser at throwingwood.com. Add
> computer players to either team at Beginner, Club or Pro, and press Start match. Each
> throw follows from the thrower's end to where it lands, a throw that fells two kubbs or
> the king plays again, slower, and Play/Pause shows the whole pitch. You can also watch
> an open game others are playing.
>
> Or play on the TV itself: practise, or play the computer, with the Siri Remote or a game
> controller. Swipe down to pull back, lift to start the swing, and click as it crosses
> the mark.
>
> Left on its own, the TV plays the computer against the computer, scene after scene, with
> a code in the corner to join.
>
> Nine scenes, each its own ground and kubb set: Park, Beach, Camping, Tournament, Court,
> Snow, Black & White, Techno and Mars.
>
> Every name is made from the game's own word lists. No ads, no tracking.

### Promotional text (122 characters)

> The room's screen for a match of kubb. Scan the code and throw from your phone, or play
> the computer with the Siri Remote.

### Keywords (96 characters)

`kubb,lawn game,party game,living room,viking chess,backyard,multiplayer,family,remote,scoreboard`

### What's New

None: 2.0.0 is the platform's first version in the store, and App Store Connect refuses
What's New there (HTTP 409 `STATE_ERROR` on 1.9.0, 2026-12-02).

## Apple Vision Pro (visionOS 2.0.0)

Apple's visionOS rules for the listing: no "Apple Vision Pro" in the app's name, and the
app and the device are not called AR, VR, XR, MR or a headset
([Apple: visionOS submission](https://developer.apple.com/visionos/submit/)). The words
below follow that, and say nothing about online play.

### Description (1,353 characters)

> Kubb, the lawn game, at life size in your room. Kubb: Throwing Wood lays a real 5 by 8
> metre pitch on your floor with your throwing spot at your feet. Pinch the wood at your
> hip and pull your hand back, open your fingers to start the swing, and pinch again as it
> crosses the mark. Timing makes the throw, and the same timing always makes the same
> throw.
>
> Play the computer, from a gentle Kid match to Pro, or practise. Raise your field kubbs
> by pinching an end, place the punishment kubbs, and watch the computer's batons fly
> toward you. Short of floor? Tabletop puts the same match on a table, to play seated.
> THROW on the board takes the same throw on three presses, for anyone who cannot pull.
>
> Replay the last throw slowly, from the line or beside the targets, then freeze it and
> walk round it: Inspect shows each piece's collision shape, where it meets the ground,
> the throw's path and the surface's numbers as the game's physics uses them. Inspect a
> set stands a corner stake, a kubb, the king and a baton at true size, to pick up and
> turn.
>
> Nine scenes, each its own ground and kubb set: the Park, the Beach, Camping in a
> clearing of pines by a campfire, a Tournament with live matches on the pitches round
> yours, the Court's foam mat, Snow, Black & White, Techno and Mars.
>
> Every name is made from the game's own word lists. No ads, no tracking.

### Promotional text (128 characters)

> A kubb pitch at life size on your floor. Pinch, pull back and let go, then pinch on the
> mark. Or play the same match on a table.

### Keywords (92 characters)

`kubb,lawn game,life size,viking chess,backyard,throw,baton,physics,family,tabletop,immersive`

### What's New

None, as on Apple TV: 2.0.0 is the platform's first version in the store.

## Checked against the code

| Claim | Where it is true |
| --- | --- |
| The timed throw: pull, let go, tap on the mark; Easy, Standard, Hard | `TimedThrow`, `ThrowHud`, `ThrowChoice`; docs/RENDER.md "The meter" |
| Best of 3, 5 or 7; PLAY AGAIN; the online games list | the engine's `pitch.*` lobby rows; docs/ONLINE.md |
| Watching the other side from the side (the TV camera) | engine 1.13.2 kind `watch`; docs/MATCH.md |
| TV: practice and solo with the Siri Remote or a controller | docs/TVOS.md "Playing on the TV" (`CouchThrow`) |
| Vision: pinch and pull, open, pinch on the mark; THROW on three presses | docs/VISIONOS.md "Throwing" (`SpatialPull`, `TimedHud`) |
| Kid, Beginner, Club, Pro; Kid three kubbs a side from the cones | the engine's level row; QA iPhone and Vision Kid matches |
| Nine scenes and their names | `SceneLook.catalogue`; engine `core/scenes.lua` |
| Court: foam mat, low boards, still air | `core/scenes.lua` (`court`, `foam`, four `board` obstacles, `still`) |
| Mars: its own gravity, rocks | `core/scenes.lua` (`law = { g = 3.71 }`), its seeded obstacles |
| A scene's sounds | `SceneSounds` (wood, hall, techno) |
| Every pitch flat | engine 1.11.0 `ground.flat` |
| The aim offered keeps the king out of the line; "the king is in the way" | engine 1.13.0 (`session/throw.lua`, `aim.kingInLine`), and the iPhone's warning |
| Online with the web | the web on the same engine minor as 2.0.0 (1.13; `/versions.json` `onlinePlay` set to 2.0.0 the day it is released) |
| TV: attract match with a code to join | `KioskTune`, docs/TVOS.md "Attract mode" |
| TV: computer players at Beginner, Club or Pro | docs/TVOS.md "Computer players" |
| TV: replay of a throw that fells two kubbs or the king, 0.4 pace | `ShotReplay.notable`, docs/TVOS.md |
| TV: a phone without the app plays in the browser | docs/TVOS.md "A phone without the app" |
| Vision: 5 by 8 m pitch, Tabletop, Replay, Inspect, Inspect a set | docs/VISIONOS.md; `ThrowingWoodVision/` |
| No ads, no tracking | no ad or tracking code; with pull request 132, anonymous counts that are not tracking |
