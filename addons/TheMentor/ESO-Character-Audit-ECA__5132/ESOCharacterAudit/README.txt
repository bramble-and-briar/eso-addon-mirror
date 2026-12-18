ESO CHARACTER AUDIT (ECA) 8.1.1
Personal Progress Control Tower | PC keyboard/mouse

PURPOSE
See what your character has learned, collected and still needs, where recorded
items are located, and which actions are worth reviewing next. The dashboard
uses stored observations, read-only game APIs and separately installed addons.
All gameplay actions remain yours. ECA does not buy, sell, move, use or research
items, move your character or accept/turn in quests. Map navigation is explicit.

INSTALL / UPGRADE
1. Exit ESO. Back up the existing ESOCharacterAudit addon folder and its
   ESOCharacterAudit.lua SavedVariables file, if present.
2. Replace only the ESOCharacterAudit folder under live/AddOns. Do not copy
   SavedVariables into AddOns or delete existing character data.
3. Enable ECA and the integration providers in ESO's Add-Ons menu. Install the
   providers' own required libraries separately, using their published instructions.
4. Log in and use /eca status. Use /eca ui for the dashboard. On a new install,
   use /eca scan when out of combat to build the initial character snapshot.
   If upgrading from an old snapshot, a full scan is needed to populate newly
   supported fields; do not delete the old snapshot to force migration.
5. For a global quest index use /eca quests all. For exploration use /eca zones.
   For remote inventory cache import use /eca storage. Scans are read-only.
6. Use /eca stop to cancel pending work and the current scan. It disables general
   live refresh; quest auto has its own setting (/eca quests auto off).
   /reloadui saves the data. Use /eca live on to resume general live refresh.

INTEGRATIONS
Required: LibCharacterKnowledge (AddOnVersion >=301050),
LibSets (AddOnVersion >=9040) and LibGPS (AddOnVersion >=73). Install their own dependencies separately.
Optional providers extend coverage as described below. Use current compatible
versions and their own required dependencies:
- LibCharacterKnowledge: motifs, learning items and research matching. A full
  scan without its motif catalog cannot be marked complete.
- LibSets: set sources, zones and DLC metadata.
- Inventory Insight (IIfA): imported storage across characters and other stores.
- LibQuestData, LibMapData and LibGPS: quest catalog and map resolution.
  LibGPS itself requires LibMapPing, LibDebugLogger and LibChatMessage.
- LibLeadDrop: Antiquity source hints.
- LibTreasure: map and survey source coordinates.
- Urich's Skill Point Finder (USPF): extended skill-point progress.
- Tamriel Trade Centre (optional for price-based planning): cached price quotes.
Each provider has its own install instructions and may require additional
libraries. The live acceptance test used ESO API 101051, LibCharacterKnowledge
3.1.5, LibSets 0.9.4 and LibGPS 3.3.3. Older versions are not individually
certified. No third-party libraries are bundled.

DASHBOARD
Goals: fixed priority daily plan, storage checks, turn-ins and progress links.
Overview / Character: recorded profile, collection totals and data freshness.
Sets / Traits / Recipes / Motifs / Collectibles: collected/known, missing/locked,
and unknown states. Filter and search the lists; use Back for parent views.
Progress: skill points, Antiquities, Scribing, fragments and data status.
Quests: current journal, saved goals and recorded quest locations.
Inventory: direct observations plus available imported storage, separately labeled.
Shopping: price and budget estimates for supported candidates, not a trading tool.
Zones: exploration, acquisition hints and Smart Farming Planner.

USE AND LIMITATIONS
- Recorded observations can be stale. Missing coverage is not an empty inventory.
  Remote caches may not contain the observation time. Guild items are not owned
  personal stock; check permissions. Equipped items are not spare copies.
- Market quotes can be stale or missing. Check the actual item and price yourself.
- DLC no-lock status does not establish all entry/quest requirements. Some maps
  have ambiguous or missing coordinates. Check the destination before navigating.
- Research timers and many profile fields are snapshots. Check the live game.
- Exact individual drop sources, script acquisition and quest availability can
  remain unknown. Recommendations are not time, value or drop-rate forecasts.
- The full scanner is sliced and does not run in combat. Failed/partial attempts
  retain prior complete snapshots where available; see Overview > Data status.
  Actual performance and compatibility depend on the client and installed addons.
- PC keyboard/mouse only; console/gamepad support is not established.

COMMANDS
/eca ui | /eca status | /eca scan | /eca stop | /eca hide
/eca tab Goals | /eca quests all | /eca quests map | /eca quests refresh
/eca quests pins | /eca quests pins off | /eca quests auto on | /eca quests auto off
/eca zones | /eca storage | /eca bank | /eca guild | /eca housing
/eca refresh sets | /eca refresh recipes | /eca refresh motifs
/eca refresh inventory | /eca refresh learnables | /eca refresh wallet
/eca refresh traits | /eca refresh collectibles | /eca live on | /eca live off
/eca launcher on | /eca launcher off | /eca launcher reset

PRIVACY / SUPPORT
ECA stores local account, character, progress, inventory and diagnostic information
in the game's SavedVariables. Do not publish that file or raw logs. Review and
redact private data before sharing diagnostics. No network upload is implemented
by ECA. Separately installed addons have their own behavior and privacy policies.
The version is shown in the lower-right corner of the dashboard and in /eca status.
Report version, game API, dependency versions, steps to reproduce and redacted
error text. Do not delete SavedVariables to troubleshoot before backing them up.

SUPPORT DEVELOPMENT
Support ECA Development

ECA is completely free.

Access to additional DLC areas helps me test new content, improve data accuracy and expand the addon's coverage.

If you enjoy using ECA and would like to support its continued development, Crown Store DLC gifts are greatly appreciated.

Current DLC Wishlist

- Summerset
- Elsweyr
- Dragonhold
- Clockwork City
- Necrom
- Gold Road

The wishlist will be updated as additional DLC content becomes available to me.

Thank you for supporting ECA and helping make it better for the entire ESO community.

Please contact the author via the addon listing before gifting.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
