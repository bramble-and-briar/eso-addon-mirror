# ShadowStrikerr's World Boss Pathfinder

**AI disclosure.** This add-on was developed with AI-assisted code generation using OpenAI Codex. Automated Lua tests cover boss selection, progress, saved settings, and group rally behavior. During development, two PC clients verified the Nightmare Den character-status menu. The group confirmed rally auto-follow separately. Automatic defeat detection may miss an encounter.

**Credits.** ShadowStrikerr's SkyShard Pathfinder supplied the panel, route learning, ground arrows, and AUI trail implementation. ZeniMax Online Studios supplies the Zone Guide, achievements, group rally marker, and native UI textures. LibAddonMenu-2.0 by Seerah, sirinsidiator, and contributors provides optional settings. AUI - Advanced UI by Sensi provides the optional minimap.

Follow overland world boss locations with ground arrows and AUI minimap dots. Auto starts with the five nearest eligible undefeated bosses on your current map. AddOn Settings controls the distance limit, number of trails, and whether previously defeated bosses are included.

Click a Pathfinder pin on the world map to follow that boss. Click it again or choose **Auto** to go back to nearby bosses. The trail leads to the location listed by ESO. Boss spawn and respawn times depend on the game. If no recorded walk is available, the direct bearing may cross an obstacle.

The panel counts ESO clears and Pathfinder defeats recorded on the active character when ESO completion is enabled. Disable Count ESO completion for boss guidance to see the recorded-only total. Hover over the total to see the character checklist with native map clears and Pathfinder records, followed by available ESO account achievements. Automatic guidance counts bosses ESO shows as complete and bosses Pathfinder has recorded. Turn off **Count ESO completion for boss guidance** to use only Pathfinder's character records. If a kill was missed, right-click the boss and choose **Mark defeated on this character**. Use **Undo defeat on this character** to correct a mark. These actions update the active character’s Pathfinder checklist and pin status. ESO’s account-wide achievement criteria appear below the character checklist. ESO Default keeps ESO’s native boss skull when it is visible. Pathfinder can show a fallback pin when ESO has no marker on the displayed map. A native completed skull shows ESO’s map completion, and the tooltip identifies locally recorded character defeats separately. New profiles use ESO Default boss markers, feet and miles, and 100% panel opacity.

## Guild runs

1. On an overland map, the leader turns on the rally flag next to **Auto**, then left-clicks a Pathfinder boss pin. This starts the leader's trail and shares ESO's rally marker with the group. The leader can also right-click a pin for **Rally group here** at any time.
2. A member who wants their own arrows right-clicks the rally marker for **Follow boss trail**. This requires World Boss Pathfinder and a rally at a boss on the member's current overland map.
3. For hands-free switching as a group member, click the **rally flag** next to **Auto**. Green means auto-follow is on. Gray means it is off. Click it again to turn it off. Quick Settings and AddOn Settings also expose the same toggle. When the leader moves the rally to another boss on your current overland map, your active trail switches automatically, even with the map closed.

The rally flag is on by default for new profiles. Existing profiles retain their saved flag state. As leader, click Auto or click the selected boss again to remove the rally you placed on this map. Members auto-following it return to Auto. Members who picked a personal target keep that target. You can click a different boss and keep following it until the leader moves the rally again.

The commands still work. The leader can use `/wbp rally` after selecting a boss, and members can use `/wbp followrally`.

**Announce rally in group chat** is a separate setting in AddOn Settings. It is on by default for new profiles. When enabled, the leader's rally prepares a Party message such as “[World Boss Pathfinder] Group rally point set for Nightmare Den.” Close the world map to open the draft, then press Enter to send it. An open chat draft is left alone. Turning the chat option off leaves the rally flag and ground guidance active.

## Installation and controls

Extract the `WorldBossPathfinder` folder into ESO's `live/AddOns` folder and enable it in the Add-Ons list. AUI displays minimap dots when its minimap is on. LibAddonMenu-2.0 provides AddOn Settings and quick settings.

Use `/wbp` for quick settings, `/wbp auto` to resume automatic guidance, and `/wbp trail` for trail status. The panel chevron toggles arrows and dots together. Left-click the pause button to collapse to the boss icon and pause guidance and custom map pins. Click the icon to resume. Right-click the pause button to minimize to the title bar with guidance active. Keybindings are under **Controls → Keybindings → World Boss Pathfinder**.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
