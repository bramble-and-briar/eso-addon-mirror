# Anti DK 2.0 (AntiDK2) — v2.0

Dragonknight counter-play for ESO PvP (Cyrodiil, Imperial City, battlegrounds). AntiDK2 watches what
enemy DKs do to you and turns it into fast on-screen cues: AVOID → ROLL NOW alerts, a Corrosive Armor
card, a live radar of every DK on you, a death recap, and a saved encounter history.

v2 is built on two libraries:

| Library | What AntiDK2 uses it for |
|---|---|
| **LibFights** | The combat feed: incoming hits, DoT ticks and CC on you (`COMBAT_EVENT`), deaths with the death recap (`DEATH`), fight start/end, and its models (incoming DR %, predicted next Corrosive tick). AntiDK2 registers no `EVENT_COMBAT_EVENT` handlers of its own. |
| **LibESQL** | The saved table `antidk_encounters` and the live table `antidk_threats`. AntiDK2 never reads LibESQL's `abilities` table, so it never starts an ability scan. Ability names, icons and durations come straight from the game API, and DK skills are recognised by name, one ability at a time, as they hit you. |

## Features

| Feature | What you see |
|---|---|
| **AVOID alerts** | Shattering Rocks, Fossilize and Shifting Standard. Each card has the skill icon and the caster's name, shows **AVOID**, and changes to a pulsing **ROLL NOW** for stuns you can roll out of. A bar drains while the alert is up. Repeated events from one cast stay on one card. |
| **Corrosive Armor card** | How long you've been in the cloud, ticks per second, damage taken, tick count, a flash on crits, and LibFights' estimate of the next tick. |
| **DK radar** | One row per hostile DK, sorted by damage dealt to you. Each row shows the icon of the last skill they hit you with, their damage and hits, Molten Whip stack pips (**EMPOWERED** at 3), Power Lash pips (**READY** at 5), Wing Buffet count (amber during the stagger), and their share of all DK damage on you. The footer shows your incoming DR, the fight clock and DTPS. |
| **Death recap** | When a tracked DK kills you: their name, how much damage they did, their main skill, and your last hits taken (crits marked). |
| **History** | One row per DK per fight in `antidk_encounters`. Use `/antidk history`, or query it in the ESQL window. |

Stacks that live on the enemy (Seething Fury, Flame Lash) only show while that DK is your reticle
target. LibFights only sees events where you are the source or the target, so AntiDK2 reads these two
buffs with a filtered `EVENT_EFFECT_CHANGED` on `reticleover`.

## Look

Minimal and flat. Each panel is a single dark surface with a 1px hairline edge, 12px padding and three
text tones (value, label, meta). Color is used only where it carries meaning: AVOID is red, ROLL NOW is
yellow, Corrosive Armor is green, and stacks turn red once they're full. Bars are 2px, stack meters are
thin segments, and the only motion is a short fade. There are five accent themes (**Pride**, **Rose**,
**Ember**, **Mint**, **Mono**) and an adjustable background opacity. Frames hide in menus and ignore
mouse clicks unless they're unlocked.

### Layouts

Settings → Layout → **UI layout** (reloads the UI), or `/antidk layout`:

- **Clean** (default): the v2 look described above.
- **Classic**: the v1.5 look. Plain floating text, a main panel with Wing Buffet counts plus whip and lash
  stacks, and centered AVOID / ROLL NOW lines. It keeps its own colors, so theme and background opacity
  aren't offered. The death recap, which v1.5 didn't have, is drawn in the same style.

Both layouts share positions, scale, custom text and the show / hide settings. The settings panel only
lists what applies to the layout in use.

### Hiding frames

Settings → **Frames** has a switch for each frame, plus **Hide all frames** and **Hide out of combat**.
Hidden frames never show, not even while unlocked or previewing. Tracking and history keep running.
Frames are also cleared on every zone change, and they lock themselves again after a reload.

## Commands

| Command | Does |
|---|---|
| `/antidk` | Opens settings |
| `/antidk test` | Shows every frame with sample data |
| `/antidk hide` / `show` | Hides or shows every frame. Add `radar`, `corrosive`, `alerts` or `recap` for just one |
| `/antidk unlock` / `lock` | Lets you drag the frames / locks them again |
| `/antidk layout` | Switches between the Clean and Classic layouts and reloads the UI (`layout clean` / `layout classic` pick one) |
| `/antidk history` | Lists the DKs that did the most damage to you |
| `/antidk status` | Shows whether LibFights, LibESQL and history are working, and how many ability ids have been learned |
| `/antidk reset` | Clears current tracking state |
| `/antidk catalog` | Forgets the learned DK ability ids (they are learned again as they hit you) |

### SQL (ESQL window or `LibESQL.Select`)

```sql
SELECT enemy, SUM(damage) dmg, SUM(CASE WHEN killed_me THEN 1 ELSE 0 END) deaths FROM antidk_encounters GROUP BY enemy ORDER BY dmg DESC
SELECT * FROM antidk_threats
SELECT a.enemy, f.zone, f.dps FROM antidk_encounters a JOIN lf_fights f ON f.id = a.fight_id
```

## Install

Requires **LibFights**, **LibESQL** and **LibAddonMenu-2.0**. AntiDK2 calls `Start_Logging()` for
LibFights if no other add-on has already started it. You can turn this off in Settings → Data.

## Layout

```
AntiDK2.addon
src/Core.lua        namespace, ability ids, DK skill names, themes, fonts, defaults, helpers
src/Data.lua        ability info (game API), learned DK ids, LibESQL history + live table
src/Trackers.lua    all mechanic state (enemies, stacks, corrosive, alerts, deaths, history rows)
src/Feed.lua        LibFights callbacks + reticle-target buff watch
src/UI/Kit.lua      glass card / bar / pip / chip widgets, movable windows, animator
src/UI/Radar.lua    DK radar
src/UI/Corrosive.lua
src/UI/Alerts.lua
src/UI/Recap.lua
src/UI/Classic.lua  the v1.5 look (radar, corrosive, alerts)
src/Settings.lua    LibAddonMenu panel
src/Init.lua        load order, slash commands
legacy_v1.5/        the previous version, for reference (not loaded)
```

Saved settings from v1.5 still load (same SavedVariables name and version), and frame positions,
scales and tracker toggles carry over.
