# Tripop — Godot 4.7 port

The Flutter/Flame game rebuilt on Godot 4.7.2. The Flutter project is still in
this repository, untouched, so the two can be compared and the old build can
still be shipped if anything here proves unsatisfactory.

## Running it

```bash
# Editor
godot --path godot

# Play without the editor
godot --path godot res://scenes/main.tscn
```

## Tests

```bash
GODOT=/path/to/godot ./godot/run_tests.sh          # board logic, headless
GODOT=/path/to/godot ./godot/run_visual_tests.sh   # renders the real game, writes PNGs
```

`run_tests.sh` covers the rules: matching, gravity, cascades, chain multipliers,
the consecutive-move combo, All Clear, every special box, row pushes and game
over — plus a soak test that drives 120 randomised sessions across every
column/colour combination and asserts the board's invariants after every step.
The game ships as 4x4 only, but `Board` still takes both counts as parameters so
the suite can keep exercising the other shapes.

`run_visual_tests.sh` boots the real main scene under a virtual display, drives
it with synthesised touch events, and writes screenshots to `/tmp/tripop-shots`.
It fails if a frame renders blank or if the on-screen stack ever disagrees with
the board.

Both wrappers fail the build on any `SCRIPT ERROR`. This matters: GDScript
cannot raise runtime errors to a test harness, so without that check a test can
die half-way through and still report green.

## How this is put together

The important structural change is that **the game rules do not touch the scene
tree**. `scripts/core/board.gd` is a plain `RefCounted`: no nodes, no timers, no
animation callbacks. Every entry point resolves the whole cascade synchronously
and returns an ordered list of events. `scripts/view/game.gd` replays that list
as a tween timeline.

The Flutter version drove its state machine from animation `onComplete`
callbacks. A dropped or re-entrant callback could leave `isAnimating` stuck true
with no way back — the game would still render, still accept taps, and do
nothing with them. That failure mode cannot exist here: the rules never wait on
a frame. The view additionally carries a watchdog that resynchronises from board
state if a timeline ever fails to finish.

```
scripts/
  core/          board.gd, box_data.gd, game_config.gd   — pure rules, no nodes
  view/          game.gd and the on-screen pieces
  ui/            menu, overlays, shared widget kit
  autoload/      storage.gd, sfx.gd, juice.gd
shaders/         box, column, background, blur
tests/           board suites + the visual harness
```

`game_config.gd` mirrors `lib/game/config/game_config.dart` value for value, and
the layout maths in `game.gd::_build_layout` is ported line for line from
`TripopGame.onLoad`. The canvas is 390x844 — Flutter's logical-pixel size on the
reference device — so every ported constant keeps its proportions.

## The game

Fixed at **4 columns, 4 colours**. There is no mode picker; the menu is the logo
and a play button.

- **A much heavier time bar.** It went from 6px to 11px and now sits above the
  home-indicator inset rather than under it. It says when the next row lands,
  which is the most important thing on screen and previously the least visible.
- **A colourblind mode** (Settings, off by default) that stamps a shape on each
  box — circle, triangle, square, diamond. Red and green are both in the four
  colour set, which roughly 8% of men cannot reliably separate. The shapes sit
  on the left of the box so they never collide with a special box's icon.

## What is new here

- Screen shake, hit-stop on chained matches, landing squash-and-stretch,
  floating score popups, shockwave rings on specials and big combos
- Haptics (off/on in settings), which matter for players who play muted
- Auto-pause when the app goes to the background
- Boxes, columns and the frosted modal backdrops are single-quad shaders rather
  than stacks of `Paint` objects with blur mask filters
- Particles run on the GPU instead of being simulated per-particle in Dart
- Sounds play from a pre-allocated pool, so firing one never allocates
- Uncapped frame rate: 120Hz on ProMotion devices

## Shipping to App Store Connect

### One-time local setup

1. Install **Godot 4.7.2** (standard build, not .NET) — <https://godotengine.org/download>
2. In the editor: **Editor → Manage Export Templates → Download and Install**.
   The export fails without templates matching the editor version exactly.

### Every build

```bash
./godot/export_ios.sh
```

Godot cannot produce an `.ipa` off macOS, so this always emits an Xcode project
into `build/ios/` (gitignored). Then:

```bash
open build/ios/tripop.xcodeproj
```

Select **Any iOS Device**, **Product → Archive**, and distribute to App Store
Connect from the Organizer. Signing is automatic and the team is already set.

