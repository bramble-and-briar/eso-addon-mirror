# Road Route 0.4.13

Place a map waypoint or track a quest. Open the map to see a route from your position. Your waypoint takes priority. When you reach it, the quest can take over.

- Purple leads to your waypoint. Blue leads to the nearest objective of your focused quest.
- Solid lines follow mapped roads and paths, including trails painted as dots on the map. Dots show estimated connections or off-road stretches.
- Off-road shortcuts are optional. Turn them on to leave the road where that saves a lot of travel.
- The route updates as you move. It also appears on minimaps that share the game's map.

## Commands

- Use `/roadroute` to toggle routes.
- Use `/roadroute shortcuts` to turn off-road shortcuts on or off.
- Use `/roadroute info` to print the map ID, your position, the waypoint and the current route. Include this and a screenshot when reporting a bad turn.
- Use `/roadroutesettings` to change line width, colors and tracking options with LibAddonMenu-2.0 installed.

## Off-road shortcuts

This option is off by default. You can also find it in the settings.

With it on, the route still follows roads, but it may cut across open ground or swim across a river where that saves enough. A small hop is taken when the road is about twice as long. The longer the off-road stretch, the more it has to save. The northern Craglorn river crossing has a lower threshold of 1.45 so the route stays on the road until the bend. The add-on carries a set of shortcuts that were planned offline and checked against the map art, away from mountains, town walls, buildings, lava and the open sea. Your own start and destination can use open ground the same way.

Nothing here was read from the game world. A shortcut can still meet a ledge that the map does not show. Please report those with `/roadroute info`.

## Coverage

The 48 zone maps include the alliance zones and starter islands, Cyrodiil, Imperial City, Coldharbour, Craglorn, Eyevea, DLC and chapter regions through Solstice, and the two large Blackreach regions. Another 92 local maps cover cities, settlements, gates and districts. Three additional Leyawiin IDs use its city streets.

The add-on uses stored paths. It can miss trails on the map artwork. With shortcuts off, the route leaves the roads only to reach you or the marker, to cross a small gap, or where no road leads. It crosses open country between two roads only if that saves about half the width of the map or more.

Road Route estimates a fast route within the current zone. It favors roads and paths, penalizes off-road travel and water, and goes around mountains where the map shows a way. The map cannot reveal every cliff, locked gate, quest phase, bridge or change of floor. On separate islands a dotted line can point across water. Use the appropriate boat or wayshrine. Cross-zone journeys, teleport planning, dungeons and delves are outside this version.

## Installation

Extract the RoadRoute folder into your ESO live AddOns folder. Keep RoadRoute.addon directly inside RoadRoute. Enable Road Route in ESO and use `/reloadui` if the add-on was already running. Your existing settings carry over.

## Changes

- 0.4.13 keeps routes off the mountains around the large ruin in Alik'r, which can only be entered from the southwest, adds the two short roads beside it and joins the roads at the fort to the east. In Deshaan the east side of the walled town works as an exit again. Shortcuts that go around an obstacle are charged for their real length.
- 0.4.12 keeps closer to the roads with shortcuts on. It prefers small hops from road to road, and takes a long way across country only where that saves a lot.
- 0.4.11 treats the waterfall and rock ridge below the walled town in Deshaan as exit-only, with or without shortcuts, and no longer leads through the town wall. Detours no longer clip the corners of reported cliffs.
- 0.4.10 stays on the roads when shortcuts are off, also when that is a long way around. Before, it could still cut across open country from one road to another, for example in western Wrothgar.
- 0.4.9 routes around the mountain between the southern wayshrine and northern road in northeastern Craglorn, including when shortcuts are enabled.
- 0.4.8 follows small roads and painted dotted trails more closely across all zones. It also adds or reconnects 51 road and trail segments in 15 zones, including Craglorn and Glenumbra.
- 0.4.7 keeps the line on the road through the bend before the river shortcut in northern Craglorn.
- 0.4.6 makes the western Craglorn ledge exit-only. From below, use the eastern trail or the river.
- 0.4.5 follows the winding dotted trail west of the river in northern Craglorn, replacing a straight off-road connection.
- 0.4.4 connects the dotted trail in northern Craglorn to the main road and keeps routes off the slope between the trail and the river.
- 0.4.3 no longer leads across the long mountain ridge in western Craglorn, with or without shortcuts, and joins the road through the pass south of Dragonstar, which had a gap.
- 0.4.2 looks for a better way as soon as you leave the line, so the dots lead to the nearest good road instead of back to where you left it.
- 0.4.1 removes lines that were stored as roads by mistake, such as lava streams, lake shores, snow lines and walls, and puts the real roads back where such a line had replaced one. Roads and dotted paths on the map stay.
- 0.4.0 detects mountains much better on every zone map, so dotted lines go around them. It adds optional off-road shortcuts and keeps the line steady while you follow it.
- 0.3.1 reuses routes to a fixed destination, skips unnecessary redraws and delays loading roads until a route is needed. It also clears stale quest guidance, handles placeholder player positions and keeps previous terrain detours from affecting new routes.
- 0.3.0 expands overland and city coverage, adds terrain-aware detours, clips the route at city map edges and loads one road network at a time.
- 0.2.0 adds Sunport and Shore's Stand streets, smoother curves and thinner lines.
- 0.1.0 introduces Solstice routing.
