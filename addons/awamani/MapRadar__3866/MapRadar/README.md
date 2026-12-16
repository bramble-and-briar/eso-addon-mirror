# MapRadar

Shows map pins on your screen, turned to the direction you're looking, in two modes:

- **Radar:** a small round radar.
- **Overlay:** pins spread over the whole screen, where they are around you.

Press the MapRadar hotkey once to switch modes, or twice to open the settings. `/mr mode` and `/mr config` do the same.

## Features

- Pins for quests (Quest Map's too), wayshrines, your group, delves, dungeons, portals and dolmens, and world bosses. With LoreBooks, HarvestMap or MapPins installed, also their books, nodes and chests.
- Distance in metres under each pin, and pointers towards quest pins.
- Pins fade and shrink with distance.
- Pins beyond the edge stack outward instead of piling up on it. The closest pin stays on the edge, with quest and group pins placed first.
- Pins with the same icon closer than 10 m are drawn once, for example one place added by several addons.
- A speed widget.

## Settings

Each mode has its own settings:

- which pin types to show;
- Show distance and Show pointers;
- Max distance: pins further away aren't shown (quest and group pins ignore it);
- Zoom: metres from the center to the edge (radar 110, overlay 540 by default);
- Stack edge (on by default);
- Min and Max Alpha, Min and Max Scale;
- Hide texture (radar only).

Common settings: Show speed and Share map data.

## Slash commands

`/mapradar` works too.

| Command | What it does |
|---|---|
| `/mr config` | Open the settings |
| `/mr mode` | Switch between radar and overlay |
| `/mr all` | Show all pins (not saved) |
| `/mr speed` | Show or hide the speed widget |
| `/mr share` | Turn sharing map data on or off |
| `/mr recalibrate` | Forget the current map's measured scale and measure it again |

For checking measurements:

| Command | What it does |
|---|---|
| `/mr pending` | Maps being measured, with points and coverage. Calc calculates one now |
| `/mr report` | Measured maps, compared with the scale MapRadar ships |
| `/mr check` | The groups of points found on each measured map |
| `/mr calibrate` | The calibrator window for the current map |
| `/mr reset` | Clear the calibrator window's list |
| `/mr debug` | Debug messages in chat |

For addon development: `/mr names`, `/mr para` and `/mr analyzer` (performance readings).

## Distances and map scale

The game gives addons positions from 0 to 1 across the current map, not metres. Every map has its own scale: each zone, city, floor, delve and dungeon wing. MapRadar ships a measured scale for about 2,100 maps.

On a map it has no scale for, MapRadar measures one while you move:

- It notes where you've been on a 10 m grid, and keeps it between sessions.
- Until then, distances are estimates from the first 10, 100 and 200 m you walk, shown in **yellow**.
- Once you've covered about half the map (across, down or diagonally), or a small room after a few visits, the scale is saved and distances turn **white**.
- Points that don't fit, such as an interior that shows its zone's map, are dropped. If too many disagree, the map is measured again.
- Nothing is measured while the world map is open.

MapRadar also measures maps that already have a scale, once per account, to double-check them. The radar keeps the shipped value there. Maps that players have already confirmed aren't measured.

If a map's distances look wrong, use `/mr recalibrate` on it.

## Sharing map data (optional)

Measurements from many players help fill in maps that have no scale yet and correct the ones that are off.

- MapRadar asks once, with a popup at a quiet moment (not in combat, a dungeon, a trial, Cyrodiil, Imperial City or a battleground). Nothing is sent unless you agree.
- If you agree, your results go to the author (@awamani, on the EU and NA megaservers) in an in-game mail, "MapRadar map data", when you open your mailbox. A mail holds up to 64 results and goes once it's full, or once your results have waited a week, so the author's mailbox doesn't fill with small ones. A chat message tells you each time. Each map is sent once, and again only if its value changes.
- The mail contains:
  - for each map: its ID, the measured scale, how many points and how much coverage it was measured from, how it was calculated, and what kind of place it is (zone, city, delve, public dungeon, dungeon, solo dungeon or trial), worked out while you were there;
  - for a map whose measured scale differs by more than 0.5% from the game's own scale (read from the game while you were on the map), that scale too, so such maps can be looked at;
  - the addon version, the game API version and the calculation version;
  - a number made from your @name, so results from one account can be grouped. The mail shows your @name as its sender anyway, like every mail.
- Nothing else is sent: no positions, characters or anything else about your game.
- Turn it on or off any time with `/mr share` or "Share map data" in the settings. Without it, the measurements only stay in your saved variables.
