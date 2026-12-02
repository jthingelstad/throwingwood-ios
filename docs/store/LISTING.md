# The App Store listing for 1.8.0

The words for App Store Connect for version 1.8.0, one section a platform. The App Store
record (app id 6836326990, bundle `com.throwingwood.app`) carries three platforms since
2026-12-01: iOS (iPhone and iPad), tvOS and visionOS. Description, keywords, promotional
text, What's New and screenshots are set for each platform's version; name, subtitle,
category, age rating and App Privacy are the app's, shared by all three
([Apple: platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/),
[adding platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/)).
Adding a platform copied everything but the promotional text, description and screenshots,
so the tvOS and visionOS versions carry the iPhone's keywords and review notes today
(read from App Store Connect on 2026-12-02).

Every sentence here was checked against `main` at `3e3a1aa` (app 1.8.0, Kubb Engine
1.12.0) and the web at throwingwood.com (1.23.0 on engine 1.12.0) on 2026-12-02. The
release readiness report is [RELEASE-1.8.0.md](RELEASE-1.8.0.md); the review notes and
What to Test are [REVIEW-NOTES.md](REVIEW-NOTES.md).

Apple's limits: description and What's New 4,000 characters, promotional text 170,
keywords 100 bytes, words separated by commas. What's New is not offered on an app's first
version; whether App Store Connect counts the tvOS and visionOS versions as first versions
was not verified, so their What's New is written in case the field is there.

The app's own fields stay as they are: name "Kubb: Throwing Wood", subtitle "The lawn game,
in your hand" (the players throw from their phones on Apple TV too), Games with Sports and
Family, rated 4+, `https://throwingwood.com/support/` and `https://throwingwood.com/privacy/`.

## iPhone and iPad (iOS 1.8.0)

### Description

> Six batons. Ten kubbs. One king. Kubb is the lawn game of knocking down your opponent's
> wooden blocks before you topple the king, and Throwing Wood puts the pitch in your hand:
> set your arc, from a high lob to a low, hard drive, your tilt and your stance, then throw
> with the clock, the linear meter or Direct, a draw and a stroke of your thumb.
>
> Play the computer at four levels, from a gentle Kid match (three kubbs a side, thrown
> from the cones) to Pro. Send a pitch link to a friend and play opposite sides of the same
> match, on iPhone, iPad or a web browser at throwingwood.com, with every throw the same on
> both, and fill out either team with computer players at their own levels. Start a pitch
> on an Apple TV and the TV shows the match to the room while everyone throws from their
> phone.
>
> Nine scenes, each its own ground and kubb set: the Park, the Beach's loose sand, Camping
> under the full moon, a Tournament field with matches going on around you, the Court's foam
> mat inside low boards, Snow, the black and white of the original handheld game, Techno's
> grid of light and Mars, with its own gravity and rocks on the pitch. The Court and Techno
> sound like themselves, and every pitch is flat. Raise your field kubbs, place the punishment kubbs, and read the finished
> game back on its score sheet in Planet Kubb notation.
>
> Player and team names come from the game's own word lists. Send a preset phrase or emoji
> to the other side with HOLLER. No ads, no tracking.

### Promotional text

> Nine scenes, each its own ground and kubb set, and online play with the web again.
> Start a pitch on an Apple TV and throw from your phone.

### Keywords (94 bytes, unchanged)

`kubb,lawn game,baton,king,viking chess,backyard,throw,toss,scenes,kids,multiplayer,score sheet`

### What's New in 1.8.0

> Play online with the web again: start a pitch, share its link, and a friend joins from a
> phone or a browser at throwingwood.com. Everyone on a pitch needs this version or the
> web. Start a pitch on an Apple TV and the TV shows the match while everyone throws from
> their phone.
>
> Each of the nine scenes is now one place with its own ground, kubb set and sounds. Snow
> takes Minnesota's place, the Court plays on a foam mat with the sound of its hall, and
> Techno has sounds of its own. Every pitch is flat and stays as it is through a match.
>
> A new throw control in Settings: Direct, beside Clock and Linear. Thrown kubbs land closer
> to where you aim them, and the computer's throw to go flies straighter. VoiceOver keeps
> the meter and the map on the first throw of every turn.
>
> A match saved by an earlier version cannot be continued in this one: start a new match.
> Your name, settings and app icon carry over.

What changed since 1.4.0, the App Store's version, for whoever edits this: engine 1.10
(no wear, craters or footprints; Court on foam; the newest engine only), 1.11 (every pitch
flat), 1.12 (re-measured inkast aim tables, the computer's baton to go thrown with its
current hand); Snow in place of Minnesota (`SceneLook.catalogue`); the Court's hall and
foam sounds and Techno's synthesized sounds (`SceneSounds`); the Direct throw control (pull
request 117); VoiceOver's meter and minimap fix (124); online play on the pitch server's
revision 2 only. On updating, a kept match from 1.4.0 is refused with one sentence and
dropped (QA of 2026-12-02 checked that name, sound, haptics, throw control, side, throw
level, computer level, scene and app icon survive).

## Apple TV (tvOS 1.8.0)

### Description

