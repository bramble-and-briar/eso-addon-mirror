# Souls Dialog

Talk to NPCs like in Dark Souls 3: plain subtitles that follow the voice, a choice panel at the bottom, a framed menu for merchants, the strip with the key when you look at someone, and a camera that stays yours.

## Install

Copy the `SoulsDialog` folder to `Documents\Elder Scrolls Online\live\AddOns\`, restart the game, and turn it on in the in-game Add-Ons menu. LibAddonMenu is optional: it adds the settings page.

## Use

Talk to anyone. The addon follows your own key settings; the keys below are the game's defaults.

| Key | While they talk | At the choices |
|---|---|---|
| **E** or left click | Next line | Pick the glowing choice |
| Mouse wheel | Zoom | Move the glow |
| **1 to 0** | Skip to the choices | Pick that choice |
| Leave key | Say goodbye | Pick the last choice |
| Mouse, W A S D | Look around, walk | Look around, walk |
| Cursor key (**.**) | Cursor on or off | Cursor on or off |

- Lines go on by themselves, in step with the voice. The game does not tell where in the text a voice is, so the addon estimates it and learns how fast each NPC speaks. The first talk with someone can be a little off.
- Texts without a voice go on at your reading speed.
- Merchants, bankers and stablemasters show their menu while they greet you, and do not say the greeting again when the store opens. Quest rewards use the same menu.
- If a goodbye is all there is to choose, the talk closes by itself after the last line. Pressing the key on the last line closes it sooner. You can turn this off.
- The leave key never flees from a guard or makes a permanent choice for you while the choices are still hidden. It shows them instead.
- Get the cursor out to hover over rewards, or to click the speaker that replays the voice.
- The interact prompt shows the same as the game's own: red for stealing, locks, bait, pickpocket chance. To put it somewhere else, click **Move it** in the settings and drag it, or use the two sliders below that.
- The glow around your target is hidden while you talk. Your own glow settings are never changed for good.
- The game does not let addons switch between walking and running. Your own key for it (Controls > Keybindings > Toggle Walk / Run) works during a talk, also when it is a number key.

## Settings

Settings > Addons > Souls Dialog, or type `/soulsdialog`: size of everything, black fade, font, free camera, zoom, glow, voice, reading speed, text sizes, hiding the subtitles while choosing, closing by itself, height, and the interact prompt with its place on the screen.

## Good to know

- Keyboard UI only. Gamepad mode keeps the game's own dialog.
- Shops, banks and other windows that open from a talk look the same as always.
- Turn off SlowDialogs. It delays the choices, which this addon already does.

## Credits

Font: EB Garamond, by Georg Duffner and Octavio Pardo, under the SIL Open Font License (`fonts/OFL.txt`). Trimmed to Western letters to save space.
