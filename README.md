# iOS Cylinder

Cylinder's page effects on iOS 27: your home screen turns, bends or flies apart as you swipe. Built into [Cyanide Terminus](https://github.com/kolbicz/Cyanide-terminus), so it needs no jailbreak.

![Twelve of the effects, each at four moments of a swipe](effects.png)

| Version | Based on | iOS supported by Cyanide |
| --- | --- | --- |
| 1.0.0 | Cyanide 2.0.8 (Beta 6) | 27.0 to 27.2.1, [selected models](SUPPORT-MATRIX.md) |

- **All 62 of Cylinder's effects**, from the original scripts, and nine more. Combine as many as you like.
- **See it first.** The effect list has a live preview.
- **Follows your finger** both ways, and does nothing while the home screen is still.
- **Snow** is included too: snowfall over your icons, as light or heavy as you want.
- **Nothing permanent.** Changes live in memory, and a respring removes them.

> **Back up first.** Cyanide modifies the running system, so a run can crash or restart your iPhone. Keep Cyanide open and the screen on until it says the run is finished.

## What has been tested

| | |
| --- | --- |
| On a phone | Cube, with an earlier build, on iPhone 18 Pro Max with iOS 27.0.1. **This version, the other effects and Snow have not been run on a phone yet.** |
| On a Mac | Every effect, played back by Core Animation and compared with its script, then applied to a stand-in home screen and removed again |
| Other iOS 27 versions | The system methods it uses were checked in iOS 27.0.1, and [Apple's changes](https://github.com/blacktop/ipsw-diffs) from 27.0 beta 1 to 27.2.1 don't touch them. Not run on those versions. |

If something it needs is missing, it stops and changes nothing. Reports from other devices are welcome in [Issues](https://github.com/vishalvinjapuri/ios-cylinder/issues).

## Install

1. Download the IPA from [Releases](https://github.com/vishalvinjapuri/ios-cylinder/releases/latest).
2. Install it with Sideloadly, signed with your own Apple ID. If you already sideloaded Cyanide, use the same Apple ID and bundle ID to update it in place.

This is a modified copy of the whole Cyanide app, and also has [Carrier Alias](https://github.com/vishalvinjapuri/ios-carrier-alias). Updating to an official Cyanide version without these tweaks removes them.

## Use

1. In Cyanide, turn on **Cylinder**, open its settings and tap **Choose Effect…**. **Combine** lets you pick several.
2. Run, and stay in Cyanide until it says the run is finished.
3. Swipe between home screen pages.

Run it again after a respring, or after moving many icons, adding widgets or changing the grid.

## Build

Requires a Mac with Xcode and an iOS SDK.

```sh
git clone https://github.com/vishalvinjapuri/ios-cylinder.git
cd ios-cylinder
./build.sh
```

The unsigned IPA is written to `build/Cyanide.ipa`. Run the tests with `tests/cylinder/run.sh`.

## How it works

Cyanide can't load code into SpringBoard, so Cylinder can't run there. Instead the scripts run once inside Cyanide, on your own icon layout. What they do becomes ordinary Core Animation keyframes, which SpringBoard then moves through as the pages scroll.

- [`cylinder_recorder.m`](Cyanide/tweaks/cylinder_recorder.m) runs the scripts and picks the keyframes.
- [`cylinder.m`](Cyanide/tweaks/cylinder.m) hands them to SpringBoard and ties them to the scroll position.
- [`snow.m`](Cyanide/tweaks/snow.m) is Snow.

## Limits

- Only home screen pages move, not folders, the Dock, Today View or the App Library.
- Effects that depend on how fast you swipe (Foosball, Roadrunner) always play as for a steady swipe.
- The sides of a cube are hidden once they turn away. In the original, their mirrored backs can show for a moment.

## Credits and license

- [Cylinder](https://github.com/rweichler/cylinder) by Reed Weichler and [Cylinder-Reborn](https://github.com/ryannair05/Cylinder-Reborn) by Ryan Nair. The effects are by Beta382, cylgom, gertab, JGTweaks, KnifeOfPi, Qaanol, r_idn, rweichler, supermamon and ViktorX11 ([MIT](Cyanide/LICENSE-Cylinder)).
- [ossieandco](https://github.com/Ping-2o/lara-f2/pull/238) had Cylinder running on iOS 27 first, in lara-f2, and the idea of playing recorded animations from the scroll position is theirs.
- [Lua](https://www.lua.org) by Lua.org, PUC-Rio ([MIT](Cyanide/LICENSE-Lua)).
- Cyanide is by [kolbicz](https://github.com/kolbicz) and the contributors credited in [its README](CYANIDE.md).

[AGPL-3.0](LICENSE), like Cyanide. Parts from others keep the licenses listed in [CYANIDE.md](CYANIDE.md#license). Not affiliated with Apple.
