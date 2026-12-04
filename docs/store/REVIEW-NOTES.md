# Review notes and What to Test for 1.9.0

The words for App Review's notes (App Store Connect, App Review Information, at most 4,000
characters each), one each for the iPhone and iPad, the Apple TV and the Apple Vision Pro
apps' 1.9.0 versions, and for TestFlight's What to Test (at most 4,000) on build 463 of
1.8.0 on each platform. Both are in App Store Connect as written here (set through the API
on 2026-12-02; RELEASE-1.8.0.md "App Store Connect state, 2026-12-02").

For every platform: **sign-in required: no** (no demo account; there is nothing to sign in
to). **Contact information**: the iOS record's, unchanged; the tvOS and visionOS records
already held the same name, email and phone, so nothing was copied or changed.
**Attachment**: none.

The notes describe 1.9.0 on Kubb Engine 1.13 as planned (LISTING.md says what it adds and
how it was checked): the aim offered keeps the king out of the line, with "the king is in
the way" when it is not; on the Apple TV the remote's Back asks before leaving a pitch the
TV hosts and during any match until its winner card (status cards, the start screen and the
screensaver leave at once); and
the Vision Pro board says how to throw when hand tracking is not allowed. Check those three
sentences against the 1.9.0 builds before submitting. A reviewer's phone with the App
Store's 1.4.0 of the iPhone app cannot join a 1.9.0 pitch (the pitch asks it to update),
hence the lines about Safari below.

## iPhone and iPad: review notes (2,039 characters)

