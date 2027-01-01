# Trophy Tracker

**AI disclosure:** the code for this add-on was written by AI (Claude, by Anthropic) under the direction of @moo.cifer.

Tracks kills, drops and drop rates for ESO's eight monster trophy achievements (51 trophies). No libraries required; install LibAddonMenu-2.0 if you want the settings menu.

## Commands

| Command | What it does |
| --- | --- |
| `/trophies` | Open or close the window (it also closes when you move) |
| `/trophies settings` | Open the settings menu |
| `/trophies debug` | Print how each kill is counted, or why it was ignored |
| `/trophies unmatched` | List enemies killed this session that aren't linked to a trophy |
| `/trophies reset` | Erase all counts (asks for confirmation) |

## How counting works

- Counts start when the add-on is installed. The game has no record of earlier kills. The Collected column comes from the achievements, so it does include trophies found earlier.
- Drop rate = trophies looted / kills. Bodies you don't loot still count as kills, so loot everything for an accurate rate.
- In a group, hit each enemy at least once to make sure it counts, even if someone else lands the killing blow. Enemies you never hit are often missed, because the game doesn't tell add-ons what died.
- Counts are shared by all characters on an account, and kept separately for each server.
- Enemies are recognised by their English names, so kill counting needs the English game client.

## Settings

Change the font, font size and row colors under Settings > Add-Ons > Trophy Tracker. The window resizes to fit the text; if a font size would be too wide for the screen, the largest one that fits is used. The Defaults button resets the appearance only. Reset counters is a separate button that asks for confirmation.

## Fixing an enemy that isn't counted

Add its name to the right trophy in `Data.lua`: `match` for a word that identifies the whole creature family, or `exact` for one specific enemy. Then type `/reloadui` in game.

## Credits

Creature and location data is summarised from the [UESP wiki](https://en.uesp.net/wiki/Online:Trophies) (CC BY-SA).
