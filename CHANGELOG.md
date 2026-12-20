# Changes

What changed, newest first. Written each night from the day's work.

## 2026-12-19
- Fixed a startup problem where the app could fail to connect to the Duo device if the device sent a status update at the same moment as its first set of information. The app now accepts the first valid reply and carries on.
- Kept the safety checks that confirm the device is the right one before connecting.
- The app now releases its temporary local network connection once the connection test finishes.
- Made the connection retry and timeout checks more reliable.
- Tested on an iPhone with a Duo over WiFi, where it worked. Starting up fully over cellular still needs to be checked.

## 2026-12-17
- The Duo controller now shows cooldowns on each button, with a clock sweep and a countdown timer.
- The Interact button now has a swing ring that follows your auto attack rhythm.
- You can change the key for any spell button, including Shift, Ctrl or Alt combinations.
- You can give any spell button a new picture, taken from the game, a photo or a Wowhead link.
- The controller now knows what each key casts, because the PaladinDuo addon passes that along.
- When the game hides cooldowns from addons, the addon now times them itself from the confirmed cast or the key press.

## 2026-12-16
- Added an iPhone Duo thumb controller. When the phone folds sideways, the game fills the top half and the bottom half turns into a controller with two curved spell arcs, two sticks, and Combat, Fishing and Auctions modes.
- Added an optional Bobber panel and a companion addon that links the controller to your PaladinDuo session.
- Added support for the live WoW Forever client, including a new spot in the edition list and a profile that points at the live game.
- Server lists from the content network now survive updates instead of being wiped.
- Crash reports now show more detail, which makes problems easier to track down.
- Added small tools for reading Blizzard's public content manifests.
- Added experimental bridge tools for running with an external JIT (a speed-boosting way of running code).
- Wrote a new README for Wolkara Duo with screenshots, and moved the original Wolkara README into the docs folder with its links intact.
- Gave the feature table in the README a header row.
