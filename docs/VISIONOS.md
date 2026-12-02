# Throwing Wood on visionOS

Open the **ThrowingWoodVision** scheme in the iPhone Xcode project. The minimum deployment target is visionOS 26. The Park prototype uses the same vendored engines and Swift package as iPhone.

## Play the Park turn

The app opens at a group of field kubbs, or resumes a saved solo match. Look at the tabletop and pinch to aim. Select **Stand** and tap the pitch to change your legal stance. Choose **Throw** to send the wood at the target. The strength slider sets the backswing. On the tabletop you can also pull down on the throw pad and release to choose power by distance.

**Play** opens three repeatable positions. **Drill the group** starts a human inkast. **Choose a raise** starts a human raise with two legal ends. **Throw at the group** restores the batting position. **Watch the shot** replays a recorded baton through that group. It takes three kubbs and ends on web-reference hash `dc4e4d41`. These four JSON resources come from engine 1.9, golden driver match 13, seed 1013 with hand raising and a 16-turn limit. Preserve the numeric text when reading or updating the snapshot and action.

### Watch the recorded shot

Choose **Play → Watch the shot** from the tabletop or the throwing line. The full-size pitch opens with the baton at release. Choose **Play shot** to watch at quarter speed. **Pause** at the first knock, switch to **Target side**, and look across the group at the same instant. **Resume** continues from there. At **3 DOWN**, choose **Replay** to see the same throw from either side. You can turn your head or lean around the wood at either viewpoint.

Choose **Back to game** at any point to return to the turn and the place you entered from. To try the replay candidate in Xcode, run the **ThrowingWoodVision** scheme on an Apple Vision Pro simulator.

### Play at full scale

**Throwing line** opens a mixed immersive space with the pitch in metres. It places the chosen stance at the player's feet on entry. The tabletop window closes and the controls move beside the pitch. Look at a spot on the pitch and pinch to aim. Grab the wood in front of you, draw it towards your chest, and release for an assisted throw. For an underhand throw, swing forward past the pickup point before letting go. Both use the engine’s normal release and flight. **Throw** also works seated at the line. **Return to tabletop** brings back the same game.

Choose **Play → Practice** and select a scene. Camping gives the tabletop luminous pieces and stardust from the recorded throw. At the throwing line, a full moon and stands of pines surround the pitch, with a campfire outside the left sideline. The room dims and stays visible through the gaps between the trees. Reduce Motion uses the same quieter throw effects as the other Apple renderer.

## Direct throw trial

Turn on **Direct trial** for the tabletop and throwing line. On the tabletop, look at the pitch and pinch to place the aim marker. Keep the pinch, draw down, swing up and open your fingers. You can also pinch the nearby wood to throw at the current marker. At the throwing line, pinch the pitch to aim and pinch the wood to begin your stroke. Draw toward your body and swing forward. A higher or lower finish changes the arc.

The piece cocks during the draw and dots over the pitch sketch the projected flight. On the return, the baton leans with your stroke, or the kubb turns with a curved finish. Opening your fingers during the draw or returning slowly lowers the wood. **Throw** still provides an assisted throw. Turn off **Direct trial** at either presentation to return to the default gesture.

## Five-minute headset playtest

1. Open **Play → Practice → Camping**, then **Throwing line**. Look at a kubb, pinch to aim, and press **Throw**. Watch the recorded flight for stardust. Try grabbing the wood, drawing it toward you, and releasing. Check whether the wood sits within comfortable reach.
2. Choose **Return to tabletop**. Check that Camping and the result of your throw are still there. Choose **Play → Practice → Tournament** and enter the throwing line again.
3. Find the number 1 by the far corner of your own pitch. Look across a numbered neighboring pitch until a baton flies and hits wood. Turn your head while listening. Check whether you can locate the game by ear and whether your own next throw is easy to follow. With Reduce Motion enabled, the neighboring pitches are still and quiet.
4. Return to the tabletop. Listen for any neighboring knock that continues there. The most useful feedback is which pitch you heard, how the spacing felt, and which throw control you used.

