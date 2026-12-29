# Road Route 0.3.1

Place a map waypoint or track a quest. Open the map to see a route from your position. Your waypoint takes priority. When you reach it, the quest can take over.

- Purple leads to your waypoint. Blue leads to the nearest objective of your focused quest.
- Solid lines follow mapped roads and paths. Dots show estimated connections or off-road stretches.
- The route updates as you move. It also appears on minimaps that share the game's map.

## Commands

- Use `/roadroute` to toggle routes.
- Use `/roadroute info` to print the map ID, your position, the waypoint and the current route. Include this and a screenshot when reporting a bad turn.
- Use `/roadroutesettings` to change line width, colors and tracking options with LibAddonMenu-2.0 installed.

## Coverage

The 48 zone maps include the alliance zones and starter islands, Cyrodiil, Imperial City, Coldharbour, Craglorn, Eyevea, DLC and chapter regions through Solstice, and the two large Blackreach regions. Another 92 local maps cover cities, settlements, gates and districts. Three additional Leyawiin IDs use its city streets.

Road Route estimates a fast route within the current zone. It favors roads and paths and penalizes off-road travel, water and likely mountain terrain. The map cannot reveal every cliff, locked gate, quest phase, bridge or change of floor. On separate islands a dotted line can point across water. Use the appropriate boat or wayshrine. Cross-zone journeys, teleport planning, dungeons and delves are outside this version.

## Installation

Extract the RoadRoute folder into your ESO live AddOns folder. Keep RoadRoute.addon directly inside RoadRoute. Enable Road Route in ESO and use `/reloadui` if the add-on was already running. Your existing settings carry over.

## Changes

- 0.3.1 reuses routes to a fixed destination, skips unnecessary redraws and delays loading roads until a route is needed. It also clears stale quest guidance, handles placeholder player positions and keeps previous terrain detours from affecting new routes.
- 0.3.0 expands overland and city coverage, adds terrain-aware detours, clips the route at city map edges and loads one road network at a time.
- 0.2.0 adds Sunport and Shore's Stand streets, smoother curves and thinner lines.
- 0.1.0 introduces Solstice routing.
