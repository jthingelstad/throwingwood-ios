# Review notes and What to Test for 1.8.0

The words for App Review's notes (App Store Connect, App Review Information, at most 4,000
characters each) and for TestFlight's What to Test (at most 4,000), one each for the
iPhone and iPad, the Apple TV and the Apple Vision Pro apps. Read from App Store Connect on
2026-12-02: the tvOS and visionOS versions carry a copy of the iPhone's 1.4.0 notes, which
end on a "Version 1.4.0" paragraph about Court and Mars; replace all three.

For every platform: **sign-in required: no** (no demo account; there is nothing to sign in
to). **Contact information**: unchanged, as App Store Connect already holds it for all
three versions (DISTRIBUTION.md "The App Store submission"); nothing here changes it.
**Attachment**: none.

Checked against `main` at `3e3a1aa` and the live web (1.23.0, engine 1.12.0) on
2026-12-02. A reviewer's phone with the App Store's 1.4.0 of the iPhone app cannot join a
1.8.0 pitch (the pitch asks it to update), hence the lines about Safari below.

## iPhone and iPad: review notes

> Kubb: Throwing Wood is a free hobby game made by one person. It is the lawn game kubb:
> throw six batons to knock down the other side's kubbs, then the king.
>
> No account and no sign-in: there is nothing to log in to, so no demo account is needed.
> PRACTICE and PLAY THE COMPUTER work offline.
>
> Online play: tap PLAY ONLINE, then START A PITCH, and share the pitch's link. To play the
> other side yourself, open that link in a web browser (the same match plays at
> https://throwingwood.com) or on a second iPhone or iPad with this version. Either team can
> also be filled with computer players, so one device is enough to see a whole online match.
>
> Player content: players type nothing that others see. Every player and team name is picked
> from names the game makes from its own word lists, and the only messages between players
> are HOLLER, a fixed list of 24 preset phrases (such as NICE!, OOH!, TOK!, UNLUCKY) and 12
> emoji; a device shows only exact members of that list. Send feedback goes privately to the
> developer, with a picture of the pitch the player may paint on.
>
> Photos: the app asks for add-only photo access only when you choose Save Video on a
> finished match's highlight reel. It never reads the library.
>
> Version 1.8.0: on the home screen, tap PLAY THE COMPUTER and pick any of the nine scenes;
> each scene is its own ground and kubb set, so there is no surface or set to choose. Settings
> (the gear on the home screen) has the new Direct throw control beside Clock and Linear. A
> match saved by an earlier version is not continued: the app says so once and starts fresh.
>
> This record also carries the Apple TV and Apple Vision Pro apps, each with notes of its
> own. To see the iPhone with the Apple TV app: on the TV choose "Start a pitch for this
> TV", scan the TV's QR code with this iPhone, and pick a team.
>
> Help: https://throwingwood.com/support/  Privacy: https://throwingwood.com/privacy/

## Apple TV: review notes

> Kubb: Throwing Wood on Apple TV is the screen for a shared match of kubb, the lawn game.
> It is watch-only by design: the players throw on their own phones, and the TV shows every
> throw to the room. The Siri Remote moves the focus and presses buttons; it never throws.
>
> No account and no sign-in, so no demo account is needed.
>
> With the TV alone: launch the app and leave the remote. The start screen plays a match of
> the computer against the computer behind the menu, scene after scene; after 20 seconds the
> menu fades and a small card with a QR code and a link appears at the lower left. Any press
> brings the menu back. "Watch an open game" lists matches others are playing (often none).
>
> To play with only your own phone and the TV (about 3 minutes):
> 1. On the TV, choose "Start a pitch for this TV" (or let the menu fade and use the card's
>    QR code). The TV shows a QR code, a 12-character code and an address,
>    throwingwood.com/p/ followed by the code.
> 2. On an iPhone, open Safari and type that address. The web version of the game opens on
>    the same pitch; nothing needs to be installed. (Scanning the QR code with the Camera
>    also works, but if an older version of Kubb: Throwing Wood is on the phone the link
>    opens that app, which asks to be updated; typing the address in Safari avoids that. The
>    iPhone app 1.8.0 under review opens the pitch directly.)
> 3. On the phone, join Team A. The TV shows the name in its lobby. Press Start match on
>    the TV (or, on the start screen's own pitch, wait: the match starts by itself 20
>    seconds after someone has taken a side). The computer plays Team B, and the TV throws
>    for it.
> 4. Throw from the phone as its screen shows (aim, then swing the meter). Each throw plays on the TV,
>    and a throw that fells two kubbs or the king is played again, slower. Play/Pause on the
>    remote switches to a view of the whole pitch. The remote's Back button leaves the pitch.
>
> The lobby's Add computer puts computer players on either team (Beginner, Club or Pro); a
> match needs at least one person on a phone.
>
> Screen: "Stay on as a kiosk" on the start screen is on by default, so the TV does not
> sleep while the start screen plays its computer match; turn it off and tvOS sleeps the TV
> as usual. The QR card moves a few points every three minutes. A pitch on screen keeps the
> TV awake while it is shown.
>
> Names are generated from the game's word lists; nothing typed by a player is shown.
>
> Help: https://throwingwood.com/support/  Privacy: https://throwingwood.com/privacy/

## Apple Vision Pro: review notes

> Kubb: Throwing Wood for Apple Vision Pro is a solo game of kubb, the lawn game, against
> the computer, with practice and an inspector for its sets and throws. It has no online
> play in this version.
>
> No account and no sign-in, so no demo account is needed.
>
> To play: on Home pick a scene, then "Play the computer" and an opponent (Kid, Beginner,
> Club or Pro). A life-size pitch, 5 by 8 metres, opens on the floor with your throwing spot
> at your feet; the app asks once for hand tracking. The baton waits by your right hip:
> pinch it, swing your arm underhand and open your fingers to throw. Look at a kubb and
> pinch to aim at it.
>
> Without a swing: turn on "Throw by holding" on Home (or More on the board). Then press
> and hold "Hold to throw" on the board (or look at the target, pinch and hold) and let go:
> a ring fills at the target and a mark on it shows the planned strength. If hand tracking
> is not allowed, the baton is thrown by pinching it, pulling it back and pushing it
> forward.
>
> Short of floor: "Tabletop" on the board puts the same match on a table in a volume, to
> play seated with a pinch, a pull and a flick. "Life-size" brings it back.
>
> Also try: "Replay" (the last throw, slowly, from the line or by the targets), "Inspect"
> (the moment frozen, with each piece's collision shape, ground contacts and the throw's
> path), and "Inspect a set" on Home (a stake, kubb, king and baton at true size to pick
> up). "Home" on the board, or the Digital Crown, keeps the match; "Resume match" on Home
> carries it on.
>
> Hand tracking: used only to follow the pinch, the swing and the release; hand data never
> leaves the device. Names are generated from the game's word lists.
>
> Help: https://throwingwood.com/support/  Privacy: https://throwingwood.com/privacy/

## TestFlight: What to Test in 1.8.0

### iPhone and iPad

> 1.8.0 is on Kubb Engine 1.12: it plays online with the web at throwingwood.com, and with
> no older version.
>
> - Start a pitch, open its link on the web or a second device, and play a match to the
>   end. Leave a match with HOME and come back by its link: the match should show within a
>   few seconds, never an empty pitch.
> - Your first match against the computer: play it without moving the target for the first
>   few batons and say what happens.
> - Every scene: does each look and sound like itself? Listen for the Court's foam thud and
>   Techno's own sounds, and feel the landing haptics.
> - Settings, Throw control: try Direct beside Clock and Linear.
> - If you had a match in progress on an earlier version: the app should say once that it
>   cannot continue it, and keep your name and settings.
> - With an Apple TV on 1.8.0: start a pitch on the TV, scan its code, and play from the
>   phone.

### Apple TV

> Throwing Wood on Apple TV is the room's screen: the players throw on their phones.
>
> - Launch it and put the remote down. After about 20 seconds the menu fades to a match of
>   the computer against the computer with a QR code. Is it worth watching from the couch,
>   and is the sound right?
> - Scan the code with a phone (the app, or Safari without it), pick a team and put the
>   phone down: the match should start by itself after 20 seconds with the computer on the
>   empty side.
> - Start a pitch from the menu, add computer players to a team, and press Start match.
> - Sleep the Apple TV for 30 seconds mid-match while the phones throw, then wake it: it
>   should catch up and carry on.
> - Can you read the code, the address and the names from across the room?
> - Press Back in a match by mistake: what happened, and should it have asked first?

### Apple Vision Pro

> Throwing Wood for Apple Vision Pro: a solo game at life size, on a table, with an
> inspector. No online play yet.
>
> - Pick Park, Play the computer, Club. Is the pitch on the floor, and your baseline at your
>   toes?
> - Pinch the baton at your hip, swing underhand and let go. Short, right or long at 8 m?
>   Did any throw fire oddly when your hand went behind your hip?
> - Watch the computer's turn, raise your kubbs by their numbered ends, and try Skip.
> - Try Tabletop, Replay (from the line and by the targets), Inspect and Inspect a set.
> - Turn on Throw by holding and play a turn with it: too easy, too hard?
> - Deny hand tracking once (Settings, Privacy) and try to throw: did the app tell you how?
> - Press the Digital Crown mid-turn, reopen and Resume.