Bump `application/version` in `godot/export_presets.cfg` before each upload —
App Store Connect rejects a build number it has already seen.

### What is configured

| | |
|---|---|
| Bundle ID | `com.tripop` (unchanged, so this updates the existing listing) |
| Team | `J6KMZQ3J2M` |
| Version | `1.1.0`, build `11` (the Flutter build was `1.0.0+8`) |
| Orientation | Portrait only |
| Deployment target | iOS 15.0 (the AdMob plugin's floor) |
| Ads | AdMob via `addons/admob` (poingstudios/godot-admob-plugin 5.1.0). App ID in `project.godot` under `[admob]`; unit IDs at the top of `scripts/ads/admob_backend.gd`. Debug exports always use Google's test units. |
| Tracking prompt | `NSUserTrackingUsageDescription` is set. The ATT prompt itself is shown by Google's consent SDK, and only once an "IDFA explainer" message is published in AdMob → Privacy & messaging. |
| Renderer | GL Compatibility — see below, do not change casually |
| Encryption | `ITSAppUsesNonExemptEncryption=false`, so App Store Connect stops asking the export-compliance question on every upload |
| Privacy manifest | Generated by Godot, declares no tracking |

App icons are generated from `assets/icons/icon_1024.png`, which is the same
1024px artwork the current App Store build uses, so the listing does not change.

The export includes an iOS simulator slice, which makes `build/ios/` large
(~370 MB). That is only there so you can run it in the Simulator; Xcode strips
it when archiving, and the shipped app is far smaller.

## Shipping to Google Play

```bash
./godot/export_android.sh          # signed release bundle -> build/android/tripop.aab
./godot/export_android.sh --apk    # debug APK for a phone: adb install -r build/android/tripop-debug.apk
```

- Two presets share every setting but the format: `Android` (AAB, for Play) and
  `Android APK` (for sideloading). Package `com.tripop`, min SDK 24, target SDK 36,
  arm64-v8a + armeabi-v7a, immersive mode.
- It is a Gradle build, because the AdMob plugin ships as AARs. The build
  template is installed into `godot/android/` on demand and is not committed.
- Signing: the upload key's path, alias and password come from
  `godot/android-signing.env` (ignored by git); the header of the script lists
  the three variables. Create the key once with
  `keytool -genkeypair -v -keystore tripop-upload.jks -alias tripop-upload -keyalg RSA -keysize 2048 -validity 10000`
  and keep it out of the repo. Play App Signing holds the real signing key, so a
  lost upload key can be reset through Play support.
- Before every upload, bump `version/code` in **both** Android presets.
- The script refuses a release while `project.godot` has no
  `general/android/app_id` under `[admob]`: without it the plugin falls back to
  Google's sample app id. The Android ad units go in `LIVE_REWARDED` /
  `LIVE_INTERSTITIAL` in `scripts/ads/admob_backend.gd`.
- Android's back button pauses a run and leaves the app from the menu
  (`scripts/main.gd`; `quit_on_go_back` is off).
- Store text, data-safety answers and graphics: `docs/play-store/`.

## Things to know before shipping

- **High scores reset.** Flutter kept them in `NSUserDefaults` under
  `flutter.high_score`; this build uses `user://tripop.cfg`. Godot cannot read
  the old value without a native plugin. Existing testers will start from zero.
- **iOS 15 minimum, up from 12.** Godot 4.7 needs 14 and the AdMob plugin needs
  15. iPhone 6s and newer are unaffected; anything stuck on iOS 12–14 will not
  get the update.
- **The simulator build is x86_64 only**, because that is all Godot's simulator
  template contains. Build it with
  `xcodebuild -sdk iphonesimulator ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO`; it runs
  under Rosetta and several times slower than a device (launch takes ~15 s).
- **App Store Connect's privacy answers must change** now that the app shows
  ads: declare Device ID, Advertising Data, Product Interaction and Coarse
  Location as collected for third-party advertising.
- **The renderer is deliberately GL Compatibility, not Mobile.** The Mobile
  (Vulkan/MoltenVK) renderer makes Godot stamp
  `iphone-ipad-minimum-performance-a12` into `UIRequiredDeviceCapabilities`,
  which blocks installation on iPhone X, 8 and 7. Do not switch it without
  understanding that cost.
- **Download size grows**, roughly 15–25 MB to 35–45 MB, because the engine is
  linked into the app.
- **Analytics is not carried over.** Firebase has no first-party Godot support;
  it needs a third-party plugin or a small Swift plugin.
