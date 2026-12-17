# Duo touch controls

On a phone with a Documents/DuoControls folder, the game host uses the active UIKit division to size the game and the controller independently. An open screen keeps the usual Wolkara interface. Book posture also keeps the full view. A horizontal fold activates the controller. The short outer display defaults to Fishing. Game returns to the normal view and the fish symbol opens Bobber again.

Icons: by default each button shows the icon of whatever its key casts, fetched once from Wowhead's tooltip data when the addon reports a new spell or item, then cached in Documents/DuoControls/wowhead. Hold a spell button to enter edit mode and pick a photo or a Wowhead link instead. Hand placed files named after the original key (Documents/DuoControls/KEY.jpg, with S1 through S5 for the Shift keys) still work as a fallback; icons.json lists the reference Paladin's. The layout is saved in Documents/DuoControls/layout.json.

Cooldowns and the swing ring come from the addon through the controller link described in the main README. Test it with Lua 5.1 and tests/test_duo_link.lua.

Copy the PaladinDuo folder into the live game's Interface/AddOns directory. It uses session overrides for Paladins only. Removing or disabling the addon restores the game's own bindings. It never saves account bindings. Each action button maps to one key or mouse click. The left and right sticks hold W or S and A or D respectively. Centering a stick releases the key. The Trades menu contains Cooking, Smelting, First Aid, Fishing and the spellbook. A profession must be learned to use it.

Run the input fixture on a Duo simulator with `SIMULATOR="iPhone Duo" tools/test_touch_controls_ui.sh --duo-test`. It uses a synthetic window and no game files. For visual inspection use the fixture without arguments and select the half open posture in DeviceHub, with the hinge horizontal. The test makes its own empty controls folder in the fixture sandbox. An optional local copy of the icon files can go there.

Tap the winged crest to choose Combat, Fishing or Auctions. Turning uses A and D until a vertical tilt enters camera mode. Return to center to release the right mouse drag. F10 and F11 zoom on this Paladin only. The wheel keeps its existing assignments.

Bobber uses the owner's existing page for visual assets and effects. Package a local copy with `python3 support/Duo/bobber_panel.py path/to/fish.html path/to/Bobber.png build/duo/Fishing.html`. The source page is the PC service's /fish/ response. Install Fishing.html and a Bobber.json array of the owner's private HTTP service URLs in Documents/DuoControls. Keep all private files out of git. PC history uses a receive only socket. The original auction page uses /gold/?nofish#market. Full screen hides WoW and retains the page. Check the scan time in Gold Remote.

Cast sends F9. Reel In sends mouse button 5. No automatic fishing. The local English client addon recognizes personal loot during a Fishing channel and up to four seconds afterward. Its catch card is shown inside WoW and counts reset on reload. The independent PC haul displays its own item icons and counts. Tap an item to see its card.

Test the addon from the project root with Lua 5.1 and tests/test_duo_fishing.lua. The simulator fixture checks touch tracking, mode changes and button events. A device test is still required for real game behavior.
