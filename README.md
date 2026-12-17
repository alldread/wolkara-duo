<div align="center">

# Wolkara Duo

**World of Warcraft on a folding iPhone, played with your thumbs.**

A fork of [Wolkara](https://github.com/fJavierLasso/wolkara) tuned for one real setup:
a Paladin, an iPhone Duo held like a tiny laptop, and a lot of fishing.
Fold the phone and the bottom half turns into a controller.

[![License: MIT](https://img.shields.io/badge/license-MIT-c9a24b.svg)](LICENSE)
![iOS 27](https://img.shields.io/badge/iOS-27-1d3557.svg)
![WoW Forever 1.60.1](https://img.shields.io/badge/WoW%20Forever-1.60.1-1d3557.svg)
![Objective-C and UIKit](https://img.shields.io/badge/Objective--C-UIKit-1d3557.svg)
[![Built on Tolkara](https://img.shields.io/badge/built%20on-Tolkara-c9a24b.svg)](https://github.com/tolkara/tolkara)

<img src="docs/images/duo-combat.png" alt="The combat controller: two curved arcs of Paladin spells around a left and a right thumb stick, with Menu, Character, Bags, Trades, Map and Keyboard along the top" width="760">

</div>

## What it does

Wolkara already runs the real macOS WoW client on iPhone and iPad, locally, with no streaming.
This fork adds a controller built for the moment you fold the phone.

| Feature | What you get |
|---|---|
| **Fold aware layout** | Open flat, you get the normal full screen game. Fold it horizontally and the game sits on the top half while the bottom half becomes a thumb controller. Book posture keeps the full view. |
| **Two thumb arcs** | Fourteen spells on two curved arcs around two sticks, so every button sits where a thumb lands, each showing the icon of whatever its key casts and its key (1 to 5, Q, E, R, F, Shift 1 to 5). |
| **Cooldowns on the buttons** | When you cast, the button darkens and a clock sweep counts it back, with the seconds in the middle, gold for the last three. The global cooldown shows as a lighter sweep on the rest. A small glint says the spell is ready. |
| **Swing ring** | While auto attack is on, a gold ring around Interact fills once per weapon swing and glints when the swing lands, so you can time your casts between swings. |
| **Edit any button** | Hold a spell for a moment (or tap the crest, then the pencil) and tap the one to change. Pick the key it sends, with Shift, Ctrl or Alt, and its picture: the icon of what the key casts, a photo, or any Wowhead link. Saved on the phone. |
| **Sticks that feel right** | Left stick holds W and S. Right stick turns with A and D and slides into camera look when you tilt it up or down. Let go and everything releases. |
| **Three modes** | Tap the winged crest to switch between **Combat**, **Fishing** and **Auctions**. The phone's outer screen opens straight into Fishing. |
| **Fishing mode** | One big **Cast** and one big **Reel In**. A small in game card shows what you just caught, with its icon and count. |
| **Bobber panel** | Optional: shows your fishing haul and auction prices from a companion service on your own PC, as tappable item cards. |
| **PaladinDuo addon** | A tiny Lua addon that maps the keys for Paladins only, for this session only. Disable it and your normal bindings come back. Nothing is saved to your account. |
| **Live WoW Forever** | A profile and edition entry for the live WoW Forever client (1.60.1), plus small tools for reading Blizzard's public CDN manifests. |

<p align="center">
  <img src="docs/images/duo-fishing.png" alt="Fishing mode: a Bobber strip with caught items across the top, then a large Cast button and a large Reel In button" width="49%">
  <img src="docs/images/duo-on-device.png" alt="The combat controller as it appears on a real iPhone Duo" width="49%">
</p>
<p align="center"><sub>Fishing mode, and the controller running on a real iPhone Duo.</sub></p>

## Confirmed on a real phone

On an iPhone Duo running iOS 27.3 with WoW Forever 1.60.1 (build 71427): logging in, entering the world, casting, jumping, bags and the map all work, driven from the thumb controller.

## Make it yours

Most of it happens on the phone: hold any spell button, then tap a button to give it a new key or picture. Your layout lives in `Documents/DuoControls/layout.json`.

For a different class or a different arc layout:

1. **Your keys in game.** [`support/Duo/PaladinDuo/PaladinDuo.lua`](support/Duo/PaladinDuo/PaladinDuo.lua) binds the default keys to action bar slots for Paladins. Change the `"PALADIN"` check to your class, or remove it and use your own bindings. The cooldowns and icons follow whatever your keys are bound to.
2. **Your arcs.** The default key for each slot is in [`translation/AppKit/DuoLayout.m`](translation/AppKit/DuoLayout.m) (`DefaultKeys`), and the arc geometry is in [`DuoControls.m`](translation/AppKit/DuoControls.m).
3. **Your fishing setup (optional).** See [`support/Duo/README.md`](support/Duo/README.md) for the Bobber panel. Without it, Fishing mode still works and simply shows the haul as offline.

## How the cooldowns reach the controller

The controller is an iPhone view, not part of the game, so the PaladinDuo addon hands it what the action bars already show. The addon reads each key's cooldown, what each key casts and the auto attack rhythm, and passes short messages through the game's own text to speech call. Wolkara catches anything starting with `wkduo1|` before it is spoken ([`DuoLink.m`](translation/AppKit/DuoLink.m)); real text to speech still plays. Nothing reads game memory.

The newest WoW engine can hide combat numbers from addons. The addon never works around that: when cooldowns are hidden it times each one from the cast the game confirms, using the spell's own cooldown length, and if that is hidden too, from your press. Type `/duo` in game to see which of the three it is using. Icons come from Wowhead's public tooltip data the first time a key casts something new, then from a cache on the phone.

The controller turns on only when a `Documents/DuoControls` folder exists on the phone, so a normal Wolkara install is not affected.

## Getting started

1. Build and install Wolkara first, following **[Build and run Wolkara](docs/GETTING_STARTED.md)**. You need a Mac with Xcode, XcodeGen and Python 3, your own Apple developer signing, and your own game account.
2. Create `Documents/DuoControls` on the phone (Finder file sharing works) and add your icons.
3. Copy `support/Duo/PaladinDuo` into the game's `Interface/AddOns` folder.
4. Launch, fold the phone, play.

## Tests

```bash
tools/test_emulation.sh                                          # engine, launcher and updater
SIMULATOR="iPhone Duo" tools/test_touch_controls_ui.sh --duo-test   # controller on a synthetic window
lua5.1 tests/test_duo_fishing.lua                                # PaladinDuo fishing card, no game needed
lua5.1 tests/test_duo_link.lua                                   # cooldown, icon and swing messages
```

## Fair play

Every button is one key press or one click, sent only when you touch it. There is no automatic fishing, no botting and nothing that reads or changes game memory. The addon only shows what the game already shows you: your loot line for the catch card, and your own action bar cooldowns and swing for the controller. This fork keeps Wolkara's [policy](docs/WOLKARA.md#policy) as is.

## Credits

- **[Tolkara](https://github.com/tolkara/tolkara)** by Vasilii Kharitonov and contributors: the runtime and macOS translation layer that makes any of this possible.
- **[Wolkara](https://github.com/fJavierLasso/wolkara)** by Javier Lasso: the WoW launcher, updater and touch input this fork starts from. Its original README is kept at [docs/WOLKARA.md](docs/WOLKARA.md).
- **Wolkara Duo** additions by [@alldread](https://github.com/alldread).

Released under the [MIT License](LICENSE), with third party notices in [NOTICE.md](NOTICE.md). No game files, game art or Apple system components are included.

Not affiliated with or endorsed by Blizzard Entertainment or Apple. World of Warcraft is a trademark of Blizzard Entertainment, Inc. iPhone is a trademark of Apple Inc.
