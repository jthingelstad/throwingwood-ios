# Release readiness: Kubb: Throwing Wood 1.8.0, and the candidate 1.9.0

**The App Store candidate is now 1.9.0** (the owner's plan of 2026-12-02): 1.8.0, build 463
on engine 1.12, stays in TestFlight, and 1.9.0 on Kubb Engine 1.13 is the version submitted,
with M2 (the king out of the offered line, and "the king is in the way"), M4 (the Vision Pro
message with hand tracking denied), S4 (a leave confirmation on the Apple TV) and corrected
wording. Where this report says "1.8.0" of the App Store submission, read 1.9.0; the
findings below were made on 1.8.0 and are kept as they were found. App Store Connect was
prepared for 1.9.0 the same day: "App Store Connect state, 2026-12-02" at the end.
Build 481 (commit `554723c`) was uploaded for iPhone and iPad, Apple Vision Pro and Apple TV
as external TestFlight builds on 2026-12-02; pull request 140's privacy manifest changes are
not in 481.

Written on 2026-12-02 for the owner's App Store submission of 1.8.0: the iPhone and iPad
app, and the first App Store versions of the Apple TV and Apple Vision Pro apps, all in one
App Store record (app id 6836326990, `com.throwingwood.app`). When it was written nothing was
uploaded, submitted or changed in App Store Connect; uploads, groups and submissions are the
owner's. The version records, words and review notes were set later that day (the last section).

Read against `main` at `3e3a1aa` (app 1.8.0, Kubb Engine 1.12.0), the live site and
`/versions.json` (web 1.23.0 on engine 1.12.0; `appStore` 1.4.0, `onlinePlay` 1.8.0,
`supported` none), the pitch server's `/health` (version 11) and App Store Connect through
`scripts/asc.swift GET`. The defects come from the workstream's QA reports of the night of
2026-12-01 to 12-02 (private, `trials/playthrough-2026-12-02/<surface>/README.md`; "QA ios
3" is the iPhone report's finding 3), its audit of 2026-12-02 and STATE.md's "Decisions
waiting on Jamie". Each was checked against `main` before it was listed; many were fixed
overnight (pull requests 124 to 135).

The store words are [LISTING.md](LISTING.md), the review notes and What to Test
[REVIEW-NOTES.md](REVIEW-NOTES.md), and the App Privacy answers DISTRIBUTION.md's "App
Privacy worksheet".

## Verdict

**Not yet.** No 1.8.0 build is in App Store Connect (the newest are 1.7.0, build 452, on all
three platforms), the tvOS and visionOS versions have no description, screenshots or build
and carry the iPhone's review notes and the version string "1.0", and eight items below
should be closed first. Most are small.

## What App Store Connect holds today

Read on 2026-12-02.

| | iOS | tvOS | visionOS |
| --- | --- | --- | --- |
| Version records | 1.4.0 ready for distribution (build 359); no 1.8.0 record | "1.0", Prepare for Submission, made 2026-12-01 | "1.0", Prepare for Submission, made 2026-12-01 |
| Build | 359 (1.4.0) | none chosen; 437 and 452 (1.7.0) uploaded | none chosen; 452 (1.7.0) the newest |
| Description | 1.4.0's ("a Minnesota snowfall") | empty | empty |
| Keywords | 94 bytes | the iPhone's, copied | the iPhone's, copied |
| Promotional text | empty | empty | empty |
| What's New | 1.4.0's | empty | empty |
| Screenshots | 10 iPhone (1320 x 2868), 10 iPad 13-inch (2064 x 2752) | none | none |
| Previews | 3 iPhone, 3 iPad (the highlight reels) | none | none |
| Review notes | 1.4.0's, 1,476 characters | the iPhone's 1.4.0 notes, copied | the iPhone's 1.4.0 notes, copied |
| Demo account | not required | not required | not required |
| Support and marketing URLs | throwingwood.com/support/, throwingwood.com/ | the same | the same |

The app's own fields are filled and shared: name, subtitle "The lawn game, in your hand",
Games, privacy policy URL, and the age rating (every answer None or No, 4+). The Apple TV
privacy policy text field is empty (it is optional as far as Apple's page says; not
verified). App Privacy is not readable through the API.

## Go or no-go

**Must fix** is a crash, data loss, a broken first minute, a false claim or a likely review
rejection. **Should fix** is worth doing before the App Store if it fits. **Can ship** is
known and acceptable for 1.8.0. Fix sizes: trivial (a line or two), small (an hour or two),
medium (a day or less, more than one repository).

### Must fix

| # | What | Platform | Evidence | On main today | Smallest fix |
| --- | --- | --- | --- | --- | --- |
| M1 | A late joiner or watcher can still see an empty pitch with no way out, about 1 in 30 joins under load: the rebuild's last slice run by the 200 ms presence clock never tells the screen | iPhone, iPad, Apple TV | QA ios 1 (fixed by PR 129); the release gate's `WatcherMidMatchTests` failure of 2026-12-02 | Fixed: pull request 136 merged on 2026-12-02 (`195bed7`, in build 463), with a test that fails without it | Done |
| M2 | A new player who just swings loses on the second baton: the inkast's target starts on the centre line behind the king, and the next baton's target is the nearest kubb, straight through the king ("KING TOO EARLY: GAME OVER") | iPhone, iPad (web too) | QA ios 3; STATE.md "iPhone" | Open. Engine `session/throw.lua` `markerHome` (x 0) and `retarget` (nearest target, no look at the king) are unchanged in 1.12.0 | Medium: in kubb-engine, `retarget` skips a target whose line from the stance passes within a king's reach of the standing king (or starts the inkast mark off the centre line); a 1.12.x patch, then sync on web and iPhone. The rule is the owner's call |
| M3 | The Apple TV and Vision Pro apps have no privacy manifest, but both use required-reason APIs (`UserDefaults`; `systemUptime` in `TVModel.now` and `Game.charge`). Apple: such apps "aren't accepted by App Store Connect" since May 2024 ([required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)); builds 452 processed as valid all the same, so where it is enforced is the open question | Apple TV, Vision Pro | `git ls-files` finds only `ThrowingWood/PrivacyInfo.xcprivacy` | Open. Pull request 132 adds both, with its analytics entry | Small: two `PrivacyInfo.xcprivacy` files (UserDefaults `CA92.1`, system boot time `35F9.1`; the TV's collected types as the iPhone's online ones, Vision Pro's none), taken from 132 without Product Interaction if 132 stays held |
| M4 | Vision Pro with hand tracking denied says nothing: the coach line still says "swing underhand", but only pinch, pull back and push throws. A reviewer who taps Don't Allow sees a game that does not respond | Vision Pro | QA visionos 9 and "7. The swing path" | Open. `HandTracker.run` returns silently; `Game.coachLine` does not read `available` | Small: a coach line and a board line when hand tracking is off ("Hand tracking is off: pinch the baton, pull it back and push it forward"), shown on every throw while it is off; the review notes already say it |
| M5 | The store's words are false for 1.8.0: "a Minnesota snowfall", 1.4.0's What's New ("Grass keeps the marks", "footprints"), and the tvOS and visionOS versions have no description | all three | App Store Connect, read 2026-12-02 | This pull request | Trivial for the owner: paste [LISTING.md](LISTING.md) |
| M6 | The tvOS and visionOS versions carry the iPhone's review notes, with nothing on how to see an Apple TV app that needs a phone, or a Vision Pro app with a swing; and their version strings read "1.0" while every build is 1.8.0 | Apple TV, Vision Pro | App Store Connect, read 2026-12-02 | This pull request has the notes | Trivial for the owner: paste [REVIEW-NOTES.md](REVIEW-NOTES.md) and set both version strings to 1.8.0 (Apple's pages do not say a build must match its version's string; App Store Connect offers builds by version, so set them alike) |
| M7 | Store screenshots show what the app no longer is: slot 6 is the retired Minnesota scene (and shows the hand-raise header fault, S5), slot 9 the Court before its foam mat; all were taken on engines 1.4.1 to 1.8.1, before flat, unmarked pitches. Apple TV and Vision Pro have none, and both platforms require them | all three | "Screenshots" below | Open | Medium: retake, a separate step ("Screenshots") |
| M8 | The privacy page, which every platform's listing links, promises a shared replay "kept for a year" that anyone with the link can watch, and covers only "this website and the iPhone app" | all three (the web repository's page) | docs QA "Left for the owner"; audit 3; STATE.md "The privacy page promises replays for a year" | Open: the web's `src/site/pages.mjs` privacy and support text unchanged | Small, in the web repository: say the replay is kept a year and plays on the current version of the game, and name the iPad, Apple TV and Vision Pro apps (the TV joins pitches as the iPhone does; Vision Pro sends nothing). The wording is a product call |

### Should fix

| # | What | Platform | Evidence | On main today | Smallest fix |
| --- | --- | --- | --- | --- | --- |
| S1 | Updating from 1.4.0 with a match in progress: a stock system alert says the match "can no longer be replayed", and the finished match goes too. Dropping it is the owner's decision (compatibility suspended); the verb is wrong for a game in progress | iPhone, iPad, Vision Pro | QA ios 4 | Open: `VersionWords.oldMatch`, shown by `.alert` in `GameView.swift`; Vision Pro says it once (fixed by PR 133) | Trivial: a `VersionWords.oldSave` "... and cannot be continued in this version" for a kept match (the web says "continued", web PR 220); the What's New says it |
| S2 | Vision Pro's Throw by holding cannot be used with VoiceOver: activate is a tap, which starts and ends the charge at once. It is the app's only throw for someone who cannot swing | Vision Pro | QA visionos 1 | Open: `HoldToThrow` (MatchPanel.swift) has no `accessibilityAction` | Small: an accessibility action that throws at the planned strength. The store words make no VoiceOver claim |
| S3 | Vision Pro's Throw by holding is nearly a sure hit on Earth: one fixed 1.85 s hold felled a kubb with almost every baton in eight scenes | Vision Pro | QA visionos 2 | Open: `SpatialCharge` unchanged | Product call: compare its hit rate with the phone's meter at Standard; narrower release, or the mark hidden |
| S4 | Apple TV: Back in a match leaves the pitch at once; on a TV that hosts, the host passes to a phone and the TV cannot take it back | Apple TV | QA tvos 2 | Open: `.onExitCommand { model.leave() }` (TVViews.swift) | Small: "Leave the pitch? The match goes on on the phones." with Stay focused. Apple's guidance has Back open the parent screen, so this is a choice, not a rule ([Apple: remotes](https://developer.apple.com/design/human-interface-guidelines/remotes)) |
| S5 | iPhone: raising by hand, the header reads "TURN 2" over the name in capitals, not "Turn 2 · raise 1 of 2" over the name (seen in store screenshot 6) | iPhone, iPad | QA ios 5 | Open: no change to `MatchCards.swift` since QA | Small: `HeaderWords.line` with the raise need's `setup` |
| S6 | Apple TV: the score bug's VoiceOver label says "Base kubbs standing", but its numbers are every kubb standing on the side's half, field kubbs included | Apple TV | QA tvos 4 | Open: TVViews.swift `scoreBug` label | Trivial: "Kubbs standing" |
| S7 | Apple TV: the update words speak to a phone: "Update Throwing Wood to play online." and "Update to play online. This pitch needs a newer version...", on a TV that only shows | Apple TV | QA tvos 9 | Open: `TVModel.swift` `notice`, `TVViews.swift` `.update` | Trivial: "This Apple TV needs a newer Throwing Wood to show this pitch. Update it in the App Store." |
| S8 | Online client: a name check that throws fails open (no name hidden); a number from the open games list converted with `Int(double)` can trap | iPhone, iPad, Apple TV | security QA 10 | Open (`Names.swift`, `OpenGames.swift`) | Small: treat a failed check as refusing every name; clamp before `Int()` |
| S9 | Service hardening still open in the web repository (items in the workstream's private security report and audit) | the online service | security QA 6, 7; web PR 223 | Open | In the web repository; not an App Store blocker, but players arrive with a release |
| S10 | The iPhone's privacy manifest declares Contact Info Name, which the App Privacy worksheet takes off ("no name the person types is collected") | iPhone, iPad | `ThrowingWood/PrivacyInfo.xcprivacy` | Open | Trivial: take `NSPrivacyCollectedDataTypeName` out of the manifest, so it matches the published label |
| S11 | Vision Pro's per-frame work: four ring meshes built every frame while shown, five attachments rebuilt every frame of a flight, a frame clock on `Task.sleep` | Vision Pro | QA visionos 12 | Open | Small to medium; judge on a device first (nobody has worn it) |
| S12 | Apple TV: a match waiting for a player who has gone says nothing; the throw to go shows an empty pitch with no words | Apple TV | QA tvos 6, 8 | Open | Small: a line under the lower third |

### Can ship

| What | Platform | Evidence | Why it can wait |
| --- | --- | --- | --- |
| The Apple TV app needs a second device to play | Apple TV | QA tvos "App Store review risks" | Alone it plays the computer against the computer and watches open games; a phone's browser is enough to play, with nothing installed. The review notes walk through it. Guideline 4.2.3(i) asks that an app "work on its own without requiring installation of another app", and nothing needs installing ([guidelines](https://developer.apple.com/app-store/review/guidelines/)) |
| "Stay on as a kiosk" keeps the TV awake on the start screen, on by default | Apple TV | QA tvos 7; docs/TVOS.md "Attract mode" | The owner's wish. No guideline on the idle timer; Apple's API page asks apps to turn it back on when no longer needed ([isIdleTimerDisabled](https://developer.apple.com/documentation/uikit/uiapplication/isidletimerdisabled)). The setting does, the picture moves, and the review notes say so. Default Off is the owner's call |
| Vision Pro has a fallback throw (Throw by holding) | Vision Pro | docs/VISIONOS.md | Apple's guidance asks for alternatives to gestures ([accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)); no guideline is against one |
| Black & White is not one bit on the TV (grey edges in the rough's pattern) or Vision Pro (lit grey materials) | Apple TV, Vision Pro | QA tvos 3, visionos 13 | Looks only; the store words make no one-bit claim for either |
| TV: the address during a match is 24 pt on the grass; lobby default focus; status card returns to start; VoiceOver of the code | Apple TV | QA tvos 10 to 13 | Rough or nit |
| Vision Pro: the board keeps the last verdict; the replay is long; the Tournament's neighbours never hush; walking away lays the pitch the opening way; nothing for a small room; nits 15 to 21 | Vision Pro | QA visionos 6, 7, 4, 10, 11, 15 to 21 | Rough or nit; the board no longer covers a raise and Inspect a set opens beside Home (fixed by PR 133) |
| iPhone: things drawn over the target in a few layouts; two update cards of different layouts; whose batons the winner card counts | iPhone, iPad | QA ios 7, 8 | Rough or nit |
| An online match's score sheet says `[Mode "Pass and Play"]` | iPhone, iPad | web QA 7 | Notation detail; the engine's |
| Engine physics: a baton that sleeps on its end, a kubb put back on a baton, Techno's floor creep, Mars inkasts out at 17 to 20% for the computer, the computer ignoring wind | all | engine QA | 1.12.0 fixed the two that changed play most; the rest are the engine's next release |
| Throwing Wood takes no score sheet from Pitchside | iPhone | Pitchside QA 2 | Product call |
| The pull request check runs no Swift tests | process | audit 3 | Each upload runs the full suite first (`scripts/testflight.sh`) |

Fixed overnight and checked on `main`: the empty pitch for a watcher (PR 129, with M1 its
remaining race), VoiceOver's meter and minimap (124), the TV asleep past the host's grace
(`1a395fc`, and the pitch server's version 11 makes it host again), the TV's remote in a
match and its status cards, lobby, replays and score bug (126), Vision Pro's stripes, king
and set names (125, 127, 128), Vision Pro's board over a raise, Inspect a set over Home and
the old match refused every time Home appears (133), the online client's retry loop and
unreadable frames (130), and the engine's helicopter baton to go and inkast aim (1.12.0).

## What each platform needs in App Store Connect

From Apple's pages, read on 2026-12-02, and what `scripts/asc.swift` shows is there.

| | iOS 1.9.0 | tvOS 1.9.0 | visionOS 1.9.0 |
| --- | --- | --- | --- |
| Version record | 1.9.0, made 2026-12-02 | renamed "1.0" to 1.9.0 on 2026-12-02 | renamed "1.0" to 1.9.0 on 2026-12-02 |
| Build | a 1.9.0 build (engine 1.13; M1 is in since build 463), uploaded with `--external` | the same commit's tvOS build, uploaded with `--tvos --external` (every tvOS build so far is internal only) | the same commit's visionOS build, uploaded with `--visionos --external` (likewise) |
| Description, keywords, promotional text | per platform ([platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)); LISTING.md | the same | the same |
| What's New | required from the second version ([same page](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)) | not offered on a first version; whether that applies here is unverified | as tvOS |
| Screenshots, required | iPhone and iPad 13-inch, 1 to 10 each (below) | 1920 x 1080 or 3840 x 2160, 1 to 10, "Required for Apple TV apps" | 3840 x 2160 only, 1 to 10, "Required for Apple Vision Pro" ([screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)) |
| App previews, optional | the reels are there (see below) | 1920 x 1080 | 3840 x 2160 ([preview specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications/)) |
| Review notes | REVIEW-NOTES.md | REVIEW-NOTES.md | REVIEW-NOTES.md |
| Platform-only | | Top Shelf and the layered icon are in the app's asset catalog, not App Store Connect ([app icons](https://developer.apple.com/design/human-interface-guidelines/app-icons), [Top Shelf](https://developer.apple.com/design/human-interface-guidelines/top-shelf)); they are in `ThrowingWoodTV/Assets.xcassets` (icon stacks 400 x 240, 800 x 480 and 1280 x 768; Top Shelf 1920 x 720 and wide 2320 x 720 at 1x and 2x, QA tvos "The Top Shelf image"). An Apple TV privacy policy text field (empty; optional as far as read) | **App motion information**, which "you'll need to set ... to submit your visionOS app" ([Apple](https://developer.apple.com/help/app-store-connect/manage-app-information/set-the-app-motion-information-for-apple-vision-pro)): not readable through the API here, so set it. Throwing Wood's own movement is the pitch's 0.6 s fade when it comes to the player and the replay's change of place; the camera never flies |
| Age rating | one for the app, the same on every platform ([Apple](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating)): filled, 4+ | the same | the same |
| App Privacy | one for the app, covering every platform ([Apple](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy)): DISTRIBUTION.md's worksheet | the same | the same |
| Export compliance | `ITSAppUsesNonExemptEncryption` false in `Info.plist` | false in `Info-TV.plist` | false in `Info-Vision.plist` |

Two consequences of adding the platforms: once two platforms' versions are approved the
app is a universal purchase, and no platform can then be removed
([Apple: add platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/));
and once the visionOS version is on the store it replaces the iPhone app on Apple Vision
Pro ([Apple](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-apple-vision-pro)).
tvOS apps must be built with the tvOS 27 SDK from April 2027
([Apple: tvOS submission](https://developer.apple.com/tvos/submit/)).

## Screenshots

Not retaken here (the TestFlight uploads hold the machine and the simulators today). What is
stale, the sizes, and the command for each.

### iPhone and iPad: every one is stale

The App Store has ten a device: `iphone-17-pro-max-<n>-<name>.png` (1320 x 2868) and
`ipad-pro-13-<n>-<name>.png` (2064 x 2752). Slots 1 to 8 are in `docs/store/`; slots 9
(Court) and 10 (Mars) were uploaded for 1.4.0 and are not in the repository.

| Slot | Picture | Taken | Stale because |
| --- | --- | --- | --- |
| 1 aim | Park, the clock wound | 2026-11-27, build 294's code, engine 1.4.1 | before engines 1.10 and 1.11: the ground had wear and relief; retake to show the flat, unmarked pitch |
| 2 techno | Techno, rings on the grid | same | same; Techno's look and sounds changed since |
| 3 camping | Camping in flight | same | same |
| 4 kid | Beach, Kid match, STAND | same | Beach is now uniform loose sand (engine 1.10), no footprints |
| 5 tournament | Tournament neighbours | 2026-11-29, engine 1.8.1 | before flat pitches; the newest of the set |
| 6 raise | "Minnesota", raising in snow | 2026-11-27 | **the Minnesota scene is retired** (Snow is the scene; `tools/store-snapshots.sh` still asks for `--scene minnesota`), and the header shows S5's fault |
| 7 drive | Black & White drive | 2026-11-27 | before flat pitches; Black & White is grass only now |
| 8 hit | Park, the hit and verdict | 2026-11-27 | as slot 1 |
| 9 court | Court | 2026-11-29, engine 1.8.1, not in the repository | **the Court played on acrylic then**; it is a foam mat now |
| 10 mars | Mars | 2026-11-29, not in the repository | before flat pitches |

No store picture shows a surface or set picker or a menu (by the owner's rule they are all
play), so the pickers' removal stales only the review set's cards (`docs/review`, the
`matchsettings` and `options` pictures).

Apple's iPhone requirement now reads two ways: the page's text names the medium Dynamic
Island class (1206 x 2622 or 1179 x 2556) as the iPhone size required, while its table
still accepts the large class (1320 x 2868, what the store has) in place of the 6.5-inch
class ([screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)).
App Store Connect accepted 1.4.0 with the large class alone. Not verified which App Store
Connect asks for now: if it asks for the medium class at submission, add the iPhone 17
(1206 x 2622).

To retake, after M1's merge and on the commit to be uploaded:

```sh
xcodebuild -project ThrowingWood.xcodeproj -scheme ThrowingWood -configuration Release \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build
tools/store-snapshots.sh                  # slots 1 to 8, both devices, into docs/store
```

Before running it, two changes to `tools/store-snapshots.sh` (a tool, so not in this pull
request): slot 6's `--scene minnesota` becomes `--scene snow`, and slots 9 and 10 need lines
of their own (for example `9 court flight --scene court` and `10 mars flight --scene mars`;
the shots to use are the owner's choice). The script says "each of the seven scenes": it is
nine. It boots two simulators in turn (iPhone 17 Pro Max, iPad Pro 13-inch (M5)); run it
when no more than one other is booted. Upload with
`ASC_LOCALIZATION=<1.9.0's en-US localization id> python3 tools/asc-upload-media.py shots
APP_IPHONE_67 docs/store/iphone-17-pro-max-*.png` and `... shots APP_IPAD_PRO_3GEN_129
docs/store/ipad-pro-13-*.png`, the owner's step (it changes App Store Connect).

The previews (three highlight reels a device, from 2026-11-22) were drawn by the web's reel
renderer on the engine of their day, before flat pitches. Previews are optional: keep,
remake with the web's reel renderer (DISTRIBUTION.md "App previews"), or remove.

### Apple TV: none yet

Required: 1 to 10 at 1920 x 1080 or 3840 x 2160, PNG or JPEG, no alpha. There is no store
tool for the TV. The Apple TV 4K (4th generation) simulator captures 3840 x 2160. The TV's
UI tests save screenshots as they go with `TEST_RUNNER_TV_SHOTS=<dir>` (start, hosting, the
match every few seconds, a replay, the winner card; docs/TVOS.md "Verify"):

```sh
node tools/tv-crossplay.mjs <web checkout> 4422 8897 18553 --resign-after 16
TEST_RUNNER_TV_BROWSER_PEER=18553 TEST_RUNNER_TV_SITE_PORT=4422 TEST_RUNNER_TV_ACTIONS=40 \
  TEST_RUNNER_TV_SHOTS=build/store-tv TEST_RUNNER_TV_UNTIL_OVER=1 \
  xcodebuild test -project ThrowingWood.xcodeproj -scheme ThrowingWoodTV \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation)' \
  -parallel-testing-enabled NO -only-testing:ThrowingWoodTVUITests/CrossplayTests
```

`KioskTests` gives the screensaver with its QR card. Pick four to six (the screensaver, the
lobby with a QR code and two names, the thrower's view mid-flight, a replay, the winner
card), flatten each with `swift tools/flatten-png.swift <file>`, and use invented names
only. Everything runs on 127.0.0.1.

### Apple Vision Pro: none yet

Required: 1 to 10 at 3840 x 2160. Apple asks for captures made with high-quality recording,
not foveated, and hands shown only where the app relies on them
([Apple: visionOS submission](https://developer.apple.com/visionos/submit/)). The Apple
Vision Pro simulator's screenshot is 3840 x 2160; the app's UI tests ask a watcher for
pictures (docs/VISIONOS.md "Building and testing"):

```sh
dir=$(mktemp -d); udid=<the Apple Vision Pro simulator's id>
while true; do for f in $dir/*.request(N); do xcrun simctl io $udid screenshot "${f%.request}.png"; rm $f; done; sleep 0.25; done &
TEST_RUNNER_VISION_SHOTS=$dir xcodebuild test -project ThrowingWood.xcodeproj -scheme ThrowingWoodVision \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' -parallel-testing-enabled NO
```

The simulator draws its own living room round the pitch and cannot show a hand or a swing.
Whether simulator captures satisfy "high-quality recording" is not verified; a capture from
the device (Reality Composer Pro or the device's own recording) is the sure way. Worth
showing: the pitch at life size from the line, the computer's baton in flight, Tabletop,
Inspect with its overlays, Inspect a set, Camping or Techno.

## What remains before submission, in order

The version records, listing words, review notes and contacts are done (the last section).
What is left:

1. **The 1.9.0 builds.** Engine 1.13.0 tagged and synced, the 1.9.0 fixes merged, then
   upload all three from one commit: `scripts/testflight.sh --external`, `--tvos --external`
   and `--visionos --external`. The `--external` matters for the TV and the headset: every
   tvOS and visionOS build so far (437 to 463) is `INTERNAL_ONLY` and can never be chosen
   for the App Store.
2. **Attach each build** to its 1.9.0 version once it is `VALID` (the call is in the last
   section), and check the three sentences REVIEW-NOTES.md names against the build.
3. **Screenshots**, retaken from the 1.9.0 build: iPhone and iPad 13-inch replace the ten
   each that 1.9.0 inherited from 1.4.0 (stale; the sets are full, so take the old ones out
   first), and the first Apple TV and Vision Pro sets ("Screenshots" above; the display
   types and calls in the last section). Decide whether 1.4.0's previews stay.
4. **On the website only:** visionOS app motion information; App Privacy checked against
   the worksheet, with Product Interaction added only if pull request 132 is in the build.
5. **What to Test** for the 1.9.0 builds, if they go to TestFlight testers first.
6. **The owner submits** the three versions for review together. Release is now manual
   after approval on all three: the owner releases on the day he picks, and that day sets
   `appStore` to 1.9.0 in the web repository's `src/site/versions.mjs` (with `onlinePlay`
   on the web's own 1.13 release), so 1.2.0 to 1.8.x are told to update. 1.0.0 and 1.1.0
   never read it.

## Not verified

- Whether App Store Connect requires a build's version to match its version record's
  string (Apple's pages read do not say).
- Where Apple enforces a missing required-reason declaration, when upload processing passed
  builds 452 without one (M3).
- Whether simulator captures are acceptable as Vision Pro screenshots.
- Which iPhone screenshot class App Store Connect asks for today.
- Whether the pitch server's live version 11 includes web pull requests 219 and 222 (`/health`
  says only 11).
- Anything on real hardware: the Vision Pro swing, sound and haptics on every device, the
  TV's text from a couch.

## App Store Connect state, 2026-12-02

Set through the App Store Connect API (`scripts/asc.swift`) on 2026-12-02, at the owner's
word to do as much of the App Store Connect work as possible. Nothing was submitted,
released, assigned to a tester group or uploaded; price, availability, categories, age
rating, app name, subtitle and privacy policy URL were read and left as they were. Read back
afterwards: no version changed state, the Internal and Beta groups hold the same builds,
and there is no new review or Beta App Review submission.

| | iOS | tvOS | visionOS |
| --- | --- | --- | --- |
| Version 1.9.0 | made (`f1566962-fdd4-4d00-bffe-ebbd0b8aab8e`); 1.4.0 stays on sale | renamed from "1.0" (`6660ca84-810f-4a9f-9428-e1076f772193`) | renamed from "1.0" (`b9f1570e-cb2e-4212-8f25-b44fe14bd2a3`) |
| State | Prepare for Submission | Prepare for Submission | Prepare for Submission |
| Release | manual after approval (made so) | manual (was after approval, automatic) | manual (was after approval, automatic) |
| Build | none yet | none yet | none yet |
| Description, keywords, promotional text | LISTING.md (1,472, 94, 150 characters) | LISTING.md (1,150, 95, 138) | LISTING.md (1,334, 92, 120) |
| What's New | LISTING.md (1,219) | refused: first version (HTTP 409, "Attribute 'whatsNew' cannot be edited at this time") | refused, the same |
| Support, marketing URLs | throwingwood.com/support/, throwingwood.com/ (kept) | the same | the same |
| Review notes | REVIEW-NOTES.md (2,039) | REVIEW-NOTES.md (2,535) | REVIEW-NOTES.md (1,981) |
| Contact, demo account | unchanged; not required | already the same as iOS; not required | already the same as iOS; not required |
| Screenshots | 10 iPhone and 10 iPad inherited from 1.4.0 (stale), and 1.4.0's previews | none | none |

en-US is the only localization on every record. TestFlight What to Test is set on build 463
for all three platforms (REVIEW-NOTES.md).

**Attaching a build** once it is `VALID` (find it with
`GET /v1/builds?filter[app]=6836326990&filter[version]=<build>&filter[preReleaseVersion.platform]=<IOS|TV_OS|VISION_OS>`):
`scripts/asc.swift PATCH /v1/appStoreVersions/<version id>/relationships/build body.json`,
the body `{"data":{"type":"builds","id":"<build id>"}}`. Only an `APP_STORE_ELIGIBLE` build
can be chosen.

**Screenshot display types** (the API's `ScreenshotDisplayType`, read 2026-12-02) and what
Apple's specification page requires:

| Platform | Display type | Sizes | Required |
| --- | --- | --- | --- |
| iPhone | `APP_IPHONE_67` (large Dynamic Island) | 1320 x 2868, 1290 x 2796, 1260 x 2736 | what 1.0.0 to 1.4.0 shipped with |
| iPhone | `APP_IPHONE_61` (medium Dynamic Island; the enum has no descriptions, so this match is by size) | 1206 x 2622, 1179 x 2556 | the page names this class "required"; add it (iPhone 17) if App Store Connect asks |
| iPad | `APP_IPAD_PRO_3GEN_129` (13-inch) | 2064 x 2752, 2048 x 2732 | required if the app runs on iPad |
| Apple TV | `APP_APPLE_TV` | 1920 x 1080 or 3840 x 2160 | required |
| Apple Vision Pro | `APP_APPLE_VISION_PRO` | 3840 x 2160 | required |

One to ten a set, PNG or JPEG, no alpha. The calls, as `tools/asc-upload-media.py shots`
makes them with `ASC_LOCALIZATION` set to the 1.9.0 localization (iOS
`5c416e66-896f-47b2-bb0b-21113a551e6a`, tvOS `1cb0a617-dcef-4202-82a8-ee9e68c8454c`,
visionOS `bbd485fc-0547-40f3-b4b9-120d129df6d7`):

1. Find or make the set: `GET /v1/appStoreVersionLocalizations/<loc>/appScreenshotSets`,
   else `POST /v1/appScreenshotSets` with `screenshotDisplayType` and the localization.
2. On iOS, take out the inherited pictures first (the sets hold ten, the most a set takes):
   `DELETE /v1/appScreenshots/<id>` for each in 1.9.0's two sets; 1.4.0's own stay.
3. Reserve: `POST /v1/appScreenshots` with `fileName`, `fileSize` and the set.
4. Upload: `PUT` each of the answer's `uploadOperations` (its `url`, `offset`, `length`,
   `requestHeaders`).
5. Commit: `PATCH /v1/appScreenshots/<id>` with `uploaded: true` and `sourceFileChecksum`
   (the file's MD5).
6. Order: `PATCH /v1/appScreenshotSets/<set>/relationships/appScreenshots` with every id in
   order.

App Privacy has no public API: the answers to enter on the website, with and without pull
request 132, are DISTRIBUTION.md's worksheet; the workstream keeps a checklist of them
beside the before and after records of these calls (private).