## Play a solo match

Choose **Play → Play the computer**. The setup card uses the engine's scene, computer and rules choices. An unfinished match resumes from its saved turn. The match menu has the score sheet and a resignation confirmation. During the computer's turn, **Skip computer turn** advances through its remaining actions. If you resign during the throw to go, throw your opening baton to finish. The winner card has the score sheet, notation sharing and **Play again**. The finished sheet survives relaunch.

The tabletop shows terrain height, each venue's playing surface, painted wood and the engine's fixed obstacles. Court boards and Mars rocks keep their positions when play changes ends.

## Verify this target

Run the app's UI test with an available Apple Vision Pro simulator:

```sh
xcodebuild test -project ThrowingWood.xcodeproj -scheme ThrowingWoodVision \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' -parallel-testing-enabled NO
```

For the return direction, start a fresh browser helper with the same arguments and append `--native-throw`. From the package directory, run the following test. It throws through the measured spatial stroke path, backgrounds the native connection mid-flight, rejoins, and compares the native board with the browser's completed action.

```sh
cd ThrowingWoodKit
TEST_RUNNER_VISION_BROWSER_PEER=18443 xcodebuild test -scheme ThrowingWoodKit-Package -configuration Release \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' -parallel-testing-enabled NO \
  -only-testing:KubbRendererTests/NativeCrossplayTests OTHER_SWIFT_FLAGS='$(inherited) -enable-testing'
```

Run the golden comparison from the package directory:

```sh
cd ThrowingWoodKit
xcodebuild test -scheme ThrowingWoodKit-Package -configuration Release \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' -parallel-testing-enabled NO \
  -only-testing:KubbEngineTests/GoldenTests OTHER_SWIFT_FLAGS='$(inherited) -enable-testing'
```

Regenerate the layered king icon with `swift run --package-path ThrowingWoodKit make-app-icons --vision`.

## Play on a shared pitch

Select **Play → Play online**. Create a pitch and share its link, or enter an existing code and select **Join** or **Watch**. Players choose a team in the lobby. The host can add a computer and start the match. A watcher can see the throw from the tabletop or the throwing line. Leaving the pitch brings back the local game.

For the cross-play UI test, run the web preview and its development Worker on loopback. Pass their ports and a free peer port to the browser helper. It uses the web checkout's Playwright installation, launches a browser host and starts an in-memory local API. Set the optional `CHROME_CHANNEL=chrome` to use installed Google Chrome.

```sh
node tools/vision-crossplay.mjs /path/to/kubb.thingelstad.xyz 4322 8797 18443
```

When the browser reports ready, run the simulator test in another terminal. It joins Team B, compares the spatial board's first action hash with the browser's committed hash, then leaves and checks the hash again as a watcher. Stop the browser helper afterward. Start it again for a fresh pitch on every run.

```sh
TEST_RUNNER_VISION_BROWSER_PEER=18443 xcodebuild test \
  -project ThrowingWood.xcodeproj -scheme ThrowingWoodVision \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' -parallel-testing-enabled NO \
  -only-testing:ThrowingWoodVisionUITests/CrossplayTests
```

## Prepare a TestFlight candidate

From a clean commit on main, run `scripts/testflight.sh --visionos --archive-only`. This runs the full Mac release suite, archives the native headset target, verifies its signature and checks the embedded commit. The archive and test log are under `build/testflight/<version>-<build>/visionOS/`. In a linked worktree, `THROWINGWOOD_SIGNING_CONFIG` can point to the existing local signing configuration. Xcode must already have a usable device signing profile for a local archive.

Use `scripts/testflight.sh --visionos` for an authorized internal upload. The existing iPhone and visionOS apps share `com.throwingwood.app`. App Store Connect platform configuration, tester groups and review submissions belong to Jamie.