> Kubb: Throwing Wood is a free hobby game made by one person. It is the lawn game kubb:
> throw six batons to knock down the other side's kubbs, then the king.
>
> No account and no sign-in: there is nothing to log in to, so no demo account is needed.
> PRACTICE and PLAY THE COMPUTER work offline.
>
> Online play: tap PLAY ONLINE, then START A PITCH, and share the pitch's link. To play
> the other side yourself, open that link in a web browser (the same match plays at
> https://throwingwood.com) or on a second iPhone or iPad with this version. Either team
> can also be filled with computer players, so one device is enough to see a whole online
> match.
>
> Player content: players type nothing that others see. Every player and team name is
> picked from names the game makes from its own word lists, and the only messages between
> players are HOLLER, a fixed list of 24 preset phrases (such as NICE!, OOH!, TOK!,
> UNLUCKY) and 12 emoji; a device shows only exact members of that list. Send feedback
> goes privately to the developer, with a picture of the pitch the player may paint on.
>
> Photos: the app asks for add-only photo access only when you choose Save Video on a
> finished match's highlight reel. It never reads the library.
>
> Version 1.9.0: on the home screen, tap PLAY THE COMPUTER and pick any of the nine
> scenes; each scene is its own ground and kubb set, so there is no surface or set to
> choose. The aim the game offers keeps the king out of the line; if you move where you
> stand (STAND) so that the line to a field kubb passes the king, the game says the king
> is in the way. Settings (the gear on the
> home screen) has the Direct throw control beside Clock and Linear. A match saved by an
> earlier version is not continued: the app says so once and starts fresh.
>
> This record also carries the Apple TV and Apple Vision Pro apps, each with notes of its
> own. To see the iPhone with the Apple TV app: on the TV choose "Start a pitch for this
> TV", scan the TV's QR code with this iPhone, and pick a team.
>
> Help: https://throwingwood.com/support/  Privacy: https://throwingwood.com/privacy/

## Apple TV: review notes (2,535 characters)

> Kubb: Throwing Wood on Apple TV is the screen for a shared match of kubb, the lawn game.
> It is watch-only by design: the players throw on their own phones, and the TV shows
> every throw to the room. The Siri Remote moves the focus and presses buttons; it never
> throws.
>
> No account and no sign-in, so no demo account is needed.
>
> With the TV alone: launch the app and leave the remote. The start screen plays a match
> of the computer against the computer behind the menu, scene after scene; after 20
> seconds the menu fades and a small card with a QR code and a link appears at the lower
> left. Any press brings the menu back. "Watch an open game" lists matches others are
> playing (often none).
>
> To play with only your own phone and the TV (about 3 minutes; Safari on the phone is
> enough, nothing needs installing):
> 1. On the TV, choose "Start a pitch for this TV" (or let the menu fade and use the
>    card's QR code). The TV shows a QR code, a 12-character code and an address,
>    play.throwingwood.com/p/ followed by the code.
> 2. On an iPhone, open Safari and type that address. The web version of the game opens on
>    the same pitch. (Scanning the QR code with the Camera also works, but if an older
>    version of Kubb: Throwing Wood is on the phone the link opens that app, which asks to
>    be updated; typing the address in Safari avoids that. The iPhone app 1.9.0 under
>    review opens the pitch directly.)
> 3. On the phone, join Team A. The TV shows the name in its lobby. Press Start match on
>    the TV (or, on the start screen's own pitch, wait: the match starts by itself 20
>    seconds after someone has taken a side). The computer plays Team B, and the TV throws
>    for it.
> 4. Throw from the phone as its screen shows (aim, then swing the meter). Each throw
>    plays on the TV, and a throw that fells two kubbs or the king is played again,
>    slower. Play/Pause on the remote switches to a view of the whole pitch. The remote's
>    Back button asks before leaving a pitch the TV hosts, and during any match until its
>    winner card; status cards, the start screen and the screensaver leave at once.
>
> The lobby's Add computer puts computer players on either team (Beginner, Club or Pro); a
> match needs at least one person on a phone.
>
> Screen: "Stay on as a kiosk" on the start screen is on by default, so the TV does not
> sleep while the start screen plays its computer match; turn it off and tvOS sleeps the
> TV as usual. The QR card moves a few points every three minutes. A pitch on screen keeps
> the TV awake while it is shown.
>
> Names are generated from the game's word lists; nothing typed by a player is shown.
>
> Help: https://throwingwood.com/support/  Privacy: https://throwingwood.com/privacy/

## Apple Vision Pro: review notes (1,981 characters)

> Kubb: Throwing Wood for Apple Vision Pro is a solo game of kubb, the lawn game, against
> the computer, with practice and an inspector for its sets and throws. It has no online
> play in this version.
>
> No account and no sign-in, so no demo account is needed.
>
> To play: on Home pick a scene, then "Play the computer" and an opponent (Kid, Beginner,
> Club or Pro). A life-size pitch, 5 by 8 metres, opens on the floor with your throwing
> spot at your feet; the app asks once for hand tracking. The baton waits by your right
> hip: pinch it, swing your arm underhand and open your fingers to throw. Look at a kubb
> and pinch to aim at it.
>
> Without a swing: turn on "Throw by holding" on Home (or More on the board). Then press
> and hold "Hold to throw" on the board (or look at the target, pinch and hold) and let
> go: a ring fills at the target and a mark on it shows the planned strength.
>
> If hand tracking is not allowed (Don't Allow at the prompt, or turned off in Settings):
> the game says so on the board and tells you how to throw without it, by pinching the
> baton, pulling it back and pushing it forward; Throw by holding works too. Nothing else
> needs hand tracking.
>
> Short of floor: "Tabletop" on the board puts the same match on a table in a volume, to
> play seated with a pinch, a pull and a flick. "Life-size" brings it back.
>
> Also try: "Replay" (the last throw, slowly, from the line or by the targets), "Inspect"
> (the moment frozen, with each piece's collision shape, ground contacts and the throw's
> path), and "Inspect a set" on Home (a stake, kubb, king and baton at true size to pick
> up). "Home" on the board, or the Digital Crown, keeps the match; "Resume match" on Home
> carries it on. "Move board here" brings the board in front of you.
>
> Hand tracking: used only to follow the pinch, the swing and the release; hand data never
> leaves the device. Names are generated from the game's word lists.
>
> Help: https://throwingwood.com/support/  Privacy: https://throwingwood.com/privacy/

## TestFlight: What to Test on build 463 (1.8.0)

Set on 2026-12-02 on the three builds 463 (iOS, tvOS, visionOS; 1.8.0 on engine 1.12, from
`195bed7`), in the voice of earlier builds' notes. No build was added to a group or sent to
Beta App Review: that stays the owner's.

### iPhone and iPad (1,069 characters)

> New in this build (1.8.0, build 463), on Kubb Engine 1.12:
>
> - Joining a match under way: open a pitch's link while its match is being played, as a
>   player or to watch, and the match shows within a few seconds, never an empty pitch.
> - The computer's first throw is tidier: its throw to go is thrown with the hand it is
>   using, so far fewer of its opening batons spin flat like a helicopter. Kubbs thrown in
>   are aimed with newly measured tables.
> - With an Apple TV on this build: the TV can host a pitch for phones, put computer
>   players on either team, and, left alone, plays a kubb screensaver with a Play now code
>   to scan.
>
> Good to know: this build plays online with throwingwood.com and other 1.8.0 builds only.
> A match saved by an earlier build is not continued.
>
> Please try: join a friend's pitch after its match has started, and watch an open game
> from its middle. Play the computer at Beginner and watch its throw to go. With an Apple
> TV, scan its Play now code, pick a team and throw from the phone. Tell us anything that
> feels wrong with Send Feedback in the menu.

### Apple TV (1,131 characters)

> New in this build (1.8.0, build 463):
>
> - Computer players: in the lobby, Add computer puts computer players on either team, at
>   Beginner, Club or Pro, all with the remote.
> - A kubb screensaver: leave the start screen alone and after 20 seconds the menu fades
>   to a match of the computer against the computer, scene after scene, with a Play now
>   card and its code in the lower left. Scan the code with a phone, pick a team, and the
>   match starts by itself 20 seconds later with the computer on the empty side.
> - Stay on as a kiosk, on the start screen and on by default, keeps the TV awake while
>   the screensaver plays.
> - Watching a match already under way shows it within a few seconds.
> - The computer's throw to go is tidier, on Kubb Engine 1.12.
>
> Please try: put the remote down and watch the screensaver for a few scenes. Scan its
> Play now code with a phone, once with the app and once with Safari alone, and let the
> match start by itself. Start a pitch from the menu and add a computer player to each
> team. Can you read the code and the names from the couch? Tell us anything that feels
> wrong with Send Feedback in the phone's menu.

### Apple Vision Pro (757 characters)

> New in this build (1.8.0, build 463):
>
> - Home shows the scenes: pick one of the nine from the grid, then Play the computer,
>   Practice or Inspect a set. Resume match names the scene.
> - On the board: Home leaves the pitch and keeps the match, and Move board here brings
>   the board in front of you. The board now stands beside the pitch, clear of the kubbs
>   you raise.
> - More on the board has New match in a match and Change scene in practice.
> - The computer's throw to go is tidier, on Kubb Engine 1.12.
>
> Please try: pick a different scene from the grid for each match. Mid-match, look away
> and press Move board here, then press Home and Resume match. In practice, use Change
> scene. Watch the computer's first throw of a match. Tell us anything that feels wrong.

What to Test for the 1.9.0 builds is still to write, once they are uploaded: the king out of
the line and its warning, the Apple TV's leave confirmation and the Vision Pro message with
hand tracking off.
