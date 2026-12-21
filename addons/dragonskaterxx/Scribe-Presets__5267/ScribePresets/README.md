# Scribe Presets

Save scribing setups (a grimoire plus its Focus, Signature and Affix scripts), then re-scribe one with a single click at a Scribing Altar.

## Install

Copy the `ScribePresets` folder to:

```
Documents\Elder Scrolls Online\live\AddOns\ScribePresets
```

Then turn it on in the in-game Add-Ons menu, or type `/reloadui` if the game is already running.

## Use

Open a Scribing Altar. The **Presets** panel appears to the left of the scribing window. Drag it to move it, or drag any edge or corner to resize it; it remembers both.

- **Save Selection:** saves the grimoire and three scripts picked in the scribing window. You don't have to scribe it first, so saving costs no ink. If only a grimoire is picked, it saves the scripts that grimoire has scribed now.
- **Snapshot Bars:** saves every scribed skill on both your front and back bars, with its current scripts.
- **Click a line** to scribe that setup. A dialog shows the ink cost first. Tick **Don't ask again** in it to scribe straight away from then on. Type `/spre confirm` to turn the dialog back on (or off).
- **Right-click a line** for Delete, Rename and up/down arrows. The menu stays open while you click the arrows, so you can move a line several places in a row. Rename starts with the line's current text; whatever you type replaces the whole line (grimoire and scripts). Clear the box to go back to the grimoire and scripts. Hovering still shows the skill tooltip.
- Hover a line to see the full ability tooltip with those scripts.
- **Character dropdown** (bottom right): pick any character on your account to see and manage their list. Save Selection and Snapshot Bars add to the list you're viewing.

You can save several setups for the same grimoire; they're listed next to each other. Line colors: **green** means it's already scribed that way, **red** means this character is missing the grimoire or a script.

## Closing the panel

Click the **x** in the panel's top right to close it. It stays closed at later altar visits too, until you type `/spre`, which shows it again.

## Chat messages

The addon posts short notes in chat (saved, scribed, and so on). Type `/spre chat` to turn them off or back on. Errors still flash on screen while they're off.

The panel is keyboard UI only.

## Limits (set by the game)

- You have to be using a Scribing Altar. Scribing can't happen anywhere else.
- Each re-scribe costs Luminous Ink, the same as doing it by hand.
- A skill holds one set of scripts at a time. Scribing a setup overwrites whatever that skill had.
- Each character has its own list. The panel opens on the character you're logged in as; use the dropdown in the bottom right to view or edit another character's list. Clicking a line always scribes on the character you're playing, and green/red are checked against that character.

## Files

- `ScribePresets.txt`: addon manifest
- `ScribePresets.lua`: saved setups, scribe queue (uses `RequestScribe`), the `/spre` command
- `ScribePresets_UI.lua`: the panel attached to the keyboard scribing scene

Built against API 101051. When ZOS ships a new API version, bump `## APIVersion` in `ScribePresets.txt`.