> Put a kubb pitch on the big screen. Kubb: Throwing Wood on Apple TV is the room's screen
> for kubb, the lawn game of knocking down wooden kubbs before you topple the king. The
> players throw on their phones, and the TV shows every throw.
>
> Left on its own, the TV plays the computer against the computer, scene after scene, and
> after a moment a QR code appears in the corner. Scan it with an iPhone: Kubb: Throwing
> Wood opens the pitch, and without the app the same match plays in the phone's browser
> at throwingwood.com. Pick a team, and the match starts by itself 20 seconds later, with
> the computer on any empty side.
>
> Or start a pitch with the remote, add computer players to either team at Beginner, Club
> or Pro, and press Start match. Each throw follows from the thrower's end to where it
> lands, a throw that fells two kubbs or the king plays again, slower, and Play/Pause shows
> the whole pitch. You can also watch an open game others are playing.
>
> Nine scenes, each its own ground and kubb set: Park, Beach, Camping, Tournament, Court,
> Snow, Black & White, Techno and Mars.
>
> Every name is made from the game's own word lists. No ads, no tracking. The remote has
> no throw controls: the throwing is done on phones.

### Promotional text

> The room's screen for a match of kubb. Scan the code on the TV, pick a team on your
> phone and throw: the TV shows every throw to everyone.

### Keywords (95 bytes)

`kubb,lawn game,party game,living room,viking chess,backyard,multiplayer,family,kiosk,scoreboard`

### What's New

> Throwing Wood comes to Apple TV: the screen for a match the room plays on its phones,
> with a match of the computer against the computer and a QR code to join while nobody is
> playing.

## Apple Vision Pro (visionOS 1.8.0)

Apple's visionOS rules for the listing: no "Apple Vision Pro" in the app's name, and the
app and the device are not called AR, VR, XR, MR or a headset
([Apple: visionOS submission](https://developer.apple.com/visionos/submit/)). The words
below follow that.

### Description

> Kubb, the lawn game, at life size in your room. Kubb: Throwing Wood lays a real 5 by 8
> metre pitch on your floor with your throwing spot at your feet. Pinch the baton at your
> hip, swing underhand and open your fingers: hand tracking turns your swing into the
> throw, and the same swing always makes the same throw.
>
> Play the computer, from a gentle Kid match to Pro, or practise. Raise your field kubbs by
> pinching an end, place the punishment kubbs, and watch the computer's batons fly toward
> you. Short of floor? Tabletop puts the same match on a table, to play seated with a
> pinch, a pull and a flick. Throw by holding throws with a look and a held pinch in place
> of a swing.
>
> Replay the last throw slowly, from the line or beside the targets, then freeze it and
> walk round it: Inspect shows each piece's collision shape, where it meets the ground, the
> throw's path and the surface's numbers as the game's physics uses them. Inspect a set
> stands a corner stake, a kubb, the king and a baton at true size, to pick up and turn.
>
> Nine scenes, each its own ground and kubb set: the Park, the Beach, Camping in a
> clearing of pines by a campfire, a Tournament with live matches on the pitches round
> yours, the Court's foam mat, Snow, Black & White, Techno and Mars.
>
> Every name is made from the game's own word lists. No ads, no tracking. This version
> plays against the computer; online play is on iPhone, iPad and the web.

### Promotional text

> A kubb pitch at life size on your floor. Pinch the baton, swing underhand and let go,
> or play the same match on a table.

### Keywords (92 bytes)

`kubb,lawn game,life size,viking chess,backyard,throw,baton,physics,family,tabletop,immersive`

### What's New

> Throwing Wood comes to Apple Vision Pro: a life-size pitch on your floor, a swing of your
> arm to throw, a tabletop match, and an inspector for every set and every throw.

## Checked against the code

| Claim | Where it is true on main |
| --- | --- |
| Clock, Linear and Direct | `ThrowingWood/MeterSettings.swift` ("Throw control") |
| Kid, Beginner, Club, Pro; Kid three kubbs a side from the cones | the engine's level row; QA iPhone and Vision Kid matches |
| Nine scenes and their names | `SceneLook.catalogue`; engine `core/scenes.lua` |
| Court: foam mat, low boards, still air | `core/scenes.lua` (`court`, `foam`, four `board` obstacles, `still`) |
| Mars: its own gravity, rocks | `core/scenes.lua` (`law = { g = 3.71 }`), its seeded obstacles |
| A scene's sounds | `SceneSounds` (wood, hall, techno) |
| Every pitch flat | engine 1.11.0 `ground.flat` |
| Online with the web | web 1.23.0 on engine 1.12.0; `/versions.json` `onlinePlay` 1.8.0 |
| TV: attract match, QR after 20 s, countdown 20 s, computer on an empty side | `KioskTune` (`idle`, `countdown`), docs/TVOS.md "Attract mode" |
| TV: computer players at Beginner, Club or Pro | docs/TVOS.md "Computer players" |
| TV: replay of a throw that fells two kubbs or the king, 0.4 pace | `ShotReplay.notable`, docs/TVOS.md |
| TV: a phone without the app plays in the browser | docs/TVOS.md "A phone without the app" |
| Vision: 5 by 8 m pitch, the swing, Tabletop, Throw by holding, Replay, Inspect, Inspect a set | docs/VISIONOS.md; `ThrowingWoodVision/` |
| Vision: no online play | no `PitchClient` or `OnlinePitch` in `ThrowingWoodVision/` |
| No ads, no tracking | no ad or tracking code; with pull request 132, anonymous counts that are not tracking |
